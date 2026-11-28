import QtQuick
import "../common"

// One part of the openTHX controls (ThxControls): an outlined box like the pop-up's cards when
// `boxed`, else a plain column (inside a Settings card). Padding is the global spacing.
Rectangle {
    default property alias content: inner.data
    property alias spacing: inner.spacing
    property bool boxed: false   // set from ctl.boxed where it is used
    readonly property real line: 1 / Theme.uiScale
    readonly property real pad: boxed ? Theme.padOut + line : 0
    width: parent ? parent.width : 0
    implicitHeight: inner.implicitHeight + 2 * pad
    height: implicitHeight
    color: "transparent"
    border.width: boxed ? line : 0
    border.color: Theme.muted
    Column {
        id: inner
        x: parent.pad
        y: parent.pad
        width: parent.width - 2 * parent.pad
        spacing: 6
    }
}
