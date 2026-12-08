import QtQuick
import "../theme"

// JARVIS-inspired Acoustic Core & Multi-Harmonic Voice Waveform
// Modes:
//   "halo"   — Circular orbital voice-core ring wrapping album art / reticle
//   "ribbon" — Horizontal 3-layer harmonic oscilloscope (JARVIS speaking wave)
//   "mini"   — Compact 5-bar micro-equalizer for HudBar media telemetry
Item {
    id: root

    property string mode: "ribbon"   // "halo" | "ribbon" | "mini"
    property bool active: true       // Drives animation timer (set false when hidden)
    property bool playing: false     // MPRIS playing state
    property var bars: []            // Optional live 0..1 spectrum bars from optic-cava-stream
    property real innerRadius: 27    // Used in "halo" mode (radius of inner circular art)

    property real phase: 0.0
    property real smoothEnergy: 0.0
    property var smoothBars: [
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    ]

    readonly property bool _shouldTick: active && visible && (playing || smoothEnergy > 0.015)

    onPlayingChanged: waveCanvas.requestPaint()
    onVisibleChanged: if (visible) waveCanvas.requestPaint()

    Connections {
        target: Theme
        function onAccentModeChanged() {
            waveCanvas.requestPaint();
        }
    }

    Timer {
        id: tickTimer
        interval: root.mode === "mini" ? 45 : 33
        running: root._shouldTick
        repeat: true
        onTriggered: {
            root.phase += root.mode === "mini" ? 0.22 : 0.14;
            if (root.phase > 628.3185) root.phase -= 628.3185;

            var hasLive = root.bars && root.bars.length > 0;
            var sum = 0.0;
            var next = root.smoothBars.slice();
            var n = next.length;

            for (var i = 0; i < n; i++) {
                var raw = 0.0;
                if (hasLive) {
                    var idx = Math.min(root.bars.length - 1, Math.floor(i * root.bars.length / n));
                    raw = Math.max(0.0, Math.min(1.0, root.bars[idx] || 0.0));
                }
                // Gentle organic JARVIS harmonic floor while playing (so dialogue pauses still breathe)
                if (root.playing) {
                    var synth = 0.14 + 0.12 * Math.sin(root.phase * 1.3 + i * 0.55)
                                     + 0.08 * Math.cos(root.phase * 2.1 - i * 0.85);
                    if (raw < synth * 0.75) {
                        raw = Math.max(raw, synth * 0.65);
                    }
                } else {
                    raw = 0.0;
                }
                // Snappy attack, smooth release
                var alpha = raw > next[i] ? 0.52 : 0.22;
                next[i] = next[i] + (raw - next[i]) * alpha;
                sum += next[i];
            }

            root.smoothBars = next;
            var avg = sum / n;
            var targetE = root.playing ? Math.max(0.18, avg) : 0.0;
            root.smoothEnergy = root.smoothEnergy + (targetE - root.smoothEnergy) * (targetE > root.smoothEnergy ? 0.4 : 0.18);
            waveCanvas.requestPaint();
        }
    }

    Canvas {
        id: waveCanvas
        anchors.fill: parent
        antialiasing: true
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        function rgbaStr(c, a) {
            return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a.toFixed(3) + ")";
        }

        function buildHorizGradient(ctx, x0, x1, alpha) {
            var g = ctx.createLinearGradient(x0, 0, x1, 0);
            if (Theme.isGradient) {
                g.addColorStop(0.0, rgbaStr(Theme.accent, alpha));
                g.addColorStop(0.5, rgbaStr(Theme.accentMid, alpha));
                g.addColorStop(1.0, rgbaStr(Theme.accentEnd, alpha));
            } else {
                g.addColorStop(0.0, rgbaStr(Theme.accent, alpha * 0.7));
                g.addColorStop(0.5, rgbaStr(Theme.accent, alpha));
                g.addColorStop(1.0, rgbaStr(Theme.textPrimary, alpha * 0.85));
            }
            return g;
        }

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            if (width <= 2 || height <= 2) return;

            if (root.mode === "halo") {
                paintHalo(ctx);
            } else if (root.mode === "mini") {
                paintMini(ctx);
            } else {
                paintRibbon(ctx);
            }
        }

        function paintHalo(ctx) {
            var cx = width / 2;
            var cy = height / 2;
            var baseR = Math.min(cx, cy) - 10;
            var innerR = Math.min(root.innerRadius, baseR - 4);
            var maxReach = Math.max(4, Math.min(cx, cy) - innerR - 2);
            var n = 36;
            var bars = root.smoothBars;
            var energy = root.smoothEnergy;

            // 1. Subtle rotating outer calibration arcs (JARVIS reticle)
            var rot = root.phase * 0.18;
            ctx.lineWidth = 1;
            ctx.strokeStyle = rgbaStr(Theme.accent, root.playing ? 0.34 : 0.16);
            for (var a = 0; a < 3; a++) {
                var sa = rot + a * (Math.PI * 2 / 3);
                ctx.beginPath();
                ctx.arc(cx, cy, innerR + maxReach * 0.85, sa, sa + 0.72, false);
                ctx.stroke();
            }

            // Counter-rotating inner hairline arc
            ctx.strokeStyle = rgbaStr(Theme.accentEnd, root.playing ? 0.30 : 0.14);
            for (var b = 0; b < 2; b++) {
                var sb = -rot * 1.4 + b * Math.PI + 0.4;
                ctx.beginPath();
                ctx.arc(cx, cy, innerR + 3, sb, sb + 0.95, false);
                ctx.stroke();
            }

            // 2. Soft harmonic closed wave halo around the art
            var pts = [];
            for (var i = 0; i < n; i++) {
                var ang = (i / n) * Math.PI * 2 - Math.PI / 2;
                var bIdx = Math.floor((i % (n / 2)) * bars.length / (n / 2));
                var v = bars[bIdx] || 0;
                var harmonic = Math.sin(ang * 3 + root.phase * 1.4) * 0.22 + Math.cos(ang * 5 - root.phase * 1.9) * 0.14;
                var amp = (v * 0.82 + Math.max(0, harmonic) * energy * 0.55) * (maxReach - 2);
                var r = innerR + 2.5 + amp;
                pts.push({ x: cx + Math.cos(ang) * r, y: cy + Math.sin(ang) * r, v: v, ang: ang });
            }

            // Translucent acoustic glow ribbon
            ctx.beginPath();
            for (var p = 0; p < n; p++) {
                var cur = pts[p];
                var nxt = pts[(p + 1) % n];
                var mx = (cur.x + nxt.x) / 2;
                var my = (cur.y + nxt.y) / 2;
                if (p === 0) {
                    var prev = pts[n - 1];
                    ctx.moveTo((prev.x + cur.x) / 2, (prev.y + cur.y) / 2);
                }
                ctx.quadraticCurveTo(cur.x, cur.y, mx, my);
            }
            ctx.closePath();
            ctx.lineWidth = 1.6;
            ctx.strokeStyle = buildHorizGradient(ctx, cx - baseR, cx + baseR, root.playing ? 0.88 : 0.32);
            ctx.stroke();

            // 3. Crisp radial acoustic ticks (36 symmetric spokes)
            ctx.lineCap = "round";
            for (var k = 0; k < n; k++) {
                var ang2 = (k / n) * Math.PI * 2 - Math.PI / 2;
                var bi = Math.floor((k % (n / 2)) * bars.length / (n / 2));
                var bv = bars[bi] || 0;
                var len = 2.0 + bv * (maxReach - 3.5);
                var r0 = innerR + 2;
                var r1 = r0 + len;
                var t = (Math.cos(ang2) + 1) * 0.5;
                var col = Theme.gradientAt(t);
                ctx.beginPath();
                ctx.moveTo(cx + Math.cos(ang2) * r0, cy + Math.sin(ang2) * r0);
                ctx.lineTo(cx + Math.cos(ang2) * r1, cy + Math.sin(ang2) * r1);
                ctx.lineWidth = 1.4;
                ctx.strokeStyle = rgbaStr(col, root.playing ? (0.35 + bv * 0.65) : 0.18);
                ctx.stroke();
            }
        }

        function paintRibbon(ctx) {
            var w = width;
            var h = height;
            var cy = h / 2;
            var bars = root.smoothBars;
            var energy = root.smoothEnergy;

            // Baseline drafting hairline + subtle tick marks
            ctx.strokeStyle = Theme.borderSubtle.toString();
            ctx.lineWidth = 1;
            ctx.beginPath();
            ctx.moveTo(0, cy + 0.5);
            ctx.lineTo(w, cy + 0.5);
            ctx.stroke();

            var samples = 48;
            var maxAmp = (h * 0.44);

            // Helper to sample symmetric JARVIS voice envelope at normalized u in [0..1]
            function sampleWave(u, layerFreq, layerPhase, scale) {
                // Hann window tapers smoothly to 0 at left and right ends
                var win = Math.pow(Math.sin(Math.PI * u), 1.35);
                // Symmetric spectrum lookup (bass in center, treble toward edges — classic JARVIS core)
                var distFromCenter = Math.abs(u - 0.5) * 2.0;
                var bIdx = Math.min(bars.length - 1, Math.floor(distFromCenter * (bars.length - 1)));
                var spec = bars[bIdx] || 0;
                var carrier = Math.sin(u * Math.PI * layerFreq + root.phase * layerPhase) * 0.62
                            + Math.sin(u * Math.PI * (layerFreq * 1.73) - root.phase * (layerPhase * 1.35)) * 0.38;
                var amp = (0.08 * energy + spec * 0.92) * win * maxAmp * scale;
                return carrier * amp;
            }

            // Soft mirrored harmonic fill for primary voice envelope
            if (energy > 0.02) {
                ctx.beginPath();
                ctx.moveTo(0, cy);
                for (var s = 0; s <= samples; s++) {
                    var u = s / samples;
                    var y = cy - Math.abs(sampleWave(u, 4.0, 1.25, 0.92));
                    ctx.lineTo(u * w, y);
                }
                for (var s2 = samples; s2 >= 0; s2--) {
                    var u2 = s2 / samples;
                    var y2 = cy + Math.abs(sampleWave(u2, 4.0, 1.25, 0.92));
                    ctx.lineTo(u2 * w, y2);
                }
                ctx.closePath();
                ctx.fillStyle = buildHorizGradient(ctx, 0, w, 0.14);
                ctx.fill();
            }

            // 3 layered smooth harmonic ribbons (JARVIS talking effect)
            var layers = [
                { freq: 6.5, speed: -1.65, scale: 0.58, width: 1.0, alpha: root.playing ? 0.32 : 0.12 },
                { freq: 4.5, speed:  1.15, scale: 0.80, width: 1.3, alpha: root.playing ? 0.58 : 0.18 },
                { freq: 3.2, speed:  1.45, scale: 1.00, width: 1.9, alpha: root.playing ? 0.95 : 0.28 }
            ];

            for (var li = 0; li < layers.length; li++) {
                var L = layers[li];
                ctx.beginPath();
                for (var j = 0; j <= samples; j++) {
                    var uj = j / samples;
                    var xj = uj * w;
                    var yj = cy + sampleWave(uj, L.freq, L.speed, L.scale);
                    if (j === 0) ctx.moveTo(xj, yj);
                    else ctx.lineTo(xj, yj);
                }
                ctx.lineWidth = L.width;
                ctx.lineCap = "round";
                ctx.lineJoin = "round";
                ctx.strokeStyle = buildHorizGradient(ctx, 0, w, L.alpha);
                ctx.stroke();
            }
        }

        function paintMini(ctx) {
            var count = 5;
            var gap = 2;
            var barW = Math.max(1.5, (width - gap * (count - 1)) / count);
            var h = height;
            ctx.lineCap = "round";

            for (var i = 0; i < count; i++) {
                var x = i * (barW + gap);
                var t = i / (count - 1);
                var col = Theme.gradientAt(t);
                var val = 0.16;
                if (root.playing) {
                    var wave = 0.5 + 0.5 * Math.sin(root.phase * (1.2 + i * 0.27) + i * 1.35);
                    var wave2 = 0.5 + 0.5 * Math.cos(root.phase * 0.9 - i * 0.9);
                    val = 0.22 + (wave * 0.62 + wave2 * 0.16) * (i === 2 ? 1.0 : (i === 1 || i === 3 ? 0.86 : 0.68));
                }
                var bh = Math.max(2.5, val * (h - 2));
                var y = (h - bh) / 2;
                ctx.fillStyle = rgbaStr(col, root.playing ? 0.92 : 0.42);
                ctx.fillRect(x, y, barW, bh);
            }
        }
    }
}
