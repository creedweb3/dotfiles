import QtQuick
import "../common"

// A text button in the bar's box style; primary is filled with the accent.
Rectangle {
    id: root

    property string text
    property bool primary: false
    readonly property bool hovered: mouse.containsMouse
    signal clicked()

    implicitWidth: Theme.snapUp(label.implicitWidth + 36)
    implicitHeight: Theme.boxHeight
    opacity: enabled ? 1 : 0.45
    color: primary ? (hovered ? Theme.mix(Theme.accent, Theme.fg, 0.85) : Theme.accent) : Theme.boxFill
    border.width: Theme.border
    border.color: primary || hovered ? Theme.edge : Theme.line
    Behavior on color {
        ColorAnimation { duration: 150 }
    }

    Label {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.primary ? Theme.bg : Theme.fg
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
