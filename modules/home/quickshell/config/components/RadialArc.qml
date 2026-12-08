import QtQuick
import "../theme"

// JARVIS-inspired concentric segmented optical telemetry ring
// Supports smooth multi-stop optical gradients when gradient accent modes are active.
Item {
    id: root

    property real value: 0.0                // 0.0 .. 1.0
    property string label: ""
    property string valueText: Math.round(value * 100) + "%"
    property string subText: ""
    property color arcColor: Theme.accent
    property bool useThemeGradient: true
    property real ringWidth: 2.5
    property bool compact: false
    property bool showTicks: !compact
    property bool showCenterText: !compact

    property real animatedValue: value
    Behavior on animatedValue {
        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
    }

    onAnimatedValueChanged: canvas.requestPaint()
    onArcColorChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()

    Connections {
        target: Theme
        function onAccentModeChanged() { canvas.requestPaint(); }
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            var cx = width / 2;
            var cy = height / 2;
            var r = Math.min(width, height) / 2 - (root.compact ? 2.5 : 8);
            if (r <= 3) return;

            var startAngle = -Math.PI * 0.5;
            var clamped = Math.max(0, Math.min(1, root.animatedValue));

            // Outer segmented optical reticle ring (non-compact only)
            if (root.showTicks) {
                var outerR = r + 5;
                ctx.lineWidth = 1;
                ctx.strokeStyle = Theme.tickDim.toString();
                for (var t = 0; t < 24; t++) {
                    var ang = (t / 24) * Math.PI * 2 - Math.PI * 0.5;
                    var len = (t % 6 === 0) ? 4 : 2;
                    ctx.beginPath();
                    ctx.moveTo(cx + Math.cos(ang) * (outerR - len), cy + Math.sin(ang) * (outerR - len));
                    ctx.lineTo(cx + Math.cos(ang) * outerR, cy + Math.sin(ang) * outerR);
                    ctx.stroke();
                }

                // Inner subtle drafting circle
                ctx.beginPath();
                ctx.arc(cx, cy, r - 6, 0, Math.PI * 2);
                ctx.strokeStyle = Theme.borderSubtle.toString();
                ctx.lineWidth = 1;
                ctx.stroke();
            }

            // Track ring
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2);
            ctx.strokeStyle = Theme.tickDim.toString();
            ctx.lineWidth = root.ringWidth;
            ctx.stroke();

            // Active sweep arc
            if (clamped > 0.004) {
                var endAngle = startAngle + clamped * Math.PI * 2;
                var strokeStyleVal = root.arcColor.toString();

                // Apply subtle 3-stop gradient when a gradient optical theme is active and arc uses Theme.accent
                if (root.useThemeGradient && Theme.isGradient && root.arcColor === Theme.accent) {
                    var grad = ctx.createLinearGradient(cx - r, cy - r, cx + r, cy + r);
                    grad.addColorStop(0.0, Theme.accent.toString());
                    grad.addColorStop(0.5, Theme.accentMid.toString());
                    grad.addColorStop(1.0, Theme.accentEnd.toString());
                    strokeStyleVal = grad;
                }

                // Soft optical glow halo
                ctx.beginPath();
                ctx.arc(cx, cy, r, startAngle, endAngle);
                ctx.strokeStyle = Qt.rgba(root.arcColor.r, root.arcColor.g, root.arcColor.b, 0.24).toString();
                ctx.lineWidth = root.ringWidth + 3;
                ctx.stroke();

                // Crisp core sweep
                ctx.beginPath();
                ctx.arc(cx, cy, r, startAngle, endAngle);
                ctx.strokeStyle = strokeStyleVal;
                ctx.lineWidth = root.ringWidth;
                ctx.stroke();

                // Bright optical tip dot
                if (!root.compact) {
                    var tx = cx + Math.cos(endAngle) * r;
                    var ty = cy + Math.sin(endAngle) * r;
                    ctx.beginPath();
                    ctx.arc(tx, ty, 2.2, 0, Math.PI * 2);
                    ctx.fillStyle = Theme.textPrimary.toString();
                    ctx.fill();
                }
            }
        }
    }

    Column {
        visible: root.showCenterText
        anchors.centerIn: parent
        spacing: 1

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.valueText
            color: Theme.textPrimary
            font.family: Theme.fontMono
            font.pixelSize: Math.max(12, Math.round(root.height * 0.19))
            font.weight: Font.DemiBold
        }

        Text {
            visible: root.label.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.label
            color: Theme.textSecondary
            font.family: Theme.fontDisplay
            font.pixelSize: 9
            font.letterSpacing: 2.0
            font.capitalization: Font.AllUppercase
        }

        Text {
            visible: root.subText.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.subText
            color: Theme.textMuted
            font.family: Theme.fontMono
            font.pixelSize: 9
        }
    }
}
