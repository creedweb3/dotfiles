// rice-toplevel-drag: the xdg-toplevel-drag-v1 Wayland protocol for Hyprland, as a plugin.
//
// Chromium browsers (Brave, Chrome, Vivaldi...) and Firefox use this protocol to drag a tab out of a
// window: the app attaches the tab's new window to the drag, and the compositor moves that window
// with the pointer until the drop. Hyprland 0.57 doesn't offer it, so Brave fell back to a plain
// drag-and-drop: a tab dragged past the top of the tab list split off into a new window that
// tiled away from the pointer and could not be dropped back, and the drag could get stuck and
// freeze Brave until a click or Esc.
//
// With the protocol offered, the window being dragged follows the pointer (floating, on top), and
// is left out of hit-testing while it does, so the window under it (another browser window's tab
// strip, to merge the tab back) gets the drag. On drop it goes back into the tiling layout, as any
// new window would. The protocol: wayland-protocols, staging/xdg-toplevel-drag/xdg-toplevel-drag-v1.xml.

#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/protocols/WaylandProtocol.hpp>
#include <hyprland/src/protocols/XDGShell.hpp>
#include <hyprland/src/protocols/core/DataDevice.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/layout/LayoutManager.hpp>
#include <hyprland/src/layout/target/Target.hpp>
#include <hyprland/src/managers/input/InputManager.hpp>
#include <hyprland/src/event/EventBus.hpp>

#include <wayland-server-core.h>

static HANDLE g_handle = nullptr;

// RICE_TLD_DEBUG=1 in Hyprland's environment: a trace in $XDG_RUNTIME_DIR/rice-toplevel-drag.log
#include <cstdio>
static FILE* g_dbg = nullptr;
#define DBG(...)                                                                                                                                                                   \
    do {                                                                                                                                                                           \
        if (g_dbg) {                                                                                                                                                               \
            std::fprintf(g_dbg, __VA_ARGS__);                                                                                                                                      \
            std::fputc('\n', g_dbg);                                                                                                                                              \
            std::fflush(g_dbg);                                                                                                                                                    \
        }                                                                                                                                                                          \
    } while (0)

// ---- the protocol's wire interfaces (from the XML; no generated code needed) --------------------
extern "C" {
static const wl_interface*  g_dragTypes[]   = {nullptr, nullptr, nullptr};
static const wl_message     g_dragReqs[]    = {{"destroy", "", g_dragTypes}, {"attach", "oii", g_dragTypes}};
static const wl_interface   g_dragIface     = {"xdg_toplevel_drag_v1", 1, 2, g_dragReqs, 0, nullptr};
static const wl_interface*  g_mgrGetTypes[] = {&g_dragIface, nullptr};
static const wl_message     g_mgrReqs[]     = {{"destroy", "", g_dragTypes}, {"get_xdg_toplevel_drag", "no", g_mgrGetTypes}};
static const wl_interface   g_mgrIface      = {"xdg_toplevel_drag_manager_v1", 1, 2, g_mgrReqs, 0, nullptr};
}

// The protocol's errors on misuse (a second mapped toplevel attached, destroying the drag
// object mid-drag) are not raised: a protocol error disconnects the app, which for a browser is a
// crash with every tab gone, while letting the request through costs nothing here.
enum : uint32_t {
    MGR_ERROR_INVALID_SOURCE = 0,
};

// ---- state: one drag object per get_xdg_toplevel_drag ------------------------------------------
struct SToplevelDrag {
    wl_resource*              resource = nullptr;
    WP<CWLDataSourceResource> source;
    WP<CXDGToplevelResource>  toplevel;
    Vector2D                  offset;      // pointer position inside the toplevel's window geometry
    PHLWINDOWREF              floated;     // the window we made floating, to tile again on drop
    bool                      dragging = false;
};

static std::vector<SToplevelDrag*> g_drags;
static bool                        g_released = false; // a tab drag's release is being completed

