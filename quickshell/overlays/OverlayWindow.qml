import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../common"

// A full-screen layer on the focused monitor for the rice's pop-ups. It takes the keyboard while open
// and dims what is behind it; a click on the dimmed part emits dismissed().
// Blur behind needs a Hyprland layer rule for the namespace "rice-<name>".
PanelWindow {
    id: win

    property string name
    property bool open: false
    // the bar stays visible and clickable on top of this overlay's dim (Bar.qml rises above it)
    property bool raiseBar: false
    // One at a time: opening this closes the quick panel, the pop-ups and any other overlay; opening
    // one of those closes this. The polkit prompt is left out (exclusive: false), so it is never closed
    // from under you.
    property bool exclusive: true
    onOpenChanged: {
        if (raiseBar) Popup.overlays = Math.max(0, Popup.overlays + (open ? 1 : -1))
        if (open && exclusive) {
            Popup.close()
            Popup.front = name
        }
    }
    Connections {
        target: Popup
        function onFrontChanged() {
            if (win.open && win.exclusive && Popup.front !== win.name)
                win.dismissed()
        }
    }
    property real dim: 0.45
    // true: stop at the bar's reserved space, so the bar stays visible and clickable above the layer
    property bool keepBar: false
    signal dismissed()
    default property alias content: holder.data

    // Move to the focused monitor first, then map, so the layer opens where the user is.
    function show() {
        const m = Hyprland.focusedMonitor
        const s = m ? Quickshell.screens.find(x => x.name === m.name) : null
        if (s) win.screen = s
        win.open = true
    }

    visible: open
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: keepBar ? ExclusionMode.Normal : ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-" + name
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, win.dim)
        MouseArea { anchors.fill: parent; onClicked: win.dismissed() }
    }
    Item { id: holder; anchors.fill: parent }
}
