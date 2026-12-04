import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../common"

// Cover art of the current track; the wallpaper stands in when the player has none.
// Settings > Panels > media player (Prefs.mstyle):
//   poster  the cover fills the square (default)
//   disc    a CD: the cover printed on a round disc in an accent ring, a clear hub in the
//           middle and a fixed sheen, turning while music plays; no square behind it
//   vinyl   a black record with the cover as its label, turning while music plays, a texture
//           pressed into it (Settings > Panels > vinyl, Prefs.vtex: auto picks one per track
//           title) and a tonearm that swings onto the record while playing
Rectangle {
    id: root

    readonly property string art: Sys.shownArt || (Theme.wallpaperPath ? "file://" + Theme.wallpaperPath : "")
    // thumbnails (the dashboard's 40px one) are too small for a record and its tonearm: a small CD
    readonly property bool small: Math.min(width, height) < 90
    readonly property string style: small ? "disc" : Prefs.mstyle
    readonly property bool playing: Sys.player !== null && Sys.player.isPlaying
    // something to print on the disc: the track's cover (nothing playing: the music app's last
    // track's, Sys.shownArt), else the wallpaper
    readonly property bool hasArt: art !== ""
    readonly property string title: Sys.shownTitle

    // vinyl texture; "auto" until Prefs has the vtex setting
    readonly property var textures: ["smoke", "nebula", "ink", "lava", "frost"]
    readonly property string vtex: Prefs.spec.vtex ? Prefs.vtex : "auto"
    readonly property int seed: {
        let h = 7;
        for (let i = 0; i < title.length; i++)
            h = (h * 31 + title.charCodeAt(i)) % 2147483647;
        return h || 7;
    }
    readonly property string texture: vtex === "auto" ? textures[seed % textures.length] : vtex

    // only the poster fills its square; the disc and the record stand on the glass behind them
    color: style === "poster" ? Theme.panel : "transparent"
    clip: true

    CoverImage {   // keeps the last cover while the next track's loads
        visible: root.style === "poster"
        anchors.fill: parent
        want: root.style === "poster" ? root.art : ""
        fillMode: Image.PreserveAspectCrop
        smooth: true
        sourceSize: Sys.coverSize   // the size Sys preloads the next cover at
    }

    // disc and vinyl: a round thing that turns while playing
    Item {
        id: round
        visible: root.style !== "poster"
        readonly property real d: Math.min(root.width, root.height) * (root.small ? 1 : root.style === "disc" ? 0.96 : 0.86)
        width: d
        height: d
        anchors.centerIn: parent

        // An Animator: it turns on the render thread, so the disc keeps going when the shell's
        // main thread is busy for a moment (a RotationAnimation stopped with every such hitch).
        // Stopped, it writes its angle back, so the next turn starts where this one stopped.
        RotationAnimator on rotation {
            // only while the panel is on screen, its closing animation included (Popup.panelShown):
            // closed, it is kept faded out with this still "visible", and a turn would redraw the
            // whole panel layer every frame for nothing
            running: round.visible && root.playing && Popup.panelShown
            loops: Animation.Infinite
            from: round.rotation
            to: round.rotation + 360
            duration: root.style === "vinyl" ? 6000 : 12000
        }

        // vinyl: the record with faint grooves
        Rectangle {
            visible: root.style === "vinyl"
            anchors.fill: parent
            radius: width / 2
            color: "#101012"
            border.width: 1
            border.color: Theme.alpha(Theme.fg, 0.12)
            // the texture: value noise in the palette's colours, between the label and the rim,
            // drawn small and scaled up. Worked out in a worker thread (VinylTexture.js): done here
            // it took 20-50 ms on the thread that turns the disc, so the disc stopped at every new
            // track. Only the finished pixels are copied in.
            Canvas {
                id: tex
                readonly property int n: 96
                width: n
                height: n
                scale: parent.width / n
                transformOrigin: Item.TopLeft
                readonly property bool wanted: round.visible && root.style === "vinyl"
                readonly property string key: [root.texture, root.seed, Theme.accent, Theme.accent2, Theme.dim].join("|")
                property string drawnKey: ""
                property var px: null
                function want() {
                    if (wanted && key !== drawnKey && worker.ready) {
                        const rgb = c => [c.r, c.g, c.b];
                        worker.sendMessage({ key: key, n: n, texture: root.texture, seed: root.seed % 97,
                            a: rgb(Theme.accent), b: rgb(Theme.accent2), d: rgb(Theme.dim) });
                    }
                }
                onKeyChanged: want()
                onWantedChanged: want()
                Component.onCompleted: want()
                WorkerScript {
                    id: worker
                    source: "VinylTexture.js"
                    onReadyChanged: tex.want()   // asked before the worker was up: ask again
                    onMessage: m => {
                        if (m.key !== tex.key)
                            return;   // a newer track is on its way
                        tex.px = m.px;
                        tex.drawnKey = m.key;
                        tex.requestPaint();
                    }
                }
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    if (!wanted || !px)
                        return;
                    const img = ctx.createImageData(n, n), d = img.data;
                    for (let i = 0; i < px.length; i++)
                        d[i] = px[i];
                    ctx.putImageData(img, 0, 0);
                }
            }
            Repeater {
                model: 5
                Rectangle {
                    required property int index
                    readonly property real s: 0.92 - index * 0.09
                    anchors.centerIn: parent
                    width: parent.width * s
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.alpha(Theme.fg, 0.05)
                }
            }
        }


        // disc with no player: a blank dark disc with a few grooves, not the wallpaper as a cover
        Rectangle {
            visible: root.style === "disc" && !root.hasArt
            anchors.fill: parent
            radius: width / 2
            color: Theme.panel
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    anchors.centerIn: parent
                    width: parent.width * (0.86 - index * 0.14)
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.alpha(Theme.fg, 0.08)
                }
            }
        }

        // the cover, cut round: full size inside the ring (disc), a label (vinyl)
        Item {
            id: cover
            // vinyl: a picture disc, the cover over the whole record; a small plain label when idle
            readonly property real d: root.style === "vinyl" && !root.hasArt ? round.d * 0.46 : round.d
            width: d
            height: d
            anchors.centerIn: parent

            CoverImage {   // keeps the last cover while the next track's loads
                id: coverImg
                anchors.fill: parent
                want: root.style !== "poster" ? root.art : ""
                fillMode: Image.PreserveAspectCrop
                smooth: true
                sourceSize: Sys.coverSize   // the size Sys preloads the next cover at
                visible: false
                layer.enabled: true
                layer.smooth: true
                layer.textureSize: Qt.size(cover.width * 2, cover.height * 2)   // 2x: stays sharp when scaled and spun
            }
            Rectangle {
                id: coverMask
                anchors.fill: parent
                radius: width / 2
                visible: false
                layer.enabled: true
                layer.smooth: true
                layer.textureSize: Qt.size(cover.width * 2, cover.height * 2)   // 2x: stays sharp when scaled and spun
            }
            MultiEffect {
                visible: root.hasArt   // no cover: none (the wallpaper cut small reads as a broken image)
                anchors.fill: parent
                source: coverImg
                maskEnabled: true
                maskSource: coverMask
                maskThresholdMin: 0.5   // feather the round edge instead of stair-stepping
                maskSpreadAtMin: 1.0
            }
            // vinyl with no player: a plain label in the palette
            Rectangle {
                visible: root.style === "vinyl" && !root.hasArt
                anchors.fill: parent
                radius: width / 2
                color: Theme.alpha(Theme.accent, 0.22)
                border.width: 1
                border.color: Theme.alpha(Theme.accent, 0.5)
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.62
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.alpha(Theme.fg, 0.15)
                }
            }
            // disc: the clear hub of a CD, a faint inner ring, then the hole
            Rectangle {
                visible: root.style === "disc"
                anchors.centerIn: parent
                width: parent.width * 0.34
                height: width
                radius: width / 2
                color: "transparent"
                border.width: 1
                border.color: Theme.alpha(Theme.fg, 0.18)
            }
            Rectangle {
                visible: root.style === "disc"
                anchors.centerIn: parent
                width: parent.width * 0.24
                height: width
                radius: width / 2
                color: Theme.alpha(Theme.bg, 0.72)
                border.width: 1
                border.color: Theme.alpha(Theme.fg, 0.3)
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.42
                    height: width
                    radius: width / 2
                    color: Theme.bg
                    border.width: 1
                    border.color: Theme.alpha(Theme.accent, 0.6)
                }
            }
            // vinyl picture disc (a song with a cover): the art edge to edge, a thin dark pressed
            // rim, a small light centre hole; no label
            Rectangle {
                visible: root.style === "vinyl" && root.hasArt
                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.width: Math.max(2, parent.width * 0.018)
                border.color: Qt.rgba(0, 0, 0, 0.55)
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: parent.border.width
                    radius: width / 2
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.12)
                }
            }
            Rectangle {
                visible: root.style === "vinyl" && root.hasArt
                anchors.centerIn: parent
                width: Math.max(6, parent.width * 0.06)
                height: width
                radius: width / 2
                color: Qt.rgba(0, 0, 0, 0.78)   // centre: the cover, dimmed to read as a hole
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.25)
            }
            // spindle hole (blank record)
            Rectangle {
                visible: root.style === "vinyl" && !root.hasArt
                anchors.centerIn: parent
                width: 6
                height: 6
                radius: 3
                color: "#101012"
            }
        }
    }

    // disc and picture disc: light catching the disc (fixed while it turns); the disc's accent rim
    Item {
        visible: root.style === "disc" || (root.style === "vinyl" && root.hasArt)
        anchors.centerIn: parent
        width: round.d
        height: round.d

        // the light wedges are off: their straight edges read as lines cutting across the art
        Shape {
            visible: false
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillGradient: ConicalGradient {
                    centerX: round.d / 2
                    centerY: round.d / 2
                    angle: 30
                    GradientStop { position: 0.00; color: "transparent" }
                    GradientStop { position: 0.10; color: Qt.rgba(1, 1, 1, 0.16) }
                    GradientStop { position: 0.20; color: "transparent" }
                    GradientStop { position: 0.50; color: "transparent" }
                    GradientStop { position: 0.60; color: Qt.rgba(1, 1, 1, 0.10) }
                    GradientStop { position: 0.70; color: "transparent" }
                    GradientStop { position: 1.00; color: "transparent" }
                }
                PathAngleArc {
                    centerX: round.d / 2
                    centerY: round.d / 2
                    radiusX: round.d / 2
                    radiusY: round.d / 2
                    startAngle: 0
                    sweepAngle: 360
                }
            }
        }
        Rectangle {
            visible: root.style === "disc"
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.width: root.small ? 1.5 : 2
            border.color: !root.hasArt ? Theme.muted : Theme.accent
        }
    }

    // vinyl: the tonearm, pivoting in the top right corner. At rest it hangs beside the record;
    // while playing it swings in so the head sits on the grooves.
    Item {
        id: arm
        visible: root.style === "vinyl"
        readonly property real len: Math.min(root.width, root.height) * 0.62
        x: root.width - 12
        y: 12
        // playing: the head rests on the outer grooves, not deep toward the label
        rotation: root.playing ? 17 : 2
        transformOrigin: Item.TopLeft

        Behavior on rotation {
            NumberAnimation { duration: 600; easing.type: Easing.InOutQuad }
        }

        // counterweight behind the pivot
        Rectangle {
            x: -4
            y: -18
            width: 8
            height: 11
            radius: 2
            color: Theme.dim
        }
        // the rod
        Rectangle {
            x: -1.5
            width: 3
            height: arm.len
            radius: 1.5
            color: Theme.alpha(Theme.fg, 0.85)
        }
        // the head, angled in towards the record
        Rectangle {
            x: -5
            y: arm.len - 4
            width: 10
            height: 16
            radius: 2
            rotation: 18
            color: Theme.accent
        }
    }
    // the pivot's base, not turning
    Rectangle {
        visible: root.style === "vinyl"
        x: root.width - 12 - width / 2
        y: 12 - height / 2
        width: 20
        height: 20
        radius: 10
        color: Theme.panel
        border.width: 1
        border.color: Theme.muted
        Rectangle {
            anchors.centerIn: parent
            width: 7
            height: 7
            radius: 3.5
            color: Theme.fg
        }
    }
}