static PHLWINDOW windowOf(const SToplevelDrag* d) {
    if (!d->toplevel)
        return nullptr;
    auto w = d->toplevel->m_window.lock();
    return w && w->mapped() ? w : nullptr;
}

// the drag that currently has a mapped window riding on the pointer, if any
static SToplevelDrag* activeDrag() {
    for (auto* d : g_drags)
        if (d->dragging && windowOf(d))
            return d;
    return nullptr;
}

static void placeAtPointer(SToplevelDrag* d) {
    auto w = windowOf(d);
    if (!w)
        return;
    auto target = w->layoutTarget();
    if (!target)
        return;
    if (!target->floating()) {
        g_layoutManager->changeFloatingMode(target);
        d->floated = w;
    }
    const auto box = w->logicalBox().value_or(CBox{});
    const auto pos = g_pInputManager->getMouseCoordsInternal() - d->offset;
    g_layoutManager->setTargetGeom(CBox{pos.x, pos.y, box.w, box.h}, target);
    target->warpPositionSize(); // on the pointer now, not sliding after it (windowsMove animation)
    g_layoutManager->bringTargetToTop(target);
}

static void endDrag(SToplevelDrag* d) {
    if (!d->dragging)
        return;
    d->dragging = false;
    DBG("drag end");
    // back into the tiling layout where it was dropped, like any new window
    if (auto w = d->floated.lock(); w && w->mapped()) {
        auto target = w->layoutTarget();
        if (target && target->floating())
            g_layoutManager->changeFloatingMode(target);
    }
    d->floated.reset();
}

// A drag is on while Hyprland's DnD is active and this drag's data source is the one in use.
static void updateDrags() {
    const bool dnd = PROTO::data && PROTO::data->dndActive();
    for (auto* d : g_drags) {
        const bool on = dnd && d->source && d->source->m_dnd && !d->source->m_dropped;
        if (on && !d->dragging) {
            d->dragging = true;
            g_released  = false;
            DBG("drag start");
        } else if (!on && d->dragging)
            endDrag(d);
    }
}

// ---- requests -------------------------------------------------------------------------------------
static void destroyDrag(wl_resource* r) {
    auto* d = static_cast<SToplevelDrag*>(wl_resource_get_user_data(r));
    if (!d)
        return;
    endDrag(d);
    std::erase(g_drags, d);
    delete d;
}

static void dragDestroy(wl_client*, wl_resource* r) {
    wl_resource_destroy(r);
}

static void dragAttach(wl_client*, wl_resource* r, wl_resource* toplevelRes, int32_t x, int32_t y) {
    auto* d = static_cast<SToplevelDrag*>(wl_resource_get_user_data(r));
    if (!d)
        return;
    auto tl = CXDGToplevelResource::fromResource(toplevelRes);
    if (!tl)
        return;
    // a new toplevel replaces the last one (the browser closed it: the tab went into a tab strip)
    if (d->toplevel != tl)
        d->floated.reset();
    DBG("attach %d,%d", x, y);
    d->toplevel = tl;
    d->offset   = {(double)x, (double)y};
    updateDrags();
    if (d->dragging)
        placeAtPointer(d);
}

static const struct {
    void (*destroy)(wl_client*, wl_resource*);
    void (*attach)(wl_client*, wl_resource*, wl_resource*, int32_t, int32_t);
} g_dragImpl = {dragDestroy, dragAttach};

static void mgrDestroy(wl_client*, wl_resource* r) {
    wl_resource_destroy(r);
}

static void mgrGetDrag(wl_client* client, wl_resource* r, uint32_t id, wl_resource* sourceRes) {
    auto source = CWLDataSourceResource::fromResource(sourceRes);
    if (!source) {
        wl_resource_post_error(r, MGR_ERROR_INVALID_SOURCE, "not a wl_data_source");
        return;
    }
    auto* res = wl_resource_create(client, &g_dragIface, wl_resource_get_version(r), id);
    if (!res) {
        wl_client_post_no_memory(client);
        return;
    }
    auto* d     = new SToplevelDrag;
    d->resource = res;
    d->source   = source;
    g_drags.push_back(d);
    wl_resource_set_implementation(res, &g_dragImpl, d, destroyDrag);
}

