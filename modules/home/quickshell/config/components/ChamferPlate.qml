import QtQuick
import "../theme"

// Tactical AR 45-degree chamfered obsidian plate (Spider-Man / FUI geometry)
Canvas {
    id: root

    property real cut: 10
    property bool cutTopLeft: false
    property bool cutTopRight: true
    property bool cutBottomLeft: true
    property bool cutBottomRight: false
    property color fillColor: Theme.bgGlassHeavy
    property color strokeColor: Theme.borderHairline
    property real strokeWidth: 1
    property bool accentLeftBar: false
    property color accentBarColor: Theme.accent

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onFillColorChanged: requestPaint()
    onStrokeColorChanged: requestPaint()
    onAccentBarColorChanged: requestPaint()
    onCutChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        if (width <= 2 || height <= 2) return;

        var pad = 0.5;
        var w = width - pad * 2;
        var h = height - pad * 2;
        var c = Math.min(cut, Math.min(w, h) * 0.45);

        var tl = cutTopLeft ? c : 0;
        var tr = cutTopRight ? c : 0;
        var br = cutBottomRight ? c : 0;
        var bl = cutBottomLeft ? c : 0;

        ctx.beginPath();
        ctx.moveTo(pad + tl, pad);
        ctx.lineTo(pad + w - tr, pad);
        if (tr > 0) ctx.lineTo(pad + w, pad + tr);
        ctx.lineTo(pad + w, pad + h - br);
        if (br > 0) ctx.lineTo(pad + w - br, pad + h);
        ctx.lineTo(pad + bl, pad + h);
        if (bl > 0) ctx.lineTo(pad, pad + h - bl);
        ctx.lineTo(pad, pad + tl);
        ctx.closePath();

        ctx.fillStyle = fillColor.toString();
        ctx.fill();

        if (strokeWidth > 0) {
            ctx.lineWidth = strokeWidth;
            ctx.strokeStyle = strokeColor.toString();
            ctx.stroke();
        }

        if (accentLeftBar) {
            ctx.fillStyle = accentBarColor.toString();
            ctx.fillRect(pad, pad + tl, 2, h - tl - bl);
        }
    }
}
