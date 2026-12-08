import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import "../theme"
import "../services"
import "../components"

// Destiny 1/2 "Director" Full-Screen Frosted Command Overlay
// Unified Spotlight-class Command Matrix: Apps + Files (fd) + Terminal Commands ($PATH / Ghostty)
// Plus JARVIS Telemetry Rings, Workspace Map, Media Deck, Notifications & Power Matrix
PanelWindow {
    id: dirWin

    property bool _mounted: false
    visible: SystemState.directorOpen || _mounted
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "optic-director"
    WlrLayershell.layer: WlrLayer.Overlay
    // Keep Exclusive constant for the mapped lifetime so Hyprland never hits its
    // Exclusive->None interactivity-change focus-loss bug; unmapping cleanly refocuses.
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    // Holographic staged enter / reverse-exit choreography progress (0..1)
    property real stageBg: 0.0
    property real stageLines: 0.0
    property real stageHeader: 0.0
    property real stageSearch: 0.0
    property real stageSec1: 0.0
    property real stageSec2: 0.0
    property real stageSec3: 0.0

    onStageLinesChanged: gridCanvas.requestPaint()

    // Live 24-band audio spectrum (0..1) from optic-cava-stream while Director is open
    property var audioBars: []

    Process {
        id: cavaProc
        running: dirWin._mounted && SystemState.directorOpen
        command: ["optic-cava-stream"]
        stdout: SplitParser {
            onRead: function(line) {
                var parts = line.trim().split(";");
                if (parts.length < 4) return;
                var out = [];
                for (var i = 0; i < parts.length; i++) {
                    if (parts[i].length === 0) continue;
                    var v = parseFloat(parts[i]);
                    if (!isNaN(v)) out.push(Math.max(0.0, Math.min(1.0, v / 100.0)));
                }
                if (out.length > 0) dirWin.audioBars = out;
            }
        }
    }

    property string searchQuery: ""
    property string searchMode: "all"       // "all" | "apps" | "files" | "cmd"
    property int selectedIdx: 0

    // Cached NixOS-safe application list (from .desktop scan) + DesktopEntries merge
    property var scannedApps: []
    property var pathCommands: []
    property var fileResults: []
    property int _desktopRevision: 0

    // Re-trigger app merge if Quickshell's DesktopEntries reloads
    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            dirWin._desktopRevision += 1;
        }
    }

    // Fallback + NixOS-complete .desktop scanner (covers system profile, user profile, home-manager, flatpak)
    Process {
        id: appScanProc
        command: ["optic-scan-apps"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(text.trim());
                    if (Array.isArray(parsed)) {
                        dirWin.scannedApps = parsed;
                    }
                } catch (e) {
                    // Fallback gracefully if python3 unavailable
                }
            }
        }
    }

    // Index available CLI binaries from $PATH once
    Process {
        id: cmdScanProc
        command: [
            "sh", "-lc",
            "IFS=:; for d in $PATH; do [ -d \"$d\" ] && ls -1 \"$d\" 2>/dev/null; done | sort -u"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split("\n");
                var out = [];
                for (var i = 0; i < lines.length; i++) {
                    var c = lines[i].trim();
                    if (c.length > 0 && c.indexOf(".") !== 0) out.push(c);
                }
                dirWin.pathCommands = out;
            }
        }
    }

    // Live file search via `fd` (debounced)
    Process {
        id: fileSearchProc
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split("\n");
                var out = [];
                for (var i = 0; i < lines.length; i++) {
                    var raw = lines[i].trim();
                    if (raw.length === 0) continue;
                    var isDir = raw.endsWith("/");
                    var clean = isDir ? raw.slice(0, -1) : raw;
                    var parts = clean.split("/");
                    var base = parts[parts.length - 1] || clean;
                    var rel = clean.replace(/^\/home\/[^\/]+/, "~");
                    out.push({
                        kind: "file",
                        name: base,
                        sub: rel,
                        path: clean,
                        isDir: isDir,
                        icon: isDir ? "folder" : "text-x-generic",
                        tag: isDir ? "DIR" : "FILE"
                    });
                }
                dirWin.fileResults = out;
            }
        }
    }

    Timer {
        id: fileSearchDebounce
        interval: 150
        repeat: false
        onTriggered: {
            var raw = dirWin.searchQuery.trim();
            var mode = dirWin.searchMode;
            var q = raw;

            if (raw.indexOf(">") === 0 || raw.indexOf("!") === 0) {
                dirWin.fileResults = [];
                return;
            }
            if (raw.indexOf("/") === 0 || raw.indexOf("~") === 0) {
                q = raw.slice(1).trim();
            } else if (mode !== "all" && mode !== "files") {
                dirWin.fileResults = [];
                return;
            }

            if (q.length < 2) {
                dirWin.fileResults = [];
                return;
            }

            if (fileSearchProc.running) {
                fileSearchProc.running = false;
            }
            fileSearchProc.command = [
                "sh", "-lc",
                "if command -v fd >/dev/null 2>&1; then " +
                "fd --max-depth 5 --max-results 12 --ignore-case --exclude .git --exclude node_modules --exclude .cache --exclude target --exclude .local/share -- \"$1\" \"$HOME\" 2>/dev/null; " +
                "else find \"$HOME\" -maxdepth 4 -iname \"*$1*\" 2>/dev/null | head -n 12; fi",
                "_", q
            ];
            fileSearchProc.running = true;
        }
    }

    // Delayed focus grab after Wayland layer surface maps
    Timer {
        id: focusTimer
        interval: 40
        repeat: false
        onTriggered: {
            if (dirWin.visible) {
                searchField.forceActiveFocus();
            }
        }
    }

    Component.onCompleted: {
        appScanProc.running = true;
        cmdScanProc.running = true;
    }

    // Unified app catalog combining Quickshell DesktopEntries + NixOS .desktop scan
    readonly property var allApps: {
        var _rev = dirWin._desktopRevision;
        var map = {};
        var list = [];

        var nativeApps = DesktopEntries.applications.values;
        if (nativeApps && nativeApps.length > 0) {
            for (var i = 0; i < nativeApps.length; i++) {
                var e = nativeApps[i];
                if (!e || e.noDisplay) continue;
                var nm = (e.name || "").trim();
                if (nm.length === 0) continue;
                var key = nm.toLowerCase();
                if (!map[key]) {
                    map[key] = true;
                    list.push({
                        kind: "app",
                        name: nm,
                        sub: e.genericName || e.comment || "",
                        icon: e.icon || "",
                        keywords: (e.keywords || []).join(" "),
                        entry: e,
                        execCmd: "",
                        terminal: !!e.runInTerminal,
                        tag: "APP"
                    });
                }
            }
        }

        for (var j = 0; j < scannedApps.length; j++) {
            var s = scannedApps[j];
            var skey = (s.name || "").toLowerCase();
            if (skey.length > 0 && !map[skey]) {
                map[skey] = true;
                list.push({
                    kind: "app",
                    name: s.name,
                    sub: s.sub || "",
                    icon: s.icon || "",
                    keywords: s.keywords || "",
                    entry: null,
                    execCmd: s.execCmd || "",
                    terminal: !!s.terminal,
                    tag: "APP"
                });
            }
        }

        list.sort(function(a, b) {
            return a.name.toLowerCase().localeCompare(b.name.toLowerCase());
        });
        return list;
    }

    // Fuzzy subsequence score helper (returns 0 if no match)
    function fuzzyScore(haystack, needle) {
        if (!needle || needle.length === 0) return 1;
        if (!haystack || haystack.length === 0) return 0;
        var h = haystack.toLowerCase();
        var n = needle.toLowerCase();
        if (h === n) return 200;
        if (h.indexOf(n) === 0) return 140;
        var idx = h.indexOf(n);
        if (idx !== -1) return 90 - Math.min(30, idx);
        // Subsequence match
        var hi = 0;
        var ni = 0;
        while (hi < h.length && ni < n.length) {
            if (h[hi] === n[ni]) ni++;
            hi++;
        }
        return ni === n.length ? 40 : 0;
    }

    // Unified live search results across Apps, Files, and Terminal Commands
    readonly property var searchResults: {
        var raw = searchQuery.trim();
        var mode = searchMode;
        var results = [];

        // Detect quick prefixes: ">" terminal, "!" background exec, "/" or "~" files
        var forceCmd = raw.indexOf(">") === 0;
        var forceBg = raw.indexOf("!") === 0;
        var forceFiles = raw.indexOf("/") === 0 || raw.indexOf("~") === 0;
        var q = (forceCmd || forceBg || forceFiles) ? raw.slice(1).trim() : raw;

        if (forceBg && q.length > 0) {
            results.push({
                kind: "bgcmd",
                name: q,
                sub: "Execute silently in background shell",
                icon: "utilities-terminal",
                cmd: q,
                tag: "EXEC"
            });
            return results;
        }

        if (forceCmd && q.length > 0) {
            results.push({
                kind: "cmd",
                name: q,
                sub: "Run command in floating Ghostty terminal",
                icon: "utilities-terminal",
                cmd: q,
                tag: "CMD"
            });
        }

        // 1. Applications
        if (!forceCmd && !forceFiles && (mode === "all" || mode === "apps")) {
            var appScored = [];
            for (var i = 0; i < allApps.length; i++) {
                var a = allApps[i];
                if (q.length === 0) {
                    appScored.push({ item: a, score: 1 });
                } else {
                    var sName = fuzzyScore(a.name, q);
                    var sSub = fuzzyScore(a.sub, q) * 0.55;
                    var sKey = fuzzyScore(a.keywords, q) * 0.5;
                    var sExec = fuzzyScore(a.execCmd, q) * 0.45;
                    var best = Math.max(sName, sSub, sKey, sExec);
                    if (best > 0) {
                        appScored.push({ item: a, score: best });
                    }
                }
            }
            appScored.sort(function(x, y) {
                if (y.score !== x.score) return y.score - x.score;
                return x.item.name.toLowerCase().localeCompare(y.item.name.toLowerCase());
            });
            var appLimit = q.length === 0 ? 40 : (mode === "apps" ? 36 : 12);
            for (var ai = 0; ai < Math.min(appScored.length, appLimit); ai++) {
                results.push(appScored[ai].item);
            }
        }

        // 2. Files (from live `fd` search)
        if (!forceCmd && (forceFiles || mode === "all" || mode === "files")) {
            var fLimit = (forceFiles || mode === "files") ? 16 : 8;
            for (var fi = 0; fi < Math.min(fileResults.length, fLimit); fi++) {
                results.push(fileResults[fi]);
            }
        }

        // 3. Terminal Commands ($PATH matches + arbitrary command runner)
        if (!forceFiles && (forceCmd || mode === "all" || mode === "cmd") && q.length >= 2) {
            var firstTok = q.split(/\s+/)[0].toLowerCase();
            var cmdMatches = [];
            for (var ci = 0; ci < pathCommands.length; ci++) {
                var bin = pathCommands[ci];
                var bLow = bin.toLowerCase();
                var sc = 0;
                if (bLow === firstTok) sc = 200;
                else if (bLow.indexOf(firstTok) === 0) sc = 120 - Math.min(40, bLow.length);
                else if (mode === "cmd" && bLow.indexOf(firstTok) !== -1) sc = 50;
                if (sc > 0) {
                    cmdMatches.push({ bin: bin, score: sc });
                }
            }
            cmdMatches.sort(function(x, y) {
                if (y.score !== x.score) return y.score - x.score;
                return x.bin.localeCompare(y.bin);
            });

            var cmdLimit = (forceCmd || mode === "cmd") ? 12 : 5;
            for (var cm = 0; cm < Math.min(cmdMatches.length, cmdLimit); cm++) {
                var matchedBin = cmdMatches[cm].bin;
                var fullCmd = (q.indexOf(" ") !== -1 && matchedBin.toLowerCase() === firstTok) ? q : matchedBin;
                if (forceCmd && fullCmd === q) continue;
                results.push({
                    kind: "cmd",
                    name: fullCmd,
                    sub: "Run in Ghostty terminal ($PATH)",
                    icon: "utilities-terminal",
                    cmd: fullCmd,
                    tag: "CMD"
                });
            }

            // Always allow executing arbitrary typed shell command if not already listed
            if (!forceCmd) {
                var alreadyExact = false;
                for (var r = 0; r < results.length; r++) {
                    if (results[r].kind === "cmd" && results[r].cmd === q) {
                        alreadyExact = true;
                        break;
                    }
                }
                if (!alreadyExact) {
                    results.push({
                        kind: "cmd",
                        name: q,
                        sub: "Execute shell command in Ghostty",
                        icon: "utilities-terminal",
                        cmd: q,
                        tag: "SHELL"
                    });
                }
            }
        }

        return results;
    }

    onSearchQueryChanged: {
        selectedIdx = 0;
        fileSearchDebounce.restart();
    }

    onSearchModeChanged: {
        selectedIdx = 0;
        fileSearchDebounce.restart();
    }

    // Staged Holographic Boot-Up (~540ms total):
    // Backdrop + Drawn Grid/Reticle Lines -> Top Header -> Search Bar -> SEC-01 -> SEC-02 -> SEC-03
    ParallelAnimation {
        id: enterAnim

        NumberAnimation { target: dirWin; property: "stageBg"; to: 1.0; duration: 150; easing.type: Easing.OutCubic }

        SequentialAnimation {
            PauseAnimation { duration: 15 }
            NumberAnimation { target: dirWin; property: "stageLines"; to: 1.0; duration: 280; easing.type: Easing.OutExpo }
        }

        SequentialAnimation {
            PauseAnimation { duration: 130 }
            NumberAnimation { target: dirWin; property: "stageHeader"; to: 1.0; duration: 185; easing.type: Easing.OutExpo }
        }

        SequentialAnimation {
            PauseAnimation { duration: 175 }
            NumberAnimation { target: dirWin; property: "stageSearch"; to: 1.0; duration: 195; easing.type: Easing.OutExpo }
        }

        SequentialAnimation {
            PauseAnimation { duration: 235 }
            NumberAnimation { target: dirWin; property: "stageSec1"; to: 1.0; duration: 210; easing.type: Easing.OutExpo }
        }

        SequentialAnimation {
            PauseAnimation { duration: 295 }
            NumberAnimation { target: dirWin; property: "stageSec2"; to: 1.0; duration: 210; easing.type: Easing.OutExpo }
        }

        SequentialAnimation {
            PauseAnimation { duration: 355 }
            NumberAnimation { target: dirWin; property: "stageSec3"; to: 1.0; duration: 210; easing.type: Easing.OutExpo }
        }
    }

    // Mirror-Reverse Holographic Collapse (~405ms total):
    // SEC-03 -> SEC-02 -> SEC-01 -> Search Bar -> Top Header -> Retracting Lines + Backdrop
    ParallelAnimation {
        id: exitAnim

        NumberAnimation { target: dirWin; property: "stageSec3"; to: 0.0; duration: 135; easing.type: Easing.InCubic }

        SequentialAnimation {
            PauseAnimation { duration: 45 }
            NumberAnimation { target: dirWin; property: "stageSec2"; to: 0.0; duration: 135; easing.type: Easing.InCubic }
        }

        SequentialAnimation {
            PauseAnimation { duration: 90 }
            NumberAnimation { target: dirWin; property: "stageSec1"; to: 0.0; duration: 135; easing.type: Easing.InCubic }
        }

        SequentialAnimation {
            PauseAnimation { duration: 140 }
            NumberAnimation { target: dirWin; property: "stageSearch"; to: 0.0; duration: 130; easing.type: Easing.InCubic }
        }

        SequentialAnimation {
            PauseAnimation { duration: 175 }
            NumberAnimation { target: dirWin; property: "stageHeader"; to: 0.0; duration: 130; easing.type: Easing.InCubic }
        }

        SequentialAnimation {
            PauseAnimation { duration: 215 }
            NumberAnimation { target: dirWin; property: "stageLines"; to: 0.0; duration: 185; easing.type: Easing.InExpo }
        }

        SequentialAnimation {
            PauseAnimation { duration: 230 }
            NumberAnimation { target: dirWin; property: "stageBg"; to: 0.0; duration: 175; easing.type: Easing.InCubic }
        }

        onFinished: {
            if (!SystemState.directorOpen) {
                dirWin._mounted = false;
                dirWin.audioBars = [];
            }
        }
    }

    Connections {
        target: SystemState
        function onDirectorOpenChanged() {
            if (SystemState.directorOpen) {
                exitAnim.stop();
                dirWin._mounted = true;
                dirWin.searchQuery = "";
                dirWin.searchMode = "all";
                dirWin.selectedIdx = 0;
                dirWin.fileResults = [];
                searchField.text = "";
                if (dirWin.scannedApps.length === 0 && !appScanProc.running) {
                    appScanProc.running = true;
                }
                enterAnim.restart();
                searchField.forceActiveFocus();
                focusTimer.restart();
            } else {
                enterAnim.stop();
                focusTimer.stop();
                // Hand active focus to a plain non-text Item so Qt sends zwp_text_input_v3::disable
                dirFocusSink.forceActiveFocus();
                if (dirWin._mounted) {
                    exitAnim.restart();
                }
            }
        }
    }

    Connections {
        target: Theme
        function onAccentModeChanged() {
            gridCanvas.requestPaint();
        }
    }

    function cycleSearchMode() {
        var modes = ["all", "apps", "files", "cmd"];
        var idx = modes.indexOf(searchMode);
        searchMode = modes[(idx + 1) % modes.length];
    }

    function launchItem(item) {
        if (!item) return;
        SystemState.closeDirector();

        if (item.kind === "app") {
            if (item.terminal) {
                var termCmd = item.execCmd || (item.entry && item.entry.command ? item.entry.command.join(" ") : "");
                if (termCmd.length > 0) {
                    Hyprland.dispatch("exec [float; center; size 1200 760] ghostty --font-size=12 -e sh -lc " + JSON.stringify(termCmd));
                    return;
                }
            }
            if (item.entry) {
                item.entry.execute();
            } else if (item.execCmd && item.execCmd.length > 0) {
                Quickshell.execDetached(["sh", "-lc", item.execCmd]);
            }
        } else if (item.kind === "file") {
            if (item.isDir) {
                Quickshell.execDetached(["nemo", item.path]);
            } else {
                Quickshell.execDetached(["xdg-open", item.path]);
            }
        } else if (item.kind === "cmd") {
            var shellScript = item.cmd + "; rc=$?; echo; printf '\\n[OPTIC] exited (%s) — press Enter to close...' \"$rc\"; read -r _";
            Quickshell.execDetached(["ghostty", "--font-size=12", "-e", "sh", "-lc", shellScript]);
        } else if (item.kind === "bgcmd") {
            Quickshell.execDetached(["sh", "-lc", item.cmd]);
        }
    }

    function launchSelected() {
        if (searchResults.length > 0 && selectedIdx >= 0 && selectedIdx < searchResults.length) {
            launchItem(searchResults[selectedIdx]);
        }
    }

    function workspaceHasWindows(wsId) {
        var list = Hyprland.workspaces.values;
        for (var i = 0; i < list.length; i++) {
            if (list[i].id === wsId) return true;
        }
        return false;
    }

    // Full-screen obsidian frosted glass + subtle drafting crosshair grid
    FocusScope {
        id: rootFocus
        anchors.fill: parent
        focus: true

        Item { id: dirFocusSink }

        Keys.onEscapePressed: SystemState.closeDirector()
        Keys.onTabPressed: {
            dirWin.cycleSearchMode();
            searchField.forceActiveFocus();
        }
        Keys.onPressed: function(event) {
            // If user starts typing while focus slipped off searchField, route straight to searchField
            if (!searchField.activeFocus && event.text && event.text.length === 1 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                var code = event.text.charCodeAt(0);
                if (code >= 32 && code !== 127) {
                    searchField.forceActiveFocus();
                    searchField.text += event.text;
                    event.accepted = true;
                }
            }
        }

        // Stage 0a: Obsidian frosted glass backdrop veil
        Rectangle {
            id: bgVeil
            anchors.fill: parent
            color: Theme.bgOverlay
            opacity: dirWin.stageBg
        }

        // Stage 0b: Live-drawn architectural drafting grid, crosshair axes & concentric reticle arcs
        Canvas {
            id: gridCanvas
            anchors.fill: parent
            antialiasing: true
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                var p = dirWin.stageLines;
                if (p <= 0.002 || width <= 2 || height <= 2) return;

                function rgbaStr(c, a) {
                    return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a.toFixed(3) + ")";
                }

                var cx = width / 2;
                var cy = height / 2;
                var halfW = width / 2;
                var halfH = height / 2;
                var step = 120;

                // 1. Drafting grid lines radiating outward from screen center
                ctx.lineWidth = 1;
                for (var x = step; x < width; x += step) {
                    var normDx = Math.abs(x - cx) / Math.max(1, halfW);
                    var lp = Math.max(0, Math.min(1, (p - normDx * 0.28) / 0.72));
                    if (lp <= 0) continue;
                    var spanY = halfH * lp;
                    ctx.strokeStyle = Theme.borderSubtle.toString();
                    ctx.beginPath();
                    ctx.moveTo(x + 0.5, cy - spanY);
                    ctx.lineTo(x + 0.5, cy + spanY);
                    ctx.stroke();

                    // Luminous holographic leading tips while drawing/retracting
                    if (lp > 0.05 && lp < 0.96) {
                        var tipCol = Theme.gradientAt(x / width);
                        ctx.strokeStyle = rgbaStr(tipCol, 0.55);
                        ctx.beginPath();
                        ctx.moveTo(x + 0.5, cy - spanY);
                        ctx.lineTo(x + 0.5, cy - Math.max(0, spanY - 18));
                        ctx.moveTo(x + 0.5, cy + spanY);
                        ctx.lineTo(x + 0.5, cy + Math.max(0, spanY - 18));
                        ctx.stroke();
                    }
                }

                for (var y = step; y < height; y += step) {
                    var normDy = Math.abs(y - cy) / Math.max(1, halfH);
                    var lpy = Math.max(0, Math.min(1, (p - normDy * 0.28) / 0.72));
                    if (lpy <= 0) continue;
                    var spanX = halfW * lpy;
                    ctx.strokeStyle = Theme.borderSubtle.toString();
                    ctx.beginPath();
                    ctx.moveTo(cx - spanX, y + 0.5);
                    ctx.lineTo(cx + spanX, y + 0.5);
                    ctx.stroke();

                    if (lpy > 0.05 && lpy < 0.96) {
                        var tipColY = Theme.gradientAt(y / height);
                        ctx.strokeStyle = rgbaStr(tipColY, 0.55);
                        ctx.beginPath();
                        ctx.moveTo(cx - spanX, y + 0.5);
                        ctx.lineTo(cx - Math.max(0, spanX - 24), y + 0.5);
                        ctx.moveTo(cx + spanX, y + 0.5);
                        ctx.lineTo(cx + Math.max(0, spanX - 24), y + 0.5);
                        ctx.stroke();
                    }
                }

                // 2. Primary center optical crosshair axes drawn in active Prism / accent gradient
                var axisGradH = ctx.createLinearGradient(0, cy, width, cy);
                axisGradH.addColorStop(0.0, rgbaStr(Theme.accent, 0.22));
                axisGradH.addColorStop(0.5, rgbaStr(Theme.isGradient ? Theme.accentMid : Theme.textPrimary, 0.28));
                axisGradH.addColorStop(1.0, rgbaStr(Theme.isGradient ? Theme.accentEnd : Theme.accent, 0.22));
                ctx.strokeStyle = axisGradH;
                ctx.lineWidth = 1;
                ctx.beginPath();
                ctx.moveTo(cx - halfW * p, cy + 0.5);
                ctx.lineTo(cx + halfW * p, cy + 0.5);
                ctx.stroke();

                var axisGradV = ctx.createLinearGradient(cx, 0, cx, height);
                axisGradV.addColorStop(0.0, rgbaStr(Theme.accent, 0.18));
                axisGradV.addColorStop(0.5, rgbaStr(Theme.isGradient ? Theme.accentMid : Theme.textPrimary, 0.24));
                axisGradV.addColorStop(1.0, rgbaStr(Theme.isGradient ? Theme.accentEnd : Theme.accent, 0.18));
                ctx.strokeStyle = axisGradV;
                ctx.beginPath();
                ctx.moveTo(cx + 0.5, cy - halfH * p);
                ctx.lineTo(cx + 0.5, cy + halfH * p);
                ctx.stroke();

                // 3. Concentric JARVIS calibration reticle arcs tracing around center
                var rInner = Math.min(width, height) * 0.21;
                var rOuter = Math.min(width, height) * 0.34;
                var arcSpan = Math.PI * 2 * p;
                ctx.lineWidth = 1;
                ctx.strokeStyle = rgbaStr(Theme.accent, 0.16 * p);
                ctx.beginPath();
                ctx.arc(cx, cy, rInner, -Math.PI / 2, -Math.PI / 2 + arcSpan, false);
                ctx.stroke();

                ctx.strokeStyle = rgbaStr(Theme.isGradient ? Theme.accentEnd : Theme.accent, 0.12 * p);
                ctx.beginPath();
                ctx.arc(cx, cy, rOuter, Math.PI / 2, Math.PI / 2 - arcSpan, true);
                ctx.stroke();

                // 4. Subtle outer frame guide trace around the command frame bounding box
                var fw = Math.min(width - 96, 1360) + 24;
                var fh = Math.min(height - 96, 790) + 24;
                var fx = cx - fw / 2;
                var fy = cy - fh / 2;
                var cornerTrace = Math.min(fw, fh) * 0.14 * p;
                ctx.lineWidth = 1.2;
                ctx.strokeStyle = rgbaStr(Theme.accent, 0.38 * p);
                ctx.beginPath();
                // Top-left
                ctx.moveTo(fx, fy + cornerTrace); ctx.lineTo(fx, fy); ctx.lineTo(fx + cornerTrace, fy);
                // Bottom-left
                ctx.moveTo(fx, fy + fh - cornerTrace); ctx.lineTo(fx, fy + fh); ctx.lineTo(fx + cornerTrace, fy + fh);
                ctx.stroke();

                ctx.strokeStyle = rgbaStr(Theme.isGradient ? Theme.accentEnd : Theme.accent, 0.38 * p);
                ctx.beginPath();
                // Top-right
                ctx.moveTo(fx + fw - cornerTrace, fy); ctx.lineTo(fx + fw, fy); ctx.lineTo(fx + fw, fy + cornerTrace);
                // Bottom-right
                ctx.moveTo(fx + fw - cornerTrace, fy + fh); ctx.lineTo(fx + fw, fy + fh); ctx.lineTo(fx + fw, fy + fh - cornerTrace);
                ctx.stroke();

                // 5. Grid intersection crosshairs (+) blooming as lines arrive
                if (p > 0.35) {
                    var tickAlpha = Math.min(1.0, (p - 0.35) / 0.45);
                    ctx.strokeStyle = rgbaStr(Theme.textPrimary, 0.18 * tickAlpha);
                    ctx.lineWidth = 1;
                    for (var ix = step; ix < width; ix += step) {
                        for (var iy = step; iy < height; iy += step) {
                            ctx.beginPath();
                            ctx.moveTo(ix - 3, iy + 0.5);
                            ctx.lineTo(ix + 4, iy + 0.5);
                            ctx.moveTo(ix + 0.5, iy - 3);
                            ctx.lineTo(ix + 0.5, iy + 4);
                            ctx.stroke();
                        }
                    }
                }
            }
        }

        // Click outside content column closes Director
        MouseArea {
            anchors.fill: parent
            onClicked: SystemState.closeDirector()
        }

        // Main Centered Command Frame
        Item {
            id: frame
            anchors.centerIn: parent
            width: Math.min(parent.width - 96, 1360)
            height: Math.min(parent.height - 96, 790)

            // Block click-through inside frame
            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                spacing: 16

                // ==================== TOP HEADER BAR (Stage 1) ====================
                RowLayout {
                    id: headerBar
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 36
                    Layout.maximumHeight: 40
                    spacing: 16
                    opacity: dirWin.stageHeader
                    transform: [
                        Translate { y: (1.0 - dirWin.stageHeader) * -14 },
                        Scale {
                            origin.x: headerBar.width / 2
                            origin.y: headerBar.height / 2
                            xScale: 0.96 + 0.04 * dirWin.stageHeader
                            yScale: 0.90 + 0.10 * dirWin.stageHeader
                        }
                    ]

                        Column {
                            spacing: 2
                            Row {
                                spacing: 8
                                Rectangle {
                                    width: 7; height: 7
                                    rotation: 45
                                    color: Theme.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: "OPTIC // DIRECTOR"
                                    color: Theme.textPrimary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 15
                                    font.weight: Font.Bold
                                    font.letterSpacing: 3.2
                                }
                            }
                            Text {
                                text: SystemState.hostname + "  //  KERN " + SystemState.kernelText + "  //  UP " + SystemState.uptimeText + "  //  " + SystemState.dateUpper
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Row {
                            spacing: 8

                            // Live Optical Palette Strip (Cyan, Tungsten, Dusk/Bi, Prism/Trans, Phosphor, Signal)
                            Rectangle {
                                height: 28
                                width: paletteRow.implicitWidth + 16
                                radius: Theme.radiusSm
                                color: Theme.bgCard
                                border.width: 1
                                border.color: Theme.borderHairline

                                Row {
                                    id: paletteRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        width: 58
                                        horizontalAlignment: Text.AlignRight
                                        text: Theme.accentLabel
                                        color: Theme.textSecondary
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                        font.letterSpacing: 1.4
                                        anchors.verticalCenter: parent.verticalCenter
                                        rightPadding: 2
                                    }

                                    Repeater {
                                        model: Theme.paletteOrder
                                        delegate: Item {
                                            required property string modelData
                                            readonly property var pal: Theme.palettes[modelData]
                                            readonly property bool isCur: Theme.accentMode === modelData
                                            width: isCur ? 22 : 16
                                            height: 14
                                            anchors.verticalCenter: parent.verticalCenter

                                            Behavior on width { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutExpo } }

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 4
                                                border.width: isCur ? 1.5 : 1
                                                border.color: isCur ? Theme.textPrimary : Theme.borderHairline
                                                gradient: Gradient {
                                                    orientation: Gradient.Horizontal
                                                    GradientStop { position: 0.0; color: pal.primary }
                                                    GradientStop { position: 0.5; color: pal.mid }
                                                    GradientStop { position: 1.0; color: pal.end }
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Theme.setAccent(modelData)
                                            }
                                        }
                                    }
                                }
                            }

                            // W.I.N.N. Warmind Assistant Trigger
                            Item {
                                width: 88; height: 28
                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.radiusSm
                                    color: (SystemState.winnOpen || dirWinnMa.containsMouse) ? Theme.accentSoft : Theme.bgCard
                                    border.width: 1
                                    border.color: (SystemState.winnOpen || dirWinnMa.containsMouse) ? Theme.accentBorder : Theme.borderHairline
                                }
                                Row {
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Rectangle {
                                        width: 6; height: 6
                                        rotation: 45
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: SystemState.winnOpen ? Theme.accent : "transparent"
                                        border.width: 1
                                        border.color: (SystemState.winnOpen || dirWinnMa.containsMouse) ? Theme.accent : Theme.textSecondary
                                    }
                                    Text {
                                        text: "W.I.N.N."
                                        color: (SystemState.winnOpen || dirWinnMa.containsMouse) ? Theme.accent : Theme.textPrimary
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                        font.letterSpacing: 1.5
                                    }
                                }
                                MouseArea {
                                    id: dirWinnMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        SystemState.closeDirector();
                                        SystemState.openWinn();
                                    }
                                }
                            }

                            // Edge Rulers Toggle
                            Item {
                                width: 98; height: 28
                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.radiusSm
                                    color: SystemState.edgeRulersVisible ? Theme.accentSoft : Theme.bgCard
                                    border.width: 1
                                    border.color: SystemState.edgeRulersVisible ? Theme.accentBorder : Theme.borderHairline
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: SystemState.edgeRulersVisible ? "RULERS ON" : "RULERS OFF"
                                    color: SystemState.edgeRulersVisible ? Theme.textPrimary : Theme.textSecondary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    font.letterSpacing: 1.4
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: SystemState.edgeRulersVisible = !SystemState.edgeRulersVisible
                                }
                            }

                            // DND Toggle
                            Item {
                                width: 82; height: 28
                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.radiusSm
                                    color: NotifService.dnd ? Theme.accentSoft : Theme.bgCard
                                    border.width: 1
                                    border.color: NotifService.dnd ? Theme.warn : Theme.borderHairline
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: NotifService.dnd ? "DND ON" : "DND OFF"
                                    color: NotifService.dnd ? Theme.warn : Theme.textSecondary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    font.letterSpacing: 1.4
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: NotifService.toggleDnd()
                                }
                            }

                            // Close Button
                            Item {
                                width: 68; height: 28
                                property bool hov: clsMa.containsMouse
                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.radiusSm
                                    color: parent.hov ? "#33F43F5E" : Theme.bgCard
                                    border.width: 1
                                    border.color: parent.hov ? Theme.crit : Theme.borderHairline
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: "ESC ×"
                                    color: parent.hov ? Theme.crit : Theme.textSecondary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                }
                                MouseArea {
                                    id: clsMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: SystemState.closeDirector()
                                }
                            }
                        }
                    }

                    // ==================== COMMAND SEARCH INPUT (Stage 1b) ====================
                    Item {
                        id: searchBarBox
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.preferredHeight: 50
                        Layout.minimumHeight: 50
                        Layout.maximumHeight: 50
                        opacity: dirWin.stageSearch
                        transform: [
                            Translate { y: (1.0 - dirWin.stageSearch) * -6 },
                            Scale {
                                origin.x: searchBarBox.width / 2
                                origin.y: searchBarBox.height / 2
                                xScale: 0.82 + 0.18 * dirWin.stageSearch
                                yScale: 0.92 + 0.08 * dirWin.stageSearch
                            }
                        ]

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.radiusMd
                            color: Theme.bgCard
                            border.width: 1
                            border.color: searchField.activeFocus ? Theme.accentBorder : Theme.borderHairline
                            clip: true

                            Rectangle {
                                visible: Theme.isGradient
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 2
                                opacity: searchField.activeFocus ? 0.9 : 0.45
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: Theme.accent }
                                    GradientStop { position: 0.5; color: Theme.accentMid }
                                    GradientStop { position: 1.0; color: Theme.accentEnd }
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.IBeamCursor
                            onClicked: searchField.forceActiveFocus()
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            spacing: 12

                            Text {
                                text: "❯"
                                color: Theme.accent
                                font.family: Theme.fontMono
                                font.pixelSize: 16
                                font.weight: Font.Bold
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 24

                                // Inline ghost autocomplete suffix for prefix matches
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: searchField.contentWidth
                                    visible: {
                                        if (searchField.text.length === 0 || dirWin.searchResults.length === 0) return false;
                                        var top = dirWin.searchResults[dirWin.selectedIdx];
                                        if (!top || !top.name) return false;
                                        return top.name.toLowerCase().indexOf(searchField.text.toLowerCase()) === 0 && top.name.length > searchField.text.length;
                                    }
                                    text: {
                                        if (dirWin.searchResults.length === 0) return "";
                                        var top = dirWin.searchResults[dirWin.selectedIdx];
                                        if (!top || !top.name) return "";
                                        return top.name.slice(searchField.text.length);
                                    }
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: 15
                                }

                                TextInput {
                                    id: searchField
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    focus: true
                                    color: Theme.textPrimary
                                    selectionColor: Theme.accentSoft
                                    selectedTextColor: Theme.textPrimary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 15
                                    clip: true
                                    onTextChanged: dirWin.searchQuery = text

                                    Keys.onEscapePressed: SystemState.closeDirector()
                                    Keys.onTabPressed: dirWin.cycleSearchMode()
                                    Keys.onReturnPressed: dirWin.launchSelected()
                                    Keys.onEnterPressed: dirWin.launchSelected()
                                    Keys.onRightPressed: function(event) {
                                        if (cursorPosition === text.length && dirWin.searchResults.length > 0) {
                                            var top = dirWin.searchResults[dirWin.selectedIdx];
                                            if (top && top.name && top.name.toLowerCase().indexOf(text.toLowerCase()) === 0) {
                                                text = top.name;
                                                cursorPosition = text.length;
                                                event.accepted = true;
                                                return;
                                            }
                                        }
                                        event.accepted = false;
                                    }
                                    Keys.onDownPressed: {
                                        if (dirWin.searchResults.length > 0) {
                                            dirWin.selectedIdx = Math.min(dirWin.searchResults.length - 1, dirWin.selectedIdx + 1);
                                            appList.positionViewAtIndex(dirWin.selectedIdx, ListView.Contain);
                                        }
                                    }
                                    Keys.onUpPressed: {
                                        if (dirWin.searchResults.length > 0) {
                                            dirWin.selectedIdx = Math.max(0, dirWin.selectedIdx - 1);
                                            appList.positionViewAtIndex(dirWin.selectedIdx, ListView.Contain);
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: searchField.text.length === 0
                                        text: "SEARCH APPS, FILES, OR COMMANDS  ( > CMD   / FILE   ! EXEC )"
                                        color: Theme.textMuted
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 11
                                        font.letterSpacing: 1.8
                                    }
                                }
                            }

                            Text {
                                text: dirWin.searchResults.length + " NODES"
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                        }
                    }

                    // ==================== 3-COLUMN ORBITAL BODY ====================
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 16

                        // ---------- LEFT WING: JARVIS TELEMETRY RINGS + ACOUSTIC CORE (Stage 2) ----------
                        ColumnLayout {
                            id: sec1Col
                            Layout.fillWidth: false
                            Layout.preferredWidth: 330
                            Layout.minimumWidth: 310
                            Layout.maximumWidth: 340
                            Layout.fillHeight: true
                            spacing: 12
                            opacity: dirWin.stageSec1
                            transform: [
                                Translate { x: (1.0 - dirWin.stageSec1) * -18 },
                                Scale {
                                    origin.x: sec1Col.width / 2
                                    origin.y: sec1Col.height / 2
                                    xScale: 0.96 + 0.04 * dirWin.stageSec1
                                    yScale: 0.88 + 0.12 * dirWin.stageSec1
                                }
                            ]

                            // Telemetry Ring Panel
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.preferredHeight: 268
                                Layout.minimumHeight: 256
                                Layout.maximumHeight: 284

                                ChamferPlate {
                                    anchors.fill: parent
                                    cut: Theme.radiusMd
                                    fillColor: Theme.bgCard
                                    strokeColor: Theme.borderHairline
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    spacing: 12

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: false
                                        Text {
                                            text: "SEC-01 // SYSTEM TELEMETRY"
                                            color: Theme.textSecondary
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                            font.letterSpacing: 2.0
                                            Layout.fillWidth: true
                                        }
                                        Text {
                                            text: "DISK " + SystemState.diskDetail + "  //  " + SystemState.netLabel
                                            color: SystemState.netConnected ? Theme.accent : Theme.textMuted
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                        }
                                    }

                                    GridLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        columns: 2
                                        rowSpacing: 8
                                        columnSpacing: 8

                                        RadialArc {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            value: SystemState.cpuPercent
                                            label: "CPU"
                                            arcColor: SystemState.cpuPercent > 0.85 ? Theme.crit : Theme.accent
                                        }

                                        RadialArc {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            value: SystemState.hasGpu ? SystemState.gpuPercent : SystemState.diskPercent
                                            label: SystemState.hasGpu ? "GPU" : "DISK"
                                            reverseGradient: true
                                            arcColor: (SystemState.hasGpu && SystemState.gpuPercent > 0.85) ? Theme.crit : Theme.accentEnd
                                        }

                                        RadialArc {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            value: SystemState.memPercent
                                            label: "MEM"
                                            subText: SystemState.memDetail
                                            useThemeGradient: false
                                            arcColor: SystemState.memPercent > 0.85 ? Theme.warn : (Theme.isGradient ? Theme.accentMid : Theme.textPrimary)
                                        }

                                        RadialArc {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            value: SystemState.hasBattery ? SystemState.batteryPercent : SystemState.volume
                                            label: SystemState.hasBattery ? (SystemState.batteryCharging ? "CHG" : "BAT") : "VOL"
                                            arcColor: SystemState.hasBattery
                                                      ? (SystemState.batteryPercent <= 0.2 ? Theme.crit : Theme.ok)
                                                      : (SystemState.muted ? Theme.crit : Theme.accent)
                                        }
                                    }
                                }
                            }

                            // Power Profile Switcher
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.preferredHeight: 68
                                Layout.minimumHeight: 68
                                Layout.maximumHeight: 68

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.radiusMd
                                    color: Theme.bgCard
                                    border.width: 1
                                    border.color: Theme.borderHairline
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 6

                                    Text {
                                        text: "POWER // GOVERNOR"
                                        color: Theme.textMuted
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 9
                                        font.letterSpacing: 1.8
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: false
                                        Layout.preferredHeight: 26
                                        Layout.maximumHeight: 26
                                        spacing: 6

                                        Repeater {
                                            model: [
                                                { id: "power-saver", label: "SAVER" },
                                                { id: "balanced",    label: "BALANCED" },
                                                { id: "performance", label: "PERF" }
                                            ]

                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool isCur: SystemState.powerProfile === modelData.id
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 26
                                                radius: Theme.radiusSm
                                                color: isCur ? Theme.accentSoft : "transparent"
                                                border.width: 1
                                                border.color: isCur ? Theme.accent : Theme.borderHairline

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData.label
                                                    color: isCur ? Theme.accent : Theme.textSecondary
                                                    font.family: Theme.fontDisplay
                                                    font.pixelSize: 9
                                                    font.weight: Font.Bold
                                                    font.letterSpacing: 1.4
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: SystemState.setPowerProfile(modelData.id)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // JARVIS Acoustic Core (MPRIS + Live Cava Orbital & Speaking Soundwave)
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: 205

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.radiusMd
                                    color: Theme.bgCard
                                    border.width: 1
                                    border.color: SystemState.mediaPlaying ? Theme.accentBorder : Theme.borderHairline
                                    clip: true

                                    // Holographic projection scan beam during SEC-01 enter/exit
                                    Rectangle {
                                        visible: dirWin.stageSec1 > 0.03 && dirWin.stageSec1 < 0.97
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        y: parent.height * dirWin.stageSec1 - 10
                                        height: 20
                                        opacity: 0.45 * Math.sin(Math.PI * dirWin.stageSec1)
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: "transparent" }
                                            GradientStop { position: 0.5; color: Theme.accent }
                                            GradientStop { position: 1.0; color: "transparent" }
                                        }
                                    }
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 13
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: false

                                        Text {
                                            text: "AUDIO // ACOUSTIC CORE"
                                            color: Theme.textSecondary
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                            font.letterSpacing: 2.0
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: SystemState.mediaPlaying ? "● LIVE" : "○ STANDBY"
                                            color: SystemState.mediaPlaying ? Theme.accent : Theme.textMuted
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.weight: Font.Bold
                                            font.letterSpacing: 1.2
                                        }
                                    }

                                    // Orbital JARVIS Soundwave Halo wrapping circular cover art + Track info
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: false
                                        spacing: 10

                                        Item {
                                            Layout.preferredWidth: 82
                                            Layout.preferredHeight: 82

                                            // Radial JARVIS acoustic voice-core halo around the art
                                            JarvisWave {
                                                anchors.fill: parent
                                                mode: "halo"
                                                innerRadius: 24
                                                active: dirWin._mounted && SystemState.directorOpen
                                                playing: SystemState.mediaPlaying
                                                bars: dirWin.audioBars
                                            }

                                            // Circular album art / Prism core reticle
                                            ClippingRectangle {
                                                anchors.centerIn: parent
                                                width: 46
                                                height: 46
                                                radius: 23
                                                color: Theme.bgVoid
                                                border.width: 1
                                                border.color: SystemState.mediaPlaying ? Theme.accentBorder : Theme.borderHairline

                                                Image {
                                                    anchors.fill: parent
                                                    source: SystemState.mediaArt
                                                    fillMode: Image.PreserveAspectCrop
                                                    visible: status === Image.Ready
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: SystemState.mediaArt.length === 0
                                                    text: "◈"
                                                    color: SystemState.mediaPlaying ? Theme.accent : Theme.textMuted
                                                    font.pixelSize: 18
                                                }
                                            }
                                        }

                                        Column {
                                            Layout.fillWidth: true
                                            spacing: 3

                                            Text {
                                                width: parent.width
                                                text: SystemState.mediaTitle
                                                color: Theme.textPrimary
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: 12
                                                font.weight: Font.DemiBold
                                                maximumLineCount: 2
                                                wrapMode: Text.Wrap
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                width: parent.width
                                                text: SystemState.mediaArtist.length > 0 ? SystemState.mediaArtist : "NO ACTIVE STREAM"
                                                color: Theme.textSecondary
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    // Horizontal Multi-Harmonic JARVIS Speaking Oscilloscope Ribbon
                                    JarvisWave {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Layout.minimumHeight: 34
                                        Layout.preferredHeight: 40
                                        mode: "ribbon"
                                        active: dirWin._mounted && SystemState.directorOpen
                                        playing: SystemState.mediaPlaying
                                        bars: dirWin.audioBars
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: false
                                        Layout.preferredHeight: 26
                                        Layout.maximumHeight: 26
                                        spacing: 8

                                        Repeater {
                                            model: [
                                                { label: "PREV", cmd: "prev" },
                                                { label: SystemState.mediaPlaying ? "PAUSE" : "PLAY", cmd: "toggle" },
                                                { label: "NEXT", cmd: "next" }
                                            ]

                                            delegate: Rectangle {
                                                required property var modelData
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 26
                                                radius: Theme.radiusSm
                                                color: mMa.containsMouse ? Theme.accentSoft : "transparent"
                                                border.width: 1
                                                border.color: mMa.containsMouse ? Theme.accent : Theme.borderHairline

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData.label
                                                    color: Theme.textPrimary
                                                    font.family: Theme.fontDisplay
                                                    font.pixelSize: 9
                                                    font.weight: Font.Bold
                                                    font.letterSpacing: 1.6
                                                }

                                                MouseArea {
                                                    id: mMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        var p = SystemState.activePlayer;
                                                        if (!p) return;
                                                        if (modelData.cmd === "prev" && p.canGoPrevious) p.previous();
                                                        else if (modelData.cmd === "next" && p.canGoNext) p.next();
                                                        else if (modelData.cmd === "toggle" && p.canTogglePlaying) p.togglePlaying();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ---------- CENTER STAGE: UNIFIED COMMAND MATRIX (Stage 3) ----------
                        Item {
                            id: sec2Panel
                            Layout.fillWidth: true
                            Layout.minimumWidth: 380
                            Layout.fillHeight: true
                            opacity: dirWin.stageSec2
                            transform: [
                                Translate { y: (1.0 - dirWin.stageSec2) * 16 },
                                Scale {
                                    origin.x: sec2Panel.width / 2
                                    origin.y: sec2Panel.height / 2
                                    xScale: 0.95 + 0.05 * dirWin.stageSec2
                                    yScale: 0.90 + 0.10 * dirWin.stageSec2
                                }
                            ]

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusMd
                                color: Theme.bgCard
                                border.width: 1
                                border.color: Theme.borderHairline
                                clip: true

                                // Holographic projection scan beam during SEC-02 enter/exit
                                Rectangle {
                                    visible: dirWin.stageSec2 > 0.03 && dirWin.stageSec2 < 0.97
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    y: parent.height * dirWin.stageSec2 - 14
                                    height: 28
                                    opacity: 0.42 * Math.sin(Math.PI * dirWin.stageSec2)
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "transparent" }
                                        GradientStop { position: 0.5; color: Theme.isGradient ? Theme.accentMid : Theme.accent }
                                        GradientStop { position: 1.0; color: "transparent" }
                                    }
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 10

                                // Header + Mode Filter Pills
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Layout.preferredHeight: 24
                                    Layout.maximumHeight: 26
                                    spacing: 8

                                    Text {
                                        text: "SEC-02 // COMMAND MATRIX"
                                        color: Theme.textSecondary
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                        font.letterSpacing: 2.0
                                        Layout.fillWidth: true
                                    }

                                    Row {
                                        spacing: 4
                                        Repeater {
                                            model: [
                                                { id: "all",   label: "ALL" },
                                                { id: "apps",  label: "APPS" },
                                                { id: "files", label: "FILES" },
                                                { id: "cmd",   label: "CMD" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool isMode: dirWin.searchMode === modelData.id
                                                height: 22
                                                width: mTxt.implicitWidth + 14
                                                radius: Theme.radiusSm
                                                color: isMode ? Theme.accentSoft : "transparent"
                                                border.width: 1
                                                border.color: isMode ? Theme.accent : Theme.borderSubtle

                                                Text {
                                                    id: mTxt
                                                    anchors.centerIn: parent
                                                    text: modelData.label
                                                    color: isMode ? Theme.accent : Theme.textMuted
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 9
                                                    font.weight: isMode ? Font.Bold : Font.Normal
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        dirWin.searchMode = modelData.id;
                                                        searchField.forceActiveFocus();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                Text {
                                    visible: dirWin.searchResults.length === 0
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: dirWin.searchQuery.trim().length > 0
                                          ? "NO MATCHING NODES — PREFIX WITH '>' TO RUN IN GHOSTTY"
                                          : "INDEXING APPLICATIONS..."
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                }

                                ListView {
                                    id: appList
                                    visible: dirWin.searchResults.length > 0
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true
                                    spacing: 4
                                    model: dirWin.searchResults
                                    currentIndex: dirWin.selectedIdx

                                    delegate: Item {
                                        id: appRow
                                        required property var modelData
                                        required property int index
                                        readonly property bool isSel: index === dirWin.selectedIdx
                                        property bool hovered: rowMa.containsMouse

                                        width: appList.width
                                        height: 48

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: Theme.radiusSm
                                            color: appRow.isSel ? Theme.accentSoft : (appRow.hovered ? Theme.bgCardHover : "transparent")
                                            border.width: appRow.isSel ? 1 : 0
                                            border.color: Theme.accentBorder
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 12

                                            Item {
                                                Layout.preferredWidth: 26
                                                Layout.preferredHeight: 26

                                                IconImage {
                                                    anchors.fill: parent
                                                    visible: source.length > 0
                                                    source: appRow.modelData.icon ? Quickshell.iconPath(appRow.modelData.icon, true) : ""
                                                    mipmap: true
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: !appRow.modelData.icon || Quickshell.iconPath(appRow.modelData.icon, true).length === 0
                                                    text: appRow.modelData.kind === "cmd" || appRow.modelData.kind === "bgcmd"
                                                          ? "❯_"
                                                          : (appRow.modelData.kind === "file" ? "▤" : "◈")
                                                    color: Theme.accent
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 13
                                                    font.weight: Font.Bold
                                                }
                                            }

                                            Column {
                                                Layout.fillWidth: true
                                                spacing: 1

                                                Text {
                                                    width: parent.width
                                                    text: appRow.modelData.name || ""
                                                    color: Theme.textPrimary
                                                    font.family: Theme.fontDisplay
                                                    font.pixelSize: 13
                                                    font.weight: appRow.isSel ? Font.Bold : Font.Medium
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    width: parent.width
                                                    visible: text.length > 0
                                                    text: appRow.modelData.sub || ""
                                                    color: Theme.textMuted
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 9
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            // Category Badge (APP / FILE / DIR / CMD / SHELL)
                                            Rectangle {
                                                Layout.preferredHeight: 20
                                                Layout.preferredWidth: badgeTxt.implicitWidth + 12
                                                radius: 4
                                                color: appRow.isSel ? Theme.bgVoid : "transparent"
                                                border.width: 1
                                                border.color: appRow.modelData.kind === "cmd" || appRow.modelData.kind === "bgcmd"
                                                              ? Theme.warn
                                                              : (appRow.modelData.kind === "file" ? Theme.ok : Theme.accentBorder)

                                                Text {
                                                    id: badgeTxt
                                                    anchors.centerIn: parent
                                                    text: appRow.isSel ? (appRow.modelData.tag + " ↵") : appRow.modelData.tag
                                                    color: appRow.modelData.kind === "cmd" || appRow.modelData.kind === "bgcmd"
                                                           ? Theme.warn
                                                           : (appRow.modelData.kind === "file" ? Theme.ok : Theme.accent)
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 8
                                                    font.weight: Font.Bold
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: rowMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: dirWin.selectedIdx = appRow.index
                                            onClicked: {
                                                dirWin.selectedIdx = appRow.index;
                                                dirWin.launchSelected();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ---------- RIGHT WING: WORKSPACE MAP + NOTIF LOG + POWER (Stage 4) ----------
                        ColumnLayout {
                            id: sec3Col
                            Layout.fillWidth: false
                            Layout.preferredWidth: 330
                            Layout.minimumWidth: 310
                            Layout.maximumWidth: 340
                            Layout.fillHeight: true
                            spacing: 14
                            opacity: dirWin.stageSec3
                            transform: [
                                Translate { x: (1.0 - dirWin.stageSec3) * 18 },
                                Scale {
                                    origin.x: sec3Col.width / 2
                                    origin.y: sec3Col.height / 2
                                    xScale: 0.96 + 0.04 * dirWin.stageSec3
                                    yScale: 0.88 + 0.12 * dirWin.stageSec3
                                }
                            ]

                            // Workspace Sector Map
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.preferredHeight: 152
                                Layout.minimumHeight: 152
                                Layout.maximumHeight: 152

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.radiusMd
                                    color: Theme.bgCard
                                    border.width: 1
                                    border.color: Theme.borderHairline
                                    clip: true

                                    // Holographic projection scan beam during SEC-03 enter/exit
                                    Rectangle {
                                        visible: dirWin.stageSec3 > 0.03 && dirWin.stageSec3 < 0.97
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        y: parent.height * dirWin.stageSec3 - 10
                                        height: 20
                                        opacity: 0.45 * Math.sin(Math.PI * dirWin.stageSec3)
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: "transparent" }
                                            GradientStop { position: 0.5; color: Theme.isGradient ? Theme.accentEnd : Theme.accent }
                                            GradientStop { position: 1.0; color: "transparent" }
                                        }
                                    }
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 10

                                    Text {
                                        text: "SEC-03 // WORKSPACE SECTORS"
                                        color: Theme.textSecondary
                                        font.family: Theme.fontDisplay
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                        font.letterSpacing: 2.0
                                    }

                                    GridLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        columns: 5
                                        rowSpacing: 6
                                        columnSpacing: 6

                                        Repeater {
                                            model: 10
                                            delegate: Item {
                                                required property int index
                                                readonly property int wsId: index + 1
                                                readonly property bool isCur: SystemState.activeWorkspaceId === wsId
                                                readonly property bool hasWin: dirWin.workspaceHasWindows(wsId)
                                                property bool hov: wMa.containsMouse

                                                Layout.fillWidth: true
                                                Layout.fillHeight: true

                                                Rectangle {
                                                    anchors.fill: parent
                                                    radius: Theme.radiusSm
                                                    color: isCur ? Theme.accentSoft : (hov ? Theme.bgCardHover : "transparent")
                                                    border.width: 1
                                                    border.color: isCur ? Theme.accent : (hasWin ? Theme.borderActive : Theme.borderSubtle)
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: Theme.workspaceLabel(wsId)
                                                    color: isCur ? Theme.accent : (hasWin ? Theme.textPrimary : Theme.textMuted)
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 12
                                                    font.weight: isCur ? Font.Bold : Font.Normal
                                                }

                                                MouseArea {
                                                    id: wMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        Hyprland.dispatch("workspace " + wsId);
                                                        SystemState.closeDirector();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Persistent Notification Feed
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: 160

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.radiusMd
                                    color: Theme.bgCard
                                    border.width: 1
                                    border.color: Theme.borderHairline
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 10

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: false
                                        Text {
                                            text: "FEED // NOTIFICATIONS (" + NotifService.count + ")"
                                            color: Theme.textSecondary
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                            font.letterSpacing: 2.0
                                            Layout.fillWidth: true
                                        }
                                        Text {
                                            visible: NotifService.count > 0
                                            text: "PURGE ALL"
                                            color: purgeMa.containsMouse ? Theme.crit : Theme.textMuted
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            MouseArea {
                                                id: purgeMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: NotifService.clearAll()
                                            }
                                        }
                                    }

                                    Text {
                                        visible: NotifService.count === 0
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        text: "NO PENDING TRANSMISSIONS"
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                    }

                                    ListView {
                                        visible: NotifService.count > 0
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        clip: true
                                        spacing: 6
                                        model: NotifService.notifications

                                        delegate: Rectangle {
                                            required property var modelData
                                            width: ListView.view.width
                                            height: nCol.implicitHeight + 16
                                            radius: Theme.radiusSm
                                            color: nMa.containsMouse ? Theme.bgCardHover : "#66080A0D"
                                            border.width: 1
                                            border.color: Theme.borderSubtle

                                            Rectangle {
                                                anchors.left: parent.left
                                                anchors.leftMargin: 4
                                                anchors.top: parent.top
                                                anchors.topMargin: 8
                                                anchors.bottom: parent.bottom
                                                anchors.bottomMargin: 8
                                                width: 2
                                                radius: 1
                                                color: Theme.accent
                                            }

                                            Column {
                                                id: nCol
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.top: parent.top
                                                anchors.margins: 8
                                                anchors.leftMargin: 12
                                                spacing: 2

                                                Text {
                                                    width: parent.width
                                                    text: (modelData.appName || "SYSTEM").toUpperCase()
                                                    color: Theme.accent
                                                    font.family: Theme.fontDisplay
                                                    font.pixelSize: 8
                                                    font.letterSpacing: 1.6
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    width: parent.width
                                                    text: modelData.summary || ""
                                                    color: Theme.textPrimary
                                                    font.family: Theme.fontDisplay
                                                    font.pixelSize: 11
                                                    font.weight: Font.Medium
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    visible: text.length > 0
                                                    width: parent.width
                                                    text: modelData.body || ""
                                                    textFormat: Text.PlainText
                                                    color: Theme.textSecondary
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 9
                                                    maximumLineCount: 2
                                                    wrapMode: Text.WordWrap
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            MouseArea {
                                                id: nMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: NotifService.dismiss(modelData)
                                            }
                                        }
                                    }
                                }
                            }

                            // Power Matrix
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.preferredHeight: 40
                                Layout.minimumHeight: 40
                                Layout.maximumHeight: 40
                                spacing: 6

                                Repeater {
                                    model: [
                                        { label: "LOCK",    cmd: ["hyprlock"], danger: false },
                                        { label: "SUSPEND", cmd: ["sh", "-c", "(pidof hyprlock || hyprlock &); sleep 0.7; systemctl suspend"], danger: false },
                                        { label: "REBOOT",  cmd: ["systemctl", "reboot"], danger: true },
                                        { label: "HALT",    cmd: ["systemctl", "poweroff"], danger: true }
                                    ]

                                    delegate: Rectangle {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: Theme.radiusSm
                                        color: pMa.containsMouse
                                               ? (modelData.danger ? "#33F43F5E" : Theme.accentSoft)
                                               : Theme.bgCard
                                        border.width: 1
                                        border.color: pMa.containsMouse
                                                      ? (modelData.danger ? Theme.crit : Theme.accent)
                                                      : Theme.borderHairline

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: pMa.containsMouse
                                                   ? (modelData.danger ? Theme.crit : Theme.accent)
                                                   : Theme.textSecondary
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                            font.letterSpacing: 1.5
                                        }

                                        MouseArea {
                                            id: pMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                SystemState.closeDirector();
                                                Quickshell.execDetached(modelData.cmd);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                }
            }
        }
    }
}
