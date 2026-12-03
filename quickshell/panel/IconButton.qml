import QtQuick
import "../common"

// A bare icon that acts as a button: accent on hover, or while `toggled`.
// `checkable` (shuffle, repeat): an on/off switch that shows which it is in any palette, even one
// whose accent is the text colour: off is dim, on is full colour with a dot under it; `badge`
// adds a small mark at the top right (repeat one: "1").
Item {
    id: root

    property string icon
    property real size: 18
    property bool toggled: false
    property bool checkable: false
    property string badge: ""

    signal clicked

    implicitWidth: size + 10
    implicitHeight: size + 10
    opacity: enabled ? 1 : 0.35

    Icon {
        anchors.centerIn: parent
        path: root.icon
        size: root.size
        stroke: 1.8
        color: mouse.containsMouse || root.toggled ? Theme.accent : root.checkable ? Theme.dim : Theme.fg
    }
    Rectangle {
        visible: root.checkable && root.toggled
        width: 4
        height: 4
        radius: 2
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: -2
        color: Theme.accent
    }
    Text {
        visible: root.badge !== ""
        text: root.badge
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: 1
        font.family: Theme.fontFamily
        font.pixelSize: 9
        font.bold: true
        color: Theme.accent
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
