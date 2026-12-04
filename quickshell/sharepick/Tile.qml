import QtQuick
import Quickshell.Widgets
import "../common"

// One choice in the share picker: a live preview above a label strip, outlined like a window
// (Theme.border in line, edge on hover). The chosen one is outlined in the accent and its label
// strip filled with it, like the bar's active workspace.
Rectangle {
    id: root

    property string title
    property string sub
    property string icon            // icon path; "" for none
    property bool selected: false
    default property alias preview: thumb.data
    readonly property bool hovered: mouse.containsMouse
    readonly property real labelH: 42
    readonly property real pad: 0       // the preview fills the card inside its border

    signal picked()
    signal chosen()                 // double click: share it at once

    color: Theme.boxFill
    border.width: Theme.border
    border.color: selected || hovered ? Theme.edge : Theme.line
    Behavior on border.color {
        ColorAnimation { duration: 150 }
    }

    // the preview, edge to edge inside the border, on a darker well so a letterboxed window still
    // reads as a box
    Rectangle {
        x: Theme.border + root.pad
        y: Theme.border + root.pad
        width: root.width - 2 * x
        height: root.height - root.labelH - y - Theme.border
        color: Theme.alpha(Theme.bg, 0.55)
        Item {
            id: thumb
            anchors.fill: parent
            clip: true
        }
    }

    Rectangle {
        id: strip
        x: Theme.border
        width: root.width - 2 * Theme.border
        height: root.labelH
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.border
        color: root.selected ? Theme.accent : "transparent"
        Behavior on color {
            ColorAnimation { duration: 150 }
        }

        readonly property color ink: root.selected ? Theme.bg : Theme.fg

        IconImage {
            id: ico
            visible: root.icon !== ""
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: 20
            source: root.icon
            asynchronous: true
        }
        Column {
            x: ico.visible ? ico.x + ico.width + 9 : 10
            width: strip.width - x - 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Label {
                width: parent.width
                text: root.title
                elide: Text.ElideRight
                color: strip.ink
            }
            Label {
                visible: root.sub !== ""
                width: parent.width
                text: root.sub
                elide: Text.ElideRight
                font.pixelSize: Theme.smallSize - 1
                color: root.selected ? Theme.alpha(Theme.bg, 0.75) : Theme.dim
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.picked()
        onDoubleClicked: root.chosen()
    }
}
