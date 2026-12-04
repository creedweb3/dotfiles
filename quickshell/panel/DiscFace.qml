import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../common"

// One CD for the disc shelf: the cover printed over the whole disc, a clear hub with its hole,
// a fixed sheen and a rim. No cover: a blank dark disc with grooves.
Item {
    id: root

    property string source: ""
    property bool spinning: false
    property color rim: Theme.accent
    // a vinyl picture disc instead of a CD: no clear hub, a small light centre hole, a dark rim
    property bool vinyl: false
    // load the cover at once, not in the background: the toast's, an image the notification
    // brought (in memory), so it shows with the toast's title instead of a moment after it
    property bool instant: false

    readonly property real d: Math.min(width, height)

    Item {
        id: face
        width: root.d
        height: root.d
        anchors.centerIn: parent

        // on the render thread, so it keeps turning through a busy moment (see Art.qml)
        RotationAnimator on rotation {
            // only while the panel is on screen, its closing animation included (Popup.panelShown):
            // closed, it is kept faded out but still "visible"
            running: root.spinning && Popup.panelShown
            loops: Animation.Infinite
            from: face.rotation
            to: face.rotation + 360
            duration: 9000
        }

        // blank disc
        Rectangle {
            visible: root.source === ""
            anchors.fill: parent
            radius: width / 2
            color: Theme.panel
            Repeater {
                model: 4
                Rectangle {
                    required property int index
                    anchors.centerIn: parent
                    width: parent.width * (0.9 - index * 0.12)
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.alpha(Theme.fg, 0.07)
                }
            }
        }

        // the cover, cut round
        CoverImage {   // keeps the last cover while the next track's loads
            id: img
            anchors.fill: parent
            want: root.source
            asynchronous: !root.instant
            fillMode: Image.PreserveAspectCrop
            smooth: true
            sourceSize: Sys.coverSize   // the size Sys preloads the next cover at
            visible: false
            layer.enabled: true
            layer.smooth: true
            layer.textureSize: Qt.size(root.d * 2, root.d * 2)   // 2x: stays sharp when scaled and spun
        }
        Rectangle {
            id: mask
            anchors.fill: parent
            radius: width / 2
            visible: false
            layer.enabled: true
            layer.smooth: true
            layer.textureSize: Qt.size(root.d * 2, root.d * 2)   // 2x: stays sharp when scaled and spun
        }
        MultiEffect {
            visible: root.source !== ""
            anchors.fill: parent
            source: img
            maskEnabled: true
            maskSource: mask
            maskThresholdMin: 0.5   // feather the round edge instead of stair-stepping
            maskSpreadAtMin: 1.0
        }

        // hub: a faint ring, the clear centre, the hole (CD only)
        Rectangle {
            visible: !root.vinyl
            anchors.centerIn: parent
            width: parent.width * 0.34
            height: width
            radius: width / 2
            color: "transparent"
            border.width: 1
            border.color: Theme.alpha(Theme.fg, 0.2)
        }
        Rectangle {
            visible: !root.vinyl
            anchors.centerIn: parent
            width: parent.width * 0.22
            height: width
            radius: width / 2
            color: Theme.alpha(Theme.bg, 0.7)
            border.width: 1
            border.color: Theme.alpha(Theme.fg, 0.3)
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.4
                height: width
                radius: width / 2
                color: Theme.bg
            }
        }
        // vinyl: a small light centre hole
        Rectangle {
            visible: root.vinyl
            anchors.centerIn: parent
            width: Math.max(4, parent.width * 0.07)
            height: width
            radius: width / 2
            color: "#c9c9cc"
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, 0.35)
        }
    }

    // light catching the disc: off, its wedge edges read as lines cutting across the art
    Shape {
        visible: false
        width: root.d
        height: root.d
        anchors.centerIn: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: ConicalGradient {
                centerX: root.d / 2
                centerY: root.d / 2
                angle: 30
                GradientStop { position: 0.00; color: "transparent" }
                GradientStop { position: 0.10; color: Qt.rgba(1, 1, 1, 0.18) }
                GradientStop { position: 0.20; color: "transparent" }
                GradientStop { position: 0.50; color: "transparent" }
                GradientStop { position: 0.60; color: Qt.rgba(1, 1, 1, 0.10) }
                GradientStop { position: 0.70; color: "transparent" }
                GradientStop { position: 1.00; color: "transparent" }
            }
            PathAngleArc {
                centerX: root.d / 2
                centerY: root.d / 2
                radiusX: root.d / 2
                radiusY: root.d / 2
                startAngle: 0
                sweepAngle: 360
            }
        }
    }
    Rectangle {
        width: root.d
        height: root.d
        anchors.centerIn: parent
        radius: width / 2
        color: "transparent"
        border.width: root.vinyl ? Math.max(1.5, root.d * 0.03) : 2
        border.color: root.vinyl ? Qt.rgba(0, 0, 0, 0.6) : root.rim
    }
}
