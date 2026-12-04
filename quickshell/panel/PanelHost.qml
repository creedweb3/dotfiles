import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import "../common"

// Holds the bar's pop-ups (quick panel, mini player) on the focused screen.
// A full-screen layer below the bar strip dims what is behind and/or the pop-up casts a
// shadow (Settings > Panels > behind open panels: Prefs.depth, Prefs.sdim); clicking
// outside or pressing Escape closes. The bar itself stays clickable.
// IPC: `qs -c rice ipc call panel toggle` (SUPER+X), `... panel system disk` (a system detail view).
PanelWindow {
    id: host

    readonly property bool open: Popup.mode !== ""
    // closing leaves the system tab's detail view, so the next opening starts on the tab
    onOpenChanged: if (!open) Stats.view = ""
    // keeps the last pop-up drawn while it fades out
    property string shownMode: "panel"

    // follows the focused monitor only while closed: once open it stays put, so moving focus to
    // another monitor never carries the panel over (and on top of that monitor's bar)
    Binding on screen {
        when: !host.live
        value: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name) ?? Quickshell.screens[0]
        restoreMode: Binding.RestoreNone
    }
    // a move maps the window again, on top of its layer: let the bars rise back above it (Bar.qml)
    onScreenChanged: Popup.hostMoved()
    // Always mapped, empty and click-through while closed: opening then draws into a window that
    // already exists, so there is no Hyprland fade-in, no flash of the bar under the dim, and it
    // opens a little sooner. `live` is when it is on screen (closing animation included).
    readonly property bool live: open || content.opacity > 0 || reveal.busy
    visible: true
    // only takes the mouse while open: during the closing animation (or if it ever stuck) clicks pass
    // through, so a pop-up that is going away can never swallow the bar or the desktop
    mask: open ? null : noInput
    Region {
        id: noInput
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    // the whole screen: the dim and blur run behind the bar too, so there is no bright band
    // around it; the bar rises above this layer while it is open (Bar.qml)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "rice-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // tell the bar (Bar.qml) and the spinning discs while this is on screen, closing animation
    // included. Delayed: on close, `open` turns false a moment before onModeChanged starts the
    // closing animation (reveal.busy), so `live` went false, true, false in one go, and the disc
    // stopped and restarted as the panel began to close; this passes on only the settled value.
    Binding {
        target: Popup
        property: "panelShown"
        value: host.live
        delayed: true
    }

    Connections {
        target: Popup
        function onModeChanged() {
            if (Popup.mode !== "") {
                host.shownMode = Popup.mode;
                reveal.play();
            } else {
                reveal.unplay();
            }
        }
    }

    Binding {
        target: Stats
        property: "detail"
        value: host.open && host.shownMode === "panel"
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: host.open || reveal.busy ? 1 : 0
        focus: true

        Keys.onEscapePressed: Popup.close()

        Rectangle {
            id: scrim
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, Prefs.scrimAlpha)
            // fades out over the whole un-build, slow at first: Hyprland blurs this layer only
            // where it is over 5% opaque (hyprland.lua, ignore_alpha), so with the quick fade the
            // blur cut off with a jump halfway through closing; now it holds almost to the end
            opacity: host.open ? 1 : 0
            Behavior on opacity {
                NumberAnimation { duration: host.open ? 180 : 300; easing.type: host.open ? Easing.OutCubic : Easing.InQuad }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: Popup.close()
            }
        }

        // the panel slides down out from under the bar and/or pixel-builds (PanelReveal, Settings > Panels > open motion)
        PanelReveal {
            id: reveal
            // top edge in line with the windows' top edges
            y: Theme.popupTop - host.margins.top
            x: host.shownMode === "player" ? Math.max(Theme.barSide, Math.min(Popup.playerX, host.width - Theme.barSide - width)) : Theme.centre(host.width, width)
            width: ld.width
            height: ld.height
            // mini player: from the music box (its left part, next to the clock); quick panel: the centre
            originX: host.shownMode === "player" ? Popup.playerX + 60 - x : width / 2

            Loader {
                id: ld
                sourceComponent: host.shownMode === "player" ? player : panel
                layer.enabled: Prefs.shadow
                layer.effect: PanelShadow {}
            }
        }
    }

    Component {
        id: panel
        QuickPanel {}
    }
    Component {
        id: player
        MiniPlayer {}
    }

    IpcHandler {
        target: "panel"
        function toggle(): void {
            Popup.toggle("panel");
        }
        // close whatever pop-up this host shows (used by rice-gapcheck to start from a known state)
        function close(): void {
            Popup.close();
        }
        // the openTHX pop-up under the bar's thx box (SUPER+A)
        function thx(): void {
            Popup.thxRequested();
        }
        // the mini player under the bar's music box (as a click on the box)
        function player(): void {
            Popup.playerRequested();
        }
        // open the quick panel on its media tab
        function media(): void {
            Popup.open("panel", "media");
        }
        // the system tab, on one card's detail view (cpu, mem, gpu, disk, net) or "" for all
        function system(view: string): void {
            Stats.openView(["", "cpu", "mem", "gpu", "disk", "net"].indexOf(view) >= 0 ? view : "");
        }
    }
}
