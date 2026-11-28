import QtQuick
import Quickshell
import "../common"

// Settings > Appearance > Lock screen: the hyprlock lock (hypr/hyprlock.conf). Everything saves to
// ~/.config/rice/prefs.json (Prefs); Settings.qml writes ~/.config/hypr/rice-lock.conf from it,
// which hyprlock reads at every lock, so a change shows on the next lock ("lock now" tries it).
Column {
    id: page
    spacing: Theme.cardGap   // global spacing (Theme)

    function on(k) { return Prefs[k] === "on" }
    function flip(k) { Prefs.set(k, on(k) ? "off" : "on") }

    SetCard {
        title: "lock screen"
        action: "lock now"
        onActionClicked: Quickshell.execDetached(["sh", "-c", "exec \"$HOME/.local/bin/rice-lock\""])
        Text {
            width: parent.width
            wrapMode: Text.Wrap
            text: "the wallpaper blurred behind a centred clock and password field, with the widgets below around it. Locks with SUPER+L, after the idle time (Power) and before sleep."
            font { family: Theme.fontFamily; pixelSize: 11 }
            color: Theme.dim
        }
    }

    // one switch per widget, as chips: lit = shown
    SetCard {
        title: "show"
        Repeater {
            model: [
                [["mlsym", "symbol"], ["mlday", "day"], ["mldate", "date"], ["mlhint", "hint line"]],
                [["mlgreet", "greeting"], ["mlstatus", "network · volume"], ["mlmusic", "now playing"], ["mlsys", "system card"]]
            ]
            Row {
                required property var modelData
                spacing: 6
                Repeater {
                    model: parent.modelData
                    Rectangle {
                        required property var modelData
                        readonly property bool lit: Prefs[modelData[0]] === "on"
                        width: chipText.implicitWidth + 20
                        height: chipText.implicitHeight + 6
                        color: lit ? Theme.accent : "transparent"
                        border.color: lit || chipArea.containsMouse ? Theme.accent : Theme.muted
                        Text {
                            id: chipText
                            anchors.centerIn: parent
                            text: parent.modelData[1]
                            font { family: Theme.fontFamily; pixelSize: 13 }
                            color: parent.lit ? Theme.bg : Theme.fg
                        }
                        MouseArea { id: chipArea; anchors.fill: parent; hoverEnabled: true; onClicked: page.flip(parent.modelData[0]) }
                    }
                }
            }
        }
        Text {
            width: parent.width
            wrapMode: Text.Wrap
            text: "now playing shows the cover in the music style (Theme > music: vinyl, disc or poster) with ⏮ ⏯ ⏭ you can click; the hint line turns into a warning when caps lock is on"
            font { family: Theme.fontFamily; pixelSize: 11 }
            color: Theme.dim
        }
    }

    SetCard {
        visible: page.on("mlday") || page.on("mldate")
        title: "day and date"
        SetRow {
            visible: page.on("mlday")
            label: "day"
            pref: "mday"
            SetSeg {
                options: [["plain", "SATURDAY"], ["kanji", "土曜日"], ["mix", "both"]]
                value: Prefs.mday
                onPicked: v => Prefs.set("mday", v)
            }
        }
        SetRow {
            visible: page.on("mldate")
            label: "format"
            pref: "mdt"
            SetSeg {
                options: [["long", "28 november"], ["short", "sat 28 nov"], ["num", "28.11.2026"], ["iso", "2026-11-28"]]
                value: Prefs.mdt
                onPicked: v => Prefs.set("mdt", v)
            }
        }
    }
}