static const struct {
    void (*destroy)(wl_client*, wl_resource*);
    void (*getDrag)(wl_client*, wl_resource*, uint32_t, wl_resource*);
} g_mgrImpl = {mgrDestroy, mgrGetDrag};

class CToplevelDragProtocol : public IWaylandProtocol {
  public:
    CToplevelDragProtocol() : IWaylandProtocol(&g_mgrIface, 1, "rice-toplevel-drag") {}
    void bindManager(wl_client* client, void*, uint32_t ver, uint32_t id) override {
        auto* res = wl_resource_create(client, &g_mgrIface, std::min<uint32_t>(ver, 1), id);
        if (!res) {
            wl_client_post_no_memory(client);
            return;
        }
        wl_resource_set_implementation(res, &g_mgrImpl, nullptr, nullptr);
    }
};

static UP<CToplevelDragProtocol> g_protocol;

// ---- hit-testing: the dragged window is see-through, so the window under it gets the drag ---------
using windowAtInternalFn = PHLWINDOW (*)(void*, const Vector2D&, uint16_t, PHLWINDOW, PHLWORKSPACE);
static CFunctionHook* g_hitHook = nullptr;

static PHLWINDOW hkWindowAtInternal(void* self, const Vector2D& pos, uint16_t props, PHLWINDOW ignore, PHLWORKSPACE ws) {
    auto orig = reinterpret_cast<windowAtInternalFn>(g_hitHook->m_original);
    if (!ignore)
        if (auto* d = activeDrag())
            ignore = windowOf(d);
    return orig(self, pos, props, ignore, ws);
}

// ---- the drop: a release with a window attached is a drop, never a cancel ----------------------
// Hyprland counts a drop as done only once the target app has read the dragged data, and aborts it
// otherwise: the source is told "cancelled". A browser dropping its own tab accepts the drop and
// finishes without reading anything, and when nothing under the pointer takes the drop there is no
// reader at all; either way the app was told to revert (the spec: a cancelled drag puts the tab
// back), undoing a tab merged into another window or a window placed by the drag. For a tab drag
// the release is the end of it: the source gets dnd_drop_performed + dnd_finished instead
// (Hyprland's own completeDrag), as on KDE. An abort before the release (Esc) still cancels, and
// the app reverts as it should.
using voidMemberFn = void (*)(void*);
static CFunctionHook* g_dropHook     = nullptr;
static CFunctionHook* g_abortHook    = nullptr;
static voidMemberFn   g_completeDrag = nullptr;
static bool           g_inDrop       = false;

// a tab drag (one with an xdg_toplevel_drag) is under way, its window attached or not: after a
// merge into another window's tab strip no window is attached, and a cancel would undo the merge
static bool tabDragOn() {
    for (auto* d : g_drags)
        if (d->dragging)
            return true;
    return false;
}

static void hkDropDrag(void* self) {
    DBG("dropDrag");
    g_inDrop   = true;
    g_released = tabDragOn();
    reinterpret_cast<voidMemberFn>(g_dropHook->m_original)(self);
    g_inDrop = false;
}

static void hkAbortDrag(void* self) {
    // g_released alone: the target's finish (the abort's other caller) can come after the drag
    // state already ended here
    const bool land = g_completeDrag && ((g_inDrop && tabDragOn()) || g_released);
    DBG("abortDrag: inDrop=%d released=%d -> %s", g_inDrop, g_released, land ? "complete" : "abort");
    g_released = false;
    if (land) {
        g_completeDrag(self);
        return;
    }
    reinterpret_cast<voidMemberFn>(g_abortHook->m_original)(self);
}

