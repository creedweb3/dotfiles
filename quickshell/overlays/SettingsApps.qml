import QtQuick
import Quickshell
import Quickshell.Io
import "../common"

// Two Settings pages, kept apart so the two kinds of choice are not confused:
//   Default apps (fileTypes: false)  the apps you use: browser and file manager (the system's choice,
//                                    xdg-settings / xdg-mime: links and folders open in them), and the
//                                    terminal, music and chat app the rice starts (Prefs: SUPER+T,
//                                    SUPER+M, the launcher's >music / >chat)
//   File types   (fileTypes: true)   which app opens each kind of file: images, videos, music files,
//                                    text (xdg-mime, every format of the kind the app can open)
// The choices are the installed apps that can open the kind (their desktop file lists its type); the
// browser and file manager also need their desktop category, so a terminal's "open folder here" or
// an app that only takes its own links is not offered as one.
Column {
    id: page
    property bool fileTypes: false
    spacing: Theme.cardGap   // global spacing (Theme)

    // [key, label, desktop category ("" for any), mime type the app must open and the current
    // choice is read from, extensions shown]. "browser" goes through xdg-settings; the rest through
    // rice-mime <key>.
    readonly property var appKinds: [
        ["browser", "browser", "WebBrowser", "x-scheme-handler/https", ""],
        ["files", "file manager", "FileManager", "inode/directory", ""]]
    readonly property var typeKinds: [
        ["images", "images", "", "image/png", ".jpg .png .webp .gif .heic .svg …"],
        ["video", "videos", "", "video/mp4", ".mp4 .mkv .webm .avi .mov …"],
        ["audio", "music files", "", "audio/mpeg", ".mp3 .flac .wav .ogg .m4a .opus …"],
        ["archives", "archives", "", "application/zip", ".zip .7z .rar .tar.gz .iso …"],
        ["editor", "text files", "", "text/plain", ".txt .json .yaml .md .log …"]]
    readonly property var kinds: fileTypes ? typeKinds : appKinds
    property var current: ({})   // key -> desktop file id ("firefox.desktop")
    property var openers: ({})   // key -> desktop file ids that list its type

    function desktopId(e) { return e.id.endsWith(".desktop") ? e.id : e.id + ".desktop" }
    function choices(kind) {
        const ids = openers[kind[0]] || []
        return DesktopEntries.applications.values
            .filter(e => ids.indexOf(desktopId(e)) >= 0 && (kind[2] === "" || e.categories.indexOf(kind[2]) >= 0))
            .map(e => [desktopId(e), e.name]).sort((a, b) => a[1].toLowerCase() < b[1].toLowerCase() ? -1 : 1)
    }
    function pick(kind, id) {
        const next = Object.assign({}, current)
        next[kind[0]] = id
        current = next
        // rice-mime sets every format of the kind the app opens (all its image or video types),
        // not only the one read back here, so no format stays on the old app.
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-mime", kind[0], id])
    }

    // Per kind, two lines: what opens it now (empty when unset), then the desktop files that list
    // its type (a file in ~/.local/share/applications hides the system one of the same name).
    Process {
        running: true
        command: ["sh", "-c", "dirs=\"${XDG_DATA_HOME:-$HOME/.local/share}/applications /usr/local/share/applications /usr/share/applications\"; "
            + "for m; do if [ \"$m\" = x-scheme-handler/https ]; then echo \"$(xdg-settings get default-web-browser)\"; "
            + "else echo \"$(xdg-mime query default \"$m\")\"; fi; "
            + "for d in $dirs; do grep -ls \"^MimeType=.*$m;\" \"$d\"/*.desktop 2>/dev/null; done | sed 's|.*/||' | awk '!s[$0]++' | tr '\\n' ' '; echo; done",
            "sh"].concat(page.kinds.map(k => k[3]))
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.split("\n"), now = {}, can = {}
                page.kinds.forEach((k, i) => {
                    now[k[0]] = (lines[2 * i] || "").trim()
                    can[k[0]] = (lines[2 * i + 1] || "").trim().split(/\s+/).filter(s => s)
                })
                page.openers = can
                page.current = now
            }
        }
    }

    SetCard {
        title: page.fileTypes ? "open with" : "apps"
        Repeater {
            model: page.kinds
            SetRow {
                id: row
                required property var modelData
                label: modelData[1]
                Column {
                    width: parent.width
                    spacing: 3
                    SetSeg {
                        visible: options.length > 0
                        width: parent.width
                        options: page.choices(row.modelData)
                        value: page.current[row.modelData[0]] || ""
                        onPicked: v => page.pick(row.modelData, v)
                    }
                    Text {
                        visible: page.choices(row.modelData).length === 0
                        text: "no app installed that opens these"
                        font { family: Theme.fontFamily; pixelSize: 11 }
                        color: Theme.dim
                    }
                    Text {
                        visible: text !== ""
                        text: row.modelData[4]
                        font { family: Theme.fontFamily; pixelSize: 11 }
                        color: Theme.dim
                    }
                }
            }
        }

        // terminal, music and chat: rice settings (Prefs), not xdg. SUPER+T starts the terminal
        // (hyprland.lua reads it, so it reloads); SUPER+M and the launcher's >music / >chat the others.
        Repeater {
            model: page.fileTypes ? [] : [["dterm", "terminal", [["kitty", "kitty"], ["foot", "foot"], ["alacritty", "Alacritty"]]],
                ["dmusic", "music", [["spotify", "Spotify"], ["tidal-hifi", "TIDAL"]]],
                ["dchat", "chat", [["vesktop", "Vesktop"], ["discord", "Discord"], ["telegram-desktop", "Telegram"]]]]
            SetRow {
                id: prow
                required property var modelData
                label: modelData[1]
                pref: modelData[0]
                SetSeg {
                    options: prow.modelData[2]
                    value: Prefs[prow.modelData[0]]
                    onPicked: v => Prefs.set(prow.modelData[0], v)
                }
            }
        }
        Text {
            width: parent.width
            wrapMode: Text.Wrap
            text: page.fileTypes
                ? "only installed apps that open each kind are listed; links and folders are under Default apps"
                : "links open in the browser and folders in the file manager; SUPER+T, SUPER+M, SUPER+C and the launcher's >music / >chat start the others. Which app opens each kind of file is under File types"
            font { family: Theme.fontFamily; pixelSize: 11 }
            color: Theme.dim
        }
    }
    // hyprland.lua reads dterm from prefs.json: reload once the file is written
    Timer { id: reloadTimer; interval: 400; onTriggered: Quickshell.execDetached(["hyprctl", "reload"]) }
    Connections {
        target: Prefs
        enabled: !page.fileTypes
        function onDtermChanged() { reloadTimer.restart() }
    }
}
