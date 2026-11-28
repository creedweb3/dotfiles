import QtQuick
import Quickshell
import Quickshell.Io
import "../common"

// openTHX: the playing app's sound mode, from `openthx-ctl bar` (JSON: text, tooltip, class).
// Left or right click opens the openTHX pop-up under it (each app's mode, spatial on / off;
// panel/SysPopup.qml), middle click turns spatial on/off.
// Hidden when openthx-ctl is not installed.
Box {
    id: root

    readonly property string ctl: Theme.thxCtl   // "" when openTHX is not installed
    property string text: ""
    signal popupRequested()   // Bar.qml opens the pop-up under this box

    visible: text !== ""

    Label {
        text: root.text
    }

    Process {
        id: poll
        command: [root.ctl, "bar"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.text = JSON.parse(text).text || "";
                } catch (e) {
                    root.text = "";
                }
            }
        }
    }

    Timer {
        running: root.ctl !== ""
        repeat: true
        triggeredOnStart: true
        interval: 5000
        onTriggered: if (!poll.running) poll.running = true
    }

    function run(arg) {
        Quickshell.execDetached([ctl, arg]);
        refresh.restart();
    }

    Timer {
        id: refresh
        interval: 400
        onTriggered: if (!poll.running) poll.running = true
    }

    onClicked: m => m.button === Qt.MiddleButton ? run("toggle") : root.popupRequested()
}
