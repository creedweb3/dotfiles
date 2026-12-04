import QtQuick
import "../common"

// The tiles of one tab: every tab the same grid of same-sized cards from the left (one monitor is
// one card, not a full-width preview), scrolling when they don't fit. The picker sets one column
// per tab and the tabs' gap, so each card lines up under a tab button, edge for edge.
Flickable {
    id: root

    property int count: 0
    property Component delegate
    property string empty: ""
    readonly property real aspect: 9 / 16   // preview height / width: a 16:9 screen fills it; windows are letterboxed
    readonly property real extra: 42 + 2 * Theme.border   // a Tile's label strip and border
    property int cols: 3
    property real gap: Theme.cardGap
    readonly property real tileW: Theme.snap((width - (cols - 1) * gap) / cols)
    readonly property real tileH: Theme.snap((tileW - 2 * Theme.border) * aspect + extra)

    clip: true
    contentWidth: width
    contentHeight: grid.height
    boundsBehavior: Flickable.StopAtBounds

    Label {
        visible: root.count === 0 && root.empty !== ""
        anchors.centerIn: parent
        text: root.empty
        color: Theme.dim
    }

    Grid {
        id: grid
        columns: root.cols
        spacing: root.gap
        Repeater {
            model: root.count
            delegate: root.delegate
            // the Tile gets its index from the Repeater (required property) and its size from here
            onItemAdded: (i, item) => {
                item.width = Qt.binding(() => root.tileW)
                item.height = Qt.binding(() => root.tileH)
            }
        }
    }
}
