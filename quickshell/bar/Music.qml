import QtQuick
import "../common"

// Now playing: three eq bars, then "title - artist". Fixed width, so the mini player under it
// never changes size and the bar stays balanced (Bar.qml sizes it to mirror the right side);
// a title that does not fit scrolls in a loop. With nothing playing it keeps its width and shows
// the default music app's last track in the dim colour (Sys.lastTitle), or "nothing played yet".
// Click: mini player. Middle click: play / pause, or start the music app on its last track.
Box {
    id: root

    readonly property var player: Sys.player
    readonly property bool playing: player !== null && player.isPlaying
    // for the scrolling title: a pause shorter than 2 s (a skip loading the next song) keeps it
    // going, or it snapped back to the old title's start for a moment, a second change
    property bool scrolling: playing
    onPlayingChanged: {
        if (playing) {
            stillTimer.stop();
            scrolling = true;
        } else {
            stillTimer.restart();
        }
    }
    Timer {
        id: stillTimer
        interval: 2000
        onTriggered: root.scrolling = root.playing
    }
    // the track as Sys holds it (heldTitle...): a new track's title and artist change together,
    // with its cover in the pop-ups, once all of them have arrived
    readonly property bool idle: Sys.idle || Sys.heldTitle === ""
    readonly property string liveTitle: player ? [Sys.heldTitle, Sys.heldArtist].filter(s => s).join(" - ") || player.identity : ""
    readonly property string lastTitle: [Sys.lastTitle, Sys.lastArtist].filter(s => s).join(" - ")
    readonly property string title: Sys.starting ? "Starting " + Sys.musicName + "…" : idle ? lastTitle || "nothing played yet" : liveTitle

    // false while the bar is slid away (auto-hide, Bar.qml): nothing moves where no one sees it
    property bool shown: true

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
        // scrolls only while music plays: each step redraws the bar (about 1.5% of a core), so a
        // paused or last-played title stays still, cut off with "…"
        readonly property bool loop: titleWidth > width && root.scrolling
        readonly property real gap: Theme.snap(2.5 * Theme.fontSize)
        readonly property real fadeL: loop ? 16 : 0
        readonly property real fadeR: loop ? 20 : 0
        // scroll position: steps of one screen pixel (tick below), so the text stays crisp
        property real offset: 0
        // where the title copies go, in this item's coordinates: the scroll position rounded to
        // whole screen pixels, worked out here once per step for every copy (TitleStrip)
        readonly property real snapX: {
            const s = Theme.uiScale
            const fx = view.mapToItem(null, 0, 0).x
            return Math.round((fx + offset) * s) / s - fx
        }
        onLoopChanged: offset = 0
        // a new song's title starts from its first letter, not where the last one had scrolled to
        Connections {
            target: root
            function onTitleChanged() {
                view.offset = 0;
            }
        }

        Label {
            id: probe
            visible: false
            text: root.title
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
                originX: view.fadeL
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
                    const ox = view.mapToItem(null, 0, 0).x + view.snapX * 0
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
                            originX: edge.x + slice.x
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

    // One clock moves the scroll and the eq bars, in steps of one screen pixel: 30 px a second
    // for the title (at 125% a step every 27 ms). Each step redraws the bar (and Hyprland
    // composites it); two animations at the screen's 144 Hz redrew it 144 times a second for
    // changes that only show ~37 times, which kept the bar at ~12% of a core while music played
    // (now ~3%). Stopped while paused, or while the bar is slid away.
    Timer {
        id: tick
        interval: Math.max(16, Math.round(1000 / (30 * Theme.uiScale)))
        repeat: true
        running: root.playing && root.shown
        property real started: 0
        onRunningChanged: {
            if (running) {
                started = Date.now()
            } else {
                view.offset = 0
                for (let i = 0; i < eqBars.count; i++)
                    eqBars.itemAt(i).height = eqBars.itemAt(i).rest
            }
        }
        onTriggered: {
            const s = Theme.uiScale
            if (view.loop && view.visible) {
                const span = view.titleWidth + view.gap
                let o = view.offset - 1 / s
                if (o <= -span) o += span
                view.offset = o
            }
            const t = Date.now() - started
            for (let i = 0; i < eqBars.count; i++) {
                const bar = eqBars.itemAt(i)
                bar.height = Math.round(bar.hop(t) * s) / s
            }
        }
    }

    // eq, at the right end (alone, centred, when the box is cramped): the bars hop while music
    // plays and rest at fixed heights otherwise.
    Row {
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 13
        spacing: 2
        leftPadding: 1

        Repeater {
            id: eqBars
            model: 3
            Rectangle {
                id: eqBar
                required property int index
                readonly property real rest: [6, 10, 4][index]   // a still equaliser
                // a hop: wait index * 200 ms, rise 3 -> 13 px and fall back, 800 ms each, eased
                // in and out (so the three bars drift in and out of step), then again
                function hop(t) {
                    const wait = index * 200
                    const u = t % (1600 + wait) - wait
                    const ease = x => (1 - Math.cos(Math.PI * x)) / 2
                    return u < 0 ? 3 : u < 800 ? 3 + 10 * ease(u / 800) : 13 - 10 * ease((u - 800) / 800)
                }
                width: 3
                height: rest
                anchors.bottom: parent.bottom
                color: root.active || root.hovered ? Theme.accent : root.playing ? Theme.fg : Theme.dim
            }
        }
    }

    onClicked: m => {
        if (m.button === Qt.MiddleButton) {
            Sys.playPause();
            return;
        }
        togglePlayer();
    }
    function togglePlayer() {
        placePlayer();
        Popup.toggle("player");
        placing = Popup.mode === "player";
    }
    // The mini player opens under this box, exactly as wide and in line with it, and stays so
    // while it is open: the box moves and resizes when a box beside it does (the clock widens by
    // its unread badge when a notification comes, a song's included) or the gaps change, and a
    // mini player placed once, on the click, was left wider than the box and out of line with it.
    property bool placing: false   // this bar's box opened it
    function placePlayer() {
        // Where the bar's window starts on the screen: its margin is a whole number of logical
        // pixels (Bar.qml: floor(barSide)), which lands on a whole screen pixel only rounded
        // down. Adding barSide itself put the mini player 1px right of the box at 125%.
        const barLeft = Math.floor(Math.floor(Theme.barSide) * Theme.uiScale) / Theme.uiScale;
        Popup.playerX = root.mapToItem(null, 0, 0).x + barLeft;
        Popup.playerWidth = root.width;
    }
    onXChanged: if (placing) placePlayer()
    onWidthChanged: if (placing) placePlayer()
    // The box also moves on the screen with nothing of its own changing: the outer gap moves the
    // bar's whole window (Settings > Windows), and x here is the place within that window.
    Connections {
        target: Theme
        function onBarSideChanged() {
            if (root.placing)
                Qt.callLater(root.placePlayer);
        }
    }
    // ...and for whatever else moves it: looked at 4 times a second while the mini player is open
    Timer {
        running: root.placing
        interval: 250
        repeat: true
        onTriggered: root.placePlayer()
    }
    Connections {
        target: Popup
        function onModeChanged() {
            if (Popup.mode !== "player")
                root.placing = false;
        }
    }
}
