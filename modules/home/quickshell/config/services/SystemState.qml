pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import "../theme"

Scope {
    id: root

    // --- UI Surface Visibility State ---
    property bool directorOpen: false
    property bool directorFocusSearch: false
    property bool wheelOpen: false
    property bool calendarOpen: false
    property bool wallpaperOpen: false
    property bool barVisible: true
    property bool edgeRulersVisible: true

    // --- Optical OSD State ---
    property bool osdVisible: false
    property string osdKind: "volume"       // "volume" | "mic" | "brightness" | "power"
    property string osdLabel: "AUDIO // OUT"
    property string osdSubtext: ""
    property real osdValue: 0.0             // 0.0 .. 1.0
    property bool osdMuted: false
    property bool _audioBootReady: false

    // --- Telemetry State ---
    property real cpuPercent: 0.0
    property real gpuPercent: 0.0
    property bool hasGpu: false
    property real memPercent: 0.0
    property string memDetail: "0.0 / 0.0G"
    property real diskPercent: 0.0
    property string diskDetail: "0%"
    property string hostname: "NIXOS"
    property string uptimeText: "0H 00M"
    property string kernelText: ""
    property string kbLayout: "US"
    property string netLabel: "OFFLINE"
    property bool netConnected: false
    property string powerProfile: "balanced"
    property real brightness: 1.0
    property bool hasBrightness: false

    // Sync Hyprland active window border gradient on startup and whenever OPTIC palette changes
    Component.onCompleted: {
        Quickshell.execDetached(["hyprctl", "keyword", "general:col.active_border", Theme.hyprBorderSpec]);
    }

    Connections {
        target: Theme
        function onAccentModeChanged() {
            Quickshell.execDetached(["hyprctl", "keyword", "general:col.active_border", Theme.hyprBorderSpec]);
        }
    }

    // --- CPU delta state ---
    property double _prevCpuTotal: 0
    property double _prevCpuIdle: 0

    // --- System Clock ---
    SystemClock {
        id: sysClock
        precision: SystemClock.Seconds
    }

    readonly property string timeHMS: Qt.formatDateTime(sysClock.date, "HH:mm:ss")
    readonly property string timeHM: Qt.formatDateTime(sysClock.date, "HH:mm")
    readonly property string dateUpper: Qt.formatDateTime(sysClock.date, "ddd // dd MMM yyyy").toUpperCase()
    readonly property string dateShort: Qt.formatDateTime(sysClock.date, "MM.dd")

    // --- PipeWire Audio ---
    PwObjectTracker {
        objects: {
            var list = [];
            if (Pipewire.defaultAudioSink) list.push(Pipewire.defaultAudioSink);
            if (Pipewire.defaultAudioSource) list.push(Pipewire.defaultAudioSource);
            return list;
        }
    }

    readonly property var sinkAudio: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.audio : null
    readonly property var sourceAudio: Pipewire.defaultAudioSource ? Pipewire.defaultAudioSource.audio : null
    readonly property real volume: sinkAudio ? Math.max(0, Math.min(1.5, sinkAudio.volume)) : 0
    readonly property bool muted: sinkAudio ? sinkAudio.muted : false
    readonly property bool micMuted: sourceAudio ? sourceAudio.muted : false

    onVolumeChanged: {
        if (_audioBootReady) {
            showOsd("volume", "AUDIO // OUTPUT", Math.round(volume * 100) + "%", Math.min(1, volume), muted);
        }
    }

    onMutedChanged: {
        if (_audioBootReady) {
            showOsd("volume", muted ? "AUDIO // MUTED" : "AUDIO // OUTPUT", muted ? "MUTED" : Math.round(volume * 100) + "%", Math.min(1, volume), muted);
        }
    }

    Timer {
        id: bootGraceTimer
        interval: 1500
        running: true
        repeat: false
        onTriggered: root._audioBootReady = true
    }

    // --- Battery (UPower) ---
    readonly property var batteryDev: UPower.displayDevice
    readonly property bool hasBattery: batteryDev !== null && batteryDev.ready && batteryDev.isLaptopBattery
    readonly property real batteryPercent: hasBattery ? batteryDev.percentage : 1.0
    readonly property bool batteryCharging: hasBattery && (batteryDev.state === UPowerDeviceState.Charging || batteryDev.state === UPowerDeviceState.FullyCharged)

    // --- Media (MPRIS) ---
    readonly property var activePlayer: {
        var list = Mpris.players.values;
        if (!list || list.length === 0) return null;
        for (var i = 0; i < list.length; i++) {
            if (list[i].isPlaying) return list[i];
        }
        for (var j = 0; j < list.length; j++) {
            if (list[j].trackTitle && list[j].trackTitle.length > 0) return list[j];
        }
        return list[0];
    }

    readonly property bool hasMedia: activePlayer !== null && ((activePlayer.trackTitle || "").length > 0)
    readonly property string mediaTitle: activePlayer ? (activePlayer.trackTitle || "STANDBY") : "STANDBY"
    readonly property string mediaArtist: activePlayer ? (activePlayer.trackArtist || activePlayer.identity || "") : ""
    readonly property string mediaArt: activePlayer ? (activePlayer.trackArtUrl || "") : ""
    readonly property bool mediaPlaying: activePlayer ? activePlayer.isPlaying : false

    // --- Active Hyprland State Helpers ---
    readonly property int activeWorkspaceId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    readonly property string activeWindowTitle: {
        var tl = Hyprland.activeToplevel;
        if (!tl) return "DESKTOP // STANDBY";
        var t = (tl.title || "").trim();
        return t.length > 0 ? t : "DESKTOP // STANDBY";
    }

    // Listen for keyboard layout switches on Hyprland event socket
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activelayout") {
                var parts = event.data.split(",");
                var layoutName = parts.length > 1 ? parts[1].trim() : event.data.trim();
                root.kbLayout = layoutName.toLowerCase().indexOf("french") !== -1 ? "FR" : "US";
            }
        }
    }

    // --- OSD Auto-Hide Timer ---
    Timer {
        id: osdHideTimer
        interval: 1650
        repeat: false
        onTriggered: root.osdVisible = false
    }

    function showOsd(kind, label, subtext, value, isMuted) {
        osdKind = kind;
        osdLabel = label;
        osdSubtext = subtext;
        osdValue = Math.max(0, Math.min(1, value));
        osdMuted = !!isMuted;
        osdVisible = true;
        osdHideTimer.restart();
    }

    // --- Surface Control Actions + Hyprland Focus Restoration ---
    property string _savedWindowAddress: ""
    property bool _skipFocusRestore: false

    function _captureFocusIfNeeded() {
        // Only capture before the first overlay opens (preserve original app if switching between overlays)
        if (!directorOpen && !wheelOpen && !calendarOpen && !wallpaperOpen) {
            var tl = Hyprland.activeToplevel;
            var addr = (tl && tl.address) ? String(tl.address).trim() : "";
            if (addr.length > 0 && addr.indexOf("0x") !== 0) {
                addr = "0x" + addr;
            }
            _savedWindowAddress = addr;
            _skipFocusRestore = false;
        }
    }

    function restoreFocusTarget() {
        if (_skipFocusRestore) return;
        if (directorOpen || wheelOpen || calendarOpen || wallpaperOpen) return;
        if (_savedWindowAddress.length > 0) {
            Quickshell.execDetached(["hyprctl", "dispatch", "focuswindow", "address:" + _savedWindowAddress]);
        }
    }

    Timer {
        id: focusRestoreTimer
        interval: 45
        repeat: false
        onTriggered: root.restoreFocusTarget()
    }

    function openDirector(focusSearch) {
        _captureFocusIfNeeded();
        wheelOpen = false;
        calendarOpen = false;
        wallpaperOpen = false;
        directorFocusSearch = !!focusSearch;
        directorOpen = true;
    }

    function closeDirector(skipRestore) {
        _skipFocusRestore = !!skipRestore;
        directorOpen = false;
        directorFocusSearch = false;
        if (!_skipFocusRestore) {
            restoreFocusTarget();
            focusRestoreTimer.restart();
        }
    }

    function toggleDirector(focusSearch) {
        if (directorOpen) {
            closeDirector(false);
        } else {
            openDirector(focusSearch);
        }
    }

    function toggleWheel() {
        if (wheelOpen) {
            closeWheel(false);
        } else {
            _captureFocusIfNeeded();
            directorOpen = false;
            calendarOpen = false;
            wallpaperOpen = false;
            wheelOpen = true;
        }
    }

    function closeWheel(skipRestore) {
        _skipFocusRestore = !!skipRestore;
        wheelOpen = false;
        if (!_skipFocusRestore) {
            restoreFocusTarget();
            focusRestoreTimer.restart();
        }
    }

    function toggleCalendar() {
        if (calendarOpen) {
            closeCalendar(false);
        } else {
            _captureFocusIfNeeded();
            directorOpen = false;
            wheelOpen = false;
            wallpaperOpen = false;
            calendarOpen = true;
        }
    }

    function closeCalendar(skipRestore) {
        _skipFocusRestore = !!skipRestore;
        calendarOpen = false;
        if (!_skipFocusRestore) {
            restoreFocusTarget();
            focusRestoreTimer.restart();
        }
    }

    function toggleWallpapers() {
        if (wallpaperOpen) {
            closeWallpapers(false);
        } else {
            _captureFocusIfNeeded();
            directorOpen = false;
            wheelOpen = false;
            calendarOpen = false;
            wallpaperOpen = true;
        }
    }

    function closeWallpapers(skipRestore) {
        _skipFocusRestore = !!skipRestore;
        wallpaperOpen = false;
        if (!_skipFocusRestore) {
            restoreFocusTarget();
            focusRestoreTimer.restart();
        }
    }

    // --- Audio / Brightness / Power Actions ---
    function adjustVolume(deltaPercent) {
        if (!sinkAudio) return;
        var next = Math.max(0.0, Math.min(1.0, sinkAudio.volume + (deltaPercent / 100.0)));
        sinkAudio.volume = next;
        if (sinkAudio.muted && deltaPercent > 0) {
            sinkAudio.muted = false;
        }
        showOsd("volume", "AUDIO // OUTPUT", Math.round(next * 100) + "%", next, sinkAudio.muted);
    }

    function toggleMute() {
        if (!sinkAudio) return;
        sinkAudio.muted = !sinkAudio.muted;
        showOsd("volume", sinkAudio.muted ? "AUDIO // MUTED" : "AUDIO // OUTPUT",
                sinkAudio.muted ? "MUTED" : Math.round(sinkAudio.volume * 100) + "%",
                Math.min(1, sinkAudio.volume), sinkAudio.muted);
    }

    function toggleMicMute() {
        if (sourceAudio) {
            sourceAudio.muted = !sourceAudio.muted;
            var m = sourceAudio.muted;
            Quickshell.execDetached(["sh", "-c", "brightnessctl -d platform::micmute set " + (m ? "1" : "0") + " 2>/dev/null || true"]);
            showOsd("mic", m ? "MIC // MUTED" : "MIC // LIVE", m ? "MUTED" : "ACTIVE", m ? 0.0 : 1.0, m);
        } else {
            Quickshell.execDetached(["toggle-mic"]);
        }
    }

    function adjustBrightness(deltaPercent) {
        var arg = deltaPercent >= 0 ? (deltaPercent + "%+") : (Math.abs(deltaPercent) + "%-");
        brightnessSetProc.command = ["sh", "-c", "brightnessctl set " + arg + " >/dev/null 2>&1 && brightnessctl -m | awk -F, '{gsub(/%/,\"\",$4); print $4}'"];
        brightnessSetProc.running = true;
    }

    function setBrightness(percent) {
        var p = Math.max(1, Math.min(100, percent));
        brightnessSetProc.command = ["sh", "-c", "brightnessctl set " + p + "% >/dev/null 2>&1 && brightnessctl -m | awk -F, '{gsub(/%/,\"\",$4); print $4}'"];
        brightnessSetProc.running = true;
    }

    function setPowerProfile(profile) {
        powerProfile = profile;
        Quickshell.execDetached(["sh", "-c", "powerprofilesctl set " + profile + " 2>/dev/null || true"]);
        var val = profile === "performance" ? 1.0 : (profile === "balanced" ? 0.6 : 0.25);
        showOsd("power", "POWER // PROFILE", profile.toUpperCase(), val, false);
    }

    function cyclePowerProfile() {
        var order = ["power-saver", "balanced", "performance"];
        var idx = order.indexOf(powerProfile);
        var next = order[(idx + 1) % order.length];
        setPowerProfile(next);
    }

    // --- Lightweight Telemetry Processes ---
    Process {
        id: brightnessSetProc
        stdout: StdioCollector {
            onStreamFinished: {
                var v = parseFloat(text.trim());
                if (!isNaN(v)) {
                    root.hasBrightness = true;
                    root.brightness = Math.max(0, Math.min(1, v / 100.0));
                    root.showOsd("brightness", "OPTICS // LUMA", Math.round(v) + "%", root.brightness, false);
                }
            }
        }
    }

    // Fast telemetry: CPU + GPU + RAM every 2s
    Process {
        id: fastStatsProc
        command: [
            "sh", "-c",
            "head -n1 /proc/stat; " +
            "awk '/MemTotal|MemAvailable/ {print $1, $2}' /proc/meminfo; " +
            "g=\"\"; " +
            "for f in /sys/class/drm/card*/device/gpu_busy_percent; do [ -r \"$f\" ] && g=$(cat \"$f\" 2>/dev/null) && break; done; " +
            "if [ -z \"$g\" ] && command -v nvidia-smi >/dev/null 2>&1; then g=$(nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null | head -n1 | tr -d ' '); fi; " +
            "[ -n \"$g\" ] && echo \"GPU:$g\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split("\n");
                var memTotal = 0;
                var memAvail = 0;
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i].trim();
                    if (line.indexOf("cpu ") === 0) {
                        var parts = line.split(/\s+/);
                        if (parts.length >= 8) {
                            var user = parseFloat(parts[1]) || 0;
                            var nice = parseFloat(parts[2]) || 0;
                            var sys = parseFloat(parts[3]) || 0;
                            var idle = parseFloat(parts[4]) || 0;
                            var iowait = parseFloat(parts[5]) || 0;
                            var irq = parseFloat(parts[6]) || 0;
                            var softirq = parseFloat(parts[7]) || 0;
                            var total = user + nice + sys + idle + iowait + irq + softirq;
                            var idleAll = idle + iowait;
                            if (root._prevCpuTotal > 0 && total > root._prevCpuTotal) {
                                var dt = total - root._prevCpuTotal;
                                var di = idleAll - root._prevCpuIdle;
                                root.cpuPercent = Math.max(0, Math.min(1, (dt - di) / dt));
                            }
                            root._prevCpuTotal = total;
                            root._prevCpuIdle = idleAll;
                        }
                    } else if (line.indexOf("MemTotal:") === 0) {
                        memTotal = parseFloat(line.split(/\s+/)[1]) || 0;
                    } else if (line.indexOf("MemAvailable:") === 0) {
                        memAvail = parseFloat(line.split(/\s+/)[1]) || 0;
                    } else if (line.indexOf("GPU:") === 0) {
                        var gv = parseFloat(line.slice(4).trim());
                        if (!isNaN(gv)) {
                            root.hasGpu = true;
                            root.gpuPercent = Math.max(0, Math.min(1, gv / 100.0));
                        }
                    }
                }
                if (memTotal > 0) {
                    var used = memTotal - memAvail;
                    root.memPercent = Math.max(0, Math.min(1, used / memTotal));
                    var usedGb = (used / 1048576.0).toFixed(1);
                    var totGb = (memTotal / 1048576.0).toFixed(1);
                    root.memDetail = usedGb + " / " + totGb + "G";
                }
            }
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!fastStatsProc.running) fastStatsProc.running = true;
        }
    }

    // Slow telemetry: disk, uptime, hostname, kernel, network, power profile, brightness every 10s
    Process {
        id: slowStatsProc
        command: [
            "sh", "-c",
            "echo HOST:$(hostname);" +
            "echo KERN:$(uname -r | cut -d- -f1);" +
            "echo DISK:$(df -P / | awk 'NR==2 {gsub(/%/,\"\",$5); print $5}');" +
            "echo UP:$(awk '{h=int($1/3600); m=int(($1%3600)/60); printf \"%dH %02dM\", h, m}' /proc/uptime);" +
            "echo PROF:$(powerprofilesctl get 2>/dev/null || echo balanced);" +
            "echo NET:$(nmcli -t -f TYPE,STATE,CONNECTION dev 2>/dev/null | awk -F: '$2==\"connected\" {print $1\"|\"$3; exit}');" +
            "echo BRT:$(brightnessctl -m 2>/dev/null | awk -F, '{gsub(/%/,\"\",$4); print $4; exit}')"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split("\n");
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i];
                    if (line.indexOf("HOST:") === 0) {
                        root.hostname = line.slice(5).trim().toUpperCase();
                    } else if (line.indexOf("KERN:") === 0) {
                        root.kernelText = line.slice(5).trim();
                    } else if (line.indexOf("DISK:") === 0) {
                        var dp = parseFloat(line.slice(5).trim());
                        if (!isNaN(dp)) {
                            root.diskPercent = Math.max(0, Math.min(1, dp / 100.0));
                            root.diskDetail = Math.round(dp) + "%";
                        }
                    } else if (line.indexOf("UP:") === 0) {
                        root.uptimeText = line.slice(3).trim();
                    } else if (line.indexOf("PROF:") === 0) {
                        var pr = line.slice(5).trim();
                        if (pr.length > 0) root.powerProfile = pr;
                    } else if (line.indexOf("NET:") === 0) {
                        var netVal = line.slice(4).trim();
                        if (netVal.length > 0) {
                            var segs = netVal.split("|");
                            root.netConnected = true;
                            root.netLabel = (segs[1] || segs[0] || "LINK").toUpperCase();
                        } else {
                            root.netConnected = false;
                            root.netLabel = "OFFLINE";
                        }
                    } else if (line.indexOf("BRT:") === 0) {
                        var b = parseFloat(line.slice(4).trim());
                        if (!isNaN(b)) {
                            root.hasBrightness = true;
                            root.brightness = Math.max(0, Math.min(1, b / 100.0));
                        }
                    }
                }
            }
        }
    }

    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!slowStatsProc.running) slowStatsProc.running = true;
        }
    }
}
