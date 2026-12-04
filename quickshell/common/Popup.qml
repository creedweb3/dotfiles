pragma Singleton
import QtQuick
import Quickshell

// Which bar pop-up is open. One at a time, as in the demo.
//   mode  the quick panel or the mini player (panel/PanelHost.qml)
//   side  the notification centre or a small sound / Bluetooth / Wi-Fi pop-up (panel/SideHost.qml)
// Opening one kind closes the other.
Singleton {
    id: root

    property string mode: ""         // "", "panel" (quick panel) or "player" (mini player)
    property string tab: "dash"      // quick panel tab: dash, media, system
    // mini player: lines up with the bar's music box, its left edge and width (from the screen's left)
    property real playerX: 0
    property real playerWidth: 248

    property string side: ""         // "", "nc", "sound", "bt", "wifi" or "thx"
    // open full-screen overlays that keep the bar above them (OverlayWindow.raiseBar): the bar rises
    // over their dim, as it does for the quick panel
    property int overlays: 0
    property real sideX: 0           // small pop-ups: centre of the bar icon they belong to, in screen pixels
    // the bar span a small pop-up lines up with, so pop-ups keep the bar's balanced edges: the right
    // group (sound, Bluetooth, Wi-Fi, thx) or the left one (clock + music: the notification centre).
    // Width 0: its own width, centred under sideX.
    property real sideLeft: 0
    property real sideWidth: 0
    property string sideScreen: ""   // name of the screen whose bar opened it
    // still on screen (open, or playing its closing animation): the bar stays above them till then
    property bool panelShown: false
    property bool sideShown: false
    // a pop-up window moved to another screen and was mapped again, on top of the bars
    signal hostMoved()
    // SUPER+A (panel ipc thx): the bar on the focused screen opens the openTHX pop-up from its thx
    // box, measured at that moment exactly as a click does (Bar.qml)
    signal thxRequested()
    // `panel player` (ipc): the bar on the focused screen opens (or closes) the mini player under
    // its music box, placed as a click on the box places it (Bar.qml)
    signal playerRequested()

    // One at a time: whatever opened last is in front, and everything else closes. "popup" for the
    // quick panel and the small pop-ups (mode / side), else an overlay's name (OverlayWindow).
    property string front: ""

    onModeChanged: if (mode !== "") { side = ""; front = "popup" }
    onSideChanged: if (side !== "") { mode = ""; front = "popup" }

    function toggle(m) {
        mode = mode === m ? "" : m;
    }

    function open(m, t) {
        if (t)
            tab = t;
        mode = m;
    }

    // A second click on the same bar item closes its pop-up. `left` / `width`: the bar span to line
    // up with (see sideLeft).
    function toggleSide(s, x, screenName, left, width) {
        if (side === s) {
            side = "";
            return;
        }
        sideX = x || 0;
        sideScreen = screenName || "";
        sideLeft = left || 0;
        sideWidth = width || 0;
        side = s;
    }

    function close() {
        mode = "";
        side = "";
    }
}
