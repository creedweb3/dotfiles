import QtQuick
import Quickshell
import Quickshell.Io
import "../common"

// The sysmon's process list: every /proc/<pid>/stat in one `cat`, and `ps` for the owners.
// CPU % is the change in user + system time since the last read, as a share of all threads
// (btop's default); this assumes the usual 100 clock ticks a second and 4 KiB pages.
// Kernel threads (kthreadd, pid 2, and its children) are left out. Reads only while `active`.
Item {
    id: root

    property bool active: false
    // [{ pid, ppid, name, user, state, cpu, mem (bytes), threads, nice, start (epoch s) }]
    property var list: []
    readonly property string me: Quickshell.env("USER")

    property var lastTicks: ({})
    property real lastT: 0

    function parse(text) {
        const parts = text.split("@@\n");
        const owner = {};
        for (const l of (parts[1] || "").split("\n")) {
            const f = l.trim().split(/\s+/);
            if (f.length === 2)
                owner[f[0]] = f[1];
        }
        // no thread count yet (cpuinfo not read): no fair share, so this read only sets the baseline
        const now = Date.now() / 1000, dt = lastT > 0 && Stats.threads > 0 ? now - lastT : 0;
        const threads = Math.max(1, Stats.threads), boot = now - Stats.uptime;
        const ticks = {}, out = [];
        for (const l of parts[0].split("\n")) {
            // the name sits in brackets and may hold spaces or brackets itself: cut at the last ")"
            const o = l.indexOf("("), c = l.lastIndexOf(")");
            if (o < 0 || c < o)
                continue;
            const pid = parseInt(l.slice(0, o)), f = l.slice(c + 2).split(" ");
            const ppid = parseInt(f[1]);
            if (pid === 2 || ppid === 2)
                continue;
            const t = Number(f[11]) + Number(f[12]);
            ticks[pid] = t;
            const before = lastTicks[pid];
            out.push({
                pid: pid,
                ppid: ppid,
                name: l.slice(o + 1, c),
                user: owner[pid] || "?",
                state: f[0],
                cpu: dt > 0 && before !== undefined ? Math.max(0, (t - before) / 100 / dt / threads * 100) : 0,
                mem: Number(f[21]) * 4096,
                threads: Number(f[17]),
                nice: Number(f[16]),
                start: boot + Number(f[19]) / 100
            });
        }
        lastTicks = ticks;
        lastT = now;
        list = out;
    }

    Process {
        id: reader
        command: ["sh", "-c", "cat /proc/[0-9]*/stat 2>/dev/null; echo @@; ps -eo pid=,user:32="]
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
    }

    Timer {
        running: root.active
        repeat: true
        triggeredOnStart: true
        interval: Stats.interval
        onTriggered: if (!reader.running) reader.running = true
    }
    onActiveChanged: if (!active) lastT = 0   // the first read after a pause has no fair interval
}
