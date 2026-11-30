import QtQuick
import "../common"

// One sysmon tile, like the "lined" panel cards: a 1px muted outline on faint glass, a small caps
// title, a big value with its unit (on the right for `wide` tiles), a note under it, then the
// tile's own content filling the rest.
Rectangle {
    id: tile

    property string title
    property string value: ""
    property string unit: ""
    property string note: ""
    property bool wide: false       // cpu / gpu: the value sits on the title line
    default property alias content: body.data
    readonly property real pad: 12

    color: Theme.alpha(Theme.panel, 0.45)
    border.width: 1
    border.color: Theme.muted

    // inline components do not see the outer ids: the value and unit are passed in
    component BigValue: Row {
        id: bv
        property string value
        property string unit
        spacing: 3
        Label {
            id: big
            text: bv.value
            font.pixelSize: 22
            font.bold: true
        }
        Label {
            anchors.baseline: big.baseline
            text: bv.unit
            color: Theme.dim
            font.pixelSize: Theme.smallSize
        }
    }

    Column {
        id: head
        x: tile.pad
        y: tile.pad
        width: parent.width - tile.pad * 2
        spacing: 4

        Item {
            width: parent.width
            height: Math.max(titleText.implicitHeight, wideValue.visible ? wideValue.implicitHeight : 0)
            Label {
                id: titleText
                width: parent.width - (wideValue.visible ? wideValue.implicitWidth + 10 : 0)
                text: tile.title.toUpperCase()
                color: Theme.dim
                font.pixelSize: Theme.smallSize
                font.letterSpacing: 1.5
                elide: Text.ElideRight
            }
            BigValue {
                id: wideValue
                value: tile.value
                unit: tile.unit
                visible: tile.wide && tile.value !== ""
                anchors.right: parent.right
            }
        }
        BigValue {
            value: tile.value
            unit: tile.unit
            visible: !tile.wide && tile.value !== ""
        }
        Label {
            visible: tile.note !== ""
            width: parent.width
            text: tile.note
            color: Theme.dim
            font.pixelSize: Theme.smallSize
            elide: Text.ElideRight
        }
    }

    Item {
        id: body
        anchors {
            left: parent.left
            right: parent.right
            top: head.bottom
            bottom: parent.bottom
            margins: tile.pad
            topMargin: 6
        }
    }
}
