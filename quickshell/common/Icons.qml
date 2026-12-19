pragma Singleton
import QtQuick
import Quickshell

// Line icons on a 24 x 24 grid, the same paths the demo draws (Tabler-style strokes).
// Drawn by Icon.qml as one stroked path.
Singleton {
    // clipboard (launcher ;): what an entry is, and the pinned band
    readonly property string link: "M9 15l6-6M11 6l.5-.5a5 5 0 0 1 7 7l-.5.5M13 18l-.4.5a5 5 0 0 1-7.1 0a5 5 0 0 1 0-7l.5-.5"
    readonly property string term: "M5 7l5 5l-5 5M12 19h7"
    readonly property string text: "M4 6h16M4 12h10M4 18h14"
    readonly property string pin: "M15 4.5l-4 4l-4 1.5l-1.5 1.5l7 7l1.5-1.5l1.5-4l4-4M9 15l-4.5 4.5M14.5 4l5.5 5.5"
    // the same pin with its head closed, drawn filled for an entry that is pinned
    readonly property string pinned: "M15 4.5l-4 4l-4 1.5l-1.5 1.5l7 7l1.5-1.5l1.5-4l4-4zM9 15l-4.5 4.5M14.5 4l5.5 5.5"
    readonly property string vol0: "M4 9h4l5-4v14l-5-4H4z"
    readonly property string vol1: "M4 9h4l5-4v14l-5-4H4zM16 9a4 4 0 0 1 0 6"
    readonly property string vol: "M4 9h4l5-4v14l-5-4H4zM16 9a4 4 0 0 1 0 6M18.5 6.5a8 8 0 0 1 0 11"
    readonly property string volx: "M4 9h4l5-4v14l-5-4H4zM16 9l5 6M21 9l-5 6"
    readonly property string mic: "M9 3h6v11H9zM5 11a7 7 0 0 0 14 0M12 18v3"
    readonly property string micoff: "M9 3h6v11H9zM5 11a7 7 0 0 0 14 0M12 18v3M3 3l18 18"
    readonly property string sun: "M12 8a4 4 0 1 0 0 8a4 4 0 1 0 0-8zM12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"
    readonly property string moon: "M20 14.5A8 8 0 1 1 9.5 4a6.5 6.5 0 0 0 10.5 10.5z"
    readonly property string lock: "M6 11h12v9H6zM8 11V8a4 4 0 0 1 8 0v3"
    readonly property string sleep: moon
    readonly property string logout: "M10 4H5v16h5M15 8l4 4-4 4M19 12H9"
    readonly property string reboot: "M20 12a8 8 0 1 1-2.3-5.7M20 4v4h-4"
    readonly property string power: "M12 3v8M6.3 6.3a8 8 0 1 0 11.4 0"
    readonly property string bt: "M7 7l10 10-5 5V2l5 5L7 17"
    readonly property string slash: "M3 3l18 18"
    readonly property string wired: "M5 14h14v6H5zM9 14v-4h6v4M12 10V4"
    readonly property string battery: "M3 8h15v8H3zM21 11v2"
    readonly property string music: "M9 18V5l11-2v13M9 18a3 3 0 1 1-6 0a3 3 0 1 1 6 0zM20 16a3 3 0 1 1-6 0a3 3 0 1 1 6 0z"
    readonly property string star: "M12 3l2.7 5.6 6.1.8-4.5 4.3 1.1 6.1L12 16.9l-5.4 2.9 1.1-6.1L3.2 9.4l6.1-.8z"
    readonly property string check: "M5 12.5l4.5 4.5L19 7.5"
    readonly property string cross: "M6 6l12 12M18 6L6 18"
    readonly property string undo: "M9 14L4 9l5-5M4 9h10.5a5.5 5.5 0 0 1 0 11H11"
    readonly property string play: "M7 4l13 8-13 8z"
    readonly property string pause: "M7 4h3v16H7zM14 4h3v16h-3z"
    readonly property string next: "M5 5l10 7-10 7zM19 5v14"
    readonly property string prev: "M19 5L9 12l10 7zM5 5v14"
    // a broom sweeping, with sparkles ("free up memory", system tab): Hugeicons' "clean" (free set,
    // stroke rounded, MIT, Copyright (c) 2025 Hugeicons; CREDITS.md), its paths joined into one
    readonly property string clean: "M21 3L13 11.5M9.44573 11.0854C6.96539 12.0368 4.98269 11.8736 3 11.0885C3.50059 17.531 6.50414 20.0089 10.5089 21C10.5089 21 13.5261 18.8664 13.961 13.8074C14.0081 13.2595 14.0317 12.9856 13.9178 12.6769C13.8038 12.3682 13.5802 12.1468 13.1329 11.704C12.3973 10.9757 12.0295 10.6116 11.5929 10.5204C11.1564 10.4293 10.5862 10.648 9.44573 11.0854ZM4.5 16.4464C4.5 16.4464 7 16.9286 9.5 15M8.5 7.25C8.5 7.94036 7.94036 8.5 7.25 8.5C6.55964 8.5 6 7.94036 6 7.25C6 6.55964 6.55964 6 7.25 6C7.94036 6 8.5 6.55964 8.5 7.25ZM11.125 4H11M11.25 4C11.25 4.13807 11.1381 4.25 11 4.25C10.8619 4.25 10.75 4.13807 10.75 4C10.75 3.86193 10.8619 3.75 11 3.75C11.1381 3.75 11.25 3.86193 11.25 4Z"
    readonly property string shuffle: "M3 7h4l10 10h4M3 17h4l3-3M14 10l3-3h4M18 4l3 3-3 3M18 14l3 3-3 3"
    readonly property string repeat: "M4 11V9a2 2 0 0 1 2-2h13M16 4l3 3-3 3M20 13v2a2 2 0 0 1-2 2H5M8 20l-3-3 3-3"
    readonly property string thx: "M3 12h3l3-7 4 14 3-7h5"

    // Wi-Fi with 1..3 arcs (signal strength), optionally struck through.
    // The shape drawn (the arcs shown plus the dot) is moved up or down so it sits centred on the
    // 24-unit grid: with fewer arcs the top is lower, and it sat up to 5 units low in its bar box.
    function wifi(arcs, off) {
        const n = Math.max(1, Math.min(3, arcs));
        // [start y, rise of the arc's top above its ends]: chord 7 / 14 / 20 on radius 5 / 10 / 15
        const rows = [[16, 1.43], [12.5, 2.86], [9, 3.82]];
        const top = rows[n - 1][0] - rows[n - 1][1], bottom = 20.1;
        const dy = 12 - (top + bottom) / 2;
        const y = v => (v + dy).toFixed(2);
        const all = ["M8.5 " + y(16) + "a5 5 0 0 1 7 0", "M5 " + y(12.5) + "a10 10 0 0 1 14 0", "M2 " + y(9) + "a15 15 0 0 1 20 0"];
        return all.slice(0, n).join("") + "M11.4 " + y(19.5) + "a.6 .6 0 1 0 1.2 0a.6 .6 0 1 0-1.2 0" + (off ? slash : "");
    }

    // the bar's volume: one wave up to 30%, two up to 70%, three above (speaker moved left for room)
    readonly property string volw1: "M2 9h4l5-4v14l-5-4H2zM14.5 10a2.5 2.5 0 0 1 0 4"
    readonly property string volw2: "M2 9h4l5-4v14l-5-4H2zM14.5 10a2.5 2.5 0 0 1 0 4M17 7.5a6 6 0 0 1 0 9"
    readonly property string volw3: "M2 9h4l5-4v14l-5-4H2zM14.5 10a2.5 2.5 0 0 1 0 4M17 7.5a6 6 0 0 1 0 9M19.5 5a9.5 9.5 0 0 1 0 14"
    function volume(level, isMuted) {
        if (isMuted || level <= 0)
            return volx;
        return level >= 70 ? volw3 : level >= 30 ? volw2 : volw1;
    }
}
