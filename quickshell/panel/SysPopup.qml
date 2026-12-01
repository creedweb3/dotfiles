import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Bluetooth
import "../common"
import "../overlays/SettingsNetCli.js" as Cli

// The small pop-ups under the bar's sound, Bluetooth and Wi-Fi icons, as the demo:
//   sound  volume, the output devices (click one to use it)
//   thx    openTHX (the bar's thx box, SUPER+A; only when installed):
//   bt     on / off, then the paired devices (click to connect or disconnect)
//   wifi   on / off, then the networks in range (click a saved or open one to join)
//          spatial on / off, what is playing, then each app with a button per mode, then
//          the EQ profiles (default, game, movie, music, custom ...; one click applies one) and
//          their effects: bass boost, normalize, vocal clarity (level and on / off)
//          (scrolls past 6 apps; scripts/rice-thx); "open openTHX" opens its own window
// "more settings" opens the matching Settings page.
Rectangle {
    id: root

    required property string kind
    // openTHX lives in the sound pop-up (spatial, apps, EQ), only when openTHX is installed
    readonly property bool thxShown: kind === "thx" && Theme.thxCtl !== ""   // its own pop-up, under the bar's thx box
    readonly property string page: ({ sound: "out", bt: "bt", wifi: "wifi" })[kind] || "out"

    width: Popup.sideWidth > 0 ? Popup.sideWidth : 390   // the bar's right group (Bar.sideFor)
    height: col.implicitHeight + 2 * Theme.inset
    color: Theme.glass
    border.width: Theme.border
    border.color: Theme.line

    // swallow clicks so they do not reach the scrim behind and close the pop-up
    MouseArea {
        anchors.fill: parent
    }

    Column {
        id: col
        x: Theme.inset
        y: Theme.inset
        width: parent.width - 2 * Theme.inset
        spacing: Theme.cardGap

        // ---- sound
        Card {
            visible: root.kind === "sound"
            width: parent.width
            title: "volume"

            RangeRow {
                width: parent.width
                label: "level"
                value: Sys.volume
                onMoved: v => Sys.setVolume(v)
            }
        }

        Card {
            visible: root.kind === "sound"
            width: parent.width
            title: "output"

            Repeater {
                // devices hidden in Settings > Sound are left out, unless in use
                model: root.kind === "sound" ? Pipewire.nodes.values.filter(n => n.audio && n.isSink && !n.isStream
                    && (!Sys.isHidden(n) || n === Pipewire.defaultAudioSink)) : []

                ListRow {
                    required property var modelData
                    width: parent.width
                    name: Sys.deviceName(modelData)
                    detail: modelData === Pipewire.defaultAudioSink ? "in use" : ""
                    on: modelData === Pipewire.defaultAudioSink
                    onClicked: Pipewire.preferredDefaultAudioSink = modelData
                }
            }
        }

        // ---- openTHX: part of the sound pop-up (the bar's thx box and SUPER+A open it too)
        ThxControls {   // its three parts as separate boxes, like the other pop-ups' cards
            visible: root.thxShown
            width: parent.width
            active: root.thxShown
            boxed: true
        }

        // ---- Bluetooth
        Card {
            visible: root.kind === "bt"
            width: parent.width

            Item {
                width: parent.width
                height: 20

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Bluetooth"
                    font.bold: true
                }
                Switch2 {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    on: Sys.btOn
                    onToggled: Sys.toggleBt()
                }
            }
        }

        Card {
            visible: root.kind === "bt" && Sys.btOn
            width: parent.width
            title: "devices"

            Label {
                visible: btList.count === 0
                text: "no paired devices yet: scan below"
                color: Theme.dim
            }

            Repeater {
                id: btList
                model: root.kind === "bt" && Sys.btAdapter ? Sys.btAdapter.devices.values.filter(d => (d.paired || d.bonded) && !Sys.btHidden(d)) : []

                ListRow {
                    required property var modelData
                    // Bluetooth says connected once the radio link is up; headphones and speakers
                    // only play a few seconds later, when their sound output (bluez_output.<address>)
                    // appears. Until then the row keeps saying "connecting…".
                    readonly property bool audio: /^audio/.test(modelData.icon || "")
                    readonly property bool ready: !audio || Pipewire.nodes.values.some(n => (n.name || "").indexOf(modelData.address.replace(/:/g, "_")) >= 0)
                    width: parent.width
                    name: modelData.name || modelData.deviceName
                    detail: modelData.state === BluetoothDeviceState.Connecting || (modelData.connected && !ready) ? "connecting…"
                        : modelData.state === BluetoothDeviceState.Disconnecting ? "disconnecting…"
                        : modelData.connected ? "connected" + (modelData.batteryAvailable ? " · " + Math.round(modelData.battery * 100) + "%" : "")
                        : "paired"
                    on: modelData.connected && ready
                    onClicked: modelData.connected ? modelData.disconnect() : modelData.connect()
                }
            }
        }

        // new devices: scan here (stops on its own after 30 s), click one to pair, trust and connect it
        Card {
            id: btNew
            visible: root.kind === "bt" && Sys.btOn
            width: parent.width
            title: "new devices"

            readonly property bool scanning: Sys.btAdapter !== null && Sys.btAdapter.discovering
            // unnamed devices in range are only addresses (mostly phones' and TVs' beacons): left out
            readonly property var found: Sys.btAdapter ? Sys.btUnique(Sys.btAdapter.devices.values.filter(d => !d.paired && !d.bonded && d.deviceName && !Sys.btHidden(d))) : []

            function scan(on) {
                if (!Sys.btAdapter)
                    return;
                Sys.btAdapter.discovering = on;
                if (on)
                    btScanStop.restart();
            }
            Timer {
                id: btScanStop
                interval: 30000
                onTriggered: btNew.scan(false)
            }

            // an outlined button like "more settings"; lit in the accent while scanning
            Rectangle {
                width: scanLabel.implicitWidth + 24
                height: 28
                color: "transparent"
                border.width: 1
                border.color: btNew.scanning || scanMouse.containsMouse ? Theme.accent : Theme.muted

                Label {
                    id: scanLabel
                    anchors.centerIn: parent
                    text: btNew.scanning ? "scanning… stop" : "scan for devices"
                    color: btNew.scanning || scanMouse.containsMouse ? Theme.accent : Theme.fg
                }
                MouseArea {
                    id: scanMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: btNew.scan(!btNew.scanning)
                }
            }

            Repeater {
                model: root.kind === "bt" ? btNew.found : []

                ListRow {
                    id: newRow
                    required property var modelData
                    width: parent.width
                    name: modelData.name || modelData.deviceName
                    detail: modelData.pairing ? "pairing…" : "pair"
                    onClicked: {
                        if (modelData.pairing)
                            return modelData.cancelPair();
                        modelData.trusted = true;   // so it reconnects on its own later
                        modelData.pair();
                    }
                    Connections {
                        target: newRow.modelData
                        ignoreUnknownSignals: true
                        function onPairedChanged() {
                            if (newRow.modelData.paired)
                                newRow.modelData.connect();
                        }
                    }
                }
            }
        }

        // ---- Wi-Fi
        Card {
            visible: root.kind === "wifi"
            width: parent.width

            Item {
                width: parent.width
                height: 20

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Wi-Fi"
                    font.bold: true
                }
                Switch2 {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    on: Sys.wifiOn
                    onToggled: Sys.toggleWifi()
                }
            }
        }

        Card {
            visible: root.kind === "wifi" && Sys.wifiOn && Sys.wifiDevice !== null
            width: parent.width
            title: "networks"

            Label {
                visible: netList.count === 0
                text: "searching…"
                color: Theme.dim
            }

            Repeater {
                id: netList
                model: root.kind === "wifi" && Sys.wifiDevice ? Array.from(Sys.wifiDevice.networks.values).filter(n => n.name)
                    .sort((a, b) => (b.connected - a.connected) || (b.signalStrength - a.signalStrength)).slice(0, 8) : []

                ListRow {
                    required property var modelData
                    readonly property bool open: Cli.isOpen(modelData.security)
                    width: parent.width
                    name: modelData.name
                    detail: (modelData.connected ? "connected" : modelData.known ? "saved" : open ? "open" : "secured")
                        + " · " + "▂▄▆█".slice(0, Cli.bars(modelData.signalStrength))
                    on: modelData.connected
                    onClicked: {
                        if (modelData.connected)
                            return;
                        // a new secured network needs its password: the Wi-Fi page asks for it
                        if (modelData.known || open)
                            modelData.connect();
                        else
                            root.more();
                    }
                }
            }
        }

        Item {
            width: parent.width
            height: 28

            // openTHX's own window, beside "more settings" (sound pop-up, openTHX installed)
            Rectangle {
                visible: root.thxShown
                anchors.right: moreBox.left
                anchors.rightMargin: 6
                width: thxOpenLabel.implicitWidth + 24
                height: 28
                color: "transparent"
                border.width: 1
                border.color: thxOpenMouse.containsMouse ? Theme.accent : Theme.muted
                Label {
                    id: thxOpenLabel
                    anchors.centerIn: parent
                    text: "openTHX"   // opens its window; "open openTHX" read twice
                    color: thxOpenMouse.containsMouse ? Theme.accent : Theme.fg
                }
                MouseArea {
                    id: thxOpenMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { Popup.close(); Quickshell.execDetached(["openthx"]) }
                }
            }
            Rectangle {
                id: moreBox
                anchors.right: parent.right
                width: moreLabel.implicitWidth + 24
                height: 28
                color: "transparent"
                border.width: 1
                border.color: moreMouse.containsMouse ? Theme.accent : Theme.muted

                Label {
                    id: moreLabel
                    anchors.centerIn: parent
                    text: "more settings"
                    color: moreMouse.containsMouse ? Theme.accent : Theme.fg
                }
                MouseArea {
                    id: moreMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.more()
                }
            }
        }
    }

    function more() {
        Popup.close();
        Quickshell.execDetached(["qs", "-c", "rice", "ipc", "call", "settings", "openPage", page]);
    }




}
