//@ pragma IconTheme Papirus-Dark
// (install.sh installs Papirus; naming it here keeps icons working without qt6ct)
import QtQuick
import Quickshell
import Quickshell.Io
import "bar"
import "panel"
import "osd"
import "overlays"
import "sysmon"

// The rice's desktop shell (Quickshell). Installed to ~/.config/quickshell/rice and
// started by Hyprland with `qs -c rice`.
//   bar/       top bar, one per screen
//   panel/     quick panel and mini player       ipc: panel toggle|player|media|thx|close
//              notification centre, sound / Bluetooth / Wi-Fi pop-ups (SideHost)
//   osd/       volume / mic / brightness pill, notification toasts
//              (the notification daemon is common/Notifs.qml)  ipc: notifs toggleDnd|clear
//   overlays/  cheatsheet, settings, wallpaper picker, launcher, polkit prompt
//   sysmon/    the system monitor window on SUPER+Esc (special:sysmon)  ipc: sysmon open|close
//   common/    theme (palette.json), system state, icons
ShellRoot {
    // Heartbeat for scripts/rice-barwatch, written twice a second to a file in memory:
    // "<time ms> <stalls so far> <length of the last stall, ms> <hitches so far> <hitch time so
    // far, ms>". A shell that is frozen can't write it, so its age is how long the shell (and the
    // launcher typing into it) has been unable to respond; a stall it came out of shows as a beat
    // that came late, which it measures itself (exact, however short) and counts: 1 s or more late
    // is a stall, 0.25 s or more a hitch (lag you see: the launcher stutters; anything the shell
    // does on purpose takes 44 ms at most). No redraw, ~nothing to run.
    FileView {
        id: heartbeat
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/rice-shell.heartbeat"
        printErrors: false
    }
    Timer {
        interval: 500
        running: true
        repeat: true
        triggeredOnStart: true
        property real last: 0
        property int stalls: 0
        property int lastStall: 0
        property int hitches: 0
        property real hitchMs: 0
        onTriggered: {
            const now = Date.now()
            const late = last > 0 ? now - last - interval : 0
            if (late >= 1000) {
                stalls++
                lastStall = late
            }
            if (late >= 250) {
                hitches++
                hitchMs += late
            }
            last = now
            heartbeat.setText(now + " " + stalls + " " + lastStall + " " + hitches + " " + Math.round(hitchMs))
        }
    }

    Variants {
        model: Quickshell.screens

        Bar {}
    }

    // The always-mapped windows (panel hosts, OSD, toasts) are rebuilt when the screen list changes.
    // A monitor that drops out while asleep comes back as a new screen; these windows stayed tied to
    // the gone one, so the quick panel never opened again until a shell restart. The bars rebuild
    // through Variants; 
    id: root
    property bool rebuilding: false
    Connections {
        target: Quickshell
        function onScreensChanged() {
            root.rebuilding = true;
            rebuildTimer.restart();
        }
        // Quickshell's own "Config reloaded" box (its plain style, not the rice's toasts) after every
        // save of a shell file: dropped. A failed reload still shows its box, with the error.
        function onReloadCompleted() { Quickshell.inhibitReloadPopup(); }
    }
    Timer {
        id: rebuildTimer
        interval: 800   // let the new screen settle first
        onTriggered: root.rebuilding = false
    }
    Loader { active: !root.rebuilding; sourceComponent: Component { PanelHost {} } }
    Loader { active: !root.rebuilding; sourceComponent: Component { SideHost {} } }
    Loader { active: !root.rebuilding; sourceComponent: Component { Osd {} } }
    Loader { active: !root.rebuilding; sourceComponent: Component { Toasts {} } }

    Cheatsheet {}
    Settings {}
    WallPicker {}
    Launcher {}
    PolkitPopup {}
    Sysmon {}
}
