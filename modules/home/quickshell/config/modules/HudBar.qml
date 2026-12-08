import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import "../theme"
import "../services"
import "../components"

// Ambient Optical Telemetry Rail (Destiny restraint + JARVIS micro-gauges)
PanelWindow {
    id: bar

    visible: SystemState.barVisible
    color: "transparent"
    implicitHeight: 34

    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: 8
        left: 12
        right: 12
    }

    exclusionMode: ExclusionMode.Auto
    WlrLayershell.namespace: "optic-bar"
    WlrLayershell.layer: WlrLayer.Top

    // Helper: check if workspace id has any open windows or exists in Hyprland.workspaces
    function workspaceExists(wsId) {
        var list = Hyprland.workspaces.values;
        for (var i = 0; i < list.length; i++) {
            if (list[i].id === wsId) return true;
        }
        return false;
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bgGlass
        radius: Theme.radiusMd
        border.width: 1
        border.color: Theme.borderHairline
        clip: true

        // Subtle optical millimeter ruler ticks along bottom edge
        Canvas {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 5
            onWidthChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = Theme.tickDim.toString();
                for (var x = 16; x < width - 16; x += 24) {
                    var tall = (x % 96 === 16);
                    ctx.fillRect(x, tall ? 1 : 3, 1, tall ? 4 : 2);
                }
            }
        }

        // --- LEFT SECTOR: Command Reticle + Workspace Nodes + Active Window ---
        RowLayout {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            // Director Command Trigger
            Item {
                id: directorBtn
                Layout.preferredWidth: 74
                Layout.preferredHeight: 24

                property bool hovered: dirMa.containsMouse

                Rectangle {
                    anchors.fill: parent
                    color: (SystemState.directorOpen || directorBtn.hovered) ? Theme.accentSoft : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                }

                CornerBrackets {
                    anchors.fill: parent
                    bracketSize: 5
                    restInset: 2
                    active: SystemState.directorOpen || directorBtn.hovered
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 5

                    // Geometric diamond reticle
                    Rectangle {
                        width: 6
                        height: 6
                        anchors.verticalCenter: parent.verticalCenter
                        rotation: 45
                        color: SystemState.directorOpen ? Theme.accent : "transparent"
                        border.width: 1
                        border.color: (SystemState.directorOpen || directorBtn.hovered) ? Theme.accent : Theme.textPrimary
                    }

                    Text {
                        text: "OPTIC"
                        color: (SystemState.directorOpen || directorBtn.hovered) ? Theme.accent : Theme.textPrimary
                        font.family: Theme.fontDisplay
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 2.2
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: dirMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: function(mouse) {
                        if (mouse.button === Qt.RightButton) {
                            SystemState.toggleWheel();
                        } else {
                            SystemState.toggleDirector(false);
                        }
                    }
                }
            }

            // W.I.N.N. Warmind Neural Node Quick Trigger (Left: Toggle · Right: Voice PTT)
            Item {
                id: winnBtn
                Layout.preferredWidth: 74
                Layout.preferredHeight: 24

                property bool hovered: winnMa.containsMouse
                readonly property bool lit: SystemState.winnOpen || WinnService.busy || WinnService.listening || WinnService.speaking

                Rectangle {
                    anchors.fill: parent
                    color: WinnService.listening
                           ? "#38F43F5E"
                           : ((winnBtn.lit || winnBtn.hovered) ? Theme.accentSoft : "transparent")
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                }

                CornerBrackets {
                    anchors.fill: parent
                    bracketSize: 5
                    restInset: 2
                    active: winnBtn.lit || winnBtn.hovered
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 5

                    // Nested Warmind diamond core glyph
                    Item {
                        width: 9
                        height: 9
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.centerIn: parent
                            width: 7
                            height: 7
                            rotation: 45
                            color: "transparent"
                            border.width: 1
                            border.color: WinnService.listening
                                          ? Theme.crit
                                          : ((winnBtn.lit || winnBtn.hovered) ? Theme.accent : Theme.textSecondary)
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: 3
                            height: 3
                            rotation: 45
                            color: WinnService.listening
                                   ? Theme.crit
                                   : (WinnService.busy ? Theme.warn : (winnBtn.lit ? Theme.accent : Theme.textMuted))
                        }
                    }

                    Text {
                        text: "W.I.N.N."
                        color: WinnService.listening
                               ? Theme.crit
                               : ((winnBtn.lit || winnBtn.hovered) ? Theme.accent : Theme.textSecondary)
                        font.family: Theme.fontDisplay
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 1.6
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: winnMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: function(mouse) {
                        if (mouse.button === Qt.RightButton) {
                            if (!SystemState.winnOpen) SystemState.openWinn();
                            WinnService.toggleVoice();
                        } else {
                            SystemState.toggleWinn();
                        }
                    }
                }
            }

            // Hairline divider
            Rectangle {
                Layout.preferredWidth: 1
                Layout.preferredHeight: 14
                color: Theme.borderHairline
            }

            // Workspace Nodes (I - X, show 1..5 always + any occupied 6..10)
            Row {
                spacing: 3

                Repeater {
                    model: 10

                    delegate: Item {
                        id: wsNode
                        required property int index
                        readonly property int wsId: index + 1
                        readonly property bool isActive: SystemState.activeWorkspaceId === wsId
                        readonly property bool isOccupied: bar.workspaceExists(wsId)
                        readonly property bool shouldShow: wsId <= 5 || isActive || isOccupied
                        property bool hovered: wsMa.containsMouse

                        visible: shouldShow
                        width: shouldShow ? 28 : 0
                        height: 24

                        CornerBrackets {
                            anchors.fill: parent
                            bracketSize: 4
                            restInset: 3
                            restOpacity: wsNode.hovered ? 0.6 : 0.0
                            active: wsNode.isActive
                        }

                        // Active bottom accent tick (renders 3-stop gradient for Dusk/Prism)
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 1
                            width: wsNode.isActive ? 18 : (wsNode.isOccupied ? 4 : 0)
                            height: 2
                            radius: 1
                            color: wsNode.isActive ? Theme.accent : Theme.textSecondary
                            Behavior on width { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }

                            Rectangle {
                                visible: wsNode.isActive && Theme.isGradient
                                anchors.fill: parent
                                radius: parent.radius
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: Theme.accent }
                                    GradientStop { position: 0.5; color: Theme.accentMid }
                                    GradientStop { position: 1.0; color: Theme.accentEnd }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: Theme.workspaceLabel(wsNode.wsId)
                            color: wsNode.isActive
                                   ? Theme.textPrimary
                                   : (wsNode.isOccupied ? Theme.textSecondary : Theme.textMuted)
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            font.weight: wsNode.isActive ? Font.Bold : Font.Normal
                        }

                        MouseArea {
                            id: wsMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Hyprland.dispatch("workspace " + wsNode.wsId)
                            onWheel: function(wheel) {
                                if (wheel.angleDelta.y > 0) {
                                    Hyprland.dispatch("workspace e-1");
                                } else if (wheel.angleDelta.y < 0) {
                                    Hyprland.dispatch("workspace e+1");
                                }
                            }
                        }
                    }
                }
            }

            // Hairline divider
            Rectangle {
                Layout.preferredWidth: 1
                Layout.preferredHeight: 14
                color: Theme.borderHairline
            }

            // Active Window Telemetry Label
            Text {
                Layout.maximumWidth: 320
                elide: Text.ElideRight
                text: "// " + SystemState.activeWindowTitle
                color: Theme.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: 11
            }
        }

        // --- CENTER SECTOR: Optical Chronometer ---
        Item {
            id: clockBox
            anchors.centerIn: parent
            width: clockRow.implicitWidth + 24
            height: 24
            property bool hovered: clockMa.containsMouse

            CornerBrackets {
                anchors.fill: parent
                bracketSize: 5
                restInset: 3
                restOpacity: 0.25
                active: clockBox.hovered || SystemState.calendarOpen
            }

            Row {
                id: clockRow
                anchors.centerIn: parent
                spacing: 8

                Text {
                    text: SystemState.dateShort
                    color: Theme.textMuted
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    width: 4
                    height: 1
                    color: Theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: SystemState.timeHMS
                    color: Theme.textPrimary
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.4
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

                MouseArea {
                id: clockMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: function(mouse) {
                    if (mouse.button === Qt.RightButton) {
                        SystemState.toggleDirector(false);
                    } else {
                        SystemState.toggleCalendar();
                    }
                }
            }
        }

        // --- RIGHT SECTOR: Mini JARVIS Gauges + Audio + Battery + Tray + Wheel ---
        RowLayout {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            // Now Playing Media Capsule (Music & Videos via MPRIS)
            Item {
                id: mediaPill
                visible: SystemState.hasMedia
                Layout.preferredWidth: visible ? Math.min(265, mediaRow.implicitWidth + 18) : 0
                Layout.preferredHeight: 24
                property bool hovered: mediaPillMa.containsMouse || prevBarMa.containsMouse || nextBarMa.containsMouse

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusSm
                    color: mediaPill.hovered ? Theme.accentSoft : "#66080A0D"
                    border.width: 1
                    border.color: mediaPill.hovered ? Theme.accentBorder : (SystemState.mediaPlaying ? Theme.borderHairline : Theme.borderSubtle)
                    clip: true
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    // Subtle Prism / accent bottom signal line while playing
                    Rectangle {
                        visible: SystemState.mediaPlaying
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 1.5
                        opacity: mediaPill.hovered ? 0.95 : 0.65
                        color: Theme.accent
                        Rectangle {
                            visible: Theme.isGradient
                            anchors.fill: parent
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Theme.accent }
                                GradientStop { position: 0.5; color: Theme.accentMid }
                                GradientStop { position: 1.0; color: Theme.accentEnd }
                            }
                        }
                    }
                }

                CornerBrackets {
                    anchors.fill: parent
                    bracketSize: 4
                    restInset: 2
                    restOpacity: 0.0
                    active: mediaPill.hovered
                }

                // Base click/wheel interaction (play/pause, scroll next/prev, right-click Director)
                MouseArea {
                    id: mediaPillMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: function(mouse) {
                        var p = SystemState.activePlayer;
                        if (mouse.button === Qt.RightButton) {
                            SystemState.toggleDirector(false);
                        } else if (mouse.button === Qt.MiddleButton) {
                            if (p && p.canGoNext) p.next();
                        } else {
                            if (p && p.canTogglePlaying) p.togglePlaying();
                        }
                    }
                    onWheel: function(wheel) {
                        var p = SystemState.activePlayer;
                        if (!p) return;
                        if (wheel.angleDelta.y > 0 && p.canGoPrevious) p.previous();
                        else if (wheel.angleDelta.y < 0 && p.canGoNext) p.next();
                    }
                }

                Row {
                    id: mediaRow
                    anchors.centerIn: parent
                    spacing: 6

                    // Live JARVIS 5-bar micro-equalizer
                    JarvisWave {
                        width: 16
                        height: 12
                        mode: "mini"
                        active: bar.visible && SystemState.hasMedia
                        playing: SystemState.mediaPlaying
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    // Track / Video title (+ artist/channel if distinct)
                    Text {
                        readonly property string fullLabel: {
                            var t = SystemState.mediaTitle || "";
                            var a = SystemState.mediaArtist || "";
                            if (a.length > 0 && t.toLowerCase().indexOf(a.toLowerCase()) === -1) {
                                return t + "  ·  " + a;
                            }
                            return t;
                        }
                        width: Math.min(mediaPill.hovered ? 178 : 210, implicitWidth)
                        elide: Text.ElideRight
                        text: fullLabel
                        color: SystemState.mediaPlaying ? Theme.textPrimary : Theme.textSecondary
                        font.family: Theme.fontDisplay
                        font.pixelSize: 10
                        font.weight: SystemState.mediaPlaying ? Font.Medium : Font.Normal
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    // Inline hover micro-controls (Prev / Next)
                    Row {
                        visible: mediaPill.hovered
                        spacing: 2
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            text: "‹"
                            color: prevBarMa.containsMouse ? Theme.accent : Theme.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            leftPadding: 2
                            rightPadding: 2
                            MouseArea {
                                id: prevBarMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var p = SystemState.activePlayer;
                                    if (p && p.canGoPrevious) p.previous();
                                }
                            }
                        }

                        Text {
                            text: "›"
                            color: nextBarMa.containsMouse ? Theme.accent : Theme.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            leftPadding: 2
                            rightPadding: 2
                            MouseArea {
                                id: nextBarMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var p = SystemState.activePlayer;
                                    if (p && p.canGoNext) p.next();
                                }
                            }
                        }
                    }
                }
            }

            // CPU + GPU + MEM Mini Radial Gauges
            Row {
                spacing: 8

                Item {
                    width: cpuRow.implicitWidth + 6
                    height: 24
                    Row {
                        id: cpuRow
                        anchors.centerIn: parent
                        spacing: 5
                        RadialArc {
                            width: 18; height: 18
                            compact: true
                            ringWidth: 2
                            value: SystemState.cpuPercent
                            arcColor: SystemState.cpuPercent > 0.85 ? Theme.crit : Theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: "CPU " + Math.round(SystemState.cpuPercent * 100) + "%"
                            color: Theme.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Hyprland.dispatch("exec [float; center; size 1200 760] ghostty --font-size=12 -e btop")
                    }
                }

                Item {
                    visible: SystemState.hasGpu
                    width: visible ? (gpuRow.implicitWidth + 6) : 0
                    height: 24
                    Row {
                        id: gpuRow
                        anchors.centerIn: parent
                        spacing: 5
                        RadialArc {
                            width: 18; height: 18
                            compact: true
                            ringWidth: 2
                            value: SystemState.gpuPercent
                            reverseGradient: true
                            arcColor: SystemState.gpuPercent > 0.85 ? Theme.crit : Theme.accentEnd
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: "GPU " + Math.round(SystemState.gpuPercent * 100) + "%"
                            color: Theme.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Hyprland.dispatch("exec [float; center; size 1200 760] ghostty --font-size=12 -e btop")
                    }
                }

                Item {
                    width: memRow.implicitWidth + 6
                    height: 24
                    Row {
                        id: memRow
                        anchors.centerIn: parent
                        spacing: 5
                        RadialArc {
                            width: 18; height: 18
                            compact: true
                            ringWidth: 2
                            value: SystemState.memPercent
                            arcColor: SystemState.memPercent > 0.85 ? Theme.warn : Theme.textPrimary
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: "MEM " + Math.round(SystemState.memPercent * 100) + "%"
                            color: Theme.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Hyprland.dispatch("exec [float; center; size 1200 760] ghostty --font-size=12 -e btop")
                    }
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 14; color: Theme.borderHairline }

            // Audio Readout (scroll adjusts volume, click toggles mute, right-click opens pavucontrol)
            Item {
                Layout.preferredWidth: volText.implicitWidth + 8
                Layout.preferredHeight: 24

                Text {
                    id: volText
                    anchors.centerIn: parent
                    text: SystemState.muted
                          ? "VOL MUT"
                          : ("VOL " + Math.round(SystemState.volume * 100) + "%")
                    color: SystemState.muted ? Theme.crit : Theme.textPrimary
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: function(mouse) {
                        if (mouse.button === Qt.RightButton) {
                            Quickshell.execDetached(["pavucontrol"]);
                        } else {
                            SystemState.toggleMute();
                        }
                    }
                    onWheel: function(wheel) {
                        SystemState.adjustVolume(wheel.angleDelta.y > 0 ? 3 : -3);
                    }
                }
            }

            // Battery (auto-hidden on desktop hosts)
            Item {
                visible: SystemState.hasBattery
                Layout.preferredWidth: visible ? batText.implicitWidth + 8 : 0
                Layout.preferredHeight: 24

                Text {
                    id: batText
                    anchors.centerIn: parent
                    text: (SystemState.batteryCharging ? "CHG " : "BAT ") + Math.round(SystemState.batteryPercent * 100) + "%"
                    color: (!SystemState.batteryCharging && SystemState.batteryPercent <= 0.20)
                           ? Theme.crit
                           : (SystemState.batteryCharging ? Theme.accent : Theme.textSecondary)
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                }
            }

            // Keyboard layout tag (US / FR)
            Text {
                text: SystemState.kbLayout
                color: Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.weight: Font.Bold
            }

            // Native SystemTray
            Row {
                spacing: 6
                visible: SystemTray.items.values.length > 0

                Repeater {
                    model: SystemTray.items

                    delegate: Item {
                        required property var modelData
                        width: 18
                        height: 18
                        anchors.verticalCenter: parent.verticalCenter

                        IconImage {
                            anchors.fill: parent
                            source: modelData.icon
                            mipmap: true
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            onClicked: function(mouse) {
                                if (mouse.button === Qt.RightButton || modelData.onlyMenu) {
                                    var pos = mapToItem(null, 0, height);
                                    modelData.display(bar, pos.x, pos.y + 4);
                                } else if (mouse.button === Qt.MiddleButton) {
                                    modelData.secondaryActivate();
                                } else {
                                    modelData.activate();
                                }
                            }
                        }
                    }
                }
            }

            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 14; color: Theme.borderHairline }

            // Notification Count / DND Badge
            Item {
                id: notifBadge
                Layout.preferredWidth: notifRow.implicitWidth + 10
                Layout.preferredHeight: 24
                property bool hovered: notifMa.containsMouse

                CornerBrackets {
                    anchors.fill: parent
                    bracketSize: 4
                    restInset: 2
                    restOpacity: notifBadge.hovered ? 0.7 : 0.0
                    active: NotifService.count > 0 && !NotifService.dnd
                }

                Row {
                    id: notifRow
                    anchors.centerIn: parent
                    spacing: 4

                    Rectangle {
                        width: 5
                        height: 5
                        anchors.verticalCenter: parent.verticalCenter
                        color: NotifService.dnd
                               ? Theme.textMuted
                               : (NotifService.count > 0 ? Theme.accent : Theme.borderActive)
                    }

                    Text {
                        text: NotifService.dnd ? "DND" : String(NotifService.count)
                        color: NotifService.count > 0 && !NotifService.dnd ? Theme.textPrimary : Theme.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                    }
                }

                MouseArea {
                    id: notifMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: function(mouse) {
                        if (mouse.button === Qt.RightButton) {
                            NotifService.toggleDnd();
                        } else {
                            SystemState.toggleDirector(false);
                        }
                    }
                }
            }

            // Spider-Man / Tactical Radial Wheel Button
            Item {
                id: wheelBtn
                Layout.preferredWidth: 26
                Layout.preferredHeight: 24
                property bool hovered: wheelMa.containsMouse

                Canvas {
                    id: wheelIconCanvas
                    anchors.fill: parent
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        var cx = width / 2;
                        var cy = height / 2;
                        var col = (SystemState.wheelOpen || wheelBtn.hovered) ? Theme.accent.toString() : Theme.textSecondary.toString();
                        ctx.strokeStyle = col;
                        ctx.lineWidth = 1.2;
                        ctx.beginPath();
                        ctx.arc(cx, cy, 6.5, 0, Math.PI * 2);
                        ctx.stroke();

                        ctx.fillStyle = col;
                        ctx.beginPath();
                        ctx.arc(cx, cy, 2, 0, Math.PI * 2);
                        ctx.fill();
                    }
                    Connections {
                        target: wheelBtn
                        function onHoveredChanged() { wheelIconCanvas.requestPaint(); }
                    }
                    Connections {
                        target: SystemState
                        function onWheelOpenChanged() { wheelIconCanvas.requestPaint(); }
                    }
                    Connections {
                        target: Theme
                        function onAccentModeChanged() { wheelIconCanvas.requestPaint(); }
                    }
                }

                MouseArea {
                    id: wheelMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SystemState.toggleWheel()
                }
            }
        }
    }
}
