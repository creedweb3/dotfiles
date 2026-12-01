import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../common"

// Holds the notification centre (left, under the clock, down to the bottom edge) and the
// small sound / Bluetooth / Wi-Fi pop-ups (under their bar icon), on the screen whose bar
// opened them. Same behaviour as PanelHost: dim and/or shadow per Settings > Panels,
// clicking outside or Escape closes, the bar stays clickable.
PanelWindow {
    id: host

    readonly property bool open: Popup.side !== ""
    // keeps the last pop-up drawn while it fades out
    property string shownSide: "nc"

    // follows the bar that opened it (a click on another screen's bar moves it there, even while
    // open); otherwise picks the focused screen only while closed, so focus moving never carries it
    Binding on screen {
        when: !host.live || Popup.sideScreen !== ""
        value: Quickshell.screens.find(s => s.name === Popup.sideScreen)
            ?? Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name)
            ?? Quickshell.screens[0]
        restoreMode: Binding.RestoreNone
    }
    // a move maps the window again, on top of its layer: let the bars rise back above it (Bar.qml)
    onScreenChanged: Popup.hostMoved()
    // Always mapped, empty and click-through while closed: opening then draws into a window that
    // already exists, so there is no Hyprland fade-in, no flash of the bar under the dim, and it
    // opens a little sooner. `live` is when it is on screen (closing animation included).
    readonly property bool live: open || hold || reveal.busy
    // set on open, cleared only once the closing animation has finished: when the pop-up closes,
    // `open` turns false a moment before the un-build starts, and without this the content was
    // dropped and made again in that gap (a blank, reset first frame of closing)
    property bool hold: false
    visible: true
    // only takes the mouse while open: during the closing animation (or if it ever stuck) clicks pass
    // through, so a pop-up that is going away can never swallow the bar or the desktop
    mask: open ? null : noInput
    Region {
        id: noInput
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    // the whole screen: the dim and blur run behind the bar too, so there is no bright band
    // around it; the bar rises above this layer while it is open (Bar.qml)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "rice-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // tell the bar (Bar.qml) while this is on screen, closing animation included
    Binding {
        target: Popup
        property: "sideShown"
        value: host.live
    }

    Connections {
        target: Popup
        function onSideChanged() {
            if (Popup.side !== "") {
                host.hold = true;
                host.shownSide = Popup.side;
                reveal.play();
            } else {
                reveal.unplay();
            }
        }
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: host.live ? 1 : 0
        focus: true

        Keys.onEscapePressed: Popup.close()

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, Prefs.scrimAlpha)
            // fades out over the whole un-build, slow at first: Hyprland blurs this layer only
            // where it is over 5% opaque (hyprland.lua, ignore_alpha), so with the quick fade the
            // blur cut off with a jump halfway through closing; now it holds almost to the end
            opacity: host.open ? 1 : 0
            Behavior on opacity {
                NumberAnimation { duration: host.open ? 180 : 300; easing.type: host.open ? Easing.OutCubic : Easing.InQuad }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: Popup.close()
            }
        }

        // slides down out from under the bar and/or pixel-builds (PanelReveal, Settings > Panels > open motion)
        PanelReveal {
            id: reveal
            // `busy` blinks false for an instant as closing starts (the build stops before the
            // un-build starts): only let go once it is still false a moment later
            onBusyChanged: if (!busy) Qt.callLater(() => { if (!reveal.busy && !host.open) host.hold = false; })
            y: Theme.popupTop - host.margins.top
            // in line with the bar span it belongs to (Popup.sideLeft), else centred under its box
            x: host.shownSide === "nc" ? Theme.barSide
                : Popup.sideWidth > 0 ? Math.round(Math.max(Theme.barSide, Math.min(Popup.sideLeft, host.width - Theme.barSide - width)))
                : Math.round(Math.max(Theme.barSide, Math.min(Popup.sideX - width / 2, host.width - Theme.barSide - width)))
            width: loader.width
            height: loader.height
            originX: host.shownSide === "nc" ? 0 : Popup.sideX - x

            Loader {
                id: loader
                // a fresh pop-up each time it opens (after the last one faded), so the centre
                // resets its month and marks everything read
                active: host.live
                sourceComponent: host.shownSide === "nc" ? centre : small
                layer.enabled: Prefs.shadow
                layer.effect: PanelShadow {}
            }
        }
    }

    Component {
        id: centre
        NotifCentre {
            height: host.height - reveal.y - Theme.barSide
        }
    }
    Component {
        id: small
        SysPopup {
            kind: host.shownSide
        }
    }
}
