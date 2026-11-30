import QtQuick
import "../common"

// A small outlined button for the sysmon. `toggle` chips (sort, list / tree) are dim until `on`;
// hover outlines in the accent, or in red for `danger` (force kill).
Rectangle {
    id: chip

    property string text
    property string hint: ""        // a dim second word, e.g. the signal name
    property bool toggle: false
    property bool on: false
    property bool danger: false
    signal clicked

    implicitWidth: row.implicitWidth + 14
    implicitHeight: 20
    color: on ? Theme.alpha(Theme.fg, 0.06) : "transparent"
    border.width: 1
    border.color: mouse.containsMouse ? (danger ? Theme.crit : Theme.accent) : (toggle && !on ? "transparent" : Theme.muted)

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5
        Label {
            text: chip.text
            font.pixelSize: Theme.smallSize
            color: mouse.containsMouse && chip.danger ? Theme.crit : !chip.toggle || chip.on || mouse.containsMouse ? Theme.fg : Theme.dim
        }
        Label {
            visible: chip.hint !== ""
            text: chip.hint
            font.pixelSize: Theme.smallSize - 1
            color: Theme.dim
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: chip.clicked()
    }
}
