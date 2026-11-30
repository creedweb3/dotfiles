.pragma library
// The shortcuts the sheet (SUPER+/) and the settings window show. Keep in step with hypr/hyprland.lua.
// Each row: [action, keys, run, id]. run is what Enter does from the sheet:
//   {d: "..."}   a Hyprland dispatcher, Lua form (hl.dsp...; Hyprland 0.55+)
//   {c: [...]}   a command (argv, no shell)
//   {ipc: "x"}   toggle another rice overlay (qs -c rice ipc call x toggle)
//   null         nothing to run (the shortcut needs a held key or the mouse)
// id names the bind in hyprland.lua (K("id", ...)); rows with an id can be changed in Settings > Shortcuts,
// which writes ~/.config/hypr/rice-keys.lua. Rows without one use several keys, the mouse or a media key.
var groups = [
    ["apps", [
        ["app launcher", "SUPER+SUPER_L", {ipc: "launcher"}, "launcher"],
        ["terminal", "SUPER+T", {c: ["kitty"]}, "terminal"],
        ["files", "SUPER+E", {c: ["kitty", "-e", "yazi"]}, "files"],
        ["browser", "SUPER+B", {c: ["brave"]}, "browser"],
        ["settings", "SUPER+S", {ipc: "settings"}, "settings"]]],
    ["windows", [
        ["close window", "SUPER+Q", {d: "hl.dsp.window.close()"}, "close"],
        ["fullscreen", "SUPER+F", {d: 'hl.dsp.window.fullscreen({ action = "toggle" })'}, "fullscreen"],
        ["float", "SUPER+ALT+Space", {d: 'hl.dsp.window.float({ action = "toggle" })'}, "float"],
        ["move focus", "SUPER+arrows", null],
        ["resize", "SUPER+right drag", null],
        ["switch window", "ALT+Tab", {d: "hl.dsp.window.cycle_next()"}],
        ["width", "SUPER+-", null],
        ["height", "SUPER+SHIFT+-", null],
        ["maximize", "SUPER+ALT+F", {d: 'hl.dsp.window.fullscreen({ mode = "maximized" })'}, "maximize"],
        ["pin", "SUPER+P", {d: "hl.dsp.window.pin()"}, "pin"],
        ["centre window", "CTRL+SUPER+\\", {d: "hl.dsp.window.center()"}, "center"],
        ["pip", "SUPER+ALT+\\", null, "pip"]]],
    ["workspaces", [
        ["go to workspace", "SUPER+1..9, 0", {d: "hl.dsp.focus({ workspace = 1 })"}],
        ["move to", "SUPER+ALT+1..9", {d: "hl.dsp.window.move({ workspace = 1 })"}],
        ["send to", "SUPER+SHIFT+1..9", null],
        ["step ws", "CTRL+SUPER+arrows", {d: 'hl.dsp.focus({ workspace = "+1" })'}],
        ["scroll ws", "SUPER+scroll", {d: 'hl.dsp.focus({ workspace = "e+1" })'}],
        ["music", "SUPER+M", {c: ["sh", "-c", "exec \"$HOME/.local/bin/rice-special\" music"]}, "music"],
        ["chat", "SUPER+C", {c: ["sh", "-c", "exec \"$HOME/.local/bin/rice-special\" chat"]}, "chat"],
        ["web", "SUPER+SHIFT+B", {c: ["sh", "-c", "exec \"$HOME/.local/bin/rice-special\" browser"]}, "browserspecial"],
        ["system monitor", "SUPER+Escape", {c: ["sh", "-c", "exec \"$HOME/.local/bin/rice-special\" sysmon"]}, "sysmon"]]],
    ["media", [
        ["play key", "XF86AudioPlay", {c: ["playerctl", "play-pause"]}],
        ["volume", "XF86AudioRaiseVolume", {c: ["wpctl", "set-volume", "-l", "1", "@DEFAULT_AUDIO_SINK@", "5%+"]}],
        ["mute", "XF86AudioMute", {c: ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]}],
        ["mic mute", "SUPER+U", {c: ["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]}, "micmute"],
        ["play", "CTRL+SUPER+Space", {c: ["playerctl", "play-pause"]}, "playpause"],
        ["next track", "CTRL+SUPER+=", {c: ["playerctl", "next"]}, "next"],
        ["previous track", "CTRL+SUPER+-", {c: ["playerctl", "previous"]}, "prev"],
        ["audio", "CTRL+ALT+V", {c: ["pavucontrol"]}, "audio"]]],
    ["system", [
        ["quick panel", "SUPER+X", {ipc: "panel"}, "panel"],
        ["wallpaper", "SUPER+W", {ipc: "wallpaper"}, "wallpaper"],
        ["lock", "SUPER+L", {c: ["sh", "-c", "exec \"$HOME/.local/bin/rice-lock\""]}, "lock"],
        ["shortcuts sheet", "SUPER+/", null, "sheet"],
        ["power", "CTRL+ALT+Delete", {c: ["qs", "-c", "rice", "ipc", "call", "launcher", "open", "power"]}, "session"],
        ["clear", "CTRL+ALT+C", {c: ["qs", "-c", "rice", "ipc", "call", "notifs", "clear"]}, "clearnotifs"],
        ["sleep", "SUPER+SHIFT+L", {c: ["systemctl", "suspend"]}, "sleep"],
        ["restart", "CTRL+SUPER+ALT+R", {c: ["sh", "-c", "exec \"$HOME/.local/bin/rice-shell\" --restart"]}, "shellrestart"],
        ["reload", "CTRL+SUPER+SHIFT+R", {c: ["hyprctl", "reload"]}, "hyprreload"],
        ["save setup", "CTRL+SUPER+S", {c: ["sh", "-c", "exec \"$HOME/.local/bin/rice-snapshot\""]}, "snapshot"]]],
    ["tools", [
        ["shot area", "SUPER+SHIFT+S", {c: ["sh", "-c", "grim -g \"$(slurp)\" - | wl-copy"]}, "screenshot"],
        ["colour picker", "SUPER+SHIFT+C", {c: ["hyprpicker", "-a"]}, "picker"],
        ["clipboard", "SUPER+V", {c: ["qs", "-c", "rice", "ipc", "call", "launcher", "open", "clip"]}, "clipboard"],
        ["emoji", "SUPER+.", {c: ["qs", "-c", "rice", "ipc", "call", "launcher", "open", "emoji"]}, "emoji"],
        ["shot screen", "Print", null, "screenfull"],
        ["record", "CTRL+ALT+R", {c: ["sh", "-c", "exec \"$HOME/.local/bin/rice-record\""]}, "record"],
        ["rec area", "SUPER+SHIFT+ALT+R", {c: ["sh", "-c", "exec \"$HOME/.local/bin/rice-record\" region"]}, "recordregion"]]]]

var MEDIA = {XF86AudioPlay: ["play"], XF86AudioRaiseVolume: ["vol +", "vol −"], XF86AudioMute: ["mute"]}
var NAME = {Escape: "esc", Return: "⏎", Enter: "⏎", arrows: "← ↑ ↓ →", "1..9, 0": "1 – 0", "1..9": "1 – 9", Delete: "del", SUPER_L: "tap super", Print: "prt", SHIFT: "shift", CTRL: "ctrl", ALT: "alt"}
// short labels for the lit keys; anything else uses the first word of the action
var SHORT = {"app launcher": "run", settings: "setup", browser: "web", terminal: "term", "close window": "close", fullscreen: "full",
    "system monitor": "sysmon", "mic mute": "mic", "quick panel": "panel", "wallpaper": "wall",
    "shortcuts sheet": "help", "width": "size", "clipboard": "clip", "move focus": "focus"}

// The drawn keyboard: every row is 15 units. [label, width]; right-hand duplicates carry a trailing
// space so only the left ones light up.
var ROWS = [
    [["esc", 1], ["1", 1], ["2", 1], ["3", 1], ["4", 1], ["5", 1], ["6", 1], ["7", 1], ["8", 1], ["9", 1], ["0", 1], ["-", 1], ["=", 1], ["⌫", 2]],
    [["tab", 1.5], ["q", 1], ["w", 1], ["e", 1], ["r", 1], ["t", 1], ["y", 1], ["u", 1], ["i", 1], ["o", 1], ["p", 1], ["[", 1], ["]", 1], ["\\", 1.5]],
    [["caps", 1.8], ["a", 1], ["s", 1], ["d", 1], ["f", 1], ["g", 1], ["h", 1], ["j", 1], ["k", 1], ["l", 1], [";", 1], ["'", 1], ["⏎", 2.2]],
    [["shift", 2.3], ["z", 1], ["x", 1], ["c", 1], ["v", 1], ["b", 1], ["n", 1], ["m", 1], [",", 1], [".", 1], ["/", 1], ["shift ", 2.7]],
    [["ctrl", 1.5], ["super", 1.5], ["alt", 1.5], ["space", 6.1], ["alt ", 1.5], ["fn", 1.4], ["ctrl ", 1.5]]]

// "SUPER+SHIFT+S" -> {sup: true, k: ["shift", "s"]}
function parse(s) {
    if (MEDIA[s]) return {sup: false, k: MEDIA[s]}
    let p = s.split("+")
    const sup = p.indexOf("SUPER") >= 0
    p = p.filter(x => x !== "SUPER")
    return {sup: sup, k: p.map(x => NAME[x] || x.toLowerCase())}
}

function hit(q, a, b) { return !q || (a + " " + b).toLowerCase().indexOf(q) >= 0 }

function matches(q) {
    let out = []
    for (const g of groups) out = out.concat(g[1].filter(r => hit(q, r[0], r[1])))
    return out
}

function rowsOf(group, q) {
    const g = groups.find(x => x[0] === group)
    return g ? g[1].filter(r => hit(q, r[0], r[1])) : []
}

// Keys lit while super is held: super plus one key, no other modifier, matching the search.
// The picked row also lights its own keys (with shift).
function lit(q, pick) {
    const M = {}
    for (const g of groups) for (const r of g[1]) {
        const p = parse(r[1])
        if (!p.sup || p.k.length !== 1 || !hit(q, r[0], r[1])) continue
        const k = p.k[0], l = SHORT[r[0]] || r[0].split(" ")[0]
        if (k === "1 – 0") { for (let i = 1; i <= 9; i++) M["" + i] = "ws " + i; M["0"] = "ws 10" }
        else if (k === "← ↑ ↓ →") { for (const x of ["←", "↑", "↓", "→"]) M[x] = l }
        else if (k.length === 1 || k === "⏎" || k === "esc") M[k] = l
    }
    if (pick) for (const k of parse(pick[1]).k) {
        if (k === "shift") M.shift = ""
        else if ((k.length === 1 || k === "⏎" || k === "esc") && M[k] === undefined) M[k] = ""
    }
    return M
}

// Run a row's action. hyprland and quickshell are the Hyprland and Quickshell singletons.
function run(row, hyprland, quickshell) {
    const r = row && row[2]
    if (!r) return
    if (r.d) hyprland.dispatch(r.d)
    else if (r.c) quickshell.execDetached(r.c)
    else if (r.ipc) quickshell.execDetached(["qs", "-c", "rice", "ipc", "call", r.ipc, "toggle"])
}

// ---- Changing shortcuts (Settings > Shortcuts). The keys shown here are the display form, "SUPER+SHIFT+/";
// hyprland.lua and rice-keys.lua use the Hyprland form, "SUPER + SHIFT + slash".

// Default keys by id, taken before any change is applied.
var DEFAULTS = {}
for (const g of groups) for (const r of g[1]) if (r[3]) DEFAULTS[r[3]] = r[1]

// Binds in hyprland.lua the sheet does not list; a changed shortcut must not take them either.
var RESERVED = [["THX app picker", "SUPER+A"], ["toggle split", "SUPER+J"], ["exit Hyprland", "SUPER+SHIFT+E"],
    // the other half of rows that show one key for a pair (hyprland.lua binds both)
    ["switch window back", "SHIFT+ALT+Tab"], ["width", "SUPER+="], ["height", "SUPER+SHIFT+="],
    ["step ws", "CTRL+SUPER+Left"], ["step ws", "CTRL+SUPER+Right"],
    ["move window", "SUPER+SHIFT+Left"], ["move window", "SUPER+SHIFT+Right"], ["move window", "SUPER+SHIFT+Up"], ["move window", "SUPER+SHIFT+Down"]]

// One spelling per combo: modifiers in a fixed order, so "CTRL+SUPER+X" (as the list writes it) and
// "SUPER+CTRL+X" (as a recorded key comes in) count as the same shortcut.
var MOD_ORDER = ["SUPER", "CTRL", "ALT", "SHIFT"]
function norm(combo) {
    const p = combo.split("+"), key = p.pop()
    return MOD_ORDER.filter(m => p.indexOf(m) >= 0).concat([key]).join("+")
}

// Display key -> Hyprland key name (xkb keysym).
var SYM = {"/": "slash", ",": "comma", ".": "period", ";": "semicolon", "'": "apostrophe", "[": "bracketleft",
    "]": "bracketright", "-": "minus", "=": "equal", "`": "grave", "\\": "backslash", Space: "space"}
// With shift held Qt reports the shifted symbol; binds use the unshifted key (US layout).
var UNSHIFT = {"!": "1", "@": "2", "#": "3", "$": "4", "%": "5", "^": "6", "&": "7", "*": "8", "(": "9", ")": "0",
    "_": "-", "+": "=", "{": "[", "}": "]", "|": "\\", ":": ";", "\"": "'", "<": ",", ">": ".", "?": "/", "~": "`"}
// Qt key codes for the named keys a shortcut may use (values from Qt::Key).
var NAMED = {0x01000001: "Tab", 0x01000002: "Tab", 0x01000003: "BackSpace", 0x01000004: "Return", 0x01000005: "Return",
    0x01000006: "Insert", 0x01000007: "Delete", 0x01000009: "Print", 0x01000010: "Home", 0x01000011: "End",
    0x01000012: "Left", 0x01000013: "Up", 0x01000014: "Right", 0x01000015: "Down", 0x01000016: "Prior", 0x01000017: "Next"}
// Shift, Control, Meta, Alt, CapsLock, NumLock, Super_L, Super_R, Hyper_L, Hyper_R, AltGr: wait for the real key.
var MODKEYS = [0x01000020, 0x01000021, 0x01000022, 0x01000023, 0x01000024, 0x01000025, 0x01000053, 0x01000054,
    0x01000056, 0x01000057, 0x01001103]

function toHypr(combo) { return combo.split("+").map(k => SYM[k] || k).join(" + ") }
function fromHypr(s) {
    const back = {}
    for (const k in SYM) back[SYM[k]] = k
    return s.split("+").map(x => x.trim()).map(k => back[k] || k).join("+")
}

// A key press while recording -> {combo} | {err} | null (a modifier alone: keep waiting).
// No modifier held: SUPER is added, as in the demo.
function comboOf(key, modifiers) {
    if (MODKEYS.indexOf(key) >= 0) return null
    let k = NAMED[key]
    if (!k && key >= 0x01000030 && key <= 0x01000052) k = "F" + (key - 0x01000030 + 1)
    if (!k && key > 0x20 && key < 0x7f) {
        const c = String.fromCharCode(key)
        k = UNSHIFT[c] || c.toUpperCase()
    }
    if (!k && key === 0x20) k = "Space"
    if (!k) return {err: "that key can't be used for a shortcut"}
    const mods = []
    if (modifiers & 0x10000000) mods.push("SUPER")
    if (modifiers & 0x04000000) mods.push("CTRL")
    if (modifiers & 0x08000000) mods.push("ALT")
    if (modifiers & 0x02000000) mods.push("SHIFT")
    // SHIFT or ALT alone would take a key away from typing in every app
    const sup = mods.indexOf("SUPER") >= 0, ctl = mods.indexOf("CTRL") >= 0
    if (mods.length && !sup && !ctl) return {err: "hold SUPER or CTRL too, or that key stops typing"}
    return {combo: (mods.length ? mods : ["SUPER"]).concat([k]).join("+")}
}

// The action already on combo (other than row), or "". thx: openTHX is installed (SUPER+A is only
// bound then; without it the key is free to take).
function clash(row, combo, thx) {
    combo = norm(combo)
    for (const g of groups) for (const r of g[1]) if (r !== row && norm(r[1]) === combo) return r[0]
    for (const r of RESERVED) if (norm(r[1]) === combo && (thx || r[1] !== "SUPER+A")) return r[0]
    if (/^SUPER\+[0-9]$/.test(combo)) return "go to workspace"
    if (/^SUPER\+ALT\+[0-9]$/.test(combo)) return "move to"
    if (/^SUPER\+SHIFT\+[0-9]$/.test(combo)) return "send to"
    if (/^SUPER\+(Left|Right|Up|Down)$/.test(combo)) return "move focus"
    if (/^SUPER\+SHIFT\+(Left|Right|Up|Down)$/.test(combo)) return "move window"
    return ""
}

// rice-keys.lua text -> {id: "SUPER + K"}; unknown ids and odd values are dropped.
function readFile(text) {
    const out = {}, re = /\["(\w+)"\]\s*=\s*"([A-Za-z0-9_ +]+)"/g
    let m
    while ((m = re.exec(text || "")) !== null) if (DEFAULTS[m[1]] !== undefined) out[m[1]] = m[2]
    return out
}

// Put the changed keys into the rows (the sheet and the settings page read them from there).
function setOverrides(map) {
    for (const g of groups) for (const r of g[1]) if (r[3]) r[1] = map[r[3]] ? fromHypr(map[r[3]]) : DEFAULTS[r[3]]
}

// The changes as they stand, Hyprland form, only where they differ from the default.
function overrides() {
    const out = {}
    for (const g of groups) for (const r of g[1]) if (r[3] && r[1] !== DEFAULTS[r[3]]) out[r[3]] = toHypr(r[1])
    return out
}

function fileText(map) {
    let s = "-- Written by Settings > Shortcuts. Each line moves one shortcut away from its default;\n" +
        "-- delete a line (or the file) to put it back. hyprland.lua reads this on every reload.\nreturn {\n"
    for (const id in map) s += '    ["' + id + '"] = "' + map[id] + '",\n'
    return s + "}\n"
}
