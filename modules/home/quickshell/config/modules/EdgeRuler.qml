import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

// Subtle JARVIS-style optical peripheral tick-rulers on left and right edges.
// Completely click-through (empty mask) and reserves zero screen space.
Scope {
    id: root
    required property var screen

    // Left Edge Ruler (Workspace altitude scale)
    PanelWindow {
        screen: root.screen
        visible: SystemState.edgeRulersVisible
        color: "transparent"
        implicitWidth: 16

        anchors {
            left: true
            top: true
            bottom: true
        }

        margins {
            top: 54
            bottom: 20
        }

        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "optic-rulers"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        // Empty region = 100% click-through
        mask: Region {}

        readonly property int wsClamped: Math.max(1, Math.min(10, SystemState.activeWorkspaceId))
        property real activeY: height > 0 ? ((wsClamped - 0.5) / 10.0) * height : 0
        Behavior on activeY {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }

        Canvas {
            id: leftCanvas
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                var steps = 40;
                for (var i = 0; i <= steps; i++) {
                    var y = Math.round((i / steps) * (height - 2)) + 1;
                    var major = (i % 4 === 0);
                    ctx.fillStyle = major ? Theme.borderHairline.toString() : Theme.tickDim.toString();
                    ctx.fillRect(0, y, major ? 7 : 3, 1);
                }
            }
        }

        // Gliding optical workspace chevron notch
        Rectangle {
            x: 0
            y: parent.activeY - 10
            width: 2
            height: 20
            color: Theme.accent
            opacity: 0.85
        }
        Rectangle {
            x: 2
            y: parent.activeY - 0.5
            width: 8
            height: 1
            color: Theme.accent
            opacity: 0.75
        }
    }

    // Right Edge Ruler (Subtle CPU load telemetry scale)
    PanelWindow {
        screen: root.screen
        visible: SystemState.edgeRulersVisible
        color: "transparent"
        implicitWidth: 16

        anchors {
            right: true
            top: true
            bottom: true
        }

        margins {
            top: 54
            bottom: 20
        }

        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "optic-rulers"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        mask: Region {}

        property real loadHeight: Math.max(8, height * SystemState.cpuPercent)
        Behavior on loadHeight {
            NumberAnimation { duration: 360; easing.type: Easing.OutCubic }
        }

        Canvas {
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                var steps = 40;
                for (var i = 0; i <= steps; i++) {
                    var y = Math.round((i / steps) * (height - 2)) + 1;
                    var major = (i % 4 === 0);
                    var len = major ? 7 : 3;
                    ctx.fillStyle = major ? Theme.borderHairline.toString() : Theme.tickDim.toString();
                    ctx.fillRect(width - len, y, len, 1);
                }
            }
        }

        // Bottom-up optical telemetry fill hairline (3-stop vertical gradient in Dusk/Prism)
        Rectangle {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: 2
            height: parent.loadHeight
            color: SystemState.cpuPercent > 0.85 ? Theme.crit : Theme.accentEnd
            opacity: 0.72

            Rectangle {
                visible: Theme.isGradient && SystemState.cpuPercent <= 0.85
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.accent }
                    GradientStop { position: 0.5; color: Theme.accentMid }
                    GradientStop { position: 1.0; color: Theme.accentEnd }
                }
            }
        }
    }
}
