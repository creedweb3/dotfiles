import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../common"

// The sysmon's task manager: the processes as a list or a tree, filtered and sorted, and a detail
// panel for the selected one with every common signal and its priority (nice).
// Other users' processes (root's) and raising a priority (any lower nice) go through pkexec, so the
// rice's polkit prompt (overlays/PolkitPopup.qml) asks for the password.
// Keys: up / down select, Delete ends (SIGTERM), Shift+Delete force kills (SIGKILL), Escape deselects.
Rectangle {
    id: panel

    required property Procs procs
    property string sort: "cpu"       // cpu, mem, name
    property string view: "list"      // list, tree
    property int sel: -1              // selected pid
    // pid -> { t (ms), sig } for processes sent TERM / INT / KILL; a TERM still running after 3 s
    // shows "not responding" with a force kill button
    property var ending: ({})
    property var selHist: []          // the selected process's cpu, one value per read

    readonly property var selected: byPid(sel)
    readonly property var rows: order(procs.list, filter.text.toLowerCase(), sort, view)
    property real now: Date.now()     // ticks once a second, for "not responding"

    color: Theme.alpha(Theme.panel, 0.45)
    border.width: 1
    border.color: Theme.muted
    focus: true
    Keys.onPressed: event => event.accepted = key(event)

    function byPid(pid) {
        return procs.list.find(p => p.pid === pid) || null;
    }

    // The rows go into a ListModel updated in place, so the list keeps its scroll position and
    // hover as the values change every read (a new JS array would rebuild every row).
    ListModel { id: rowModel }
    onRowsChanged: {
        for (let i = 0; i < rows.length; i++) {
            const r = rows[i], p = r.p;
            const item = { pid: p.pid, name: p.name, user: p.user, pstate: p.state, cpu: p.cpu, mem: p.mem, tree: r.tree };
            if (i < rowModel.count)
                rowModel.set(i, item);
            else
                rowModel.append(item);
        }
        if (rowModel.count > rows.length)
            rowModel.remove(rows.length, rowModel.count - rows.length);
    }
    Timer {
        running: Object.keys(panel.ending).length > 0
        repeat: true
        interval: 1000
        onTriggered: panel.now = Date.now()
    }

    // ---- ordering: a flat sorted list, or children under their parents (siblings sorted)
    function order(list, q, by, how) {
        const cmp = (a, b) => by === "mem" ? b.mem - a.mem : by === "name" ? a.name.localeCompare(b.name) : b.cpu - a.cpu;
        const shown = q ? list.filter(p => p.name.toLowerCase().indexOf(q) >= 0 || String(p.pid).indexOf(q) >= 0) : list;
        if (how !== "tree" || q)
            return shown.slice().sort(cmp).map(p => ({ p: p, tree: "" }));
        const ids = new Set(shown.map(p => p.pid)), kids = {}, out = [];
        for (const p of shown) {
            const parent = ids.has(p.ppid) ? p.ppid : 0;
            (kids[parent] = kids[parent] || []).push(p);
        }
        const walk = (pid, prefix, depth) => {
            const k = (kids[pid] || []).sort(cmp);
            k.forEach((p, i) => {
                const last = i === k.length - 1;
                out.push({ p: p, tree: depth ? prefix + (last ? "└ " : "├ ") : "" });
                walk(p.pid, depth ? prefix + (last ? "  " : "│ ") : "", depth + 1);
            });
        };
        walk(0, "", 0);
        return out;
    }

    // ---- actions
    function run(p, args) {
        Quickshell.execDetached((p.user === procs.me ? [] : ["pkexec"]).concat(args));
    }
    function send(p, sig) {
        if (!p)
            return;
        run(p, ["kill", "-" + sig, String(p.pid)]);
        if (sig === "TERM" || sig === "INT" || sig === "KILL") {
            const e = Object.assign({}, ending);
            e[p.pid] = { t: Date.now(), sig: sig };
            now = Date.now();
            ending = e;
        }
    }
    function renice(p, d) {
        const v = Math.max(-20, Math.min(19, p.nice + d));
        if (v === p.nice)
            return;
        const args = ["renice", "-n", String(v), "-p", String(p.pid)];
        // any higher priority (a lower nice) needs root, even for your own process
        Quickshell.execDetached(d < 0 || p.user !== procs.me ? ["pkexec"].concat(args) : args);
    }
    function endState(pid) {
        const e = ending[pid];
        if (!e)
            return "";
        return e.sig !== "KILL" && now - e.t > 3000 ? "hang" : "closing";
    }
    function key(event) {
        const i = rows.findIndex(r => r.p.pid === sel);
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            const n = Math.max(0, Math.min(rows.length - 1, i + (event.key === Qt.Key_Down ? 1 : -1)));
            if (rows.length) {
                sel = rows[n].p.pid;
                list.positionViewAtIndex(n, ListView.Contain);
            }
        } else if (event.key === Qt.Key_Delete && selected) {
            send(selected, event.modifiers & Qt.ShiftModifier ? "KILL" : "TERM");
        } else if (event.key === Qt.Key_Escape) {
            sel = -1;
        } else {
            return false;
        }
        return true;
    }

    Connections {
        target: panel.procs
        function onListChanged() {
            // forget processes that are gone; keep the selected one's cpu history
            const alive = new Set(panel.procs.list.map(p => p.pid)), e = {};
            for (const pid in panel.ending)
                if (alive.has(Number(pid)))
                    e[pid] = panel.ending[pid];
            panel.ending = e;
            if (panel.selected)
                panel.selHist = panel.selHist.concat([panel.selected.cpu]).slice(-40);
        }
    }
    onSelChanged: {
        selHist = [];
        cmdline = "";
        ioRead = -1;
        ioWrite = -1;
        if (sel > 0)
            info.read();
    }

    // command line and disk totals of the selected process (the pid goes in as $1, not into the script)
    property string cmdline: ""
    property real ioRead: -1
    property real ioWrite: -1
    Process {
        id: info
        property int pid: 0     // whose output this is: a late answer for an earlier selection is dropped
        function read() {
            if (!running) {
                pid = panel.sel;
                command = ["sh", "-c", "tr '\\0' ' ' < /proc/$1/cmdline; echo; grep -E '^(read|write)_bytes' /proc/$1/io 2>/dev/null", "sh", String(panel.sel)];
                running = true;
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                if (info.pid !== panel.sel)
                    return;
                const lines = text.split("\n");
                panel.cmdline = lines[0].trim();
                const num = k => { const l = lines.find(x => x.indexOf(k) === 0); return l ? Number(l.split(":")[1]) : -1; };
                panel.ioRead = num("read_bytes");
                panel.ioWrite = num("write_bytes");
            }
        }
    }
    Timer {
        running: panel.sel > 0 && panel.procs.active
        repeat: true
        interval: Stats.interval
        onTriggered: info.read()
    }

    function bytes(b) {
        return b < 0 ? "—" : b >= 1073741824 ? (b / 1073741824).toFixed(1) + " GiB" : b >= 1048576 ? Math.round(b / 1048576) + " MiB" : Math.round(b / 1024) + " KiB";
    }
    readonly property var stateName: ({ R: "running", S: "sleeping", D: "disk wait", T: "stopped", t: "traced", Z: "zombie", I: "idle" })

    // ---- header: count, filter, list / tree, sort
    Item {
        id: head
        x: 12
        width: parent.width - 24
        height: 40

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: "PROCESSES · " + panel.procs.list.length
                color: Theme.dim
                font.pixelSize: Theme.smallSize
                font.letterSpacing: 1.5
            }
            Rectangle {
                width: 220
                height: 22
                color: "transparent"
                border.width: 1
                border.color: filter.activeFocus ? Theme.accent : Theme.muted
                TextInput {
                    id: filter
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.smallSize
                    clip: true
                    Keys.onEscapePressed: { text = ""; panel.forceActiveFocus(); }
                }
                Label {
                    visible: !filter.text
                    anchors.verticalCenter: parent.verticalCenter
                    x: 8
                    text: "filter by name or pid"
                    color: Theme.dim
                    font.pixelSize: Theme.smallSize
                }
            }
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Repeater {
                model: ["list", "tree"]
                Chip {
                    required property string modelData
                    text: modelData
                    toggle: true
                    on: panel.view === modelData
                    onClicked: panel.view = modelData
                }
            }
            Item { width: 12; height: 1 }
            Repeater {
                model: ["cpu", "mem", "name"]
                Chip {
                    required property string modelData
                    text: modelData
                    toggle: true
                    on: panel.sort === modelData
                    onClicked: panel.sort = modelData
                }
            }
        }
    }
    Rectangle { y: head.height; width: parent.width; height: 1; color: Theme.muted }

    // ---- the list
    readonly property real colPid: 64
    readonly property real colUser: 80
    readonly property real colCpu: 64
    readonly property real colMem: 76
    readonly property real colAct: 160

    // process names and command lines are whatever the program set: never read them as rich text
    component Cell: Label {
        textFormat: Text.PlainText
        font.pixelSize: Theme.smallSize
        color: Theme.dim
        elide: Text.ElideRight
    }

    Item {
        id: body
        anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: parent.bottom; topMargin: 1 }

        Item {
            id: listArea
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: detail.visible ? detail.left : parent.right }
            // the name column takes what the fixed columns and the 10px gaps leave
            readonly property real nameW: Math.max(80, width - 24 - 16 - panel.colPid - panel.colUser - panel.colCpu - panel.colMem - panel.colAct - 60)

            Row {
                id: colHead
                x: 12
                height: 24
                spacing: 10
                Item { width: 16; height: 1 }
                Cell { width: listArea.nameW; anchors.verticalCenter: parent.verticalCenter; text: "NAME"; font.letterSpacing: 1.5 }
                Cell { width: panel.colPid; anchors.verticalCenter: parent.verticalCenter; text: "PID"; font.letterSpacing: 1.5 }
                Cell { width: panel.colUser; anchors.verticalCenter: parent.verticalCenter; text: "USER"; font.letterSpacing: 1.5 }
                Cell { width: panel.colCpu; anchors.verticalCenter: parent.verticalCenter; text: "CPU"; horizontalAlignment: Text.AlignRight; font.letterSpacing: 1.5 }
                Cell { width: panel.colMem; anchors.verticalCenter: parent.verticalCenter; text: "MEM"; horizontalAlignment: Text.AlignRight; font.letterSpacing: 1.5 }
                Cell { width: panel.colAct; anchors.verticalCenter: parent.verticalCenter; text: "DEL · SHIFT+DEL"; horizontalAlignment: Text.AlignRight; font.letterSpacing: 1.5 }
            }

            ListView {
                id: list
                anchors { left: parent.left; right: parent.right; top: colHead.bottom; bottom: parent.bottom }
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: rowModel

                delegate: Rectangle {
                    id: row
                    required property int pid
                    required property string name
                    required property string user
                    required property string pstate
                    required property real cpu
                    required property real mem
                    required property string tree
                    readonly property bool isSel: pid === panel.sel
                    readonly property string st: panel.ending[pid] ? panel.endState(pid) : ""

                    width: list.width
                    height: 24
                    color: isSel || hover.hovered ? Theme.alpha(Theme.accent, 0.12) : "transparent"

                    HoverHandler { id: hover }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: { panel.sel = row.isSel ? -1 : row.pid; panel.forceActiveFocus(); }
                    }
                    Rectangle { visible: row.isSel; width: 2; height: parent.height; color: Theme.accent }

                    Row {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10
                        IconImage {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 16
                            source: Quickshell.iconPath(row.name.toLowerCase(), true)
                        }
                        Row {
                            width: listArea.nameW
                            anchors.verticalCenter: parent.verticalCenter
                            clip: true
                            Label { text: row.tree; color: Theme.muted; font.pixelSize: Theme.smallSize }
                            Label {
                                text: row.name
                                textFormat: Text.PlainText
                                font.pixelSize: Theme.smallSize
                                color: row.pstate === "T" ? Theme.warn : row.st ? Theme.dim : Theme.fg
                            }
                        }
                        Cell { width: panel.colPid; anchors.verticalCenter: parent.verticalCenter; text: row.pid }
                        Cell { width: panel.colUser; anchors.verticalCenter: parent.verticalCenter; text: row.user }
                        Cell {
                            width: panel.colCpu
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            text: row.cpu.toFixed(1) + "%"
                            color: Theme.fg
                        }
                        Cell { width: panel.colMem; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: panel.bytes(row.mem) }
                        Row {
                            width: panel.colAct
                            anchors.verticalCenter: parent.verticalCenter
                            layoutDirection: Qt.RightToLeft
                            spacing: 6
                            visible: hover.hovered || row.isSel || row.st !== ""
                            Chip {
                                visible: row.st !== "closing"
                                text: "force kill"
                                danger: true
                                onClicked: panel.send(panel.byPid(row.pid), "KILL")
                            }
                            Chip {
                                visible: row.st === ""
                                text: "end"
                                onClicked: panel.send(panel.byPid(row.pid), "TERM")
                            }
                            Label {
                                visible: row.st !== ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.st === "hang" ? "not responding" : "closing…"
                                color: Theme.warn
                                font.pixelSize: Theme.smallSize
                            }
                        }
                    }
                }
            }
        }

        // ---- detail panel
        Rectangle {
            id: detail
            visible: panel.selected !== null
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
            width: 300
            color: "transparent"
            Rectangle { width: 1; height: parent.height; color: Theme.muted }

            Flickable {
                anchors.fill: parent
                anchors.margins: 12
                anchors.leftMargin: 13
                contentHeight: info2.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: info2
                    width: parent.width
                    spacing: 9
                    readonly property var p: panel.selected || ({ name: "", pid: 0, ppid: 0, user: "", state: "S", cpu: 0, mem: 0, threads: 0, nice: 0, start: 0 })
                    readonly property var parentProc: panel.procs.list.find(x => x.pid === info2.p.ppid) || null

                    Item {
                        width: parent.width
                        height: 22
                        Row {
                            spacing: 8
                            anchors.verticalCenter: parent.verticalCenter
                            IconImage {
                                anchors.verticalCenter: parent.verticalCenter
                                implicitSize: 18
                                source: Quickshell.iconPath(info2.p.name.toLowerCase(), true)
                            }
                            Label { text: info2.p.name; textFormat: Text.PlainText; font.pixelSize: 14 }
                        }
                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: stText.implicitWidth + 12
                                height: 18
                                color: "transparent"
                                border.width: 1
                                border.color: info2.p.state === "R" ? Theme.accent : info2.p.state === "T" ? Theme.warn : Theme.muted
                                Label {
                                    id: stText
                                    anchors.centerIn: parent
                                    text: panel.stateName[info2.p.state] || info2.p.state
                                    font.pixelSize: Theme.smallSize - 1
                                    color: info2.p.state === "R" ? Theme.accent : info2.p.state === "T" ? Theme.warn : Theme.dim
                                }
                            }
                            Label {
                                text: "✕"
                                color: closeMouse.containsMouse ? Theme.fg : Theme.dim
                                MouseArea { id: closeMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: panel.sel = -1 }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: cmdText.implicitHeight + 10
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.muted
                        Label {
                            id: cmdText
                            x: 7
                            y: 5
                            width: parent.width - 14
                            text: panel.cmdline || "[" + info2.p.name + "]"
                            textFormat: Text.PlainText
                            color: Theme.dim
                            font.pixelSize: Theme.smallSize
                            wrapMode: Text.WrapAnywhere
                        }
                    }

                    Grid {
                        width: parent.width
                        columns: 2
                        columnSpacing: 12
                        rowSpacing: 3
                        Repeater {
                            model: [
                                ["pid", String(info2.p.pid)],
                                ["parent", info2.parentProc ? info2.parentProc.name + " · " + info2.p.ppid : String(info2.p.ppid)],
                                ["user", info2.p.user],
                                ["threads", String(info2.p.threads)],
                                ["started", info2.p.start ? Qt.formatDateTime(new Date(info2.p.start * 1000), "ddd HH:mm") : "—"],
                                ["cpu", info2.p.cpu.toFixed(1) + "%"],
                                ["memory", panel.bytes(info2.p.mem)],
                                ["disk read", panel.bytes(panel.ioRead)],
                                ["disk write", panel.bytes(panel.ioWrite)]
                            ].reduce((a, kv) => a.concat(kv), [])
                            Cell {
                                required property string modelData
                                required property int index
                                width: index % 2 ? info2.width - 90 : 78
                                horizontalAlignment: index % 2 ? Text.AlignRight : Text.AlignLeft
                                text: modelData
                                color: index % 2 ? Theme.fg : Theme.dim
                            }
                        }
                    }

                    Cell { text: "CPU · LAST MINUTE"; font.letterSpacing: 1.5 }
                    Area {
                        width: parent.width
                        height: 40
                        values: panel.selHist
                        max: 0
                    }

                    Cell { text: "SIGNAL"; font.letterSpacing: 1.5 }
                    Grid {
                        id: sigGrid
                        width: parent.width
                        columns: 2
                        spacing: 5
                        Repeater {
                            model: [["end", "TERM"], ["force kill", "KILL"],
                                info2.p.state === "T" ? ["resume", "CONT"] : ["pause", "STOP"], ["reload", "HUP"], ["interrupt", "INT"]]
                            Chip {
                                required property var modelData
                                width: (sigGrid.width - sigGrid.spacing) / 2
                                text: modelData[0]
                                hint: modelData[1]
                                danger: modelData[1] === "KILL"
                                onClicked: panel.send(panel.selected, modelData[1])
                            }
                        }
                    }

                    Cell { text: "PRIORITY"; font.letterSpacing: 1.5 }
                    Row {
                        spacing: 8
                        Cell { anchors.verticalCenter: parent.verticalCenter; text: "nice" }
                        Chip { text: "−"; onClicked: panel.renice(panel.selected, -1) }
                        Label { anchors.verticalCenter: parent.verticalCenter; width: 24; horizontalAlignment: Text.AlignHCenter; text: info2.p.nice; font.pixelSize: Theme.smallSize }
                        Chip { text: "+"; onClicked: panel.renice(panel.selected, 1) }
                        Cell { anchors.verticalCenter: parent.verticalCenter; text: info2.p.nice < 0 ? "higher" : info2.p.nice > 0 ? "lower" : "normal" }
                    }
                }
            }
        }
    }
}
