import QtQuick
import "../common"

// One notification in the centre's timeline: a thin line down the card's left edge with an accent
// square (red for critical), then app and time with ✕, the title, the whole body (wrapped, up to
// 8 lines), and its actions. The time sits in the header row, so the text has the card's full width.
Item {
    id: root

    required property var n
    readonly property bool crit: Notifs.isCritical(n)

    implicitHeight: col.implicitHeight + 14

    // the timeline and this item's marker
    Rectangle {
        x: 3
        width: 1
        height: parent.height
        color: Theme.alpha(Theme.muted, 0.9)
    }
    Rectangle {
        x: 0
        y: 5
        width: 7
        height: 7
        color: root.crit ? Theme.crit : Theme.accent
    }

    Column {
        id: col
        x: 16
        width: parent.width - 16
        spacing: 2

        Item {
            width: parent.width
            height: appName.implicitHeight

            Label {
                id: appName
                width: parent.width - stamp.implicitWidth - 30
                text: (root.n.appName || "notification").toUpperCase()
                color: Theme.dim
                font.pixelSize: 10
                font.letterSpacing: 1
                elide: Text.ElideRight
            }
            Label {
                id: stamp
                anchors.right: parent.right
                anchors.rightMargin: 20
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatTime(new Date(Notifs.timeOf(root.n)), "HH:mm")
                color: Theme.dim
                font.pixelSize: 10
            }
            Icon {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                path: Icons.cross
                size: 11
                stroke: 2.4
                color: dismissArea.containsMouse ? Theme.accent : Theme.dim
                MouseArea {
                    id: dismissArea
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Notifs.dismiss(root.n)
                }
            }
        }

        Label {
            width: parent.width
            text: root.n.summary
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }

        // the whole body, not just its first line: a long line wraps, and past 8 lines it ends in "…"
        Label {
            visible: text !== ""
            width: parent.width
            text: root.n.body.trim()
            textFormat: Text.PlainText
            color: Theme.dim
            wrapMode: Text.Wrap
            maximumLineCount: 8
            elide: Text.ElideRight
        }

        // action links wrap onto a new line, and a long one ends in "…"
        Flow {
            visible: root.n.actions.length > 0
            width: parent.width
            topPadding: 4
            spacing: 12

            Repeater {
                model: root.n.actions

                Label {
                    required property var modelData
                    width: Math.min(implicitWidth, parent.width)
                    elide: Text.ElideRight
                    text: modelData.text
                    color: Theme.accent
                    font.underline: actMouse.containsMouse

                    MouseArea {
                        id: actMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Notifs.invoke(root.n, modelData)
                    }
                }
            }
        }
    }
}
