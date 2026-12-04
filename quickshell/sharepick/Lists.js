.pragma library
// Reads what xdg-desktop-portal-hyprland (1.5.0) says can be shared, from the environment it starts
// the picker with (src/shared/ScreencopyShared.cpp), and writes the answer it expects back.

// Name lengths in the lists are UTF-8 bytes: the index in `s` after `bytes` bytes from `i`.
function skipBytes(s, i, bytes) {
    while (bytes > 0 && i < s.length) {
        const c = s.codePointAt(i)
        bytes -= c < 0x80 ? 1 : c < 0x800 ? 2 : c < 0x10000 ? 3 : 4
        i += c >= 0x10000 ? 2 : 1
    }
    return i
}

// XDPH_OUTPUT_SHARING_LIST: "<name length>:<name>:<x>:<y>:<w>:<h>;" per monitor, logical pixels
function outputs(s) {
    const r = []
    let i = 0
    while (i < s.length) {
        const c = s.indexOf(":", i)
        if (c < 0) break
        const n = parseInt(s.slice(i, c), 10)
        if (isNaN(n)) break
        const e = skipBytes(s, c + 1, n)
        const name = s.slice(c + 1, e)
        const end = s.indexOf(";", e)
        if (s[e] !== ":" || end < 0) break
        const g = s.slice(e + 1, end).split(":").map(v => parseInt(v, 10))
        i = end + 1
        if (g.length === 4 && g.every(v => !isNaN(v)) && g[2] > 0 && g[3] > 0)
            r.push({ name: name, x: g[0], y: g[1], w: g[2], h: g[3] })
    }
    return r
}

// XDPH_WINDOW_SHARING_LIST: "<id>[HC>]<class>[HT>]<title>[HE>]<Hyprland address, decimal>[HA>]"
// per window. id is what the answer names; the address finds the window in Hyprland.
function windows(s) {
    const r = []
    for (const e of s.split("[HA>]")) {
        const a = e.indexOf("[HC>]"), b = e.indexOf("[HT>]"), c = e.indexOf("[HE>]")
        if (a < 0 || b < a || c < b) continue
        const addr = Number(e.slice(c + 5))
        r.push({
            id: e.slice(0, a),
            cls: e.slice(a + 5, b),
            title: e.slice(b + 5, c),
            // as Hyprland writes it (hex), to compare with HyprlandToplevel.address
            addr: addr > 0 ? addr.toString(16) : ""
        })
    }
    return r
}

// XDPH_WORKSPACE_SHARING_LIST_V3:
// "<id>[HN>]<name length>:<name>[HM>]<count>:<length>:<monitor>...[HE>]" per workspace
function workspaces(s) {
    const r = []
    let i = 0
    while (i < s.length) {
        const hn = s.indexOf("[HN>]", i)
        if (hn < 0) break
        const id = s.slice(i, hn)
        const c = s.indexOf(":", hn + 5)
        if (c < 0) break
        const e = skipBytes(s, c + 1, parseInt(s.slice(hn + 5, c), 10) || 0)
        const ws = { id: id, name: s.slice(c + 1, e), outputs: [] }
        if (s.slice(e, e + 5) !== "[HM>]") break
        let j = e + 5
        const cc = s.indexOf(":", j)
        if (cc < 0) break
        let count = parseInt(s.slice(j, cc), 10) || 0
        j = cc + 1
        while (count-- > 0) {
            const lc = s.indexOf(":", j)
            if (lc < 0) break
            const oe = skipBytes(s, lc + 1, parseInt(s.slice(j, lc), 10) || 0)
            ws.outputs.push(s.slice(lc + 1, oe))
            j = oe
        }
        if (s.slice(j, j + 5) !== "[HE>]") break
        i = j + 5
        if (id !== "" && id !== "0") r.push(ws)
    }
    return r
}

// The line xdph reads from stdout: "[SELECTION]<flags>/<choice>"; flag r allows a restore token.
// choice is { kind: "screen", name } | { kind: "window", id } | { kind: "workspace", id }
//          | { kind: "region", name, x, y, w, h } (x, y in the monitor, logical pixels)
function answer(choice, remember) {
    const head = "[SELECTION]" + (remember ? "r" : "") + "/"
    switch (choice.kind) {
    case "screen": return head + "screen:" + choice.name
    case "window": return head + "window:" + choice.id
    case "workspace": return head + "workspace-id:" + choice.id
    case "region": return head + "region:" + choice.name + "@" + [choice.x, choice.y, choice.w, choice.h].join(",")
    }
    return ""
}
