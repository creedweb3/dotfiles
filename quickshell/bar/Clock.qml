import QtQuick
import Quickshell
import "../common"

// "Thu Nov 12 | 14:05": day in the accent; a moon while focus mode holds pop-ups back,
// and the count of notifications not yet seen. Click opens the notification centre.
Box {
    id: root

    property string screenName: ""    // the bar's screen, where the centre opens
    property real spanWidth: 0        // the left group's width (Bar.qml): the centre is as wide

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Label {
        text: Qt.formatDate(clock.date, "ddd")
        color: Theme.accent
    }
    Label {
        text: Qt.formatDate(clock.date, "MMM d")
    }
    Label {
        text: "|"
        color: Theme.muted
    }
    Row {   // "4:20" and "pm" a hair apart (a space would be a full character)
        spacing: 2
        anchors.verticalCenter: parent.verticalCenter
        Label { text: Prefs.timeMain(clock.date) }
        Label { text: Prefs.timeAp(clock.date); visible: text !== "" }
    }
    Icon {
        visible: Notifs.dnd
        anchors.verticalCenter: parent.verticalCenter
        path: Icons.moon
        size: 13
        color: Theme.dim
        filled: true   // solid moon: do not disturb is on
    }

    Rectangle {
        visible: Notifs.unreadShown > 0   // steady through a music app's next-track notification
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(16, count.implicitWidth + 8)
        height: 16
        color: Theme.accent

        Text {
            id: count
            anchors.centerIn: parent
            text: Notifs.unreadShown > 99 ? "99+" : Notifs.unreadShown
            font.family: Theme.fontFamily
            font.pixelSize: 10
            font.bold: true
            color: Theme.bg
        }
    }

    active: Popup.side === "nc"
    onClicked: Popup.toggleSide("nc", 0, screenName, 0, spanWidth)
}
