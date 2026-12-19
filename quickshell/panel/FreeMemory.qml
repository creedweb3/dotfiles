import QtQuick
import "../common"

// "free up memory": a broom (Icons.clean) in a square outlined box, at the right of the system
// tab's memory cards. Stats.freeMemory() runs rice-trim --now, which compresses what apps aren't
// using into zram. A hint shows on hover, "freeing…" while it works (the broom pulses), then how
// much RAM came back, for a few seconds. The hint takes no room in the layout: `hintAbove` puts it over the box
// on the card title's line (empty on that side), otherwise it sits to the box's left.
Item {
    id: root

    property bool hintAbove: false

    implicitWidth: box.width
    implicitHeight: box.height

    Rectangle {
        id: box
        anchors.right: parent.right
        width: 26
        height: 26
        color: mouse.containsMouse ? Theme.alpha(Theme.accent, 0.12) : "transparent"
        border.width: 1 / Theme.uiScale   // exactly 1 screen pixel, like the cards' outline
        border.color: mouse.containsMouse || Stats.freeing ? Theme.accent : Theme.muted

        Icon {
            anchors.centerIn: parent
            path: Icons.clean
            size: 16
            stroke: 1.5   // as Hugeicons draws it
            color: mouse.containsMouse || Stats.freeing ? Theme.accent : Theme.fg

            SequentialAnimation on opacity {
                running: Stats.freeing
                loops: Animation.Infinite
                alwaysRunToEnd: true
                NumberAnimation { to: 0.3; duration: 450; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 450; easing.type: Easing.InOutSine }
            }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Stats.freeing ? Qt.BusyCursor : Qt.PointingHandCursor
            onClicked: Stats.freeMemory()
        }
    }

    Label {
        visible: text !== ""
        anchors.right: box.right
        anchors.rightMargin: root.hintAbove ? 0 : box.width + 8
        // above: on the card title's line. The title is a Label of this size, Card.qml's column
        // spacing (10) above the card's body, and the row this button is in comes first in the
        // body: so the line is that far above the row's top, wherever the row centres this button
        y: root.hintAbove ? -root.y - 10 - height : (box.height - height) / 2
        text: Stats.freeing ? "freeing…" : Stats.freeNote || (mouse.containsMouse ? "free up memory" : "")
        color: Stats.freeNote && !Stats.freeing ? Theme.fg : Theme.dim
        font.pixelSize: Theme.smallSize
    }
}
