pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Mpris
import Quickshell.Hyprland

// Sound, network, Bluetooth, brightness, focus mode and night light: state plus the
// small actions the bar, quick panel and OSD need.
Singleton {
    id: root

    // ---- sound (PipeWire default sink and source)
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource

    PwObjectTracker {
        objects: [root.sink, root.source].filter(n => n !== null)
    }

    readonly property bool hasSink: sink !== null && sink.audio !== null
    readonly property int volume: hasSink ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: hasSink ? sink.audio.muted : true
    readonly property string sinkName: sink ? deviceName(sink) : "no output"
    readonly property bool hasSource: source !== null && source.audio !== null
    readonly property int micVolume: hasSource ? Math.round(source.audio.volume * 100) : 0
    readonly property bool micMuted: hasSource ? source.audio.muted : true
    readonly property string sourceName: source ? deviceName(source) : "no input"

    // A readable name for a sound device instead of its chip name ("Starship/Matisse HD Audio
    // Controller Analog Stereo"): what it is and how it is connected.
    //   HDMI / DisplayPort  the monitor's name when PipeWire knows it: "DELL S2721HGF · HDMI"
    //   motherboard jack    "Headphones / speakers · jack", "Microphone · jack"
    //   Bluetooth, USB      the device's own name: "WH-1000XM4 · Bluetooth", "Razer Seiren Mini · USB"
    function deviceName(n) {
        if (!n)
            return "";
        const name = n.name || "", desc = n.description || n.nickname || name;
        const clean = d => d.replace(/\s+(Analog|Digital)?\s*(Stereo|Mono|Surround[\s\d.]*)(\s*\(HDMI\))?$/i, "").replace(/^Audio\s+/, "").trim();
        if (/^bluez_/.test(name))
            return clean(desc) + " · Bluetooth";
        if (/hdmi|iec958|displayport/i.test(name)) {
            const mon = desc.match(/\[([^\]]+)\]/);
            return (mon ? mon[1] : "Monitor speakers") + " · HDMI";
        }
        if (/\.usb-|^alsa_\w+\.usb/.test(name))
            return clean(desc) + " · USB";
        if (/^alsa_/.test(name) && /analog/i.test(name))
            return (n.isSink ? "Headphones / speakers" : "Microphone") + " · jack";
        return clean(desc) || name;
    }

    function setVolume(percent) {
        if (!hasSink)
            return;
        sink.audio.muted = false;
        sink.audio.volume = Math.max(0, Math.min(100, percent)) / 100;
    }

    function toggleMute() {
        if (hasSink)
            sink.audio.muted = !sink.audio.muted;
    }

    function toggleMic() {
        if (hasSource)
            source.audio.muted = !source.audio.muted;
    }

    // ---- hidden and switched-off sound devices (Settings > Sound), in ~/.config/rice/audio.json:
    //   hidden  node names left out of the output / input lists; the device still works
    //   off     sound cards (motherboard jack, HDMI, USB) with their profile set to off: no outputs
    //           or inputs at all, as if unplugged. { card, label }: label is the name shown before.
    // Cards go off and back on live through pactl, never by restarting WirePlumber: a restart drops
    // connected Bluetooth headphones and speakers to their call (headset) profile until reconnected.
    property var audioHidden: []
    property var audioOff: []
    property bool audioApplied: false
    readonly property string audioFile: Quickshell.env("HOME") + "/.config/rice/audio.json"

    FileView {
        id: audioView
        path: root.audioFile
        watchChanges: true
        printErrors: false   // missing until the first hide or off
        onFileChanged: reload()
        onLoaded: {
            let d = {};
            try {
                d = JSON.parse(text()) || {};
            } catch (e) {}
            root.audioHidden = Array.isArray(d.hidden) ? d.hidden.filter(x => typeof x === "string") : [];
            root.audioOff = Array.isArray(d.off) ? d.off.filter(x => x && typeof x.card === "string") : [];
            // once per shell start: cards saved as off stay off (after a reboot, a replug or an install)
            if (!root.audioApplied) {
                root.audioApplied = true;
                for (const o of root.audioOff)
                    root.cardProfile(o.card, false);
            }
        }
    }

    function saveAudio() {
        audioView.setText(JSON.stringify({ hidden: audioHidden, off: audioOff }, null, 2) + "\n");
    }

    function isHidden(n) {
        return !!n && audioHidden.indexOf(n.name) >= 0;
    }
    function hideNode(n) {
        if (!n || isHidden(n))
            return;
        audioHidden = audioHidden.concat([n.name]);
        saveAudio();
    }
    function showNode(name) {
        audioHidden = audioHidden.filter(x => x !== name);
        saveAudio();
    }

    // The sound card a motherboard, HDMI or USB node belongs to ("alsa_output.pci-0000_0c_00.4.analog-stereo"
    // -> "alsa_card.pci-0000_0c_00.4"); "" for Bluetooth, openTHX and other virtual devices, which
    // can be hidden but not switched off here (Bluetooth: disconnect it instead).
    function cardOf(n) {
        const m = n ? /^alsa_(?:output|input)\.(.+)\.[^.]+$/.exec(n.name || "") : null;
        return m ? "alsa_card." + m[1] : "";
    }
    function cardOff(n) {
        const card = cardOf(n);
        if (card === "")
            return;
        if (!audioOff.some(o => o.card === card))
            audioOff = audioOff.concat([{ card: card, label: deviceName(n) }]);
        saveAudio();
        cardProfile(card, false);
    }
    function cardOn(card) {
        audioOff = audioOff.filter(o => o.card !== card);
        saveAudio();
        cardProfile(card, true);
    }
    // off: profile "off"; on: the card's best available profile (highest priority, as WirePlumber
    // would pick), e.g. analog stereo output + input for the motherboard
    function cardProfile(card, on) {
        Quickshell.execDetached(["sh", "-c", on
            ? 'p=$(pactl -f json list cards | jq -r --arg c "$1" \'.[] | select(.name == $c) | .profiles | to_entries'
              + ' | map(select(.value.available and .key != "off")) | max_by(.value.priority) | .key // empty\');'
              + ' [ -n "$p" ] && pactl set-card-profile "$1" "$p"'
            : 'pactl set-card-profile "$1" off', "sh", card]);
    }

    // ---- network (NetworkManager through Quickshell.Networking)
    readonly property var devices: Networking.devices.values
    readonly property var wifiDevice: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wifiNet: wifiDevice ? (wifiDevice.networks.values.find(n => n.connected) ?? null) : null
    readonly property bool wired: devices.some(d => d.type === DeviceType.Wired && d.connected)
    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property int wifiBars: wifiNet ? (wifiNet.signalStrength > 0.66 ? 3 : wifiNet.signalStrength > 0.33 ? 2 : 1) : 0
    readonly property string netName: wifiNet ? wifiNet.name : wired ? "wired" : wifiOn ? "offline" : "off"

    function toggleWifi() {
        Networking.wifiEnabled = !Networking.wifiEnabled;
    }

    // ---- Bluetooth
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btOn: btAdapter !== null && btAdapter.enabled
    readonly property var btDevice: btAdapter ? (btAdapter.devices.values.find(d => d.connected && !btHidden(d)) ?? null) : null
    readonly property string btName: !btOn ? "off" : btDevice ? (btDevice.name || btDevice.deviceName) : "on"

    // Devices that only speak Bluetooth Low Energy and name themselves "… [LE]" (a speaker's app and
    // battery side, beside its real audio device): hidden from the Bluetooth lists, as they can't
    // play sound and look like a second copy of the device.
    function btHidden(d) {
        const n = d ? (d.name || d.deviceName || "") : "";
        return /\[LE\]\s*$/.test(n);
    }

    // One entry per name for the "new devices" lists. Earbuds and headphones (a Px7 S3, say)
    // advertise under their real address and one or more random Bluetooth LE ones, all with the
    // same name; keep the one that looks like the real device: an audio icon first, then any
    // icon, then the first seen.
    function btUnique(list) {
        const rank = d => /audio|headset|headphone|speaker/.test(d.icon || "") ? 2 : d.icon ? 1 : 0;
        const best = {};
        for (const d of list) {
            const k = d.deviceName;
            if (!(k in best) || rank(d) > rank(best[k]))
                best[k] = d;
        }
        return list.filter(d => best[d.deviceName] === d);
    }

    // An icon-theme name for a Bluetooth device's kind, from the icon BlueZ gives it (its device
    // class): headset, headphones, mouse, phone... BlueZ calls a speaker "audio-card", which icon
    // themes draw as a PC sound card, so that one becomes audio-speakers.
    function btIcon(d) {
        const ic = d ? (d.icon || "") : "";
        return ic === "audio-card" ? "audio-speakers" : ic || "bluetooth";
    }

    // The paired device a Bluetooth notification is about: blueman titles its connect, disconnect
    // and battery notifications with the device's name. null when it is not about one.
    function btDeviceNamed(name) {
        if (!btAdapter || !name)
            return null;
        const n = name.trim();
        return btAdapter.devices.values.find(d => !btHidden(d) && (d.name || d.deviceName) === n) ?? null;
    }

    function toggleBt() {
        if (btAdapter)
            btAdapter.enabled = !btAdapter.enabled;
    }

    // ---- brightness (laptops; -1 when the machine has no backlight)
    property string backlight: ""
    property int brightness: -1

    Process {
        running: true
        command: ["sh", "-c", "ls -d /sys/class/backlight/* 2>/dev/null | head -n 1"]
        stdout: StdioCollector {
            onStreamFinished: root.backlight = text.trim()
        }
    }

    FileView {
        id: briNow
        path: root.backlight ? root.backlight + "/actual_brightness" : ""
        printErrors: false
        onLoaded: root.readBrightness()
    }

    FileView {
        id: briMax
        path: root.backlight ? root.backlight + "/max_brightness" : ""
        printErrors: false
        onLoaded: root.readBrightness()
    }

    function readBrightness() {
        const now = parseInt(briNow.text()), max = parseInt(briMax.text());
        if (now >= 0 && max > 0)
            brightness = Math.round(now / max * 100);
    }

    // sysfs files do not raise change events, so poll; cheap (one small read).
    Timer {
        running: root.backlight !== ""
        interval: 300
        repeat: true
        onTriggered: briNow.reload()
    }

    function setBrightness(percent) {
        Quickshell.execDetached(["brightnessctl", "-q", "s", Math.max(1, Math.min(100, percent)) + "%"]);
    }

    // ---- night light (hyprsunset running = on)
    property bool night: false
    readonly property int nightTemp: 4500

    Process {
        id: nightCheck
        running: true
        command: ["pgrep", "-x", "hyprsunset"]
        onExited: code => root.night = code === 0
    }

    function toggleNight() {
        if (night)
            Quickshell.execDetached(["pkill", "-x", "hyprsunset"]);
        else
            // Settings > Night light saves warmth and schedule here; without it, a fixed warmth.
            Quickshell.execDetached(["sh", "-c",
                'f="$HOME/.config/hypr/rice-night.conf"; if [ -f "$f" ]; then exec hyprsunset -c "$f"; else exec hyprsunset -t "$1"; fi',
                "sh", String(nightTemp)]);
        night = !night;
    }

    // ---- media player (MPRIS): the one picked in the media tab's source row while it is
    // running, else the playing one, else the first
    // Electron apps (Tidal, Vesktop...) often show up twice: their own player and an empty one the
    // built-in Chromium adds ("chromium.instance…", stopped, no controls). Players whose names match
    // once spaces and dashes are dropped ("Tidal Hi-Fi" / "tidal-hifi") count as one app; the
    // non-Chromium one is kept.
    readonly property var players: {
        const all = Mpris.players.values;
        const key = p => String(p.identity || p.desktopEntry || p.dbusName || "").toLowerCase().replace(/[^a-z0-9]/g, "");
        const isChromium = p => String(p.dbusName || "").indexOf("chromium.instance") >= 0;
        return all.filter(p => !(isChromium(p) && all.some(q => q !== p && !isChromium(q) && key(q) === key(p))));
    }
    property string chosenPlayer: ""   // its dbusName
    readonly property MprisPlayer player: players.find(p => p.dbusName === chosenPlayer) ?? players.find(p => p.isPlaying) ?? players[0] ?? null

    function choosePlayer(p) {
        chosenPlayer = p ? p.dbusName : "";
    }

    // MPRIS position does not update by itself; nudge it once a second while a pop-up shows it.
    Timer {
        running: root.player !== null && root.player.isPlaying && Popup.mode !== ""
        interval: 1000
        repeat: true
        onTriggered: root.player.positionChanged()
    }

    function fmtTime(s) {
        s = Math.max(0, Math.floor(s));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    // ---- last played: the bar's music box and the lock screen show it when nothing plays
    // (scripts/rice-lockinfo remember writes it). Saved once a track has played 3 s, so skipping
    // through tracks doesn't save each one.
    property string lastTitle: ""
    property string lastArtist: ""
    readonly property var playingTrack: player && player.isPlaying && player.trackTitle
        ? [player.trackTitle, player.trackArtist || "", player.trackArtUrl || "", player.identity || ""] : null
    readonly property string playingKey: playingTrack ? playingTrack.join("\n") : ""
    onPlayingKeyChanged: if (playingKey) rememberTimer.restart()
    Timer {
        id: rememberTimer
        interval: 3000
        onTriggered: {
            if (!root.playingTrack)
                return;
            root.lastTitle = root.playingTrack[0];
            root.lastArtist = root.playingTrack[1];
            Quickshell.execDetached([root.home + "/.local/bin/rice-lockinfo", "remember"].concat(root.playingTrack));
        }
    }
    // the saved one, for a fresh start of the shell (title, artist, player, when: one per line)
    FileView {
        path: root.home + "/.cache/rice/lock/last.txt"
        printErrors: false
        onLoaded: {
            const l = text().split("\n");
            if (!root.lastTitle) {
                root.lastTitle = l[0] || "";
                root.lastArtist = l[1] || "";
            }
        }
    }
    readonly property string home: Quickshell.env("HOME")

    // ---- Hyprland 0.55+ (Lua config): dispatch takes an hl.dsp expression
    function goWorkspace(id) {
        Hyprland.dispatch(`hl.dsp.focus({ workspace = ${id} })`);
    }

    // ---- who
    readonly property string user: Quickshell.env("USER")
}
