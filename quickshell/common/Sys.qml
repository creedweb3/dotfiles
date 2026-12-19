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
    // The device the volume and mute act on: the default output, except openTHX. Apps play
    // straight into the openTHX engine, not through the openTHX device, so that device's volume
    // does nothing (0% there still played). For openTHX they act on the device the engine plays
    // into (headphones, speakers), followed from its link; no link yet, openTHX itself.
    readonly property PwNode volSink: {
        const s = sink;
        if (!s || s.name !== "openthx")
            return s;
        const g = Pipewire.linkGroups.values.find(l => l.source && l.source.name === "openthx-engine"
            && l.target && l.target.isSink && !l.target.isStream);
        return g ? g.target : s;
    }

    PwObjectTracker {
        objects: [root.sink, root.volSink, root.source].filter(n => n !== null)
    }

    readonly property bool hasSink: volSink !== null && volSink.audio !== null
    readonly property int volume: hasSink ? Math.round(volSink.audio.volume * 100) : 0
    readonly property bool muted: hasSink ? volSink.audio.muted : true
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
        volSink.audio.muted = false;
        volSink.audio.volume = Math.max(0, Math.min(100, Math.round(percent))) / 100;
    }

    function toggleMute() {
        if (hasSink)
            volSink.audio.muted = !volSink.audio.muted;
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
    // 0 to 3, always a number: while NetworkManager's network object is still being set up (at
    // every shell reload) its strength isn't there yet, which used to leave this undefined
    readonly property int wifiBars: {
        const s = Number(wifiNet?.signalStrength);
        return !wifiNet ? 0 : !(s >= 0) ? 1 : s > 0.66 ? 3 : s > 0.33 ? 2 : 1;
    }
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
            setBt(!btAdapter.enabled);
    }

    // Bluetooth on or off. A blocked adapter (rfkill: a killswitch, or another app's "off") can't
    // be powered, and the block outlives reboots, so "on" lifts it first and powers the adapter
    // once BlueZ sees it unblocked. Anyone in the session may unblock (systemd gives /dev/rfkill
    // to the logged-in user).
    function setBt(on) {
        if (!btAdapter)
            return;
        if (on && btAdapter.state === BluetoothAdapterState.Blocked) {
            Quickshell.execDetached(["rfkill", "unblock", "bluetooth"]);
            btUnblockWait.tries = 0;
            btUnblockWait.restart();
            return;
        }
        btUnblockWait.stop();
        btAdapter.enabled = on;
    }

    Timer {
        id: btUnblockWait
        property int tries: 0
        interval: 250
        repeat: true
        onTriggered: {
            if (root.btAdapter && root.btAdapter.state !== BluetoothAdapterState.Blocked) {
                stop();
                root.btAdapter.enabled = true;
            } else if (++tries >= 12) {
                stop();
            }
        }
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

    // ---- media player (MPRIS)
    // The one the pop-ups show and control: the one picked in the media tab's source row while
    // it is running, else the one playing (any app: a video in VLC, a browser tab), else the
    // default music app (Settings > Default apps > music) when it is open. Nothing else: with
    // nothing playing and the music app closed, `player` is null and the pop-ups and the bar show
    // the music app's last track (lastTitle...), which play (playPause) resumes by starting it.
    // playerctld is left out: it is a stand-in that repeats another player (VLC twice in the row).
    // Electron apps (Tidal, Vesktop...) often show up twice: their own player and an empty one the
    // built-in Chromium adds ("chromium.instance…", stopped, no controls). Players whose names match
    // once spaces and dashes are dropped ("Tidal Hi-Fi" / "tidal-hifi") count as one app; the
    // non-Chromium one is kept. Frozen players (stalledPlayers) are left out too.
    readonly property var players: {
        const all = Mpris.players.values;
        const stalled = stalledPlayers;
        const isChromium = p => String(p.dbusName || "").indexOf("chromium.instance") >= 0;
        return all.filter(p => String(p.dbusName || "").indexOf("playerctld") < 0
            && stalled.indexOf(String(p.dbusName || "")) < 0
            && !(isChromium(p) && all.some(q => q !== p && !isChromium(q) && playerKey(q) === playerKey(p))));
    }
    // A player that froze while quitting (VLC does: its window closes, the process stays) keeps
    // saying "Playing" its last video with its clock stopped at the end, and won the pick below
    // over the music actually heard. A player still "Playing" past the end of its track on two
    // checks 5 s apart is one of these (a working one moves on or stops at the end) and is left
    // out until it plays something again or goes away.
    // A frozen VLC that has no window left is also shut down (reapFrozen): it never goes away on
    // its own (one stayed 20 hours), and its D-Bus name kept taking files double-clicked later.
    property var stalledPlayers: []   // their dbusNames
    property var pastEnd: ({})        // past the end at the last check
    Timer {
        running: Mpris.players.values.some(p => p.isPlaying)
        interval: 5000
        repeat: true
        onRunningChanged: if (!running && root.stalledPlayers.length > 0) root.stalledPlayers = []
        onTriggered: {
            const seen = {}, out = [];
            for (const p of Mpris.players.values) {
                // position is Quickshell's own estimate, which keeps counting while "Playing"
                if (!p.isPlaying || !p.lengthSupported || !(p.length > 0) || !(p.position > p.length + 3))
                    continue;
                const n = String(p.dbusName || "");
                seen[n] = true;
                if (root.pastEnd[n])
                    out.push(n);
            }
            root.pastEnd = seen;
            if (out.join("\n") !== root.stalledPlayers.join("\n")) {
                for (const n of out)
                    if (root.stalledPlayers.indexOf(n) < 0)
                        root.reapFrozen(n);
                root.stalledPlayers = out;
            }
        }
    }
    // Only VLC, and only with no Hyprland window: a VLC still showing a window is left alone.
    // TERM first; a VLC frozen while quitting can freeze again on it, so KILL 3 s later.
    function reapFrozen(name) {
        if (!/(^|\.)vlc(\.|$)/i.test(String(name).replace(/^org\.mpris\.MediaPlayer2\./, "")))
            return;
        Quickshell.execDetached(["sh", "-c",
            'pid=$(busctl --user status "$1" 2>/dev/null | sed -n "s/^PID=//p"); [ -n "$pid" ] || exit 0; '
            + 'hyprctl clients 2>/dev/null | grep -qx "[[:space:]]*pid: $pid" && exit 0; '
            + 'kill "$pid" 2>/dev/null; sleep 3; kill -0 "$pid" 2>/dev/null && kill -9 "$pid"; exit 0',
            "sh", String(name)]);
    }
    function playerKey(p) {
        return String(p.identity || p.desktopEntry || p.dbusName || "").toLowerCase().replace(/[^a-z0-9]/g, "");
    }
    property string chosenPlayer: ""   // its dbusName
    readonly property MprisPlayer player: players.find(p => p.dbusName === chosenPlayer)
        ?? players.find(p => p.isPlaying)
        ?? musicPlayer

    function choosePlayer(p) {
        chosenPlayer = p ? p.dbusName : "";
    }

    // the default music app's player, when it is running ("tidal-hifi" is "Tidal Hi-Fi" on the
    // bus, "spotify" Spotify)
    readonly property string musicKey: String(Prefs.dmusic || "tidal-hifi").toLowerCase().replace(/[^a-z0-9]/g, "")
    readonly property MprisPlayer musicPlayer: players.find(p => isMusic(p)) ?? null
    function isMusic(p) {
        return musicKey !== "" && (playerKey(p).indexOf(musicKey) >= 0
            || String(p.dbusName || "").toLowerCase().replace(/[^a-z0-9.]/g, "").split(".").pop().indexOf(musicKey) >= 0);
    }

    // ---- what the bar and the pop-ups show: the player's, else the music app's last track
    // idle: no player, or the music app is still starting up to resume (its player may show up
    // before it has the track loaded): the last track, and "Starting TIDAL…" under it
    readonly property bool idle: player === null || starting
    readonly property string shownTitle: idle ? lastTitle : heldTitle
    readonly property string shownArtist: starting ? "Starting " + musicName + "…"
        : player ? (heldTitle ? heldArtist || player.identity || "" : (player.identity || "player") + " is open")
        : lastTitle ? [lastArtist, lastPlayerName].filter(s => s).join("  ·  ") : ""
    readonly property string shownArt: idle ? lastArt : heldArt

    // ---- the track on show. Everything about a song changes in one moment, in the bar and every
    // pop-up, and that moment is when the song is heard:
    //   together  title, artist, cover, the seek bars' length and position (and the music
    //             notification, Notifs.showMedia) are held while a new song gathers and set in one
    //             go (commitTrack). tidal-hifi sends a song's fields in updates up to a second
    //             apart, often the artist first ("old title - new artist" in the bar, then a
    //             second change), and its cover (a 1280px JPEG over https) takes 0.1-0.5 s more.
    //   the title leads  a change that leaves the title as it is waits for the title (fieldWait:
    //             after it, a correction, shown as it is); a title blanked between songs is not
    //             shown (blankWait).
    //   heard     a player names its next song before or after it is heard (tidal-hifi, measured:
    //             on a skip the old song plays on for a second, the new one is named, and heard
    //             0.3-1.4 s later; at the end of a song it is named 0.5 s after it began). So the
    //             player's sound is listened to, at its own stream and where it leaves the PC
    //             (scripts/rice-heard, a program of its own that runs while music plays), and a
    //             named song waits for it (heard()).
    // Covers are loaded here first, at coverSize, as the pop-ups load theirs (CoverImage): the
    // one loaded here is the one they show, from the cache, in the frame the title changes.
    //   the cover  the player's URL for it (heldArtKey) is fetched with curl into a file, and
    //             that file is what is loaded (heldArt): 0.2 s, where the Image's own download
    //             took 0.5 s (coverFetch). Not the file tidal-hifi keeps of it
    //             (custom:localAlbumArt): it can name a song while that file still holds the
    //             last song's cover.
    readonly property size coverSize: Qt.size(512, 512)
    property string heldTitle: ""
    property string heldArtist: ""
    property string heldArt: ""      // what the pop-ups load: the fetched file, or the URL itself
    property string heldArtKey: ""   // the song's cover as the player names it (its URL)
    readonly property string liveArtist: player ? player.trackArtist || "" : ""
    readonly property string liveArt: player ? player.trackArtUrl || "" : ""
    readonly property string liveKey: [title, liveArtist, liveArt].join("\n")
    onLiveKeyChanged: {
        wantCover();   // its cover at once: the fetch is what a new song waits for longest
        trackSettle.restart();
    }
    // another player (or the first one): its track at once, no old track under its name
    onPlayerChanged: commitTrack()
    Component.onCompleted: {
        commitTrack();
        shownLength = liveLength;
    }

    // a new song being gathered: when its title came (0: none) and when its first sign did (often
    // its artist, a second before), to judge its sound against
    property real pendingSince: 0
    property string pendingTitle: ""
    property real changeSince: 0
    // holding the old track on show (its seek bars too)
    readonly property bool holding: pendingSince > 0 || trackSettle.running || fieldWait.running || blankWait.running

    // The one moment the shown track changes (cover first, so whatever reads the title finds the
    // new cover set).
    function commitTrack() {
        trackSettle.stop();
        fieldWait.stop();
        blankWait.stop();
        showBy.stop();
        heardPoll.stop();
        pendingSince = 0;
        pendingTitle = "";
        changeSince = 0;
        // the cover gathered for this song (its fetched file, or its URL), else its URL
        const src = coverLoader.want === liveArt && String(coverLoader.source) !== "" ? String(coverLoader.source) : liveArt;
        heldArt = src;
        heldArtKey = liveArt;
        heldArtist = liveArtist;
        if (liveLength > 0)
            shownLength = liveLength;
        shownPosition = player ? player.position : 0;
        heldTitle = title;
        coverLoader.want = liveArt;
        coverLoader.source = src;   // keeps the shown cover loaded (in the cache)
    }

    Timer {
        id: trackSettle
        interval: 25   // gathers the fields one update brings
        onTriggered: {
            if (root.title === root.heldTitle && root.liveArtist === root.heldArtist && root.liveArt === root.heldArtKey) {
                root.commitTrack();   // back to what is on show: nothing is pending any more
                return;
            }
            if (root.changeSince === 0)
                root.changeSince = Date.now() - interval;
            if (root.title === "" && root.heldTitle !== "") {
                if (!blankWait.running)
                    blankWait.restart();
            } else if (root.title === root.heldTitle && root.title !== "") {
                if (!fieldWait.running)
                    fieldWait.restart();
            } else {
                root.gatherTrack();
            }
        }
    }
    Timer {
        id: fieldWait   // the artist or the cover changed alone: its title follows within a second or so
        interval: 3000
        onTriggered: root.gatherTrack()
    }
    Timer {
        id: blankWait   // no title: between two songs, or (after this) really none
        interval: 1500
        onTriggered: root.commitTrack()
    }
    // A new title (or a change that outlasted its wait): load its cover, then show it when heard.
    function gatherTrack() {
        fieldWait.stop();
        blankWait.stop();
        if (pendingSince === 0 || pendingTitle !== title) {
            pendingSince = Date.now();
            pendingTitle = title;
            showBy.restart();
        }
        wantCover();
        showIfDue();
    }
    // Load the cover the player names now, if it is not the one on show or on its way.
    function wantCover() {
        if (liveArt === heldArtKey || coverLoader.want === liveArt)
            return;
        coverLoader.want = liveArt;
        if (liveArt.startsWith("http")) {
            coverLoader.source = "";   // fetched first (coverFetch), the URL itself if that fails
            if (!coverFetch.running)
                startFetch();
        } else {
            coverLoader.source = liveArt;
        }
    }
    function coverIn() {
        return liveArt === heldArtKey || liveArt === ""
            || (coverLoader.want === liveArt && String(coverLoader.source) !== "" && coverLoader.status !== Image.Loading);
    }
    // A cover on the web is fetched into a file first (curl: 0.2 s; the Image's own download of
    // the same URL: 0.5 s), into one of six files written over in turn. Failing that, the URL
    // is loaded as it is.
    property int coverSlot: 0
    function startFetch() {
        coverSlot = (coverSlot + 1) % 6;
        coverFetch.art = liveArt;
        const dest = home + "/.cache/rice/covers/slot" + coverSlot;
        // a slot's file is written over in turn: the "?..." makes each song's a picture of its own
        coverFetch.shown = "file://" + dest + "?" + Qt.md5(liveArt);
        coverFetch.command = ["sh", "-c", 'mkdir -p "${2%/*}" && curl -sfL --proto "=http,https" --max-time 4 '
            + '--max-filesize 20000000 -o "$2.part" -- "$1" && mv -f "$2.part" "$2"', "sh", liveArt, dest];
        coverFetch.running = true;
    }
    Process {
        id: coverFetch
        property string art: ""    // the cover (URL) being fetched
        property string shown: ""  // what is loaded once it is in
        onExited: code => {
            if (art !== root.liveArt) {   // a newer song came meanwhile: its cover now
                if (coverLoader.want === root.liveArt && String(coverLoader.source) === "" && root.liveArt.startsWith("http"))
                    root.startFetch();
                return;
            }
            if (coverLoader.want === art && String(coverLoader.source) === "")
                coverLoader.source = code === 0 ? shown : art;
            root.showIfDue();
        }
    }
    function showIfDue() {
        if (pendingSince === 0 || !coverIn())
            return;   // the cover's arrival comes back here
        if (heard())
            commitTrack();
        else
            heardPoll.start();
    }
    Timer {
        id: heardPoll   // while a named song with its cover in waits to be heard
        interval: 10
        repeat: true
        onTriggered: root.showIfDue()
    }
    Timer {
        id: showBy   // a cover that never loads, a song that opens in silence: shown anyway
        interval: 5000
        onTriggered: root.commitTrack()
    }
    Image {
        id: coverLoader
        property string want: ""
        visible: false
        asynchronous: true
        fillMode: Image.PreserveAspectCrop   // part of the cache key, as sourceSize: as CoverImage's
        sourceSize: root.coverSize
        onStatusChanged: root.showIfDue()
    }

    // ---- heard: the player's sound, from scripts/rice-heard: "on" / "off" as it starts and stops
    // at the output device (so what stands between is counted: openTHX holds a sound 0.1-0.2 s),
    // "delay N" for what the device itself adds (Bluetooth: about 200 ms), "none" with no stream
    // of the player's. Run only while the player plays (and 10 s on, so a pause between songs
    // does not stop it); not running, or nothing found to listen to, a song is shown when its
    // cover is in. A program of its own on
    // purpose, not Quickshell's PwNodePeakMonitor: turned on and off around a song change that
    // crashed the whole shell (a segfault in pw_stream_queue_buffer, three starts in a row), and
    // it reads no peaks at all from a stream that openTHX has upmixed to 8 channels.
    property bool soundKnown: false
    property bool soundOn: false
    property real soundOnAt: 0     // Date.now() of the last "on" / "off"
    property real soundOffAt: 0
    property int soundDelay: 0     // ms the output adds before the sound is heard
    // Is the pending song (named at pendingSince) being heard?
    function heard() {
        if (!soundKnown || !player)
            return true;
        const now = Date.now(), t = pendingSince;
        if (soundOn) {
            // The sound came (back) on after the first sign of the song: this is it. A skip:
            // the old song plays on for up to a second, then silence while the new one loads,
            // then this; the title comes anywhere from before that silence to 0.5 s into the song.
            if (soundOnAt >= changeSince)
                return now - soundOnAt >= soundDelay;
            // ...or after a silence that ended just before the first sign: the last song ended
            // by itself, and this one was named into it (0.2-0.65 s, measured).
            if (soundOffAt > 0 && soundOnAt > soundOffAt && changeSince - soundOnAt <= 1000)
                return now - soundOnAt >= soundDelay;
            // Still on from before, and no silence in the 0.3 s since it was named: none is
            // coming, one song ran into the next.
            return now - t >= 300;
        }
        // Silent: it has not started. Paused all along: skipped while paused, nothing to wait for.
        return !playingNow && now - t >= 2500;
    }
    readonly property bool playingNow: player !== null && player.isPlaying
    onPlayingNowChanged: if (!playingNow) listenOn.restart()
    readonly property bool listening: player !== null && (playingNow || listenOn.running)
    Timer {
        id: listenOn
        interval: 10000
    }
    // which app to listen to, and on which output: a change starts the listener afresh
    readonly property string heardKey: !player ? "" : [player.identity, player.desktopEntry, String(player.dbusName || "").split(".").slice(3).join(".").replace(/\.instance\d+$/, ""), btName].join("\n")
    onHeardKeyChanged: {
        heardStarts = 0;
        heardRestart.restart();
    }
    Timer {
        id: heardRestart   // stopped for this long, so the old one is gone before the new one starts
        interval: 300
    }
    property int heardStarts: 0   // it ended by itself this often: after 5 it is left (until the player changes)
    Process {
        id: heardProc
        command: [root.home + "/.local/bin/rice-heard"].concat(root.heardKey.split("\n").slice(0, 3).filter(h => h.length >= 3))
        running: root.listening && root.heardStarts < 5 && !heardRestart.running
        stdout: SplitParser {
            onRead: line => {
                const now = Date.now();
                noneWait.stop();
                if (line === "on") {
                    root.soundKnown = true;
                    root.soundOn = true;
                    root.soundOnAt = now;
                } else if (line === "off") {
                    root.soundKnown = true;
                    root.soundOn = false;
                    root.soundOffAt = now;
                } else if (line === "none") {
                    root.soundOn = false;   // between two streams, or (after noneWait) nothing to listen to
                    noneWait.restart();
                } else if (line.startsWith("delay ")) {
                    root.soundDelay = Math.max(0, Math.min(600, parseInt(line.slice(6)) || 0));
                }
                root.showIfDue();
            }
        }
        onRunningChanged: {
            if (running)
                return;
            root.soundKnown = false;
            root.soundOn = false;
            if (root.listening && !heardRestart.running)
                root.heardStarts++;   // it ended by itself (not stopped here): started again, a few times
            root.showIfDue();
        }
    }
    Timer {
        id: noneWait
        interval: 1500
        onTriggered: {
            root.soundKnown = false;
            root.showIfDue();
        }
    }

    // The track's length for the seek bars, which show only with one: tidal-hifi reports 0 for a
    // moment around a new track (and now and then mid-song), and the seek bar went and came back,
    // the mini player shrinking and growing with it. A drop to 0 is believed after 2 s. A new
    // track's length shows with its title (commitTrack); looked at once the update that brought
    // it is all in, so a length that came before the title in it is held too.
    readonly property real liveLength: player && player.lengthSupported ? player.length : 0
    property real shownLength: 0
    onLiveLengthChanged: Qt.callLater(applyLength)
    function applyLength() {
        if (holding)
            return;
        if (liveLength > 0) {
            lengthDrop.stop();
            shownLength = liveLength;
        } else {
            lengthDrop.restart();
        }
    }
    Timer {
        id: lengthDrop
        interval: 2000
        onTriggered: root.shownLength = root.liveLength
    }
    // the seek bars' position: read once a second while a pop-up shows it, held while a new
    // track gathers, and the new track's from the moment its title shows (commitTrack)
    property real shownPosition: 0
    function seek(v) {
        if (player) {
            player.position = v;
            shownPosition = v;
        }
    }
    readonly property bool canPlay: player ? player.canTogglePlaying : lastTitle !== "" || musicApp !== ""
    // the app's name as Settings > Default apps writes it
    readonly property string musicName: ({ "tidal-hifi": "TIDAL", "spotify": "Spotify" })[musicApp] || lastPlayerName || "music app"
    readonly property string musicApp: String(Prefs.dmusic || "")

    // play / pause: the player's; with none, resume the music app: play it if it is open, else
    // start it (hidden, on its special workspace, as at login) and play once it is up and holds
    // the track it was on. Up to 60 s for a cold start on the hard drive.
    function playPause() {
        if (player) {
            player.togglePlaying();
            return;
        }
        if (starting)   // already on its way: a second press does nothing
            return;
        starting = true;
        startDeadline.restart();
        if (!musicPlayer)
            Quickshell.execDetached([home + "/.local/bin/rice-special", "--preload", "music"]);
    }
    property bool starting: false
    Timer {
        id: startDeadline
        interval: 60000
        onTriggered: root.starting = false
    }
    // once the app's player is up: play when it can (it may still be loading the track)
    Timer {
        running: root.starting
        interval: 300
        repeat: true
        onTriggered: {
            const p = root.musicPlayer;
            if (!p)
                return;
            if (p.isPlaying) {
                root.starting = false;
            } else if (p.canPlay && (p.trackTitle || ++tries > 20)) {
                p.play();
            }
        }
        property int tries: 0
        onRunningChanged: tries = 0
    }

    IpcHandler {
        target: "music"
        // the bar's play: the current player, else start the music app and resume it
        function playPause(): void {
            root.playPause();
        }
    }

    // What is on: the track's title; a file played without one (VLC on a video with no title
    // tag) by its file name, tidied: "Show (2005) - S02E20 - Name (1080p BluRay x265 RCVR).mkv"
    // reads "Show (2005) - S02E20 - Name". Everything that prints the title uses this.
    readonly property string title: titleOf(player)
    function titleOf(p) {
        if (!p)
            return "";
        if (p.trackTitle)
            return p.trackTitle;
        const url = String((p.metadata && p.metadata["xesam:url"]) || "");
        if (!url)
            return "";
        let name = url.split("?")[0].split("/").pop();
        try {
            name = decodeURIComponent(name);
        } catch (e) {}
        name = name.replace(/\.[A-Za-z0-9]{2,4}$/, "");
        if (name.indexOf(" ") < 0)   // The.Show.S01E02.1080p.WEB-DL.x264 -> The Show S01E02
            name = name.replace(/[._]+/g, " ").replace(/\s(\d{3,4}p|4k|uhd|bluray|web-?dl|webrip|hdtv|x26[45]|hevc|remux)\b.*$/i, "");
        // release tags at the end: (1080p BluRay x265 RCVR), [WEB-DL], ...
        const tag = /^\s*[([][^()[\]]*(\d{3,4}p|4k|uhd|bluray|blu-ray|web|hdtv|x26[45]|h\.?26[45]|hevc|av1|dvd|remux)[^()[\]]*[)\]]\s*$/i;
        for (let m; (m = name.match(/\s*[([][^()[\]]*[)\]]\s*$/)) && tag.test(m[0]);)
            name = name.slice(0, m.index);
        return name.trim();
    }


    // MPRIS position does not update by itself; nudge it once a second while a pop-up shows it.
    Timer {
        running: root.player !== null && root.player.isPlaying && Popup.mode !== ""
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.player.positionChanged();
            if (!root.holding)
                root.shownPosition = root.player.position;
        }
    }

    function fmtTime(s) {
        s = Math.max(0, Math.floor(s));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }

    // ---- last played: the default music app's last track (other apps' are not kept), which the
    // bar, the pop-ups and the lock screen show when nothing plays. scripts/rice-lockinfo remember
    // writes it, with the cover; saved once a track has played 3 s, so skipping through tracks
    // doesn't save each one. Read back from the file, so a fresh shell has it too.
    property string lastTitle: ""
    property string lastArtist: ""
    property string lastPlayerName: ""
    property string lastArt: ""
    readonly property var playingTrack: musicPlayer && musicPlayer.isPlaying && musicPlayer.trackTitle
        ? [musicPlayer.trackTitle, musicPlayer.trackArtist || "", musicPlayer.trackArtUrl || "", musicPlayer.identity || ""] : null
    readonly property string playingKey: playingTrack ? playingTrack.join("\n") : ""
    onPlayingKeyChanged: if (playingKey) rememberTimer.restart()
    Timer {
        id: rememberTimer
        interval: 3000
        onTriggered: {
            if (root.playingTrack)
                Quickshell.execDetached([root.home + "/.local/bin/rice-lockinfo", "remember"].concat(root.playingTrack));
        }
    }
    // title, artist, player, when, and "art" when the cover was kept (~/.cache/rice/lock/last-art;
    // the "?when" makes a new cover load instead of the cached old one)
    FileView {
        path: root.home + "/.cache/rice/lock/last.txt"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const l = text().split("\n");
            root.lastTitle = l[0] || "";
            root.lastArtist = l[1] || "";
            root.lastPlayerName = l[2] || "";
            root.lastArt = l[0] && l[4] !== "none" ? "file://" + root.home + "/.cache/rice/lock/last-art?" + (l[3] || "") : "";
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
