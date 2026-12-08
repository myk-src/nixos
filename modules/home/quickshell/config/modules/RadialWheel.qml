import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"
import "../services"
import "../components"

// Spider-Man / Tactical AR 8-Sector Radial Gadget Wheel
// Sweep cursor in any direction and click (or press 1-8) to fire action.
PanelWindow {
    id: wheelWin

    visible: SystemState.wheelOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "optic-wheel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: SystemState.wheelOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property int hoveredIndex: -1
    property real cursorAngleDeg: 0

    readonly property var actions: [
        { key: "1", title: "TERMINAL",   sub: "GHOSTTY // SHELL",   glyph: "❯_", action: "terminal" },
        { key: "2", title: "DIRECTOR",   sub: "COMMAND // MATRIX",  glyph: "◈",  action: "director" },
        { key: "3", title: "CAPTURE",    sub: "SWAPPY // REGION",   glyph: "⊞",  action: "screenshot" },
        { key: "4", title: "EYEDROP",    sub: "HYPRPICKER // HEX",  glyph: "◎",  action: "picker" },
        { key: "5", title: "BACKDROP",   sub: "WALLPAPER // CYCLE", glyph: "▣",  action: "wallpaper" },
        { key: "6", title: "POWER",      sub: "PROFILE // CYCLE",   glyph: "⚡", action: "power" },
        { key: "7", title: "MEDIA",      sub: "PLAY // PAUSE",      glyph: "▶",  action: "media" },
        { key: "8", title: "LOCK",       sub: "HYPRLOCK // SECURE", glyph: "⊘",  action: "lock" }
    ]

    function triggerAction(idx) {
        if (idx < 0 || idx >= actions.length) return;
        var act = actions[idx].action;
        SystemState.closeWheel(true);
        if (act === "terminal") {
            Quickshell.execDetached(["ghostty", "--gtk-single-instance=true"]);
        } else if (act === "director") {
            SystemState.openDirector(true);
        } else if (act === "screenshot") {
            Quickshell.execDetached(["screenshot", "--swappy"]);
        } else if (act === "picker") {
            Quickshell.execDetached(["hyprpicker", "-a"]);
        } else if (act === "wallpaper") {
            Quickshell.execDetached(["random-wallpaper"]);
        } else if (act === "power") {
            SystemState.cyclePowerProfile();
        } else if (act === "media") {
            if (SystemState.activePlayer && SystemState.activePlayer.canTogglePlaying) {
                SystemState.activePlayer.togglePlaying();
            } else {
                Quickshell.execDetached(["playerctl", "play-pause"]);
            }
        } else if (act === "lock") {
            Quickshell.execDetached(["hyprlock"]);
        }
    }

    onVisibleChanged: {
        if (visible) {
            hoveredIndex = -1;
            keyScope.forceActiveFocus();
            wheelCanvas.requestPaint();
        }
    }

    // Dim veil behind wheel
    Rectangle {
        anchors.fill: parent
        color: "#8805070A"
    }

    FocusScope {
        id: keyScope
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: SystemState.closeWheel()
        Keys.onPressed: function(event) {
            if (event.key >= Qt.Key_1 && event.key <= Qt.Key_8) {
                wheelWin.triggerAction(event.key - Qt.Key_1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (wheelWin.hoveredIndex >= 0) {
                    wheelWin.triggerAction(wheelWin.hoveredIndex);
                }
                event.accepted = true;
            }
        }

        // Fullscreen pointer tracking — sweep anywhere around center!
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            onPositionChanged: function(mouse) {
                var cx = width / 2;
                var cy = height / 2;
                var dx = mouse.x - cx;
                var dy = mouse.y - cy;
                var dist = Math.sqrt(dx * dx + dy * dy);

                if (dist < 62) {
                    if (wheelWin.hoveredIndex !== -1) {
                        wheelWin.hoveredIndex = -1;
                        wheelCanvas.requestPaint();
                    }
                    return;
                }

                // 0 deg = top (12 o'clock), clockwise
                var deg = (Math.atan2(dy, dx) * 180 / Math.PI + 90 + 360) % 360;
                wheelWin.cursorAngleDeg = deg;
                var sector = Math.floor(((deg + 22.5) % 360) / 45);
                if (sector !== wheelWin.hoveredIndex) {
                    wheelWin.hoveredIndex = sector;
                    wheelCanvas.requestPaint();
                } else {
                    wheelCanvas.requestPaint();
                }
            }

            onClicked: function(mouse) {
                if (mouse.button === Qt.RightButton) {
                    SystemState.closeWheel();
                    return;
                }
                var cx = width / 2;
                var cy = height / 2;
                var dx = mouse.x - cx;
                var dy = mouse.y - cy;
                var dist = Math.sqrt(dx * dx + dy * dy);

                if (dist < 62 || dist > 270) {
                    SystemState.closeWheel();
                } else if (wheelWin.hoveredIndex >= 0) {
                    wheelWin.triggerAction(wheelWin.hoveredIndex);
                }
            }
        }

        // Centered Precision Radial Wheel Assembly
        Item {
            id: wheelAssembly
            width: 480
            height: 480
            anchors.centerIn: parent
            scale: wheelWin.visible ? 1.0 : 0.84
            rotation: wheelWin.visible ? 0 : -18
            opacity: wheelWin.visible ? 1.0 : 0.0

            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutExpo } }
            Behavior on rotation { NumberAnimation { duration: 260; easing.type: Easing.OutExpo } }
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            Canvas {
                id: wheelCanvas
                anchors.fill: parent
                antialiasing: true

                Connections {
                    target: Theme
                    function onAccentModeChanged() { wheelCanvas.requestPaint(); }
                }

                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);

                    var cx = width / 2;
                    var cy = height / 2;
                    var innerR = 72;
                    var outerR = 192;
                    var outerReticleR = 212;
                    var count = wheelWin.actions.length;
                    var step = (Math.PI * 2) / count;
                    var gap = 0.045;

                    // Outer optical compass degree ticks
                    ctx.lineWidth = 1;
                    for (var t = 0; t < 72; t++) {
                        var ang = (t / 72) * Math.PI * 2 - Math.PI / 2;
                        var major = (t % 9 === 0);
                        var r1 = outerReticleR;
                        var r2 = outerReticleR + (major ? 10 : 4);
                        ctx.strokeStyle = major ? Theme.borderActive.toString() : Theme.tickDim.toString();
                        ctx.beginPath();
                        ctx.moveTo(cx + Math.cos(ang) * r1, cy + Math.sin(ang) * r1);
                        ctx.lineTo(cx + Math.cos(ang) * r2, cy + Math.sin(ang) * r2);
                        ctx.stroke();
                    }

                    // 8 Radial Sectors
                    for (var i = 0; i < count; i++) {
                        var isHov = (i === wheelWin.hoveredIndex);
                        var centerAng = i * step - Math.PI / 2;
                        var a0 = centerAng - step / 2 + gap;
                        var a1 = centerAng + step / 2 - gap;
                        var rIn = innerR + (isHov ? 2 : 0);
                        var rOut = outerR + (isHov ? 12 : 0);

                        ctx.beginPath();
                        ctx.arc(cx, cy, rOut, a0, a1, false);
                        ctx.arc(cx, cy, rIn, a1, a0, true);
                        ctx.closePath();

                        ctx.fillStyle = isHov ? Theme.accentSoft.toString() : Theme.bgGlassHeavy.toString();
                        ctx.fill();

                        var rimStyle = Theme.accent.toString();
                        if (Theme.isGradient) {
                            var rg = ctx.createLinearGradient(cx - rOut, cy - rOut, cx + rOut, cy + rOut);
                            rg.addColorStop(0.0, Theme.accent.toString());
                            rg.addColorStop(0.5, Theme.accentMid.toString());
                            rg.addColorStop(1.0, Theme.accentEnd.toString());
                            rimStyle = rg;
                        }

                        ctx.lineWidth = isHov ? 1.6 : 1;
                        ctx.strokeStyle = isHov ? rimStyle : Theme.borderHairline.toString();
                        ctx.stroke();

                        // Bright outer kinetic rim highlight on active wedge
                        if (isHov) {
                            ctx.beginPath();
                            ctx.arc(cx, cy, rOut + 5, a0 + 0.03, a1 - 0.03, false);
                            ctx.lineWidth = 2.5;
                            ctx.strokeStyle = rimStyle;
                            ctx.stroke();
                        }
                    }

                    // Inner hub ring
                    ctx.beginPath();
                    ctx.arc(cx, cy, 62, 0, Math.PI * 2);
                    ctx.fillStyle = Theme.bgVoid.toString();
                    ctx.fill();
                    ctx.lineWidth = 1.2;
                    ctx.strokeStyle = wheelWin.hoveredIndex >= 0 ? Theme.accent.toString() : Theme.borderHairline.toString();
                    ctx.stroke();

                    // Live pointer direction tick inside hub
                    if (wheelWin.hoveredIndex >= 0) {
                        var pRad = (wheelWin.cursorAngleDeg - 90) * Math.PI / 180;
                        ctx.beginPath();
                        ctx.moveTo(cx + Math.cos(pRad) * 52, cy + Math.sin(pRad) * 52);
                        ctx.lineTo(cx + Math.cos(pRad) * 62, cy + Math.sin(pRad) * 62);
                        ctx.lineWidth = 2.5;
                        ctx.strokeStyle = Theme.accent.toString();
                        ctx.stroke();
                    }
                }
            }

            // Sector Labels placed cleanly around the ring
            Repeater {
                model: wheelWin.actions

                delegate: Item {
                    required property var modelData
                    required property int index
                    readonly property bool isHov: wheelWin.hoveredIndex === index
                    readonly property real rad: (index * 45 - 90) * Math.PI / 180
                    property real radius: isHov ? 138 : 132

                    width: 88
                    height: 52
                    x: (wheelAssembly.width / 2) + Math.cos(rad) * radius - width / 2
                    y: (wheelAssembly.height / 2) + Math.sin(rad) * radius - height / 2

                    Behavior on radius { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 3

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.glyph
                            color: isHov ? Theme.accent : Theme.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 16
                            font.weight: Font.Bold
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.title
                            color: isHov ? Theme.textPrimary : Theme.textSecondary
                            font.family: Theme.fontDisplay
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            font.letterSpacing: 1.6
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "[" + modelData.key + "]"
                            color: isHov ? Theme.accent : Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: 8
                        }
                    }
                }
            }

            // Center Hub Telemetry Readout
            Column {
                anchors.centerIn: parent
                spacing: 3

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: wheelWin.hoveredIndex >= 0
                          ? (String(Math.round(wheelWin.cursorAngleDeg)).padStart(3, "0") + "°")
                          : "OPTIC"
                    color: Theme.accent
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    font.letterSpacing: 1.5
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: wheelWin.hoveredIndex >= 0
                          ? wheelWin.actions[wheelWin.hoveredIndex].title
                          : "RADIAL"
                    color: Theme.textPrimary
                    font.family: Theme.fontDisplay
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    font.letterSpacing: 2.0
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: wheelWin.hoveredIndex >= 0
                          ? wheelWin.actions[wheelWin.hoveredIndex].sub
                          : "ESC // CLOSE"
                    color: Theme.textMuted
                    font.family: Theme.fontMono
                    font.pixelSize: 8
                }
            }
        }
    }
}
