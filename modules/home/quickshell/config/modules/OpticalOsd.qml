import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

// Floating Chamfered + Concentric Radial Optical OSD (replaces SwayOSD)
PanelWindow {
    id: osdWin

    visible: SystemState.osdVisible || osdContainer.opacity > 0.01
    color: "transparent"
    implicitWidth: 300
    implicitHeight: 84

    anchors {
        bottom: true
    }

    margins {
        bottom: 64
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "optic-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Click-through
    mask: Region {}

    Item {
        id: osdContainer
        anchors.fill: parent
        opacity: SystemState.osdVisible ? 1.0 : 0.0
        scale: SystemState.osdVisible ? 1.0 : 0.96

        Behavior on opacity { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }

        ChamferPlate {
            anchors.fill: parent
            cut: 12
            cutTopLeft: false
            cutTopRight: true
            cutBottomLeft: true
            cutBottomRight: false
            fillColor: Theme.bgGlassHeavy
            strokeColor: SystemState.osdMuted ? Theme.crit : Theme.accentBorder
            accentLeftBar: true
            accentBarColor: SystemState.osdMuted ? Theme.crit : Theme.accent
        }

        Row {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 18
            spacing: 14

            // JARVIS Mini Concentric Telemetry Ring
            RadialArc {
                width: 54
                height: 54
                anchors.verticalCenter: parent.verticalCenter
                value: SystemState.osdMuted ? 0.0 : SystemState.osdValue
                arcColor: SystemState.osdMuted ? Theme.crit : Theme.accent
                ringWidth: 2.5
                showTicks: true
                showCenterText: true
                valueText: SystemState.osdMuted ? "X" : (Math.round(SystemState.osdValue * 100) + "")
                label: ""
            }

            // Readout + Segmented Optical Bar
            Column {
                width: parent.width - 70
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Row {
                    width: parent.width
                    Text {
                        text: SystemState.osdLabel
                        color: Theme.textSecondary
                        font.family: Theme.fontDisplay
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 2.0
                        width: parent.width - valLabel.implicitWidth
                        elide: Text.ElideRight
                    }
                    Text {
                        id: valLabel
                        text: SystemState.osdSubtext
                        color: SystemState.osdMuted ? Theme.crit : Theme.textPrimary
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }
                }

                // 20-segment optical meter
                Row {
                    width: parent.width
                    spacing: 3
                    Repeater {
                        model: 20
                        delegate: Rectangle {
                            required property int index
                            readonly property real threshold: (index + 1) / 20.0
                            readonly property bool lit: !SystemState.osdMuted && SystemState.osdValue >= (threshold - 0.025)
                            width: (parent.width - 19 * 3) / 20
                            height: lit ? 8 : 5
                            radius: 1
                            anchors.verticalCenter: parent.verticalCenter
                            color: lit ? Theme.gradientAt(index / 19.0) : Theme.tickDim
                            Behavior on color { ColorAnimation { duration: 80 } }
                        }
                    }
                }
            }
        }
    }
}
