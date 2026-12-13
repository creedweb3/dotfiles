import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../common"

// The system monitor on SUPER+Esc, in place of btop (btop stays installed as the fallback for a
// text console or SSH, themed to match). A normal window titled "rice-sysmon": hyprland.lua sends it
// to special:sysmon, and scripts/rice-special opens it the first time with
// `qs -c rice ipc call sysmon open`, then shows and hides the special workspace.
// It reads only while special:sysmon is on screen (Stats.sysmon); hidden, it costs nothing.
//   top      cpu (history, per thread, load, uptime, clock) and gpu (history, clock, power, fan, vram)
//   tiles    cpu / gpu temperature, memory (used, cache, free, swap), memory temperature (or swap
//            when there is no DIMM sensor), download, upload, / and /home (use, read / write)
//   bottom   the task manager (ProcPanel.qml)
// Graphs follow Settings > Graphs (Area.qml).
Scope {
    id: root

    property bool open: false
    property bool shown: false       // special:sysmon is on screen

    IpcHandler {
        target: "sysmon"
        // rice-special calls this only when no sysmon window exists: start a fresh one, even if a
        // window closed from Hyprland left `open` set
        function open(): void { root.open = false; root.open = true }
        function close(): void { root.open = false }
    }

    // Hyprland's activespecial event: "special:sysmon,DP-1" when it shows, ",DP-1" when hidden
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activespecial")
                root.shown = root.open && event.data.split(",")[0] === "special:sysmon";
        }
    }
    onOpenChanged: if (!open) shown = false
    Binding {
        target: Stats
        property: "sysmon"
        value: root.shown
    }

    // ---- history the shared Stats does not keep (it keeps cpu and download)
    readonly property int histLength: 60
    property var gpuHist: []
    property var cpuTempHist: []
    property var gpuTempHist: []
    property var memHist: []
    property var upHist: []
    property var dimmTempHist: []
    property var io: ({})            // mount -> { read: [MB/s], write: [MB/s] }
    property int dimmTemp: -1

    function push(list, v) {
        const out = list.concat([v]);
        return out.length > histLength ? out.slice(out.length - histLength) : out;
    }
    function stats(list) {
        if (!list.length)
            return "";
        const avg = Math.round(list.reduce((a, b) => a + b, 0) / list.length);
        return "min " + Math.round(Math.min(...list)) + "% · avg " + avg + "% · peak " + Math.round(Math.max(...list)) + "%";
    }
    function last(list) {
        return list.length ? list[list.length - 1] : 0;
    }

    Timer {
        running: root.shown
        repeat: true
        interval: Stats.interval
        onTriggered: {
            root.gpuHist = root.push(root.gpuHist, Stats.gpu);
            root.cpuTempHist = root.push(root.cpuTempHist, Math.max(0, Stats.cpuTemp));
            root.gpuTempHist = root.push(root.gpuTempHist, Math.max(0, Stats.gpuTemp));
            root.memHist = root.push(root.memHist, Stats.memUsed);
            root.upHist = root.push(root.upHist, Stats.up);
            if (dimmFile.path) {
                dimmFile.reload();
                root.dimmTempHist = root.push(root.dimmTempHist, Math.max(0, root.dimmTemp));
            }
            diskstats.reload();
        }
    }

    // memory temperature: a DIMM sensor (jc42 on DDR4, spd5118 on DDR5), if the board exposes one
    FileView {
        id: dimmFile
        printErrors: false
        onLoaded: root.dimmTemp = Math.round(parseInt(text()) / 1000)
    }
    Process {
        running: true
        command: ["sh", "-c", "for d in /sys/class/hwmon/hwmon*; do case $(cat $d/name) in jc42|spd5118) echo $d/temp1_input; exit;; esac; done"]
        stdout: StdioCollector {
            onStreamFinished: dimmFile.path = text.trim()
        }
    }

    // disk read / write: /proc/diskstats sectors (512 bytes) for the device under / and /home
    // (a btrfs source reads /dev/x[/@home]: the subvolume is cut off)
    property var devOf: ({})          // mount -> kernel device name (nvme0n1p2, dm-0)
    property var lastSectors: ({})    // device -> { r, w, t }
    Process {
        running: true
        command: ["sh", "-c", "for m in / /home; do d=$(findmnt -rnvo SOURCE --target \"$m\" 2>/dev/null) && d=${d%%[[]*} && echo \"$m $(basename \"$(readlink -f \"$d\")\")\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const map = {};
                for (const l of text.trim().split("\n")) {
                    const f = l.split(" ");
                    if (f.length === 2)
                        map[f[0]] = f[1];
                }
                root.devOf = map;
            }
        }
    }
    FileView {
        id: diskstats
        path: "/proc/diskstats"
        onLoaded: {
            const now = Date.now() / 1000, sectors = {};
            for (const l of text().split("\n")) {
                const f = l.trim().split(/\s+/);
                if (f.length > 9)
                    sectors[f[2]] = { r: Number(f[5]), w: Number(f[9]), t: now };
            }
            const next = Object.assign({}, root.io);
            for (const mount in root.devOf) {
                const dev = root.devOf[mount], s = sectors[dev], before = root.lastSectors[dev];
                if (!s)
                    continue;
                const dt = before ? s.t - before.t : 0;
                const rate = k => dt > 0 ? Math.max(0, (s[k] - before[k]) * 512 / dt / 1e6) : 0;
                const h = next[mount] || { read: [], write: [] };
                next[mount] = { read: root.push(h.read, rate("r")), write: root.push(h.write, rate("w")) };
            }
            root.lastSectors = sectors;
            root.io = next;
        }
    }

    Procs {
        id: procReader
        active: root.shown
    }

    LazyLoader {
        active: root.open

        FloatingWindow {
            id: win
            title: "rice-sysmon"
            visible: true
            color: Theme.glass
            implicitWidth: 1400
            implicitHeight: 860
            // closed from Hyprland (SUPER+Q): the next SUPER+Esc opens it again
            onVisibleChanged: if (!visible) root.open = false

            Item {
                id: page
                anchors.fill: parent
                anchors.margins: Theme.padOut
                readonly property real gap: Theme.cardGap
                readonly property real w4: (width - gap * 3) / 4
                readonly property real w2: w4 * 2 + gap

                component Meter: Rectangle {
                    property real pc: 0
                    width: parent.width
                    height: 6
                    color: Theme.alpha(Theme.muted, 0.7)
                    GraphFill {
                        width: parent.width * Math.max(0, Math.min(100, parent.pc)) / 100
                        height: parent.height
                    }
                }
                component Note: Label {
                    font.pixelSize: Theme.smallSize
                    color: Theme.dim
                    elide: Text.ElideRight
                }

                Column {
                    id: tiles
                    width: parent.width
                    spacing: page.gap

                    Row {
                        spacing: page.gap
                        Tile {
                            width: page.w2
                            height: 196
                            wide: true
                            title: "cpu" + (Stats.cpuName ? " · " + Stats.cpuName : "") + (Stats.threads ? " · " + Stats.threads + " threads" : "")
                            value: Stats.cpu
                            unit: "%"
                            note: root.stats(Stats.cpuHist) + " · load " + Stats.load + " · up " + Stats.fmtUptime(Stats.uptime)
                                + (Stats.coreMHz.length ? " · " + (Math.max(...Stats.coreMHz) / 1000).toFixed(1) + " GHz" : "")
                            Column {
                                anchors.fill: parent
                                spacing: 6
                                Area {
                                    width: parent.width
                                    height: parent.height - coreRow.height - 6
                                    values: Stats.cpuHist
                                }
                                // one bar per thread, as the quick panel's system tab
                                Row {
                                    id: coreRow
                                    width: parent.width
                                    height: 18
                                    spacing: 2
                                    Repeater {
                                        model: Stats.cores
                                        Rectangle {
                                            required property var modelData
                                            width: Math.max(1, (coreRow.width - coreRow.spacing * (Stats.cores.length - 1)) / Math.max(1, Stats.cores.length))
                                            height: coreRow.height
                                            color: Theme.alpha(Theme.muted, 0.5)
                                            GraphFill {
                                                vertical: true
                                                anchors.bottom: parent.bottom
                                                width: parent.width
                                                height: Math.max(1, parent.height * Math.min(100, parent.modelData) / 100)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        Tile {
                            width: page.w2
                            height: 196
                            wide: true
                            title: "gpu" + (Stats.gpuName ? " · " + Stats.gpuName : "")
                            value: Stats.hasGpu ? Stats.gpu : ""
                            unit: "%"
                            note: !Stats.hasGpu ? "no gpu found (nvidia-smi or amdgpu)" : root.stats(root.gpuHist)
                                + (Stats.gpuClock >= 0 ? " · " + Stats.gpuClock + " MHz" : "")
                                + (Stats.gpuPower >= 0 ? " · " + Math.round(Stats.gpuPower) + (Stats.gpuPowerMax > 0 ? " / " + Math.round(Stats.gpuPowerMax) : "") + " W" : "")
                                + (Stats.gpuFan >= 0 ? " · fan " + Stats.gpuFan + "%" : "")
                            Column {
                                anchors.fill: parent
                                spacing: 6
                                visible: Stats.hasGpu
                                Area {
                                    width: parent.width
                                    height: parent.height - vram.height - 6
                                    values: root.gpuHist
                                }
                                Column {
                                    id: vram
                                    width: parent.width
                                    spacing: 4
                                    Note { text: "vram " + Stats.vramUsed.toFixed(1) + " / " + Stats.vramTotal.toFixed(1) + " GiB" }
                                    Meter { height: 3; pc: Stats.vramTotal > 0 ? Stats.vramUsed / Stats.vramTotal * 100 : 0 }
                                }
                            }
                        }
                    }

                    Row {
                        spacing: page.gap
                        Tile {
                            width: page.w4
                            height: 136
                            title: "cpu temp"
                            value: Stats.cpuTemp >= 0 ? Stats.cpuTemp : "—"
                            unit: "°C"
                            note: root.cpuTempHist.length ? "peak " + Math.max(...root.cpuTempHist) + "°C" : ""
                            Area { anchors.fill: parent; values: root.cpuTempHist.map(t => t - 30); max: 70 }
                        }
                        Tile {
                            width: page.w4
                            height: 136
                            title: "gpu temp"
                            value: Stats.gpuTemp >= 0 ? Stats.gpuTemp : "—"
                            unit: "°C"
                            note: root.gpuTempHist.length ? "peak " + Math.max(...root.gpuTempHist) + "°C" : ""
                            Area { anchors.fill: parent; values: root.gpuTempHist.map(t => t - 30); max: 70 }
                        }
                        Tile {
                            width: page.w4
                            height: 136
                            title: "memory"
                            value: Stats.memUsed.toFixed(1)
                            unit: "GiB used"
                            note: "cache " + Stats.memCache.toFixed(1) + " · free " + Math.max(0, Stats.memTotal - Stats.memUsed - Stats.memCache).toFixed(1) + " · of " + Stats.memTotal.toFixed(1)
                            Column {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                spacing: 4
                                // used, then cache, on one track
                                Rectangle {
                                    width: parent.width
                                    height: 6
                                    color: Theme.alpha(Theme.muted, 0.7)
                                    Row {
                                        height: parent.height
                                        GraphFill {
                                            width: Stats.memTotal > 0 ? parent.parent.width * Stats.memUsed / Stats.memTotal : 0
                                            height: parent.height
                                        }
                                        Rectangle {
                                            width: Stats.memTotal > 0 ? parent.parent.width * Math.min(Stats.memCache, Stats.memTotal - Stats.memUsed) / Stats.memTotal : 0
                                            height: parent.height
                                            color: Theme.alpha(Theme.accent, 0.35)
                                        }
                                    }
                                }
                                Note { visible: Stats.swapTotal > 0; text: "swap " + Stats.swapUsed.toFixed(1) + " / " + Stats.swapTotal.toFixed(1) + " GiB" + (Stats.swapRam > 0.05 ? " · " + Stats.swapRam.toFixed(1) + " GiB of RAM, compressed" : "") }
                                Meter { visible: Stats.swapTotal > 0; height: 3; pc: Stats.swapUsed / Math.max(0.001, Stats.swapTotal) * 100 }
                            }
                        }
                        Tile {
                            width: page.w4
                            height: 136
                            // memory temperature when a DIMM sensor exists, else swap on its own
                            title: dimmFile.path ? "memory temp" : "swap"
                            value: dimmFile.path ? (root.dimmTemp >= 0 ? root.dimmTemp : "—") : Stats.swapUsed.toFixed(1)
                            unit: dimmFile.path ? "°C" : "GiB"
                            note: dimmFile.path ? "dimm sensor" : (Stats.swapTotal > 0 ? "of " + Stats.swapTotal.toFixed(1) + " GiB" : "no swap")
                            Area {
                                visible: dimmFile.path !== ""
                                anchors.fill: parent
                                values: root.dimmTempHist.map(t => t - 25)
                                max: 40
                            }
                            Meter {
                                visible: dimmFile.path === "" && Stats.swapTotal > 0
                                anchors.bottom: parent.bottom
                                pc: Stats.swapUsed / Math.max(0.001, Stats.swapTotal) * 100
                            }
                        }
                    }

                    Row {
                        spacing: page.gap
                        Tile {
                            width: page.w4
                            height: 136
                            title: "down"
                            value: Stats.rateParts(Stats.down)[0]
                            unit: Stats.rateParts(Stats.down)[1]
                            note: Stats.netHist.length ? "peak " + Stats.rate(Math.max(...Stats.netHist)) : ""
                            Area { anchors.fill: parent; values: Stats.netHist; max: Stats.rateTop(Stats.netHist) }
                        }
                        Tile {
                            width: page.w4
                            height: 136
                            title: "up"
                            value: Stats.rateParts(Stats.up)[0]
                            unit: Stats.rateParts(Stats.up)[1]
                            note: root.upHist.length ? "peak " + Stats.rate(Math.max(...root.upHist)) : ""
                            Area { anchors.fill: parent; values: root.upHist; max: Stats.rateTop(root.upHist) }
                        }
                        Repeater {
                            // / and /home (one tile each; a single tile when they are the same disk)
                            model: Stats.disks.slice(0, 2)
                            Tile {
                                id: disk
                                required property var modelData
                                readonly property var d: modelData
                                readonly property var h: d ? (root.io[d.mount] || { read: [], write: [] }) : { read: [], write: [] }
                                width: page.w4
                                height: 136
                                title: d ? d.mount + (root.devOf[d.mount] ? " · " + root.devOf[d.mount] : "") : ""
                                value: d && d.size > 0 ? Math.round(d.used / d.size * 100) : ""
                                unit: "%"
                                note: d ? Math.round(d.size - d.used) + " GiB free" : ""
                                Column {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    spacing: 4
                                    Meter { pc: disk.d && disk.d.size > 0 ? disk.d.used / disk.d.size * 100 : 0 }
                                    Row {
                                        width: parent.width
                                        spacing: 6
                                        Note { id: rd; text: "r " + Stats.rate(root.last(disk.h.read)) }
                                        Area {
                                            id: ioGraph
                                            width: parent.width - rd.width - wr.width - 12
                                            height: 16
                                            values: disk.h.read.map((r, i) => r + (disk.h.write[i] || 0))
                                            max: Stats.rateTop(ioGraph.values)
                                        }
                                        Note { id: wr; text: "w " + Stats.rate(root.last(disk.h.write)) }
                                    }
                                }
                            }
                        }
                    }
                }

                ProcPanel {
                    id: procPanel
                    procs: procReader
                    anchors { left: parent.left; right: parent.right; top: tiles.bottom; bottom: parent.bottom; topMargin: page.gap }
                    Component.onCompleted: forceActiveFocus()
                }
            }
        }
    }
}
