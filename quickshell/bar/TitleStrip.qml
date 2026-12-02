import QtQuick
import "../common"

// One copy of the music box's scrolling title: the title twice, a gap apart, at scroll position
// `sx` (Music.qml draws a sharp copy in the middle and faded copies at the two ends).
// The final on-screen position is snapped to whole device pixels: natively rendered glyphs drawn
// at fractional positions get re-rasterised every frame and shimmer while scrolling.
Row {
    id: strip
    property string text
    property bool loop: false
    property real gap: 0
    // the scrolling box (Music.qml's view), which works out the snapped position once per step
    // for every copy (frame.snapX: in its own coordinates, rounded on screen), and where this
    // copy's parent sits inside it. All copies share that one rounding, so the sharp middle and
    // each fade column always agree to the pixel (rounding each copy separately left neighbouring
    // columns a pixel apart, which tore the letters), and a step costs no per-copy mapping.
    property Item frame
    property real originX: 0
    property color color: Theme.fg
    // not scrolling: a title wider than this is cut off with "…" (0: never)
    property real maxWidth: 0

    x: frame ? frame.snapX - originX : 0
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    spacing: Theme.snap(gap)

    Label {
        text: strip.text
        color: strip.color
        width: !strip.loop && strip.maxWidth > 0 ? Math.min(implicitWidth, strip.maxWidth) : implicitWidth
        elide: Text.ElideRight
    }
    Label {
        visible: strip.loop
        text: strip.text
        color: strip.color
    }
}
