import QtQuick
import Quickshell
import Quickshell.Io
import "../common"

// openTHX's controls, shared by the sound pop-up (SysPopup) and Settings > Sound > Output, so both
// show the same thing: spatial on / off, what is playing, each app's mode (scrolls past 6 apps),
// the EQ profiles and their effects. Talks to the engine through scripts/rice-thx.
Column {
    id: ctl
    spacing: boxed ? Theme.cardGap : 6
    property bool active: false   // read the engine every second while shown
    property bool heading: true   // the small OPENTHX title (off where the card has its own)
    // boxed: each part (openTHX, apps, eq) in its own outlined box, as the pop-up's other cards;
    // unboxed: one block of small headings (inside a Settings card)
    property bool boxed: false
    // apps list paging: 5 a page; a page past the end (apps went away) falls back to the last
    readonly property int perPage: 5
    readonly property int pages: Math.max(1, Math.ceil(thxList.apps.length / perPage))
    property int page: 0
    onPagesChanged: if (page > pages - 1) page = pages - 1
    // outputs paging the same way, but only past 5 devices: 5 a page
    readonly property int outPer: 5
    readonly property int outPages: Math.max(1, Math.ceil(thxList.outputs.length / outPer))
    property int outPage: 0
    onOutPagesChanged: if (outPage > outPages - 1) outPage = outPages - 1

    // spatial on / off, the output, and what is playing
    ThxBox {
        boxed: ctl.boxed
        Label {
            visible: ctl.heading
            text: "OPENTHX"
            color: Theme.dim
            font.pixelSize: Theme.smallSize
            font.letterSpacing: 2
        }
        Label {
            visible: thxList.state === "none" || thxList.state === "busy"
            width: parent.width
            wrapMode: Text.WordWrap
            text: thxList.state === "none" ? "the openTHX engine is not running" : "the openTHX window is open and has control: change things there, or close it to use this pop-up"
            color: Theme.dim
        }
        Item {
            visible: thxList.state === "on" || thxList.state === "off"
            width: parent.width
            height: 22

            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: "spatial audio"
                color: Theme.dim
            }
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: [["on", "on"], ["off", "off"]]
                    ThxChip {
                        required property var modelData
                        label: modelData[1]
                        picked: thxList.state === modelData[0]
                        onPick: thxList.run(["spatial", modelData[0]])
                    }
                }
            }
        }
        // where openTHX plays: the "output" heading, and under it one full-width button per output
        // device it can use (the openTHX app's picker), stacked, the one in use lit. Long names
        // end in "…". Past 5 devices they page, with ‹ › like the apps list.
        Column {
            visible: (thxList.state === "on" || thxList.state === "off") && thxList.outputs.length > 0
            width: parent.width
            spacing: 6

            Label {
                text: "output"
                color: Theme.dim
            }
            Column {
                id: outFlow
                width: parent.width
                spacing: 4
                Repeater {
                    model: thxList.outputs.slice(ctl.outPage * ctl.outPer, (ctl.outPage + 1) * ctl.outPer)
                    ThxChip {
                        required property var modelData
                        width: outFlow.width
                        label: modelData
                        maxWidth: outFlow.width
                        picked: thxList.output === modelData
                        onPick: thxList.run(["output", modelData])
                    }
                }
            }
            Item {
                visible: ctl.outPages > 1
                width: parent.width
                height: 24
                ThxChip {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    label: "‹"
                    opacity: ctl.outPage > 0 ? 1 : 0.35
                    onPick: if (ctl.outPage > 0) ctl.outPage--
                }
                Label {
                    anchors.centerIn: parent
                    text: "page " + (ctl.outPage + 1) + " of " + ctl.outPages + "  ·  " + thxList.outputs.length + " outputs"
                    color: Theme.dim
                }
                ThxChip {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    label: "›"
                    opacity: ctl.outPage < ctl.outPages - 1 ? 1 : 0.35
                    onPick: if (ctl.outPage < ctl.outPages - 1) ctl.outPage++
                }
            }
        }
        Label {
            // only while something plays: no "nothing playing" line
            visible: (thxList.state === "on" || thxList.state === "off") && playing.length > 0
            width: parent.width
            elide: Text.ElideRight
            readonly property var playing: thxList.apps.filter(a => a.active)
            text: "playing  " + playing.map(a => a.display).join(", ")
            color: Theme.dim
        }
    }
    ThxBox {
        boxed: ctl.boxed
        visible: thxList.apps.length > 0
        width: parent.width
        spacing: 6
        Label {
            text: "APPS"
            color: Theme.dim
            font.pixelSize: Theme.smallSize
            font.letterSpacing: 2
            topPadding: ctl.boxed ? 0 : 6
        }

    // 5 apps per page, playing apps first (page 1); ‹ › flip pages when there are more
    Column {
        width: parent.width
        spacing: 4
        Repeater {
            model: ctl.active ? thxList.apps.slice(ctl.page * ctl.perPage, (ctl.page + 1) * ctl.perPage) : []

            Item {
                required property var modelData
                width: parent.width
                height: 24

                Label {
                    id: appName
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width - modes.width - 8 - (playing.visible ? playing.width + 8 : 0))
                    elide: Text.ElideRight
                    text: parent.modelData.display
                    color: parent.modelData.active ? Theme.fg : Theme.dim   // silent apps dimmed
                }
                // playing now: a clear accent note beside the name (the inline ♪ was too small to see)
                Text {
                    id: playing
                    visible: parent.modelData.active
                    anchors.left: appName.right
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: "♪"
                    font { pixelSize: 17; bold: true }
                    color: Theme.accent
                }
                Row {
                    id: modes
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    // dimmed while spatial is off (modes do nothing then) and for apps not playing right now
                    opacity: thxList.state === "off" ? 0.45 : modes.parent.modelData.active ? 1 : 0.55
                    Repeater {
                        model: modes.parent.modelData.modes
                        ThxChip {
                            required property var modelData
                            label: modelData[1]
                            picked: modes.parent.modelData.mode === modelData[0]
                            onPick: thxList.run(["set", modes.parent.modelData.name, modelData[0]])
                        }
                    }
                }
            }
        }
    }
    Item {
        visible: ctl.pages > 1
        width: parent.width
        height: 24
        ThxChip {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            label: "‹"
            opacity: ctl.page > 0 ? 1 : 0.35
            onPick: if (ctl.page > 0) ctl.page--
        }
        Label {
            anchors.centerIn: parent
            text: "page " + (ctl.page + 1) + " of " + ctl.pages + "  ·  " + thxList.apps.length + " apps"
            color: Theme.dim
        }
        ThxChip {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            label: "›"
            opacity: ctl.page < ctl.pages - 1 ? 1 : 0.35
            onPick: if (ctl.page < ctl.pages - 1) ctl.page++
        }
    }
    }

    // EQ profiles (the app's Global EQ list): a click applies its bands and effects
    ThxBox {
        boxed: ctl.boxed
        visible: (thxList.state === "on" || thxList.state === "off") && thxList.eq.profiles.length > 0
        width: parent.width
        spacing: 6
        Label {
            text: "EQ"
            color: Theme.dim
            font.pixelSize: Theme.smallSize
            font.letterSpacing: 2
            topPadding: ctl.boxed ? 0 : 6
        }

    Flow {
        width: parent.width
        spacing: 4
        Repeater {
            model: ctl.active ? thxList.eq.profiles : []
            ThxChip {
                required property string modelData
                required property int index
                label: modelData.toLowerCase()
                picked: thxList.eq.selected === index
                onPick: thxList.run(["eq", String(index)])
            }
        }
    }
    Label {
        visible: thxList.eq.selected < 0
        text: "custom bands set in openTHX"
        color: Theme.dim
    }

    // the profile's effects, as the knobs on openTHX's EQ page: level 10..100 and a switch.
    // A change is kept in the selected profile, as there.
    Repeater {
        model: ctl.active ? [["bass", "bass boost"], ["norm", "normalize"], ["vocal", "vocal clarity"]] : []
        Item {
            id: fx
            required property var modelData
            readonly property var cur: (thxList.eq.effects || {})[modelData[0]] || { on: false, level: 55 }
            property real pending: -1
            width: parent.width
            height: 22
            RangeRow {
                width: parent.width - fxSwitch.width - 8
                label: fx.modelData[1]
                value: fx.pending >= 0 ? fx.pending : fx.cur.level
                valueText: Math.round(value)
                opacity: fx.cur.on ? 1 : 0.5
                onMoved: v => { fx.pending = Math.max(10, Math.round(v)); fxSend.restart() }
            }
            ThxChip {
                id: fxSwitch
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                label: fx.cur.on ? "on" : "off"
                picked: fx.cur.on
                onPick: thxList.run(["effect", fx.modelData[0], "on"])
                MouseArea {   // the lit chip turns it off again
                    anchors.fill: parent
                    visible: fx.cur.on
                    cursorShape: Qt.PointingHandCursor
                    onClicked: thxList.run(["effect", fx.modelData[0], "off"])
                }
            }
            Timer {   // dragging sends one level once the slider rests, not one per step
                id: fxSend
                interval: 200
                onTriggered: { thxList.run(["effect", fx.modelData[0], String(fx.pending)]); fxClear.restart() }
            }
            Timer { id: fxClear; interval: 1500; onTriggered: fx.pending = -1 }
        }
    }
    }

    // openTHX pop-up: the engine's apps and modes, read every second while it is open
    component ThxChip: Rectangle {
        property string label
        property bool picked: false
        property real maxWidth: 10000
        signal pick()
        width: Math.min(maxWidth, Math.max(44, chipText.implicitWidth + 16))
        height: 22
        color: picked ? Theme.alpha(Theme.accent, 0.2) : "transparent"
        border.width: 1
        border.color: picked ? Theme.accent : chipMouse.containsMouse ? Theme.fg : Theme.muted
        Label {
            id: chipText
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.maxWidth - 16)
            elide: Text.ElideRight
            text: parent.label
            color: parent.picked ? Theme.accent : Theme.fg
        }
        MouseArea {
            id: chipMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (!parent.picked) parent.pick()
        }
    }

    QtObject {
        id: thxList
        readonly property string helper: Theme.home + "/.local/bin/rice-thx"
        property string state: ""
        property var apps: []
        property var eq: ({ selected: -1, profiles: [], effects: {} })
        property string output: ""
        property var outputs: []
        function run(args) {
            Quickshell.execDetached([helper].concat(args));
            thxSoon.restart();
        }
    }
    Process {
        id: thxRead
        command: [thxList.helper, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text);
                    thxList.state = j.state || "";
                    thxList.apps = j.apps || [];
                    thxList.eq = j.eq || { selected: -1, profiles: [], effects: {} };
                    thxList.output = j.output || "";
                    thxList.outputs = j.outputs || [];
                } catch (e) {
                    thxList.state = "none";
                    thxList.apps = [];
                }
            }
        }
    }
    Timer {
        running: ctl.active
        repeat: true
        triggeredOnStart: true
        interval: 1000
        onTriggered: if (!thxRead.running) thxRead.running = true
    }
    Timer {
        id: thxSoon
        interval: 250   // re-read right after a click, so the chip lights up at once
        onTriggered: if (!thxRead.running) thxRead.running = true
    }
}
