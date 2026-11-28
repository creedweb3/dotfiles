//@ pragma IconTheme Papirus-Dark
// (install.sh installs Papirus; naming it here keeps icons working without qt6ct)
import QtQuick
import Quickshell
import "bar"
import "panel"
import "osd"
import "overlays"

// The rice's desktop shell (Quickshell). Installed to ~/.config/quickshell/rice and
// started by Hyprland with `qs -c rice`.
//   bar/       top bar, one per screen
//   panel/     quick panel and mini player       ipc: panel toggle
//              notification centre, sound / Bluetooth / Wi-Fi pop-ups (SideHost)
//   osd/       volume / mic / brightness pill, notification toasts
//              (the notification daemon is common/Notifs.qml)  ipc: notifs toggleDnd|clear
//   overlays/  cheatsheet, settings, wallpaper picker, launcher, polkit prompt
//   lock/      not loaded: Manga.js, InkPanel.qml and ink.frag, used by the login screen (sddm/,
//              scripts/boot-theme). The lock screen is hyprlock (hypr/hyprlock.conf, scripts/rice-lock).
//   common/    theme (palette.json), system state, icons
ShellRoot {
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
}
