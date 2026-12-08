import QtQuick
import "../theme"

// W.I.N.N. // Warmind Interface & Neural Node — Holographic Orbital Core
// Shares OPTIC's monochrome obsidian + Prism drafting language with Director's Acoustic Core,
// while establishing its own distinct Warmind / Stark 3D gyroscopic AI core silhouette.
Item {
    id: orb

    property string stateMode: "idle"   // "idle" | "listening" | "thinking" | "executing" | "speaking"
    property real audioLevel: 0.0       // 0..1 live mic or TTS amplitude
    property bool active: true          // Set false when window is hidden for 0% idle CPU
    property bool hovered: false

    property real phase: 0.0
    property real smoothLevel: 0.0
    property real spinBoost: 1.0
    property real latticePulse: 0.0

    readonly property bool _shouldRun: active && visible

    onStateModeChanged: orbCanvas.requestPaint()
    onVisibleChanged: if (visible) orbCanvas.requestPaint()

    Connections {
        target: Theme
        function onAccentModeChanged() {
            orbCanvas.requestPaint();
        }
    }

    Timer {
        id: animTimer
        interval: 33
        running: orb._shouldRun
        repeat: true
        onTriggered: {
            var targetSpin = 1.0;
            if (orb.stateMode === "thinking") targetSpin = 2.65;
            else if (orb.stateMode === "executing") targetSpin = 3.2;
            else if (orb.stateMode === "listening") targetSpin = 1.55;
            else if (orb.stateMode === "speaking") targetSpin = 1.75;
            else if (orb.hovered) targetSpin = 1.35;

            orb.spinBoost = orb.spinBoost + (targetSpin - orb.spinBoost) * 0.14;
            orb.phase += 0.028 * orb.spinBoost;
            if (orb.phase > 628.3185) orb.phase -= 628.3185;

            var targetLvl = orb.audioLevel;
            if (orb.stateMode === "thinking") {
                targetLvl = Math.max(targetLvl, 0.32 + 0.14 * Math.sin(orb.phase * 3.1));
            } else if (orb.stateMode === "executing") {
                targetLvl = Math.max(targetLvl, 0.48 + 0.18 * Math.sin(orb.phase * 4.5));
            } else if (orb.stateMode === "idle") {
                targetLvl = 0.08 + 0.04 * Math.sin(orb.phase * 0.9);
            }
            var alpha = targetLvl > orb.smoothLevel ? 0.38 : 0.18;
            orb.smoothLevel = orb.smoothLevel + (targetLvl - orb.smoothLevel) * alpha;

            var targetPulse = (orb.stateMode === "thinking" || orb.stateMode === "executing") ? 1.0 : 0.0;
            orb.latticePulse = orb.latticePulse + (targetPulse - orb.latticePulse) * 0.12;

            orbCanvas.requestPaint();
        }
    }

    Canvas {
        id: orbCanvas
        anchors.fill: parent
        antialiasing: true
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        function rgbaStr(c, a) {
            return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + Math.max(0, Math.min(1, a)).toFixed(3) + ")";
        }

        function drawDiamond(ctx, cx, cy, r, rot) {
            ctx.beginPath();
            for (var i = 0; i < 4; i++) {
                var a = rot + i * (Math.PI / 2);
                var x = cx + Math.cos(a) * r;
                var y = cy + Math.sin(a) * r;
                if (i === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }
            ctx.closePath();
        }

        function drawOctagon(ctx, cx, cy, r, rot) {
            ctx.beginPath();
            for (var i = 0; i < 8; i++) {
                var a = rot + i * (Math.PI / 4) + Math.PI / 8;
                var x = cx + Math.cos(a) * r;
                var y = cy + Math.sin(a) * r;
                if (i === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }
            ctx.closePath();
        }

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            if (width <= 10 || height <= 10) return;

            var cx = width / 2;
            var cy = height / 2;
            var maxR = Math.min(cx, cy) - 10;
            var p = orb.phase;
            var lvl = orb.smoothLevel;
            var mode = orb.stateMode;

            // Semantic tint modulation per state while staying anchored to OPTIC Theme
            var primaryCol = (mode === "listening") ? Theme.crit : Theme.accent;
            var midCol = Theme.isGradient ? Theme.accentMid : Theme.textPrimary;
            var endCol = (mode === "executing") ? Theme.ok : (Theme.isGradient ? Theme.accentEnd : Theme.accent);

            // 1. Deep volumetric holographic core bloom
            var bloomR = maxR * (0.82 + lvl * 0.22);
            var bloom = ctx.createRadialGradient(cx, cy, maxR * 0.04, cx, cy, bloomR);
            bloom.addColorStop(0.0, rgbaStr(midCol, 0.26 + lvl * 0.28));
            bloom.addColorStop(0.32, rgbaStr(primaryCol, 0.18 + lvl * 0.20));
            bloom.addColorStop(0.68, rgbaStr(endCol, 0.06 + lvl * 0.08));
            bloom.addColorStop(1.0, rgbaStr(primaryCol, 0.0));
            ctx.fillStyle = bloom;
            ctx.beginPath();
            ctx.arc(cx, cy, bloomR, 0, Math.PI * 2);
            ctx.fill();

            // 2. Outer precision gimbal ring + 48 degree ticks + 4 Warmind cardinal diamonds
            var gimbalR = maxR * 0.94;
            ctx.lineWidth = 1;
            ctx.strokeStyle = rgbaStr(Theme.textPrimary, 0.14);
            ctx.beginPath();
            ctx.arc(cx, cy, gimbalR, 0, Math.PI * 2);
            ctx.stroke();

            for (var tk = 0; tk < 48; tk++) {
                var ta = (tk / 48) * Math.PI * 2 + p * 0.08;
                var major = (tk % 12 === 0);
                var med = (tk % 4 === 0);
                var r0 = gimbalR - (major ? 7 : (med ? 4 : 2));
                var r1 = gimbalR + (major ? 2 : 0);
                ctx.beginPath();
                ctx.moveTo(cx + Math.cos(ta) * r0, cy + Math.sin(ta) * r0);
                ctx.lineTo(cx + Math.cos(ta) * r1, cy + Math.sin(ta) * r1);
                ctx.strokeStyle = major
                    ? rgbaStr(primaryCol, 0.65)
                    : rgbaStr(Theme.textPrimary, med ? 0.22 : 0.10);
                ctx.lineWidth = major ? 1.4 : 1;
                ctx.stroke();
            }

            // Counter-rotating sweeping telemetry arcs
            ctx.lineWidth = 1.6;
            for (var a = 0; a < 3; a++) {
                var sa = p * 0.35 + a * (Math.PI * 2 / 3);
                ctx.beginPath();
                ctx.arc(cx, cy, gimbalR - 8, sa, sa + 0.55 + lvl * 0.35, false);
                ctx.strokeStyle = rgbaStr(Theme.gradientAt(a / 2.0), 0.42 + lvl * 0.38);
                ctx.stroke();
            }

            // 3. Three 3D-projected gyroscopic orbital rings + traveling data nodes
            var orbitR = maxR * (0.74 + lvl * 0.06);
            var rings = [
                { rotZ: p * 0.42,           tiltY: 0.42, speed:  1.15, col: primaryCol, nodes: 2 },
                { rotZ: -p * 0.34 + 1.05,   tiltY: 0.56, speed: -0.95, col: endCol,     nodes: 2 },
                { rotZ: p * 0.26 + 2.15,    tiltY: 0.32, speed:  1.45, col: midCol,     nodes: 1 }
            ];

            var nodePositions = [];
            for (var ri = 0; ri < rings.length; ri++) {
                var rg = rings[ri];
                var segs = 64;
                var cosZ = Math.cos(rg.rotZ);
                var sinZ = Math.sin(rg.rotZ);

                ctx.beginPath();
                for (var s = 0; s <= segs; s++) {
                    var theta = (s / segs) * Math.PI * 2;
                    var lx = Math.cos(theta) * orbitR;
                    var ly = Math.sin(theta) * orbitR * rg.tiltY;
                    var wx = cx + lx * cosZ - ly * sinZ;
                    var wy = cy + lx * sinZ + ly * cosZ;
                    if (s === 0) ctx.moveTo(wx, wy);
                    else ctx.lineTo(wx, wy);
                }
                ctx.closePath();
                ctx.lineWidth = 1.25;
                ctx.strokeStyle = rgbaStr(rg.col, 0.30 + lvl * 0.34);
                ctx.stroke();

                // Traveling telemetry nodes along each gyroscopic orbit
                for (var ni = 0; ni < rg.nodes; ni++) {
                    var nt = p * rg.speed + ni * Math.PI + ri * 1.1;
                    var nlx = Math.cos(nt) * orbitR;
                    var nly = Math.sin(nt) * orbitR * rg.tiltY;
                    var nx = cx + nlx * cosZ - nly * sinZ;
                    var ny = cy + nlx * sinZ + nly * cosZ;
                    nodePositions.push({ x: nx, y: ny, col: rg.col });

                    // Soft node halo
                    ctx.beginPath();
                    ctx.arc(nx, ny, 4.5 + lvl * 2.5, 0, Math.PI * 2);
                    ctx.fillStyle = rgbaStr(rg.col, 0.26 + lvl * 0.25);
                    ctx.fill();

                    // Crisp core dot
                    ctx.beginPath();
                    ctx.arc(nx, ny, 2.0, 0, Math.PI * 2);
                    ctx.fillStyle = rgbaStr(Theme.textPrimary, 0.92);
                    ctx.fill();
                }
            }

            // Neural synapse filaments linking orbiting nodes during thinking/executing
            if (orb.latticePulse > 0.05 && nodePositions.length >= 2) {
                ctx.lineWidth = 1;
                for (var i1 = 0; i1 < nodePositions.length; i1++) {
                    var i2 = (i1 + 1) % nodePositions.length;
                    ctx.beginPath();
                    ctx.moveTo(nodePositions[i1].x, nodePositions[i1].y);
                    ctx.lineTo(cx, cy);
                    ctx.lineTo(nodePositions[i2].x, nodePositions[i2].y);
                    ctx.strokeStyle = rgbaStr(primaryCol, 0.22 * orb.latticePulse);
                    ctx.stroke();
                }
            }

            // 4. Warmind angular geometric lattice (nested octagon + rotating diamond frame)
            var warmindR = maxR * (0.44 + lvl * 0.07);
            drawOctagon(ctx, cx, cy, warmindR * 1.12, -p * 0.22);
            ctx.lineWidth = 1.1;
            ctx.strokeStyle = rgbaStr(endCol, 0.28 + lvl * 0.30);
            ctx.stroke();

            drawDiamond(ctx, cx, cy, warmindR, p * 0.36);
            ctx.lineWidth = 1.5;
            ctx.strokeStyle = rgbaStr(primaryCol, 0.56 + lvl * 0.35);
            ctx.stroke();

            drawDiamond(ctx, cx, cy, warmindR * 0.72, -p * 0.52 + Math.PI / 4);
            ctx.lineWidth = 1.0;
            ctx.strokeStyle = rgbaStr(midCol, 0.36 + lvl * 0.32);
            ctx.stroke();

            // 5. Reactive JARVIS / Warmind harmonic voice shell around the nucleus
            var shellBase = maxR * 0.28;
            var shellPts = 48;
            ctx.beginPath();
            for (var sp = 0; sp <= shellPts; sp++) {
                var ang = (sp / shellPts) * Math.PI * 2;
                var wave1 = Math.sin(ang * 4 + p * 3.4) * 0.55;
                var wave2 = Math.cos(ang * 7 - p * 4.7) * 0.35;
                var wave3 = Math.sin(ang * 11 + p * 2.1) * 0.20;
                var disp = (wave1 + wave2 + wave3) * (maxR * 0.14) * (0.18 + lvl * 1.15);
                var sr = shellBase + disp + lvl * (maxR * 0.06);
                var sx = cx + Math.cos(ang) * sr;
                var sy = cy + Math.sin(ang) * sr;
                if (sp === 0) ctx.moveTo(sx, sy);
                else ctx.lineTo(sx, sy);
            }
            ctx.closePath();
            var shellGrad = ctx.createLinearGradient(cx - shellBase, cy - shellBase, cx + shellBase, cy + shellBase);
            shellGrad.addColorStop(0.0, rgbaStr(primaryCol, 0.85));
            shellGrad.addColorStop(0.5, rgbaStr(midCol, 0.92));
            shellGrad.addColorStop(1.0, rgbaStr(endCol, 0.85));
            ctx.lineWidth = 1.8;
            ctx.strokeStyle = shellGrad;
            ctx.stroke();

            ctx.fillStyle = rgbaStr(primaryCol, 0.10 + lvl * 0.16);
            ctx.fill();

            // 6. Central Warmind diamond nucleus
            var coreR = maxR * (0.11 + lvl * 0.045);
            drawDiamond(ctx, cx, cy, coreR, 0);
            var coreGrad = ctx.createRadialGradient(cx, cy, 1, cx, cy, coreR * 1.4);
            coreGrad.addColorStop(0.0, rgbaStr(Theme.textPrimary, 0.96));
            coreGrad.addColorStop(0.55, rgbaStr(primaryCol, 0.88));
            coreGrad.addColorStop(1.0, rgbaStr(endCol, 0.45));
            ctx.fillStyle = coreGrad;
            ctx.fill();

            // Listening radar pulse ring
            if (mode === "listening") {
                var radar = (p * 0.65) % 1.0;
                ctx.beginPath();
                ctx.arc(cx, cy, shellBase + radar * (maxR - shellBase), 0, Math.PI * 2);
                ctx.lineWidth = 1.4;
                ctx.strokeStyle = rgbaStr(Theme.crit, (1.0 - radar) * 0.65);
                ctx.stroke();
            }
        }
    }
}
