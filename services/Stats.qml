pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property bool enabled: BarLayout.has("stats") && !GameMode.sleeping
    readonly property bool detailed: Ui.open === "stats"
    readonly property int historySize: 60

    property real cpu: 0
    property real cpuTemp: 0
    property real cpuGhz: 0
    property list<real> cores: []

    property real gpu: 0
    property real gpuTemp: 0
    property real vramUsedGb: 0
    property real vramTotalGb: 0
    property real gpuWatts: 0
    property real gpuMhz: 0

    property real ramUsedGb: 0
    property real ramTotalGb: 0
    readonly property real ram: ramTotalGb > 0 ? 100 * ramUsedGb / ramTotalGb : 0
    property real swapUsedGb: 0

    property list<real> cpuHistory: []
    property list<real> gpuHistory: []
    property list<real> ramHistory: []

    // Busiest apps while the stats card is open: [{ name, cpu (% of whole PC), memMb }]
    property var topApps: []

    property var _prev: null
    property string _k10: ""
    property bool _ready: false

    FileView { id: statFile; path: "/proc/stat"; blockLoading: true }
    FileView { id: memFile; path: "/proc/meminfo"; blockLoading: true }
    FileView { id: infoFile; path: "/proc/cpuinfo"; blockLoading: true }
    FileView { id: tempFile; path: root._k10 ? root._k10 + "/temp1_input" : ""; blockLoading: true }

    // Showcase recordings (tools/showcase): calm, plausible numbers instead of whatever
    // the recording machine happens to be doing. Never set in normal use.
    readonly property bool demo: Quickshell.env("OBELISK_DEMO_STATS") === "1"
    function demoValues() {
        const t = Date.now() / 1000;
        cpu = 7 + 3 * Math.sin(t / 3.1) + 2 * Math.sin(t / 1.3);
        cpuTemp = 46 + Math.sin(t / 7);
        gpu = 5 + 2 * Math.sin(t / 2.3);
        gpuTemp = 41 + Math.sin(t / 9);
        ramUsedGb = Math.min(ramUsedGb, 9.4 + 0.1 * Math.sin(t / 11));
        swapUsedGb = 0;
        cores = cores.map((c, i) => 4 + 6 * Math.abs(Math.sin(t / (1.7 + i * 0.37))));
    }

    function push(list, v) {
        const a = list.slice(Math.max(0, list.length - historySize + 1));
        a.push(v);
        return a;
    }

    function sample() {
        statFile.reload();
        const now = {};
        for (const line of statFile.text().split("\n")) {
            if (!line.startsWith("cpu")) break;
            const parts = line.trim().split(/\s+/);
            const f = parts.slice(1).map(Number);
            now[parts[0]] = { idle: f[3] + f[4], total: f.reduce((a, b) => a + b, 0) };
        }
        if (_prev) {
            const load = k => {
                const dt = now[k].total - _prev[k].total;
                return dt > 0 ? 100 * (1 - (now[k].idle - _prev[k].idle) / dt) : 0;
            };
            cpu = load("cpu");
            const c = [];
            for (let i = 0; now["cpu" + i] && _prev["cpu" + i]; i++) c.push(load("cpu" + i));
            cores = c;
            _ready = true;
        }
        _prev = now;

        memFile.reload();
        const m = memFile.text();
        const kb = k => Number((m.match(new RegExp("^" + k + ":\\s+(\\d+)", "m")) || [0, 0])[1]);
        ramTotalGb = kb("MemTotal") / 1048576;
        ramUsedGb = (kb("MemTotal") - kb("MemAvailable")) / 1048576;
        swapUsedGb = (kb("SwapTotal") - kb("SwapFree")) / 1048576;

        if (_k10) {
            tempFile.reload();
            cpuTemp = Number(tempFile.text()) / 1000;
        }

        if (detailed) {
            infoFile.reload();
            const mhz = (infoFile.text().match(/^cpu MHz\s*:\s*([\d.]+)/gm) || []).map(l => Number(l.split(":")[1]));
            cpuGhz = mhz.length ? Math.max(...mhz) / 1000 : 0;
        }

        if (demo) demoValues();
        if (_ready) {
            cpuHistory = push(cpuHistory, cpu);
            gpuHistory = push(gpuHistory, gpu);
            ramHistory = push(ramHistory, ram);
        }
    }

    Timer {
        id: tick
        interval: 2000
        repeat: true
        running: root.enabled
        triggeredOnStart: true
        onTriggered: root.sample()
    }

    Timer {
        interval: 400
        running: root.enabled && root._prev !== null && !root._ready
        onTriggered: root.sample()
    }

    onDetailedChanged: if (detailed && enabled) sample()

    Timer {
        interval: 2500
        repeat: true
        triggeredOnStart: true
        running: root.detailed && root.enabled
        onTriggered: if (!topProc.running) topProc.running = true
    }
    // Process names cut short or made for machines, as the app they belong to.
    function appName(proc, running) {
        if (/^(kworker|ksoftirqd|migration|rcu|irq\/|kswapd|kcompactd|nvidia-|nv_|btrfs|jbd2|kthreadd|khugepaged|ksmd|kdmflush)/.test(proc)) return "Linux system";
        if (/^(Isolated |Web Content|WebExtensions|Privileged Cont|RDD Process|Socket Process|Utility Process|GeckoMain)/.test(proc)) return running["zen-bin"] ? "Zen Browser" : running["firefox"] ? "Firefox" : "Web browser";
        const known = ({ "zen-bin": "Zen Browser", qs: "Obelisk desktop", quickshell: "Obelisk desktop", kwin_wayland: "Windows and effects",
                         Xwayland: "Windows and effects", WebKitWebProces: "Web pages inside apps", WebKitNetworkPr: "Web pages inside apps",
                         pipewire: "Sound", "pipewire-pulse": "Sound", wireplumber: "Sound", python: "Python scripts", python3: "Python scripts" })[proc];
        return known ?? DesktopEntries.heuristicLookup(proc)?.name ?? proc.charAt(0).toUpperCase() + proc.slice(1);
    }
    Process {
        id: topProc
        environment: ({ LC_ALL: "C" })
        command: ["top", "-b", "-n", "2", "-d", "0.6", "-o", "%CPU", "-w", "512"]
        stdout: StdioCollector {
            onStreamFinished: {
                const blocks = text.split(/^top - /m);
                const last = blocks[blocks.length - 1].split("\n");
                const h = last.findIndex(l => /^\s*PID\s/.test(l));
                if (h < 0) return;
                const unit = s => { const n = parseFloat(s); return s.endsWith("g") ? n * 1024 : s.endsWith("m") ? n : n / 1024; };
                const byName = {}, running = {};
                const rows = last.slice(h + 1).map(l => l.trim().split(/\s+/)).filter(f => f.length >= 12);
                for (const f of rows) running[f[11]] = true;
                for (const f of rows) {
                    const name = root.appName(f.slice(11).join(" "), running);
                    const e = byName[name] || (byName[name] = { name: name, cpu: 0, memMb: 0 });
                    e.cpu += parseFloat(f[8]) || 0;
                    e.memMb += unit(f[5]);
                }
                const threads = Math.max(1, root.cores.length);
                root.topApps = Object.values(byName)
                    .map(e => ({ name: e.name, cpu: e.cpu / threads, memMb: e.memMb }))
                    .sort((a, b) => b.cpu - a.cpu || b.memMb - a.memMb)
                    .slice(0, 5);
            }
        }
    }

    Process {
        command: ["sh", "-c", "for h in /sys/class/hwmon/hwmon*; do [ \"$(cat $h/name)\" = k10temp ] && echo $h && break; done"]
        running: true
        stdout: StdioCollector { onStreamFinished: root._k10 = text.trim() }
    }

    Process {
        command: ["nvidia-smi", "--query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total,power.draw,clocks.gr", "--format=csv,noheader,nounits", "-lms", "2000"]
        running: root.enabled
        stdout: SplitParser {
            onRead: line => {
                const v = line.split(",").map(s => Number(s.trim()));
                if (v.length < 6 || isNaN(v[0])) return;
                root.gpu = v[0];
                root.gpuTemp = v[1];
                root.vramUsedGb = v[2] / 1024;
                root.vramTotalGb = v[3] / 1024;
                root.gpuWatts = v[4];
                root.gpuMhz = v[5];
                if (root.demo) root.demoValues();
            }
        }
    }
}
