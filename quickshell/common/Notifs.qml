pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// The rice's notification daemon (replaces mako). Every notification stays in the history
// for the centre (clock click) until dismissed there or closed by its app; the newest show
// as toasts (osd/Toasts.qml). Focus mode (dnd) sends them straight to the centre; critical
// ones still pop up. The clock shows how many of those in the centre came in since it was
// last opened.
Singleton {
    id: root

    // history, newest first
    readonly property var list: server.trackedNotifications.values.slice().sort((a, b) => root.timeOf(b) - root.timeOf(a))
    property var toasts: []          // notifications showing as toasts, newest first
    // unread: the ones in the centre that came in since it was last opened. Kept as the
    // notifications themselves, not a running count: one replaced (a music app's next track),
    // closed by its app or expired drops out, so the clock never shows more than the centre has.
    property var unreadList: []
    readonly property int unread: unreadList.length
    property bool dnd: false
    property var times: ({})         // notification id -> arrival time (ms)

    function timeOf(n) {
        return times[n.id] || 0;
    }

    function isCritical(n) {
        return n.urgency === NotificationUrgency.Critical;
    }

    // The name a notification shows as its sender: the app's own name, except helpers whose
    // name means nothing to most people (blueman is the Bluetooth tray app and pairing agent).
    function appLabel(n) {
        const a = n.appName || "";
        return /^blueman/i.test(a) ? "Bluetooth" : a || "notification";
    }

    // A path, URL or icon-theme name for the notification's picture; "" when it has none.
    function iconOf(n) {
        // Bluetooth (blueman): the device's own kind (speaker, headphones, headset, mouse...)
        // rather than the icon sent, which is BlueZ's "audio-card" for a speaker (a PC sound card
        // in icon themes) or a battery for "Connected 38%". Checked first: blueman sends its icon
        // as the notification's image, not only as the app icon.
        if (/blueman|bluetooth/i.test(n.appName || "")) {
            const d = Sys.btDeviceNamed(n.summary);
            if (d)
                return Quickshell.iconPath(Sys.btIcon(d), true);
        }
        if (n.image)
            return n.image;
        const ic = n.appIcon || "";
        if (ic === "")
            return "";
        if (ic.startsWith("/"))
            return "file://" + ic;
        if (ic.includes("://"))
            return ic;
        return Quickshell.iconPath(ic === "audio-card" ? "audio-speakers" : ic, true);
    }

    // ---- music: a media player's "now playing" notification (TIDAL, Spotify... one per track).
    // Skipping through tracks sent one each: a stack of toasts and a centre full of them. Now
    // each waits until the tracks settle (no new one for 0.6 s) and only the last shows: it
    // takes the place of that app's previous track notification, in the toasts and in the centre
    // (the older ones are dismissed), and counts once. Other notifications are untouched.
    function key(s) {
        return String(s || "").toLowerCase().replace(/[^a-z0-9]/g, "");
    }
    // The default music app's notifications (by name, or naming its current track), and another
    // player's only when it names the track that player is on (a browser also sends mail and
    // chat ones: those are left alone).
    function isMedia(n) {
        const app = key(n.appName);
        if (app === "")
            return false;
        const same = k => k !== "" && (k === app || k.indexOf(app) >= 0 || app.indexOf(k) >= 0);
        if (same(Sys.musicKey))
            return true;
        const text = String(n.summary || "") + "\n" + String(n.body || "");
        // sent under another name (an Electron app as "Electron"): it names the music app's track
        const mp = Sys.musicPlayer;
        if (mp && mp.trackTitle && text.indexOf(mp.trackTitle) >= 0)
            return true;
        return Sys.players.some(p => (same(key(p.identity)) || same(key(p.desktopEntry)))
            && p.trackTitle && text.indexOf(p.trackTitle) >= 0);
    }
    property var pendingMedia: null
    Timer {
        id: mediaSettle
        interval: 600
        onTriggered: {
            const n = root.pendingMedia;
            root.pendingMedia = null;
            if (!n || !n.tracked)
                return;
            const old = server.trackedNotifications.values.filter(o => o !== n && root.isMedia(o) && root.key(o.appName) === root.key(n.appName));
            if (Popup.side !== "nc")
                root.addUnread(n);
            if (!root.dnd || root.isCritical(n))
                root.toasts = [n].concat(root.toasts.filter(x => x !== n && old.indexOf(x) < 0));
            for (const o of old)
                o.dismiss();
        }
    }

    function hideToast(n) {
        toasts = toasts.filter(t => t !== n);
        // transient ones (volume changes and the like) are not kept in the history
        if (n.transient && list.includes(n))
            n.expire();
    }

    function dismiss(n) {
        hideToast(n);
        n.dismiss();
    }

    function clearAll() {
        toasts = [];
        for (const n of server.trackedNotifications.values.slice())
            n.dismiss();
    }

    function invoke(n, action) {
        hideToast(n);
        action.invoke();
    }

    function setDnd(on) {
        dnd = on;
        dndFile.setText(on ? "1\n" : "0\n");
    }

    function toggleDnd() {
        setDnd(!dnd);
    }

    function addUnread(n) {
        if (unreadList.indexOf(n) < 0)
            unreadList = unreadList.concat([n]);
    }

    // Opening the centre counts everything as read.
    function markRead() {
        unreadList = [];
    }

    Connections {
        target: Popup
        function onSideChanged() {
            if (Popup.side === "nc")
                root.markRead();
        }
    }

    // focus mode survives a shell restart
    FileView {
        id: dndFile
        path: Theme.cacheDir + "/dnd"
        printErrors: false
        onLoaded: root.dnd = text().trim() === "1"
    }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        imageSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        bodyHyperlinksSupported: false
        persistenceSupported: true

        onNotification: n => {
            n.tracked = true;
            const t = Object.assign({}, root.times);
            t[n.id] = Date.now();
            root.times = t;
            const id = n.id;
            n.closed.connect(() => {
                root.toasts = root.toasts.filter(x => x !== n);
                root.unreadList = root.unreadList.filter(x => x !== n);
                if (root.pendingMedia === n)
                    root.pendingMedia = null;
                const left = Object.assign({}, root.times);
                delete left[id];
                root.times = left;
            });
            if (root.isMedia(n) && !root.isCritical(n)) {
                // a track skipped past before it settled never shows: gone from the centre too
                const skipped = root.pendingMedia;
                root.pendingMedia = n;
                mediaSettle.restart();
                if (skipped && skipped !== n)
                    skipped.dismiss();
                return;
            }
            if (Popup.side !== "nc")
                root.addUnread(n);
            if (!root.dnd || root.isCritical(n))
                root.toasts = [n].concat(root.toasts.filter(x => x !== n));
        }
    }

    IpcHandler {
        target: "notifs"
        function toggleDnd(): void {
            root.toggleDnd();
        }
        function clear(): void {
            root.clearAll();
        }
    }
}
