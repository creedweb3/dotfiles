//@ pragma IconTheme Papirus-Dark
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "common"
import "sharepick"
import "sharepick/Lists.js" as Lists

// The screen-share picker: scripts/rice-sharepick starts it with `qs -p`, a Quickshell of its own
// that quits when you choose; its parts are in sharepick/. Tabs: monitors, windows, workspaces (when
// the portal offers them) and region, each choice a live thumbnail. Click picks, double click or
// enter shares, esc cancels. "remember this choice" (ticked when the portal passes --allow-token)
// lets the app ask again without the picker: Discord asks twice for one Go Live.
ShellRoot {
    id: root

    readonly property var outputs: Lists.outputs(Quickshell.env("XDPH_OUTPUT_SHARING_LIST") || "")
    readonly property var windows: Lists.windows(Quickshell.env("XDPH_WINDOW_SHARING_LIST") || "")
    readonly property var workspaces: Lists.workspaces(Quickshell.env("XDPH_WORKSPACE_SHARING_LIST_V3") || "")
    property bool remember: Quickshell.env("RICE_SHAREPICK_TOKEN") === "1"

    readonly property var tabs: [
        { key: "screen", label: "monitors", count: outputs.length },
        { key: "window", label: "windows", count: windows.length },
        { key: "workspace", label: "workspaces", count: workspaces.length },
        { key: "region", label: "region", count: -1 }
    ].filter(t => t.key !== "workspace" || t.count > 0)
    property int tab: 0
    readonly property string kind: tabs[tab].key

    // the pick on each tab: an index into its list, or the drawn region
    property int pickScreen: -1
    property int pickWindow: -1
    property int pickWorkspace: -1
    property var region: null
    property bool drawing: false

    readonly property var choice: {
        switch (kind) {
        case "screen": return pickScreen >= 0 ? { kind: "screen", name: outputs[pickScreen].name } : null
        case "window": return pickWindow >= 0 ? { kind: "window", id: windows[pickWindow].id } : null
        case "workspace": return pickWorkspace >= 0 ? { kind: "workspace", id: workspaces[pickWorkspace].id } : null
        case "region": return region
        }
        return null
    }

    function share() {
        if (kind === "region" && !region) return draw()
        if (!choice) return
        out.setText(Lists.answer(choice, remember) + "\n")
        Qt.quit()
    }
    function cancel() { Qt.quit() }   // nothing written: the wrapper prints nothing, the share is cancelled

    function count() {
        return kind === "screen" ? outputs.length : kind === "window" ? windows.length : kind === "workspace" ? workspaces.length : 0
    }
    function current() {
        return kind === "screen" ? pickScreen : kind === "window" ? pickWindow : kind === "workspace" ? pickWorkspace : -1
    }
    function pick(i) {
        if (kind === "screen") pickScreen = i
        else if (kind === "window") pickWindow = i
        else if (kind === "workspace") pickWorkspace = i
    }
    function step(d) {
        const n = count()
        if (n > 0) pick(current() < 0 ? 0 : (current() + d + n) % n)
    }

    // Region: the picker gets out of the way while slurp draws (as the stock picker does).
    function draw() {
        if (outputs.length === 0 || drawing) return
        drawing = true
        slurpDelay.restart()
    }
    Timer {
        id: slurpDelay
        interval: 220   // the layer's fade-out, so slurp's dim doesn't show the picker under it
        onTriggered: slurp.running = true
    }
    Process {
        id: slurp
        command: ["slurp", "-f", "%o %X %Y %W %H"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(" ")
                const o = root.outputs.find(x => x.name === f[0])
                const v = f.slice(1).map(n => parseInt(n, 10))
                if (o && v.length === 4 && v.every(n => n >= 0) && v[2] > 0 && v[3] > 0)
                    root.region = { kind: "region", name: o.name, x: v[0], y: v[1], w: v[2], h: v[3] }
            }
        }
        onExited: root.drawing = false
    }

    FileView {
        id: out
        path: Quickshell.env("RICE_SHAREPICK_OUT") || ""
        blockWrites: true   // written before Qt.quit(), so it must be on disk when setText returns
        printErrors: false
    }

    // ---- what the lists name, found in Quickshell / Hyprland for the thumbnails ----

    function screenFor(name) {
        return Quickshell.screens.find(s => s.name === name) ?? null
    }
    // xdph's titles had ' " $ ` turned into spaces; the same for comparing
    function clean(t) { return String(t ?? "").replace(/['"$`]/g, " ") }
    function toplevelFor(w) {
        const h = w.addr ? Hyprland.toplevels.values.find(t => t.address.replace(/^0x/, "").toLowerCase() === w.addr) : null
        if (h && h.wayland) return h.wayland
        return ToplevelManager.toplevels.values.find(t => clean(t.appId) === w.cls && clean(t.title) === w.title) ?? null
    }
    function hyprWindowFor(w) {
        return w.addr ? Hyprland.toplevels.values.find(t => t.address.replace(/^0x/, "").toLowerCase() === w.addr) ?? null : null
    }
    function hyprWorkspaceFor(name) {
        return Hyprland.workspaces.values.find(w => w.name === name) ?? null
    }
    function iconFor(cls) {
        const e = DesktopEntries.heuristicLookup(cls)
        return Quickshell.iconPath(e ? e.icon : cls, true)
    }

    Component.onCompleted: {
        Hyprland.refreshToplevels()     // window positions (lastIpcObject) for the workspace overviews
        Hyprland.refreshWorkspaces()
        const m = Hyprland.focusedMonitor
        const i = m ? outputs.findIndex(o => o.name === m.name) : -1
        pickScreen = outputs.length ? Math.max(0, i) : -1
    }

    PanelWindow {
        id: win

        screen: {
            const m = Hyprland.focusedMonitor
            return (m ? root.screenFor(m.name) : null) ?? Quickshell.screens[0]
        }
        visible: !root.drawing
        color: "transparent"
        implicitWidth: card.width
        implicitHeight: card.height
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "rice-sharepick"   // blurred behind, like the rice's other panels
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Rectangle {
            id: card

            readonly property real pad: Theme.inset
            width: Theme.snapEven(Math.min(1040, (win.screen ? win.screen.width : 1536) * 0.74))
            height: Theme.snapEven(Math.min(700, (win.screen ? win.screen.height : 864) * 0.8))
            color: Theme.glass
            border.width: Theme.border
            border.color: Theme.edge
            focus: true

            Keys.onPressed: e => {
                if (e.key === Qt.Key_Escape) root.cancel()
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.share()
                else if (e.key === Qt.Key_Tab) root.tab = (root.tab + 1) % root.tabs.length
                else if (e.key === Qt.Key_Backtab) root.tab = (root.tab + root.tabs.length - 1) % root.tabs.length
                else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) root.step(e.key === Qt.Key_Down ? 3 : 1)
                else if (e.key === Qt.Key_Left || e.key === Qt.Key_Up) root.step(e.key === Qt.Key_Up ? -3 : -1)
                else if (e.key === Qt.Key_Space) root.remember = !root.remember
                else if (e.key >= Qt.Key_1 && e.key < Qt.Key_1 + root.tabs.length) root.tab = e.key - Qt.Key_1
                else return
                e.accepted = true
            }

            // ---- header ----
            Label {
                id: title
                x: card.pad
                y: card.pad
                height: 18
                text: "SHARE YOUR SCREEN"
                font.pixelSize: Theme.smallSize
                font.letterSpacing: 3
                color: Theme.mix(Theme.fg, Theme.bg, 0.7)
            }
            Label {
                anchors.right: parent.right
                anchors.rightMargin: card.pad
                anchors.verticalCenter: title.verticalCenter
                text: "enter share · esc cancel · tab next"
                font.pixelSize: Theme.smallSize
                color: Theme.dim
            }

            // ---- tabs: the open one filled with the accent, like the bar's active workspace ----
            Row {
                id: tabRow
                x: card.pad
                y: title.y + title.height + 12
                spacing: Theme.gap
                readonly property real w: Theme.snap((card.width - 2 * card.pad - spacing * (root.tabs.length - 1)) / root.tabs.length)
                Repeater {
                    model: root.tabs
                    Rectangle {
                        id: tabBox
                        required property var modelData
                        required property int index
                        readonly property bool on: root.tab === index
                        width: tabRow.w
                        height: Theme.boxHeight
                        color: on ? Theme.accent : Theme.boxFill
                        border.width: Theme.border
                        border.color: on || tabMouse.containsMouse ? Theme.edge : Theme.line
                        Behavior on color {
                            ColorAnimation { duration: 150 }
                        }
                        Label {
                            anchors.centerIn: parent
                            text: tabBox.modelData.label + (tabBox.modelData.count >= 0 ? "  " + tabBox.modelData.count : "")
                            color: tabBox.on ? Theme.bg : Theme.fg
                        }
                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.tab = tabBox.index
                        }
                    }
                }
            }

            // ---- the choices ----
            Item {
                id: area
                x: card.pad
                y: tabRow.y + tabRow.height + Theme.cardGap
                width: card.width - 2 * card.pad
                height: footer.y - y - Theme.cardGap

                Loader {
                    anchors.fill: parent
                    sourceComponent: root.kind === "screen" ? screens
                        : root.kind === "window" ? wins
                        : root.kind === "workspace" ? spaces : regionPane
                }
            }

            // ---- footer: remember, cancel, share ----
            Item {
                id: footer
                x: card.pad
                width: card.width - 2 * card.pad
                height: Theme.boxHeight
                y: card.height - card.pad - height

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    Rectangle {
                        id: tick
                        width: 18
                        height: 18
                        anchors.verticalCenter: parent.verticalCenter
                        // ticked: solid accent with a dark check, like the bar's active workspace
                        color: root.remember ? Theme.accent : Theme.boxFill
                        border.width: Theme.border
                        border.color: root.remember || tickMouse.containsMouse ? Theme.edge : Theme.line
                        Label {
                            anchors.centerIn: parent
                            visible: root.remember
                            text: "✓"
                            font.pixelSize: 13
                            font.bold: true
                            color: Theme.bg
                        }
                    }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "remember this choice"
                    }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "the app's next ask is answered without this window"
                        font.pixelSize: Theme.smallSize
                        color: Theme.dim
                    }
                }
                MouseArea {
                    id: tickMouse
                    x: 0
                    width: 200
                    height: parent.height
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.remember = !root.remember
                }

                Row {
                    anchors.right: parent.right
                    height: parent.height
                    spacing: Theme.gap
                    Button {
                        text: "cancel"
                        onClicked: root.cancel()
                    }
                    Button {
                        text: root.kind === "region" && !root.region ? "draw" : "share"
                        primary: true
                        enabled: root.choice !== null || root.kind === "region"
                        onClicked: root.share()
                    }
                }
            }
        }
    }

    // ---- tab contents ----

    // monitors: the whole screen, live
    Component {
        id: screens
        Choices {
            cols: root.tabs.length   // one card per tab button, at the same width and gap
            gap: Theme.gap
            count: root.outputs.length
            delegate: Tile {
                id: st
                required property int index
                readonly property var o: root.outputs[index]
                title: o.name
                readonly property var mon: Hyprland.monitors.values.find(m => m.name === o.name) ?? null
                sub: o.w + "×" + o.h + (root.outputs.length > 1 ? "  at " + o.x + ", " + o.y : "")
                    + (mon && mon.activeWorkspace ? "  ·  workspace " + mon.activeWorkspace.name : "")
                selected: root.pickScreen === index
                onPicked: root.pickScreen = index
                onChosen: { root.pickScreen = index; root.share() }
                Live {
                    anchors.fill: parent
                    source: root.screenFor(st.o.name)
                    cover: win.screen && win.screen.name === st.o.name
                        ? Qt.size(card.width / win.screen.width, card.height / win.screen.height) : Qt.size(0, 0)
                }
            }
        }
    }

    // windows: each window live, even from another workspace
    Component {
        id: wins
        Choices {
            cols: root.tabs.length   // one card per tab button, at the same width and gap
            gap: Theme.gap
            count: root.windows.length
            empty: "no windows to share"
            delegate: Tile {
                id: wt
                required property int index
                readonly property var w: root.windows[index]
                readonly property var target: root.toplevelFor(w)
                readonly property var hypr: root.hyprWindowFor(w)
                title: w.title || w.cls
                sub: w.cls + (hypr && hypr.workspace ? "  ·  workspace " + hypr.workspace.name : "")
                icon: root.iconFor(w.cls)
                selected: root.pickWindow === index
                onPicked: root.pickWindow = index
                onChosen: { root.pickWindow = index; root.share() }
                Live {
                    id: wl
                    anchors.fill: parent
                    source: wt.target
                }
                // no picture (yet): the app's icon
                Image {
                    visible: !wl.ready
                    anchors.centerIn: parent
                    width: 48
                    height: 48
                    sourceSize: Qt.size(96, 96)
                    source: wt.icon
                    opacity: 0.5
                }
            }
        }
    }

    // workspaces: the one on screen live; the others as their windows (live) laid out over the
    // wallpaper where they sit
    Component {
        id: spaces
        Choices {
            cols: root.tabs.length   // one card per tab button, at the same width and gap
            gap: Theme.gap
            count: root.workspaces.length
            delegate: Tile {
                id: wst
                required property int index
                readonly property var ws: root.workspaces[index]
                readonly property var hws: root.hyprWorkspaceFor(ws.name)
                readonly property var mon: root.outputs.find(o => ws.outputs.indexOf(o.name) >= 0) ?? root.outputs[0] ?? null
                readonly property bool shown: !!(hws && hws.monitor && hws.monitor.activeWorkspace === hws)
                title: "workspace " + ws.name
                sub: (ws.outputs.join(", ") || "no monitor") + (shown ? "  ·  on screen" : "")
                selected: root.pickWorkspace === index
                onPicked: root.pickWorkspace = index
                onChosen: { root.pickWorkspace = index; root.share() }

                Live {
                    visible: wst.shown
                    anchors.fill: parent
                    source: wst.shown && wst.mon ? root.screenFor(wst.mon.name) : null
                    cover: wst.mon && win.screen && win.screen.name === wst.mon.name
                        ? Qt.size(card.width / win.screen.width, card.height / win.screen.height) : Qt.size(0, 0)
                }
                Item {
                    id: mini
                    visible: !wst.shown && wst.mon !== null
                    readonly property real k: wst.mon ? Math.min(parent.width / wst.mon.w, parent.height / wst.mon.h) : 1
                    width: wst.mon ? wst.mon.w * k : 0
                    height: wst.mon ? wst.mon.h * k : 0
                    anchors.centerIn: parent
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: Theme.wallpaperPath ? "file://" + Theme.wallpaperPath : ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 480
                        asynchronous: true
                        opacity: 0.6
                    }
                    Repeater {
                        model: mini.visible && wst.hws ? wst.hws.toplevels.values : []
                        Item {
                            id: mw
                            required property var modelData
                            readonly property var ipc: modelData.lastIpcObject
                            readonly property var at: ipc && ipc.at ? ipc.at : [0, 0]
                            readonly property var size: ipc && ipc.size ? ipc.size : [0, 0]
                            x: (at[0] - wst.mon.x) * mini.k
                            y: (at[1] - wst.mon.y) * mini.k
                            width: size[0] * mini.k
                            height: size[1] * mini.k
                            Rectangle {
                                anchors.fill: parent
                                color: Theme.alpha(Theme.bg, 0.5)
                                border.width: 1
                                border.color: Theme.line
                            }
                            Live {
                                anchors.fill: parent
                                source: mw.modelData.wayland
                            }
                        }
                    }
                }
            }
        }
    }

    // region: draw it with slurp, then a live view of just that part of the monitor
    Component {
        id: regionPane
        Item {
            id: rp
            readonly property var r: root.region
            readonly property var o: r ? root.outputs.find(x => x.name === r.name) ?? null : null

            Label {
                visible: !rp.r
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -24
                text: "draw the area to share on the screen; this window steps aside while you do"
                color: Theme.dim
            }
            Button {
                visible: !rp.r
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 16
                text: "draw a region"
                primary: true
                onClicked: root.draw()
            }

            Tile {
                id: rt
                visible: !!rp.r
                readonly property real k: rp.r ? Math.min((rp.width - 40) / rp.r.w, (rp.height - labelH - 40) / rp.r.h, 1.5) : 1
                width: rp.r ? Math.max(260, rp.r.w * k + 2 * (Theme.border + pad)) : 0
                height: rp.r ? rp.r.h * k + labelH + 2 * Theme.border + pad : 0
                anchors.horizontalCenter: parent.horizontalCenter
                title: rp.r ? rp.r.name + "  " + rp.r.w + "×" + rp.r.h : ""
                sub: rp.r ? "at " + rp.r.x + ", " + rp.r.y + "  ·  click to draw again" : ""
                selected: true
                onPicked: root.draw()
                onChosen: root.share()

                // the whole monitor's view, scaled and shifted so the region fills the box
                Item {
                    anchors.fill: parent
                    clip: true
                    ScreencopyView {
                        visible: !!rp.o
                        captureSource: rp.o ? root.screenFor(rp.o.name) : null
                        live: true
                        readonly property real k: rp.r ? parent.width / rp.r.w : 1
                        x: rp.r ? -rp.r.x * k : 0
                        y: rp.r ? -rp.r.y * k : 0
                        width: rp.o ? rp.o.w * k : 0
                        height: rp.o ? rp.o.h * k : 0
                    }
                }
            }
        }
    }
}