static CFunctionHook* hookByName(const std::string& name, const std::string& qualified, void* dest) {
    for (const auto& m : HyprlandAPI::findFunctionsByName(g_handle, name)) {
        if (m.demangled.find(qualified) == std::string::npos)
            continue;
        auto* h = HyprlandAPI::createFunctionHook(g_handle, m.address, dest);
        if (h && h->hook())
            return h;
        return nullptr;
    }
    return nullptr;
}

// ---- events -------------------------------------------------------------------------------------
static CHyprSignalListener g_onMove, g_onOpen, g_onTick;

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    g_handle = handle;
    if (getenv("RICE_TLD_DEBUG") && getenv("XDG_RUNTIME_DIR"))
        g_dbg = std::fopen((std::string(getenv("XDG_RUNTIME_DIR")) + "/rice-toplevel-drag.log").c_str(), "a");
    // (Hyprland itself refuses a plugin built against other headers, before this runs)

    g_hitHook    = hookByName("windowAtInternal", "CViewHitTester::windowAtInternal", (void*)&hkWindowAtInternal);
    g_dropHook   = hookByName("dropDrag", "CWLDataDeviceProtocol::dropDrag", (void*)&hkDropDrag);
    g_abortHook  = hookByName("abortDrag", "CWLDataDeviceProtocol::abortDrag", (void*)&hkAbortDrag);
    for (const auto& m : HyprlandAPI::findFunctionsByName(handle, "completeDrag"))
        if (m.demangled.find("CWLDataDeviceProtocol::completeDrag") != std::string::npos)
            g_completeDrag = reinterpret_cast<voidMemberFn>(m.address);
    DBG("hooks: hit=%d drop=%d abort=%d complete=%d", !!g_hitHook, !!g_dropHook, !!g_abortHook, !!g_completeDrag);
    if (!g_hitHook || !g_dropHook || !g_abortHook || !g_completeDrag)
        HyprlandAPI::addNotification(handle, "[rice-toplevel-drag] a hook failed: dragged-out tabs may not merge back or stay where dropped",
                                     CHyprColor{1.0, 0.6, 0.2, 1.0}, 8000);

    g_protocol = makeUnique<CToplevelDragProtocol>();

    g_onMove = Event::bus()->m_events.input.mouse.move.listen([](Vector2D, Event::SCallbackInfo&) {
        updateDrags();
        if (auto* d = activeDrag())
            placeAtPointer(d);
    });
    // A tab's new window maps after it was attached: float it under the pointer right away, and
    // don't focus it. Focusing it moves the pointer focus, and the drag with it, onto the dragged
    // window itself for a moment: Brave read that as the tab being over its own tab strip and
    // folded it back into the window it came from. (This event comes just before Hyprland's focus
    // decision for the new window.)
    g_onOpen = Event::bus()->m_events.window.open.listen([](PHLWINDOW w) {
        updateDrags();
        for (auto* d : g_drags) {
            if (!d->dragging || windowOf(d) != w)
                continue;
            w->m_state |= Desktop::View::WINDOW_STATE_NO_INITIAL_FOCUS;
            placeAtPointer(d);
        }
    });
    // the drop (button release) ends Hyprland's DnD without a pointer move: notice it
    g_onTick = Event::bus()->m_events.tick.listen([] { updateDrags(); });

    return {"rice-toplevel-drag", "xdg-toplevel-drag-v1: browser tabs dragged out follow the pointer", "rice", "1.0"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_onMove.reset();
    g_onOpen.reset();
    g_onTick.reset();
    for (auto* d : g_drags) {
        endDrag(d);
        // the resource outlives this plugin's code: it must not call back into it
        wl_resource_set_user_data(d->resource, nullptr);
        wl_resource_set_destructor(d->resource, nullptr);
        delete d;
    }
    g_drags.clear();
    g_protocol.reset();
}
