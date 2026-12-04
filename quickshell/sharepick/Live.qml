import QtQuick
import Quickshell.Wayland
import "../common"

// A live view of a monitor (ShellScreen) or a window (Toplevel), as large as fits in this item
// with its own shape kept, centred. `source` null shows nothing.
Item {
    id: root

    property var source: null
    property bool cursor: false
    // the picker itself, as a share of the source's width and height, centred: a monitor's live
    // view would show the picker showing itself, smaller and smaller; a plain box covers that
    property size cover: Qt.size(0, 0)
    readonly property bool ready: view.hasContent

    ScreencopyView {
        id: view
        anchors.centerIn: parent
        captureSource: root.source
        live: true
        paintCursor: root.cursor
        // the implicit size is the source's, shrunk to fit this box with its aspect kept
        constraintSize: Qt.size(root.width, root.height)
        width: implicitWidth
        height: implicitHeight
    }

    Rectangle {
        visible: root.cover.width > 0 && view.hasContent
        anchors.centerIn: view
        width: Math.round(view.width * root.cover.width)
        height: Math.round(view.height * root.cover.height)
        color: Theme.bg
        border.width: 1
        border.color: Theme.line
        Label {
            anchors.centerIn: parent
            text: "this picker"
            font.pixelSize: Theme.smallSize - 1
            color: Theme.dim
        }
    }
}
