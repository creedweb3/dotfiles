import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../common"
import "Ui.js" as Ui
import "LaunchRows.js" as LR

// The launcher's clipboard (;): text on the left, images on the right (stacked in the side look).
// Each side has its pins on top, in a band that holds 4 text rows / 1 row of images and scrolls on
// its own past that, then the history (cliphist), which scrolls under it. Thin scrollbars show
// only where a list overflows; the side in use has them in the accent.
//   ⏎ paste into the window that had focus   ⇧⏎ copy only   ctrl+p pin / unpin
//   ctrl+arrows on a pin: move it one place among its side's pins (the order is kept; the
//   pinned band says so while a pin is picked)
//   del delete (a pin: unpin and drop it from history)   ⇧del twice: clear history, pins stay
// Pins are kept apart from cliphist (~/.local/state/quickshell/.../clip-pins/), so neither
// clearing nor cliphist dropping old entries loses them. Unpinning keeps the entry: it is back
// in the history, stored in cliphist again (on top) when cliphist no longer has it.
ColumnLayout {
    id: view

    property string q: ""            // the search, lower case
    property bool stacked: false     // side look: text above images
    signal done()                    // close the launcher

    property var clips: []           // cliphist lines: "<id>\t<preview>"
    property var seen: ({})          // cliphist id -> when the launcher first saw it (ms), for "2 min"
    property var pins: []            // {id, kind: "text" | "image", ext, preview, at}, newest first
    property int side: 0             // 0 text, 1 images
    property int textSel: 0
    property int imgSel: 0
    property bool armed: false       // ⇧del pressed once: the next one clears
    property string note: ""         // what the last action did, shown for a moment
    property var decoded: ({})       // "<id>.<ext>" -> true for history images decoded into thumbDir
    property var seekAfter: null     // {img, text}: the history entry to pick once cliphist is read again

    readonly property string pinDir: Quickshell.statePath("clip-pins")
    readonly property string thumbDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/rice-clip"
    readonly property var textItems: entries(false)
    readonly property var imgItems: entries(true)
    readonly property int textPinN: pinCount(textItems)
    readonly property int imgPinN: pinCount(imgItems)
    readonly property var current: side ? imgItems[imgSel] : textItems[textSel]

    spacing: 0

    // "[[ binary data 12 KiB png 1920x1080 ]]" -> size, type, dimensions
    readonly property var imgRe: /binary data ([\d.]+ \w+) (\w+) (\d+x\d+)/

    function refresh() {
        armed = false
        note = ""
        textSel = 0
        imgSel = 0
        clipProc.running = true
    }
    // a new search starts at the top; a side the search emptied hands over to the other
    onQChanged: {
        textSel = 0
        imgSel = 0
        if (side === 0 && !textItems.length && imgItems.length) side = 1
        else if (side === 1 && !imgItems.length && textItems.length) side = 0
    }

    // Firefox puts a copied link or image's page on the clipboard as text/x-moz-url: the link and
    // the page title in UTF-16, a zero byte after every letter, which cliphist keeps as it came.
    // Shown without the zero bytes; pasted and pinned as the link alone, in UTF-8.
    function wide(raw) {
        return raw.indexOf("\u0000") >= 0
    }
    function clean(raw) {
        return wide(raw) ? raw.replace(/\u0000/g, "") : raw
    }
    // the shell step that turns a cliphist line ($1) into what goes on the clipboard
    function decodeSh(w) {
        return w ? "printf '%s' \"$1\" | cliphist decode | iconv -f UTF-16LE -t UTF-8 | sed -n 1p | tr -d '\\r\\n'"
            : "printf '%s' \"$1\" | cliphist decode"
    }

    function pinCount(list) {
        const i = list.findIndex(e => !e.pin)
        return i < 0 ? list.length : i
    }
    function match(t) {
        return !q || String(t).toLowerCase().indexOf(q) >= 0
    }
    function age(when) {
        return when ? LR.ago(Date.now() - when).replace(" ago", "") : ""
    }
    // one side's entries: its pins, then the history (entries already pinned left out)
    function entries(img) {
        const out = [], pinned = {}
        for (const p of pins) {
            pinned[p.preview] = true
            if ((p.kind === "image") !== img || !match(p.preview))
                continue
            const m = img ? imgRe.exec(p.preview) : null
            out.push({pin: true, p: p, text: p.preview, kind: img ? "image" : LR.clipKind(p.preview),
                thumb: img ? "file://" + pinDir + "/" + p.id + "." + p.ext : "", dims: m ? m[3] : "", when: p.at})
        }
        for (const c of clips) {
            const tab = c.indexOf("\t"), id = c.slice(0, tab), raw = c.slice(tab + 1), text = clean(raw), kind = LR.clipKind(text)
            if ((kind === "image") !== img || pinned[text] || !match(text))
                continue
            const m = img ? imgRe.exec(text) : null
            out.push({pin: false, line: c, id: id, text: text, kind: kind, wide: wide(raw),
                thumb: m && decoded[id + "." + m[2]] ? "file://" + thumbDir + "/" + id + "." + m[2] : "", dims: m ? m[3] : "", when: seen[id] || 0})
        }
        return out
    }

    function say(t) {
        note = t
        noteTimer.restart()
    }
    function pick(s, i) {
        side = s
        if (s) imgSel = i
        else textSel = i
    }
    // pick a history entry by what it says (an entry just unpinned), if it is there
    function seek(img, text) {
        const i = (img ? imgItems : textItems).findIndex(x => !x.pin && x.text === text)
        if (i >= 0) pick(img ? 1 : 0, i)
    }

    // ---- keys (the launcher hands them over in this mode); true when used
    function key(e) {
        const shift = e.modifiers & Qt.ShiftModifier, ctrl = e.modifiers & Qt.ControlModifier
        if (e.key !== Qt.Key_Delete || !shift)
            armed = false
        const list = side ? imgItems : textItems, n = list.length, np = side ? imgPinN : textPinN
        let s = Math.min(side ? imgSel : textSel, Math.max(0, n - 1))
        const k = e.key
        const arrow = k === Qt.Key_Down || k === Qt.Key_Up || k === Qt.Key_Left || k === Qt.Key_Right
        if (ctrl && arrow && current && current.pin) {
            movePin(s, k === Qt.Key_Down || k === Qt.Key_Right ? 1 : -1)
            return true
        }
        if (k === Qt.Key_Down || k === Qt.Key_Up) {
            const dir = k === Qt.Key_Down ? 1 : -1
            if (n) s = side ? gridMove(s, np, n, dir) : Math.max(0, Math.min(n - 1, s + dir))
        } else if (k === Qt.Key_Right || k === Qt.Key_Left) {
            const start = s < np ? 0 : np, end = s < np ? np : n, col = (s - start) % 2
            if (side && k === Qt.Key_Right && col === 0 && s + 1 < end) s++
            else if (side && k === Qt.Key_Left && col === 1) s--
            else if (side && k === Qt.Key_Left && textItems.length) { side = 0; return true }
            else if (!side && k === Qt.Key_Right && imgItems.length) { side = 1; return true }
        } else if (k === Qt.Key_PageDown) s = Math.min(Math.max(0, n - 1), np)
        else if (k === Qt.Key_PageUp) s = 0
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) { if (current) paste(current, shift); return true }
        else if (ctrl && k === Qt.Key_P) { if (current) togglePin(current); return true }
        else if (k === Qt.Key_Delete && shift) { clearAll(); return true }
        else if (k === Qt.Key_Delete) { if (current) remove(current); return true }
        else return false
        if (side) imgSel = s
        else textSel = s
        return true
    }
    // images, two to a row: up / down one row, from the pins into the history and back
    function gridMove(s, np, n, dir) {
        const inPins = s < np, start = inPins ? 0 : np, end = inPins ? np : n
        const off = s - start, col = off % 2, row = Math.floor(off / 2), last = Math.floor((end - start - 1) / 2)
        if (dir > 0) {
            if (row < last) return Math.min(end - 1, s + 2)
            if (inPins && n > np) return Math.min(n - 1, np + col)
            return s
        }
        if (row > 0) return s - 2
        if (!inPins && np > 0) return Math.min(np - 1, Math.floor((np - 1) / 2) * 2 + col)
        return s
    }

    // ---- actions
    function mimeOf(p) {
        return p.kind === "image" ? "image/" + (p.ext === "jpg" ? "jpeg" : p.ext) : "text/plain;charset=utf-8"
    }
    // argv that puts the entry on the clipboard
    function copyArgv(e) {
        // a text pin whose file is gone (the old unpin deleted it but kept the pin) has its text
        if (e.pin)
            return ["sh", "-c", "if [ -s \"$1\" ] || [ \"$3\" = image ]; then wl-copy -t \"$2\" < \"$1\"; else printf '%s' \"$4\" | wl-copy; fi",
                "sh", pinDir + "/" + e.p.id + "." + e.p.ext, mimeOf(e.p), e.p.kind, e.p.preview]
        return ["sh", "-c", decodeSh(e.wide) + " | wl-copy", "sh", e.line]
    }
    // ⏎: copy, close, then press paste in the window that had focus (the launcher is a layer, so
    // Hyprland's active window is still that one). Terminals paste with ctrl+shift+v.
    function paste(e, copyOnly) {
        const argv = copyArgv(e)
        view.done()
        if (copyOnly) {
            Quickshell.execDetached(argv)
            return
        }
        const app = String((ToplevelManager.activeToplevel && ToplevelManager.activeToplevel.appId) || "")
        const mods = /kitty|foot|alacritty|wezterm|ghostty|konsole|terminal|xterm|tilix/i.test(app) ? "CTRL SHIFT" : "CTRL"
        Quickshell.execDetached(["sh", "-c", argv[2] + "\nsleep 0.15; hyprctl dispatch \"hl.dsp.send_shortcut({ mods = '$0', key = 'V' })\" >/dev/null",
            mods].concat(argv.slice(4)))
    }

    function savePins() {
        pinFile.setText(JSON.stringify(pins))
    }
    // Drop a pin from the store. By id: the entry a row hands over is a copy (a JS object passed
    // through a view's model is copied), so it is never the very object in pins.
    function dropPin(e) {
        pins = pins.filter(p => p.id !== e.p.id)
        savePins()
    }
    // swap the pin at s (in the side's entries) with the pin next to it, and keep it picked
    function movePin(s, dir) {
        const list = side ? imgItems : textItems, t = s + dir
        if (t < 0 || !list[t] || !list[t].pin || !list[s] || !list[s].pin)
            return
        const a = pins.findIndex(p => p.id === list[s].p.id), b = pins.findIndex(p => p.id === list[t].p.id)
        if (a < 0 || b < 0)
            return
        const next = pins.slice()
        next[a] = pins[b]
        next[b] = pins[a]
        pins = next
        savePins()
        pick(side, t)
    }
    function inHistory(text) {
        return clips.some(c => clean(c.slice(c.indexOf("\t") + 1)) === text)
    }
    function togglePin(e) {
        if (e.pin) {
            const file = pinDir + "/" + e.p.id + "." + e.p.ext, img = e.p.kind === "image"
            dropPin(e)
            if (inHistory(e.p.preview)) {
                // still in cliphist: it shows in the history again by itself
                Quickshell.execDetached(["rm", "-f", "--", file])
                seek(img, e.p.preview)
            } else {
                // gone from cliphist (cleared, or dropped as old): put it back, then read the list again
                seekAfter = {img: img, text: e.p.preview}
                // (a text pin without its file goes back as the text it keeps)
                unpinProc.command = ["sh", "-c", "if [ -s \"$1\" ]; then cliphist store < \"$1\"; elif [ \"$2\" = text ]; then printf '%s' \"$3\" | cliphist store; fi; rm -f -- \"$1\"",
                    "sh", file, e.p.kind, e.p.preview]
                unpinProc.running = true
            }
            say("unpinned")
            return
        }
        if (pinProc.running)
            return
        const m = imgRe.exec(e.text)
        const p = {id: String(Date.now()), kind: e.kind === "image" ? "image" : "text", ext: m ? m[2] : "txt", preview: e.text, at: e.when || Date.now()}
        pinProc.pending = p
        // decodeSh reads the line as $1: here the folder and file name follow it
        pinProc.command = ["sh", "-c", "mkdir -p \"$2\" && " + decodeSh(e.wide) + " > \"$2/$3\" && [ -s \"$2/$3\" ]",
            "sh", e.line, pinDir, p.id + "." + p.ext]
        pinProc.running = true
    }
    function remove(e) {
        // a pin: unpinned, and its copies in the history go too
        const lines = e.pin ? clips.filter(c => clean(c.slice(c.indexOf("\t") + 1)) === e.p.preview) : [e.line]
        if (e.pin) {
            dropPin(e)
            Quickshell.execDetached(["rm", "-f", "--", pinDir + "/" + e.p.id + "." + e.p.ext])
        }
        clips = clips.filter(c => lines.indexOf(c) < 0)
        if (lines.length)
            Quickshell.execDetached(["sh", "-c", "for l; do printf '%s\\n' \"$l\" | cliphist delete; done", "sh"].concat(lines))
        say("deleted")
    }
    function clearAll() {
        const n = clips.length
        if (!n) {
            say("empty")
            return
        }
        if (!armed) {
            armed = true
            armTimer.restart()
            return
        }
        armed = false
        clips = []
        decoded = {}
        Quickshell.execDetached(["sh", "-c", "cliphist wipe; rm -rf -- \"$1\"", "sh", thumbDir])
        say("done")
    }

    Timer { id: armTimer; interval: 3000; onTriggered: view.armed = false }
    Timer { id: noteTimer; interval: 1000; onTriggered: view.note = "" }

    Process {
        id: pinProc
        property var pending: null
        onExited: code => {
            const p = pending
            pending = null
            if (code !== 0 || !p) {
                view.say("can't pin")
                return
            }
            view.pins = [p].concat(view.pins)
            view.savePins()
            view.pick(p.kind === "image" ? 1 : 0, 0)
            view.say("pinned")
        }
    }
    Process {
        id: unpinProc
        onExited: clipProc.running = true
    }
    FileView {
        id: pinFile
        path: Quickshell.statePath("clip-pins.json")
        printErrors: false   // missing until the first pin
        onLoaded: { try { view.pins = JSON.parse(text()) || [] } catch (e) { view.pins = [] } }
    }
    FileView {   // when each entry was first seen (cliphist keeps no times)
        id: seenFile
        path: Quickshell.statePath("clip-seen.json")
        printErrors: false
        onLoaded: { try { view.seen = JSON.parse(text()) || {} } catch (e) { view.seen = {} } }
    }
    function noteSeen(lines) {
        const now = Date.now(), s = {}
        lines.forEach(c => { const id = c.slice(0, c.indexOf("\t")); s[id] = seen[id] || now })
        seen = s
        seenFile.setText(JSON.stringify(s))
    }
    // history images, decoded once each into $XDG_RUNTIME_DIR/rice-clip/<id>.<ext> for the
    // thumbnails (gone at logout): the newest 120, only those not decoded yet
    function decodeThumbs(lines) {
        const args = []
        for (const l of lines) {
            const tab = l.indexOf("\t"), m = imgRe.exec(l.slice(tab + 1))
            if (m && /^\d+$/.test(l.slice(0, tab)) && /^\w+$/.test(m[2])) args.push(l.slice(0, tab) + "." + m[2])
            if (args.length >= 120) break
        }
        if (!args.length) return
        // prints the ones it has, so a tile only asks for a picture that is there
        thumbProc.command = ["sh", "-c", "d=\"$1\"; shift; mkdir -p \"$d\"; for f; do [ -s \"$d/$f\" ] || printf '%s\\t\\n' \"${f%.*}\" | cliphist decode > \"$d/$f\"; [ -s \"$d/$f\" ] && echo \"$f\"; done", "sh", thumbDir].concat(args)
        thumbProc.running = true
    }
    Process {
        id: thumbProc
        stdout: StdioCollector {
            onStreamFinished: {
                const have = {}
                this.text.split("\n").filter(x => x).forEach(f => have[f] = true)
                view.decoded = have
            }
        }
    }
    Process {
        id: clipProc
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.split("\n").filter(x => x)
                view.noteSeen(lines)
                view.clips = lines
                view.decodeThumbs(lines)
                if (view.seekAfter) {
                    view.seek(view.seekAfter.img, view.seekAfter.text)
                    view.seekAfter = null
                }
            }
        }
    }

    // ---- layout
    // The text side gets a fixed share (115 of 215) and the images the rest. Left to the layout,
    // the share followed what each side showed (its counts, the pinned band), so the columns
    // moved whenever an entry was pinned or copied, and the pin buttons moved with them.
    GridLayout {
        id: grid
        Layout.fillWidth: true
        Layout.fillHeight: true
        columns: view.stacked ? 1 : 3
        rowSpacing: 0
        columnSpacing: 0
        // The divider is one screen pixel, on a whole screen pixel: the grid itself may start between
        // two (at 125% the card's 2 px inset is 2.5), so the split is snapped where it lands on screen.
        readonly property real line: Theme.snap(1)
        property real ox: 0
        property real oy: 0
        function resnap() {
            const p = grid.mapToItem(null, 0, 0)
            ox = p.x
            oy = p.y
        }
        onWidthChanged: Qt.callLater(resnap)
        onHeightChanged: Qt.callLater(resnap)
        onVisibleChanged: Qt.callLater(resnap)
        Component.onCompleted: Qt.callLater(resnap)
        readonly property real textW: Theme.snap(ox + (width - line) * 115 / 215) - ox
        readonly property real textH: Theme.snap(oy + (height - line) * 115 / 215) - oy

        Pane {
            title: "TEXT"
            img: false
            items: view.textItems
            pinN: view.textPinN
            sel: view.textSel
            act: view.side === 0
            owner: view
            Layout.fillWidth: view.stacked
            Layout.fillHeight: !view.stacked
            Layout.minimumWidth: view.stacked ? 0 : grid.textW
            Layout.maximumWidth: view.stacked ? Number.POSITIVE_INFINITY : grid.textW
            Layout.preferredWidth: view.stacked ? 0 : grid.textW
            Layout.minimumHeight: view.stacked ? grid.textH : 0
            Layout.maximumHeight: view.stacked ? grid.textH : Number.POSITIVE_INFINITY
            Layout.preferredHeight: view.stacked ? grid.textH : 0
        }
        Rectangle {
            Layout.fillWidth: view.stacked
            Layout.fillHeight: !view.stacked
            Layout.preferredWidth: grid.line
            Layout.preferredHeight: grid.line
            color: Theme.muted
        }
        Pane {
            title: "IMAGES"
            img: true
            items: view.imgItems
            pinN: view.imgPinN
            sel: view.imgSel
            act: view.side === 1
            owner: view
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.minimumHeight: 0
            Layout.preferredWidth: 0
            Layout.preferredHeight: 0
        }
    }
    // one side: title and counts, the pinned band, the history
    component Pane: ColumnLayout {
        id: pane
        property string title
        property bool img
        property var items: []
        property int pinN: 0
        property int sel: 0
        property bool act
        property var owner
        readonly property int histN: items.length - pinN
        readonly property real rowH: img ? 72 : 28
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 10
            Layout.bottomMargin: 4
            Text {
                text: pane.title
                font { family: Theme.fontFamily; pixelSize: 10; letterSpacing: 3 }
                color: pane.act ? Theme.fg : Theme.dim
            }
            Item { Layout.fillWidth: true }
            Text {
                text: (pane.pinN ? pane.pinN + " pinned · " : "") + pane.histN
                font { family: Theme.fontFamily; pixelSize: 10 }
                color: Theme.dim
            }
        }
        // the pinned band, and the "history" label under it, only once something is pinned
        RowLayout {
            visible: pane.pinN > 0
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            Layout.bottomMargin: 3
            spacing: 5
            Icon { path: Icons.pinned; filled: true; size: 11; stroke: 1.6; color: Theme.dim }
            Text {
                text: "pinned"
                font { family: Theme.fontFamily; pixelSize: 10 }
                color: Theme.dim
            }
            Item { Layout.fillWidth: true }
            Text {   // with a pin picked here: how to move it
                visible: pane.act && pane.sel < pane.pinN && pane.pinN > 1
                textFormat: Text.StyledText
                text: "<font color=\"" + Theme.fg + "\">ctrl " + (pane.img ? "←→" : "↑↓") + "</font> move"
                font { family: Theme.fontFamily; pixelSize: 10 }
                color: Theme.dim
            }
            Text {
                readonly property int fit: pane.img ? 2 : 4
                visible: pane.pinN > fit
                text: (pane.pinN - fit) + " more"
                font { family: Theme.fontFamily; pixelSize: 10 }
                color: Theme.dim
            }
        }
        Cells {
            visible: pane.pinN > 0
            Layout.fillWidth: true
            Layout.preferredHeight: pane.img ? pane.rowH : Math.min(pane.pinN, 4) * pane.rowH
            img: pane.img
            model: pane.items.slice(0, pane.pinN)
            base: 0
            sel: pane.sel
            act: pane.act
            owner: pane.owner
        }
        Rectangle { visible: pane.pinN > 0; Layout.fillWidth: true; Layout.topMargin: 4; Layout.preferredHeight: 1; color: Theme.line }
        Text {
            visible: pane.pinN > 0
            Layout.leftMargin: 10
            Layout.topMargin: 6
            Layout.bottomMargin: 3
            text: "history"
            font { family: Theme.fontFamily; pixelSize: 10 }
            color: Theme.dim
        }
        Cells {
            Layout.fillWidth: true
            Layout.fillHeight: true
            img: pane.img
            model: pane.items.slice(pane.pinN)
            base: pane.pinN
            sel: pane.sel
            act: pane.act
            owner: pane.owner
            Text {
                visible: pane.histN === 0
                x: 10; y: 4
                text: pane.owner.q ? "no match" : pane.img ? "no images copied" : "nothing copied yet"
                font { family: Theme.fontFamily; pixelSize: 11 }
                color: Theme.dim
            }
        }
    }

    // a scrolling list (text, one per row) or grid (images, two per row), with its own thin
    // scrollbar; base is where it starts in the side's entries
    component Cells: Item {
        id: cells
        property bool img
        property var model: []
        property int base: 0
        property int sel: 0
        property bool act
        property var owner
        readonly property int local: sel - base
        clip: true
        // Every tile edge on a whole screen pixel: at 125% a 3 px margin is 3.75 screen pixels and
        // a 1 px border between two pixels is dropped (some tiles lost their bottom line). Sizes
        // are snapped, and the grid is nudged so it starts on a screen pixel itself.
        readonly property real s: Theme.uiScale
        readonly property real gap: Theme.snap(cells.img ? 3 : 1)
        property real dx: 0
        property real dy: 0
        function resnap() {
            const p = cells.mapToItem(null, 0, 0)
            dx = Math.round(p.x * s) / s - p.x
            dy = Math.round(p.y * s) / s - p.y
        }
        onXChanged: Qt.callLater(resnap)
        onYChanged: Qt.callLater(resnap)
        onVisibleChanged: Qt.callLater(resnap)
        Component.onCompleted: Qt.callLater(resnap)
        onLocalChanged: follow()
        onActChanged: follow()
        function follow() {
            if (act && local >= 0 && local < g.count)
                g.positionViewAtIndex(local, GridView.Contain)
        }

        GridView {
            id: g
            anchors { fill: parent; leftMargin: (cells.img ? 8 : 4) + cells.dx; rightMargin: 8 - cells.dx; topMargin: cells.dy }
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: Math.floor((cells.img ? width / 2 : width) * cells.s) / cells.s
            cellHeight: Theme.snap(cells.img ? 72 : 28)
            // the wheel stops anywhere: settle on a whole row (the last one may sit on the end
            // instead), on a whole screen pixel
            onMovementEnded: {
                const row = Math.round((contentY - originY) / cellHeight) * cellHeight + originY
                const end = originY + Math.max(0, contentHeight - height)
                contentY = Math.round(Math.min(row, end) * cells.s) / cells.s
            }
            model: cells.model
            snapMode: GridView.SnapToRow
            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                readonly property var e: modelData
                readonly property bool on: cells.act && cells.base + index === cells.sel
                // the pin button: always on a pin (a solid pin), and on other entries a hint (an
                // outline) under the mouse and on the picked one
                readonly property bool hot: cellArea.containsMouse || pinArea.containsMouse || on
                readonly property bool showPin: e.pin || hot
                width: g.cellWidth
                height: g.cellHeight

                Rectangle {
                    anchors { fill: parent; margins: cells.gap }
                    color: cell.on ? Ui.alpha(Theme.accent, 0.12) : cells.img ? Ui.alpha(Theme.fg, 0.03) : "transparent"
                    border { width: 1; color: cell.on ? Theme.accent : cells.img ? Theme.line : "transparent" }
                    clip: true

                    // an image: the picture, its size and age in the corner
                    Image {
                        id: pic
                        visible: cells.img
                        anchors { fill: parent; margins: 3 }
                        source: cells.img ? cell.e.thumb : ""
                        fillMode: Image.PreserveAspectFit
                        sourceSize { width: 320; height: 220 }
                        asynchronous: true
                        cache: false
                        smooth: true
                    }
                    Text {   // not decoded (yet): what it is
                        visible: cells.img && pic.status !== Image.Ready
                        anchors.centerIn: parent
                        text: "image"
                        font { family: Theme.fontFamily; pixelSize: 10 }
                        color: Theme.dim
                    }
                    Rectangle {
                        visible: cells.img && cap.text !== ""
                        anchors { left: parent.left; bottom: parent.bottom; margins: 3 }
                        width: cap.implicitWidth + 8
                        height: cap.implicitHeight + 2
                        color: Ui.alpha(Theme.bg, 0.75)
                        Text {
                            id: cap
                            anchors.centerIn: parent
                            text: [cell.e.dims, cell.e.pin ? "" : cells.owner.age(cell.e.when)].filter(s => s).join(" · ")
                            font { family: Theme.fontFamily; pixelSize: 10 }
                            color: Theme.fg
                        }
                    }

                    // text: what kind, one line of it, its age
                    RowLayout {
                        visible: !cells.img
                        anchors { fill: parent; leftMargin: 8; rightMargin: cell.showPin ? 30 : 8 }
                        spacing: 8
                        Rectangle {
                            visible: cell.e.kind === "swatch"
                            Layout.preferredWidth: 11
                            Layout.preferredHeight: 11
                            color: cell.e.kind === "swatch" ? cell.e.text : "transparent"
                        }
                        Icon {
                            visible: cell.e.kind !== "swatch"
                            size: 13
                            stroke: 2
                            path: cell.e.kind === "link" ? Icons.link : cell.e.kind === "command" ? Icons.term : Icons.text
                            color: cell.on ? Theme.accent : Theme.dim
                        }
                        Text {
                            Layout.fillWidth: true
                            text: cells.img ? "" : cell.e.text
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            font { family: Theme.fontFamily; pixelSize: 12 }
                            color: cell.on ? Theme.fg : Ui.alpha(Theme.fg, 0.8)
                        }
                        Text {
                            visible: !cell.e.pin && !cell.showPin
                            text: cells.owner.age(cell.e.when)
                            font { family: Theme.fontFamily; pixelSize: 10 }
                            color: Theme.dim
                        }
                    }
                }
                MouseArea {
                    id: cellArea
                    anchors.fill: parent
                    hoverEnabled: true
                    // only a real mouse move picks: entries sliding under a resting pointer while the
                    // list scrolls would otherwise pick themselves
                    onPositionChanged: cells.owner.pick(cells.img ? 1 : 0, cells.base + cell.index)
                    onClicked: {
                        cells.owner.pick(cells.img ? 1 : 0, cells.base + cell.index)
                        cells.owner.paste(cell.e, false)
                    }
                }
                // pin / unpin by mouse (ctrl+p by keyboard): right end of a text row, top right
                // corner of an image. Pinned: a solid pin, in the accent while hot. Not pinned: an
                // outline, dim, the accent under the mouse.
                Rectangle {
                    visible: cell.showPin
                    anchors { right: parent.right; rightMargin: cells.img ? 7 : 5 }
                    anchors.top: cells.img ? parent.top : undefined
                    anchors.topMargin: 7
                    anchors.verticalCenter: cells.img ? undefined : parent.verticalCenter
                    width: 22
                    height: 20
                    color: pinArea.containsMouse ? Ui.alpha(Theme.accent, 0.18) : cells.img ? Ui.alpha(Theme.bg, 0.75) : "transparent"
                    border { width: pinArea.containsMouse ? 1 : 0; color: Theme.accent }
                    Icon {
                        anchors.centerIn: parent
                        path: cell.e.pin ? Icons.pinned : Icons.pin
                        filled: cell.e.pin
                        size: 13
                        stroke: cell.e.pin ? 1.6 : 2
                        color: pinArea.containsMouse || (cell.e.pin && cell.hot) ? Theme.accent
                            : cell.e.pin ? Theme.fg : Theme.dim
                    }
                    MouseArea {
                        id: pinArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            cells.owner.pick(cells.img ? 1 : 0, cells.base + cell.index)
                            cells.owner.togglePin(cell.e)
                        }
                    }
                }
            }
        }

        // the scrollbar: a 2 px track down the right edge, only when the list overflows; drag it
        Rectangle {
            id: track
            visible: g.contentHeight > g.height + 1
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom; rightMargin: 2; topMargin: 2; bottomMargin: 2 }
            width: 2
            color: Ui.alpha(Theme.fg, 0.08)
            Rectangle {
                width: 2
                height: Math.max(14, g.visibleArea.heightRatio * track.height)
                y: Math.max(0, Math.min(track.height - height, g.visibleArea.yPosition * track.height))
                color: cells.act || drag.pressed ? Theme.accent : Theme.dim
            }
            MouseArea {
                id: drag
                anchors { fill: parent; leftMargin: -6; rightMargin: -2 }
                function scrollTo(y) {
                    const max = g.contentHeight - g.height
                    g.contentY = g.originY + Math.max(0, Math.min(max, y / track.height * g.contentHeight - g.height / 2))
                }
                onPressed: m => scrollTo(m.y)
                onPositionChanged: m => { if (pressed) scrollTo(m.y) }
            }
        }
    }
}
