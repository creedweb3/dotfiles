import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../common"
import "../panel"
import "Ui.js" as Ui

// Settings > Sound, from PipeWire:
//   out  volume and balance of the output in use, a test sound, the list of outputs (click one
//        to use it) and openTHX (openthx-ctl: spatial on / off, open the window). Pointing at a
//        device shows "hide" (left out of the lists here and in the bar) and, for a sound card
//        (motherboard jack, HDMI, USB), "off" (no sound in or out, as if unplugged); both are
//        undone from the "hidden and off" box below the list (Sys.qml, ~/.config/rice/audio.json)
//   inp  the same for microphones, a live input level (pw-record) and noise suppression
//        (scripts/rice-noise: an rnnoise filter as its own user service, no PipeWire restart;
//        needs noise-suppression-for-voice)
//   mix  a volume slider per app that is playing
Column {
    id: page
    property string kind: "out"
    spacing: Theme.cardGap   // global spacing (Theme)

    readonly property var audioNodes: Pipewire.nodes.values.filter(n => n.audio)
    readonly property var allDevices: audioNodes.filter(n => !n.isStream && n.isSink === (kind === "out"))
    // the one in use stays in the list even when hidden, so the list never hides what is playing
    readonly property var devices: allDevices.filter(n => !Sys.isHidden(n) || n === current)
    readonly property var hiddenDevices: allDevices.filter(n => Sys.isHidden(n) && n !== current)
    readonly property var streams: audioNodes.filter(n => n.isStream && !n.isSink)
    readonly property var current: kind === "inp" ? Pipewire.defaultAudioSource : Pipewire.defaultAudioSink

    // ---- balance: from the front left / right channel volumes; 50 is centre
    readonly property var chans: current && current.audio ? current.audio.channels : []
    readonly property int li: chans.indexOf(PwAudioChannel.FrontLeft)
    readonly property int ri: chans.indexOf(PwAudioChannel.FrontRight)
    readonly property bool hasBalance: li >= 0 && ri >= 0
    readonly property real balance: {
        if (!hasBalance) return 50
        const v = current.audio.volumes, l = v[li], r = v[ri]
        if (l === r) return 50
        return r < l ? 50 * r / l : 100 - 50 * l / r
    }
    function setBalance(b) {
        if (!hasBalance) return
        const v = current.audio.volumes.slice(), top = Math.max(v[li], v[ri])
        v[li] = top * Math.min(1, (100 - b) / 50)
        v[ri] = top * Math.min(1, b / 50)
        current.audio.volumes = v
    }
    function balanceText(b) {
        b = Math.round(b)
        return b === 50 ? "centre" : b < 50 ? "L " + (50 - b) * 2 + "%" : "R " + (b - 50) * 2 + "%"
    }


    // ---- input level: peak of the default mic, 10 times a second, while the page is open
    property int level: 0
    Process {
        running: page.kind === "inp"
        command: ["sh", "-c", "pw-record --rate 8000 --channels 1 --format s16 - 2>/dev/null | python3 -u -c \"$1\"", "sh",
            "import sys, array\n"
            + "while True:\n"
            + "    b = sys.stdin.buffer.read(1600)\n"
            + "    if len(b) < 2: break\n"
            + "    a = array.array('h', b[:len(b) // 2 * 2])\n"
            + "    print(min(100, round(max(abs(x) for x in a) / 327.67)))\n"]
        stdout: SplitParser { onRead: line => page.level = parseInt(line) || 0 }
    }

    // ---- noise suppression: rice-noise (on / off / status). It starts and stops a small filter
    // service and never restarts PipeWire, so Bluetooth headphones keep their music profile.
    property bool nsOn: false
    property bool nsBusy: false
    Process {
        id: nsCheck
        running: page.kind === "inp"
        command: [Quickshell.env("HOME") + "/.local/bin/rice-noise", "status"]
        onExited: code => page.nsOn = code === 0
    }
    Process {
        id: nsSet
        onExited: code => { page.nsBusy = false; nsCheck.running = true }
    }
    function setNoise(on) {
        if (nsBusy) return
        nsOn = on
        nsBusy = true
        nsSet.command = [Quickshell.env("HOME") + "/.local/bin/rice-noise", on ? "on" : "off"]
        nsSet.running = true
    }

    function nameOf(n) { return n ? (n.isStream ? (n.description || n.nickname || n.name) : Sys.deviceName(n)) : "" }
    function appName(n) { return (n.properties && n.properties["application.name"]) || nameOf(n) }

    // Volume and mute are only live on nodes that are tracked.
    PwObjectTracker { objects: page.kind === "mix" ? page.streams : page.devices }

    // A small link at the right of a device row: "hide", "off", "show", "turn on".
    component RowLink: Text {
        signal clicked()
        property alias hovered: linkArea.containsMouse
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        font { family: Theme.fontFamily; pixelSize: 12 }
        color: linkArea.containsMouse ? Theme.accent : Theme.dim
        MouseArea {
            id: linkArea
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
        }
    }

    // One volume row: slider, value, mute toggle.
    component VolumeRow: SetRow {
        id: vrow
        property var node
        Item {
            width: parent.width
            height: 22
            Slider {
                anchors { left: parent.left; right: pct.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                from: 0; to: 100; step: 1
                value: vrow.node && vrow.node.audio ? vrow.node.audio.volume * 100 : 0
                onMoved: v => { if (vrow.node && vrow.node.audio) vrow.node.audio.volume = Math.round(v) / 100 }
            }
            Text {
                id: pct
                anchors { right: mute.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                width: 40
                horizontalAlignment: Text.AlignRight
                text: vrow.node && vrow.node.audio ? Math.round(vrow.node.audio.volume * 100) + "%" : "–"
                font { family: Theme.fontFamily; pixelSize: 13 }
                color: Theme.fg
            }
            Rectangle {
                id: mute
                readonly property bool on: vrow.node && vrow.node.audio ? vrow.node.audio.muted : false
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: muteText.implicitWidth + 16
                height: 22
                color: on ? Theme.accent : "transparent"
                border.color: on || muteArea.containsMouse ? Theme.accent : Theme.muted
                Text { id: muteText; anchors.centerIn: parent; text: "mute"; font { family: Theme.fontFamily; pixelSize: 12 } color: parent.on ? Theme.bg : Theme.fg }
                MouseArea {
                    id: muteArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: if (vrow.node && vrow.node.audio) vrow.node.audio.muted = !vrow.node.audio.muted
                }
            }
        }
    }

    SetCard {
        visible: page.kind !== "mix"
        title: "volume"
        VolumeRow { label: page.kind === "inp" ? "microphone" : "level"; node: page.current }
        SetRow {
            visible: page.kind === "out" && page.hasBalance
            label: "balance"
            Item {
                width: parent.width
                height: 22
                Slider {
                    anchors { left: parent.left; right: balText.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    from: 0; to: 100; step: 5
                    value: page.balance
                    onMoved: v => page.setBalance(Math.round(v))
                }
                Text {
                    id: balText
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: 60
                    horizontalAlignment: Text.AlignRight
                    text: page.balanceText(page.balance)
                    font { family: Theme.fontFamily; pixelSize: 13 }
                    color: Theme.fg
                }
            }
        }
        SetRow {
            visible: page.kind === "out"
            label: "test"
            SettingsNetButton {
                text: "play test sound"
                onClicked: Quickshell.execDetached(["sh", "-c", "d=/usr/share/sounds/freedesktop/stereo; "
                    + "pw-play \"$d/audio-volume-change.oga\" 2>/dev/null || pw-play \"$d/bell.oga\""])
            }
        }
        SetRow {
            visible: page.kind === "inp"
            label: "input level"
            Rectangle {
                width: parent.width
                height: 8
                color: "transparent"
                border.color: Theme.muted
                Rectangle {
                    x: 1; y: 1
                    height: parent.height - 2
                    width: (parent.width - 2) * page.level / 100
                    color: Theme.accent
                    Behavior on width { NumberAnimation { duration: 90 } }
                }
            }
        }
        SetRow {
            visible: page.kind === "inp"
            label: "noise suppression"
            Row {
                spacing: 10
                SettingsNetSwitch { on: page.nsOn; enabled: !page.nsBusy; onToggled: page.setNoise(!page.nsOn) }
                Text {
                    text: page.nsBusy ? "switching…" : "rnnoise filter · makes it the input"
                    font { family: Theme.fontFamily; pixelSize: 11 }
                    color: Theme.dim
                }
            }
        }
    }

    // openTHX: the same three boxes as the bar's thx pop-up (panel/ThxControls.qml), when installed
    ThxControls {
        visible: page.kind === "out" && Theme.thxCtl !== ""
        width: parent.width
        active: page.visible && page.kind === "out" && Theme.thxCtl !== ""
        boxed: true
    }
    SettingsNetButton {
        visible: page.kind === "out" && Theme.thxCtl !== ""
        text: "openTHX"
        onClicked: Quickshell.execDetached(["openthx"])
    }

    SetCard {
        visible: page.kind !== "mix"
        title: page.kind === "inp" ? "input" : "output"
        Repeater {
            model: page.devices
            Rectangle {
                id: devRow
                required property var modelData
                readonly property bool on: modelData === page.current
                readonly property bool pointed: area.containsMouse || hideLink.hovered || offLink.hovered
                width: parent.width
                height: 32
                color: pointed ? Ui.alpha(Theme.accent, 0.10) : "transparent"
                border.color: on ? Theme.accent : "transparent"
                Text {
                    x: 8
                    width: (links.visible ? links.x - 12 : parent.width - 8) - x
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: page.nameOf(parent.modelData)
                    font { family: Theme.fontFamily; pixelSize: 13 }
                    color: parent.on ? Theme.fg : Theme.dim
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (page.kind === "inp") Pipewire.preferredDefaultAudioSource = parent.modelData
                        else Pipewire.preferredDefaultAudioSink = parent.modelData
                    }
                }
                // not on the one in use: hiding it or switching it off would leave nothing playing
                Row {
                    id: links
                    visible: devRow.pointed && !devRow.on
                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    height: parent.height
                    spacing: 14
                    RowLink { id: hideLink; text: "hide"; onClicked: Sys.hideNode(devRow.modelData) }
                    RowLink {
                        id: offLink
                        visible: Sys.cardOf(devRow.modelData) !== ""
                        text: "off"
                        onClicked: Sys.cardOff(devRow.modelData)
                    }
                }
            }
        }
        Text {
            visible: page.devices.length === 0
            text: "no devices"
            font { family: Theme.fontFamily; pixelSize: 13 }
            color: Theme.dim
        }
    }

    // hidden devices (still working, left out of the lists) and sound cards switched off
    SetCard {
        visible: page.kind !== "mix" && (page.hiddenDevices.length > 0 || Sys.audioOff.length > 0)
        title: "hidden and off"
        Repeater {
            model: page.hiddenDevices
            Item {
                required property var modelData
                width: parent.width
                height: 28
                Text {
                    x: 8
                    width: showLink.x - 12 - x
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: page.nameOf(parent.modelData) + "  ·  hidden"
                    font { family: Theme.fontFamily; pixelSize: 13 }
                    color: Theme.dim
                }
                RowLink {
                    id: showLink
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    text: "show"
                    onClicked: Sys.showNode(parent.modelData.name)
                }
            }
        }
        Repeater {
            model: Sys.audioOff
            Item {
                required property var modelData
                width: parent.width
                height: 28
                Text {
                    x: 8
                    width: onLink.x - 12 - x
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    // the whole card: for the motherboard, its jack output and its mic
                    text: (parent.modelData.label || parent.modelData.card) + "  ·  off"
                    font { family: Theme.fontFamily; pixelSize: 13 }
                    color: Theme.dim
                }
                RowLink {
                    id: onLink
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    text: "turn on"
                    onClicked: Sys.cardOn(parent.modelData.card)
                }
            }
        }
    }

    SetCard {
        visible: page.kind === "mix"
        title: "apps playing"
        Repeater {
            model: page.streams
            VolumeRow { required property var modelData; label: page.appName(modelData); node: modelData }
        }
        Text {
            visible: page.streams.length === 0
            text: "no app is playing sound"
            font { family: Theme.fontFamily; pixelSize: 13 }
            color: Theme.dim
        }
    }
}
