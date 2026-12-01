import QtQuick
import "../common"

// Now playing: three eq bars, then "title - artist". Fixed width, so the mini player under it
// never changes size and the bar stays balanced (Bar.qml sizes it to mirror the right side);
// a title that does not fit scrolls in a loop. With nothing playing it keeps its width and shows
// the last-played track in the dim colour (Sys.lastTitle), or "nothing played yet".
// Click: mini player. Middle click: play / pause.
Box {
    id: root

    readonly property var player: Sys.player
    readonly property bool playing: player !== null && player.isPlaying
    readonly property bool idle: player === null || !player.trackTitle
    readonly property string liveTitle: player ? [player.trackTitle, player.trackArtist].filter(s => s).join(" - ") || player.identity : ""
    readonly property string lastTitle: [Sys.lastTitle, Sys.lastArtist].filter(s => s).join(" - ")
    readonly property string title: idle ? lastTitle || "nothing played yet" : liveTitle

    // room the bar has for it (Bar.qml); too little for a readable title: just the eq bars
    property real maxWidth: 248
    readonly property bool cramped: maxWidth < 110
    implicitWidth: cramped ? Theme.boxHeight + 10 : maxWidth   // Bar.qml sizes it to mirror the right side
    padding: cramped ? 0 : 10
    centered: cramped

    Behavior on implicitWidth {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    active: Popup.mode === "player"

    // marquee: the title twice side by side slides left by one copy's width, then repeats.
    // A scrolling title fades out at both ends. Text drawn through an effect layer goes soft, so
    // only the two narrow fading ends use one; the middle is ordinary, sharp text.
    Item {
        id: view
        visible: !root.cramped
        // the room left of the divider and the eq bars
        width: root.width - root.padding * 2 - 16 - divider.width - root.spacing * 2
        height: Theme.boxHeight
        clip: true

        readonly property real titleWidth: probe.implicitWidth
        // scrolls only while music plays: the scroll redraws every frame (about 9% of a core), so a
        // paused or last-played title stays still, cut off with "…"
        readonly property bool loop: titleWidth > width && root.playing
        readonly property real gap: Theme.snap(2.5 * Theme.fontSize)
        readonly property real fadeL: loop ? 16 : 0
        readonly property real fadeR: loop ? 20 : 0
        // scroll position, snapped to whole screen pixels so the text stays crisp
        property real offset: 0
        readonly property real sx: Math.round(offset * Theme.uiScale) / Theme.uiScale

        Label {
            id: probe
            visible: false
            text: root.title
        }

        NumberAnimation on offset {
            running: view.loop && view.visible
            loops: Animation.Infinite
            from: 0
            to: -(view.titleWidth + view.gap)
            // about 30 px per second, as the demo's marquee
            duration: (view.titleWidth + view.gap) * 33
            onRunningChanged: if (!running) view.offset = 0
        }

        // the sharp middle
        Item {
            x: view.fadeL
            width: view.width - view.fadeL - view.fadeR
            height: parent.height
            clip: true
            TitleStrip {
                text: root.title
                loop: view.loop
                gap: view.gap
                frame: view
                sx: view.sx
                color: root.idle ? Theme.dim : Theme.fg
                maxWidth: view.width
            }
        }

        // the two fading ends: no effect layer (a layer's resampling shimmers as text slides
        // through it). Each end is a row of 1-device-pixel slices, each showing the sharp text
        // clipped to that slice at a stepped opacity.
        Repeater {
            model: view.loop ? [0, 1] : []
            Item {
                id: edge
                required property int modelData
                readonly property bool isRight: modelData === 1
                readonly property real wantX: isRight ? view.width - view.fadeR : 0
                // on whole device pixels, so every slice is exactly one screen pixel
                x: {
                    const s = Theme.uiScale
                    const ox = view.mapToItem(null, 0, 0).x + view.sx * 0
                    return Math.round((ox + wantX) * s) / s - ox
                }
                readonly property int slices: Math.round((isRight ? view.fadeR : view.fadeL) * Theme.uiScale)
                width: slices / Theme.uiScale
                height: view.height
                Repeater {
                    model: edge.slices
                    Item {
                        id: slice
                        required property int index
                        x: index / Theme.uiScale
                        width: 1 / Theme.uiScale
                        height: edge.height
                        clip: true
                        // fully clear at the outer edge, nearly opaque next to the middle
                        opacity: {
                            const t = (index + 0.5) / edge.slices
                            return edge.isRight ? 1 - t : t
                        }
                        TitleStrip {
                            text: root.title
                            loop: view.loop
                            gap: view.gap
                            frame: view
                            sx: view.sx
                            color: root.idle ? Theme.dim : Theme.fg
                        }
                    }
                }
            }
        }
    }

    // a thin line between the title and the eq bars
    Rectangle {
        id: divider
        visible: !root.cramped
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: 12
        color: Theme.muted
    }

    // eq, at the right end (alone, centred, when the box is cramped): the bars hop while music
    // plays and rest at fixed heights otherwise. A hop redraws the bar every frame (and Hyprland
    // composites each one), so an idle bar that never stops hopping kept both busy all the time.
    Row {
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 13
        spacing: 2
        leftPadding: 1

        Repeater {
            model: 3
            Rectangle {
                id: eqBar
                required property int index
                readonly property real rest: [6, 10, 4][index]   // a still equaliser
                width: 3
                height: rest
                anchors.bottom: parent.bottom
                color: root.active || root.hovered ? Theme.accent : root.playing ? Theme.fg : Theme.dim

                SequentialAnimation on height {
                    running: root.playing
                    loops: Animation.Infinite
                    PauseAnimation { duration: eqBar.index * 200 }
                    NumberAnimation { from: 3; to: 13; duration: 800; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 13; to: 3; duration: 800; easing.type: Easing.InOutSine }
                    onRunningChanged: if (!running) eqBar.height = eqBar.rest
                }
            }
        }
    }

    onClicked: m => {
        if (m.button === Qt.MiddleButton) {
            if (player)
                player.togglePlaying();
            return;
        }
        // the mini player opens under this box, exactly as wide and in line with it
        Popup.playerX = root.mapToItem(null, 0, 0).x + Theme.barSide;
        Popup.playerWidth = root.width;
        Popup.toggle("player");
    }
}
