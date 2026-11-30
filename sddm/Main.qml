// SDDM login screen for the rice (Qt 6 greeter, sddm >= 0.21), laid out as the hyprlock lock screen
// (hypr/hyprlock.conf): the wallpaper blurred and darkened, the series symbol, the weekday spaced in the
// accent, a big clock (no am / pm), the date over a short rule, a square password field outlined in the
// accent, and a hint under it. The corners: a greeting with the user (top left, click to switch user),
// the network (top right), the session (bottom left, click to switch) and sleep / restart / shut
// down (bottom right). Sizes and places are hyprlock's, for a 1080 px tall screen; k rescales them.
// `sudo boot-theme` writes theme.conf (the colours), background.png and symbol.png next to this file.
import QtQuick
import QtQuick.Shapes

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: opt("bg", "#0d0d0d")

    readonly property real k: height / 1080
    readonly property string face: config.font || "JetBrainsMono Nerd Font"
    function opt(key, fallback) { const v = config[key]; return v === undefined || v === null || String(v) === "" ? fallback : String(v) }
    // hyprlock's font_size is in points (pango at 96 dpi); QML wants pixels
    function pt(size) { return Math.round(size * 4 / 3 * k) }
    // hyprlock places a centred widget's middle at (x, y) from the screen's middle, y pointing up
    function midY(item, y) { return height / 2 - y * k - item.height / 2 }

    readonly property color acc: opt("accent", "#e8e8e8")
    readonly property color fg: opt("fg", "#e8e8e8")
    readonly property color dim: opt("dim", "#949494")
    readonly property color warn: opt("warn", "#e8a33d")
    readonly property color crit: opt("crit", "#e5534b")

    // ---- login
    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property int sessionIndex: -1   // -1 until the sessions load; then Hyprland, else the last used
    property bool failed: false
    property string busy: ""        // "logging in…", "restarting…" and so on, in place of the hint
    readonly property string userName: users.count > userIndex ? users.itemAt(userIndex).name : ""

    function login() {
        if (pw.text.length === 0 || busy === "logging in…") return
        failed = false
        busy = "logging in…"
        sddm.login(userName, pw.text, sessionIndex)
    }

    Connections {
        target: sddm
        function onLoginFailed() { pw.text = ""; root.busy = ""; root.failed = true; pw.forceActiveFocus() }
    }

    // user and session names, read from the models
    Repeater { id: users; model: userModel; Item { property string name: model.name } }
    Repeater {
        id: sessions
        model: sessionModel
        Item { property string name: model.name; property string file: model.file || "" }
        onCountChanged: {
            // the Hyprland session (plain Hyprland before a uwsm-managed one), else the last used
            let best = -1
            for (let i = 0; i < count; i++) {
                const it = itemAt(i)
                if (!it || !/hyprland/i.test(it.name + " " + it.file)) continue
                if (best < 0 || !/uwsm/i.test(it.name + " " + it.file)) best = i
                if (!/uwsm/i.test(it.name + " " + it.file)) break
            }
            root.sessionIndex = best >= 0 ? best : (sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0)
        }
    }

    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }

    // ---- the backdrop: the wallpaper as hyprlock shows it (blurred, brightness 0.45), drawn by boot-theme
    Image {
        anchors.fill: parent
        source: config.background || "background.png"
        fillMode: Image.PreserveAspectCrop
    }

    // ---- centre: symbol, day, clock, date, rule, field, hint
    Image {
        id: sym
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.midY(sym, 290)
        height: 130 * root.k
        sourceSize.height: height
        fillMode: Image.PreserveAspectFit
        source: config.symbol || "symbol.png"
    }

    Text {
        id: day
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.midY(day, 175)
        text: Qt.formatDate(root.now, "dddd").toUpperCase()
        color: root.acc
        // pango letter_spacing 4096 is 4 pt
        font { family: root.face; pixelSize: root.pt(20); letterSpacing: root.pt(4) }
    }

    Text {
        id: clock
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.midY(clock, 75)
        text: {
            const h = root.now.getHours() % 12 || 12
            return h + ":" + Qt.formatTime(root.now, "mm")
        }
        color: root.fg
        font { family: root.face; pixelSize: root.pt(104); bold: true }
    }

    Text {
        id: date
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.midY(date, -25)
        text: Qt.formatDate(root.now, "d MMMM").toLowerCase()
        color: root.dim
        font { family: root.face; pixelSize: root.pt(15) }
    }

    Rectangle {
        id: rule
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.midY(rule, -55)
        width: 90 * root.k
        height: Math.max(1, Math.round(2 * root.k))
        color: root.dim
    }

    Rectangle {   // the password field: hyprlock's input-field (outline 2, no rounding, dots in the accent)
        id: field
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.midY(field, -120)
        width: 360 * root.k
        height: 48 * root.k
        color: Qt.rgba(0, 0, 0, .25)
        border { width: Math.max(1, Math.round(2 * root.k)); color: root.failed ? root.warn : root.acc }

        MouseArea {   // a click anywhere in the field gives it the keyboard
            anchors.fill: parent
            cursorShape: Qt.IBeamCursor
            onClicked: pw.forceActiveFocus()
        }

        TextInput {
            id: pw
            anchors { left: parent.left; right: parent.right; leftMargin: 16 * root.k; rightMargin: 16 * root.k; verticalCenter: parent.verticalCenter }
            color: root.acc
            selectionColor: root.acc
            font { family: root.face; pixelSize: 16 * root.k; letterSpacing: 4 * root.k }
            echoMode: TextInput.Password
            passwordCharacter: "●"
            passwordMaskDelay: 0
            clip: true
            focus: true
            Component.onCompleted: forceActiveFocus()
            // typing again clears a failure, or a power message left over (after sleep, or a refused restart)
            onTextEdited: { root.failed = false; if (root.busy !== "logging in…") root.busy = "" }
            Keys.onReturnPressed: root.login()
            Keys.onEnterPressed: root.login()
            Keys.onEscapePressed: text = ""
        }
    }

    Text {   // the hint: what to do, a caps lock warning, or what is happening
        id: hint
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.midY(hint, -170)
        text: root.busy || (keyboard.capsLock ? "⇪ caps lock is on" : "type your password · enter logs in")
        color: keyboard.capsLock && !root.busy ? root.crit : root.dim
        font { family: root.face; pixelSize: root.pt(11) }
    }

    Text {   // the failure, outside the field, as on the lock
        id: failure
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.midY(failure, -205)
        text: root.failed ? "wrong password" : ""
        color: root.warn
        font { family: root.face; pixelSize: root.pt(11) }
    }

    // ---- top left: the greeting over the user (click to switch when there is more than one)
    Column {
        x: 40 * root.k
        y: 36 * root.k
        Text {
            text: {
                const h = root.now.getHours()
                return h < 5 ? "GOOD NIGHT" : h < 12 ? "GOOD MORNING" : h < 18 ? "GOOD AFTERNOON" : "GOOD EVENING"
            }
            color: root.fg
            font { family: root.face; pixelSize: root.pt(13); bold: true }
        }
        Text {
            text: root.userName + (users.count > 1 ? "  ›" : "")
            color: userArea.containsMouse ? root.acc : root.dim
            font { family: root.face; pixelSize: root.pt(13) }
            MouseArea {
                id: userArea
                anchors.fill: parent
                enabled: users.count > 1
                hoverEnabled: true
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: { root.userIndex = (root.userIndex + 1) % users.count; pw.text = ""; root.failed = false; pw.forceActiveFocus() }
            }
        }
    }

    // ---- top right: the network, as the lock's status line. The greeter cannot ask NetworkManager, so
    // networkmanager/90-rice-greeter keeps the name in /run/rice/net (read here every 3 s; reading a
    // file needs QML_XHR_ALLOW_FILE_READ=1, which boot-theme sets in the greeter's environment).
    property string net: ""
    function readNet() {
        const r = new XMLHttpRequest()
        r.onreadystatechange = () => { if (r.readyState === XMLHttpRequest.DONE) root.net = (r.responseText || "").trim() }
        r.open("GET", "file:///run/rice/net")
        r.send()
    }
    Timer { interval: 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.readNet() }
    Text {
        anchors { right: parent.right; rightMargin: 40 * root.k; top: parent.top; topMargin: 36 * root.k }
        textFormat: Text.StyledText
        // the Nerd Font Wi-Fi glyph, then the name in the text colour ("offline" with no network)
        text: String.fromCodePoint(0xF05A9) + "&nbsp;&nbsp;<font color=\"" + root.fg + "\">"
              + (root.net || "offline").slice(0, 40).replace(/&/g, "&amp;").replace(/</g, "&lt;") + "</font>"
        color: root.dim
        font { family: root.face; pixelSize: root.pt(13) }
    }

    // ---- bottom left: the session (click to switch when there is more than one)
    Column {
        anchors { left: parent.left; leftMargin: 40 * root.k; bottom: parent.bottom; bottomMargin: 40 * root.k }
        spacing: 8 * root.k
        Text {
            text: "SESSION"
            color: root.dim
            font { family: root.face; pixelSize: root.pt(9); letterSpacing: root.pt(2) }
        }
        Repeater {
            model: [{ label: root.sessionIndex >= 0 && sessions.count > root.sessionIndex
                              ? sessions.itemAt(root.sessionIndex).name + (sessions.count > 1 ? "  ›" : "") : "",
                      on: true, ok: true, act: "session" }]
            delegate: button
        }
    }

    // ---- bottom right: sleep, restart, shut down
    Column {
        anchors { right: parent.right; rightMargin: 40 * root.k; bottom: parent.bottom; bottomMargin: 40 * root.k }
        spacing: 8 * root.k
        Text {
            anchors.right: parent.right
            text: "POWER"
            color: root.dim
            font { family: root.face; pixelSize: root.pt(9); letterSpacing: root.pt(2) }
        }
        Row {
            spacing: 8 * root.k
            Repeater {
                model: [
                    // the shell's own icons (quickshell/common/Icons.qml): sleep, reboot, power
                    { icon: "M20 14.5A8 8 0 1 1 9.5 4a6.5 6.5 0 0 0 10.5 10.5z", on: false, ok: sddm.canSuspend, act: "sleep" },
                    { icon: "M20 12a8 8 0 1 1-2.3-5.7M20 4v4h-4", on: false, ok: sddm.canReboot, act: "restart" },
                    { icon: "M12 3v8M6.3 6.3a8 8 0 1 0 11.4 0", on: false, ok: sddm.canPowerOff, act: "off" }
                ]
                delegate: button
            }
        }
    }

    function act(what) {
        if (what === "session") {
            if (sessions.count > 1) sessionIndex = (sessionIndex + 1) % sessions.count
        } else if (what === "sleep") { busy = "sleeping…"; sddm.suspend() }
        else if (what === "restart") { busy = "restarting…"; sddm.reboot() }
        else { busy = "shutting down…"; sddm.powerOff() }
        pw.forceActiveFocus()
    }

    // a square outlined button, a word or a line icon: the muted outline, the accent one when on or hovered
    Component {
        id: button
        Rectangle {
            id: btn
            required property var modelData
            visible: modelData.ok
            width: modelData.icon ? height : label.implicitWidth + 28 * root.k
            height: 34 * root.k
            color: Qt.rgba(0, 0, 0, .25)
            border { width: 1; color: modelData.on || area.containsMouse ? root.acc : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, .25) }
            Text {
                id: label
                anchors.centerIn: parent
                visible: !parent.modelData.icon
                text: parent.modelData.label || ""
                color: root.fg
                font { family: root.face; pixelSize: root.pt(11) }
            }
            // the icon on a 24 x 24 grid, stroked like quickshell/common/Icon.qml
            Shape {
                visible: !!btn.modelData.icon
                anchors.centerIn: parent
                width: 24
                height: 24
                scale: 16 * root.k / 24
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: root.fg
                    strokeWidth: 2.4
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg { path: btn.modelData.icon || "" }
                }
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.act(parent.modelData.act)
            }
        }
    }
}
