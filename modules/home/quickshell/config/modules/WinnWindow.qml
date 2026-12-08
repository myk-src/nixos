import QtQuick
import QtQuick.Layouts
import Quickshell
import "../theme"
import "../services"
import "../components"

// W.I.N.N. // Warmind Interface & Neural Node
// Real Wayland toplevel FloatingWindow so Hyprland manages focus, float, blur, and borders natively.
FloatingWindow {
    id: winnWin

    title: "W.I.N.N."
    visible: SystemState.winnOpen
    color: "transparent"

    implicitWidth: 940
    implicitHeight: 660
    minimumSize.width: 540
    minimumSize.height: 480

    property string activeTab: "core"    // "core" | "console" | "neural"
    property bool showSidebar: true
    property string apiKeyDraft: ""
    property bool keySavedFlash: false

    onVisibleChanged: {
        if (visible) {
            focusInputTimer.restart();
        } else if (SystemState.winnOpen) {
            SystemState.winnOpen = false;
        }
    }

    Timer {
        id: focusInputTimer
        interval: 45
        repeat: false
        onTriggered: {
            if (winnWin.visible && winnWin.activeTab !== "neural") {
                promptInput.forceActiveFocus();
            }
        }
    }

    Timer {
        id: keyFlashTimer
        interval: 2200
        repeat: false
        onTriggered: winnWin.keySavedFlash = false
    }

    function submitPrompt() {
        var txt = promptInput.text.trim();
        if (!txt) return;
        promptInput.text = "";
        WinnService.sendMessage(txt);
    }

    function fmtTimer(secs) {
        var m = Math.floor(secs / 60);
        var s = secs % 60;
        return m + ":" + (s < 10 ? "0" + s : s);
    }

    // Main Obsidian Glass Frame
    Rectangle {
        id: shellFrame
        anchors.fill: parent
        radius: Theme.radiusLg
        color: Theme.bgGlassHeavy
        border.width: 1
        border.color: Theme.borderHairline
        clip: true
        focus: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                if (WinnService.listening || WinnService.busy || WinnService.speaking) {
                    WinnService.stop();
                } else {
                    SystemState.closeWinn();
                }
                event.accepted = true;
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Space) {
                WinnService.toggleVoice();
                event.accepted = true;
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_1) {
                winnWin.activeTab = "core";
                event.accepted = true;
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_2) {
                winnWin.activeTab = "console";
                event.accepted = true;
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_3) {
                winnWin.activeTab = "neural";
                event.accepted = true;
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_N) {
                WinnService.newSession();
                event.accepted = true;
            }
        }

        // Subtle Warmind architectural drafting grid backdrop
        Canvas {
            anchors.fill: parent
            opacity: 0.35
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.strokeStyle = "rgba(226, 232, 240, 0.045)";
                ctx.lineWidth = 1;
                var step = 48;
                for (var x = step; x < width; x += step) {
                    ctx.beginPath();
                    ctx.moveTo(x + 0.5, 0);
                    ctx.lineTo(x + 0.5, height);
                    ctx.stroke();
                }
                for (var y = step; y < height; y += step) {
                    ctx.beginPath();
                    ctx.moveTo(0, y + 0.5);
                    ctx.lineTo(width, y + 0.5);
                    ctx.stroke();
                }
            }
        }

        // Prism top refraction hairline
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.accent }
                GradientStop { position: 0.5; color: Theme.isGradient ? Theme.accentMid : Theme.textPrimary }
                GradientStop { position: 1.0; color: Theme.isGradient ? Theme.accentEnd : Theme.accent }
            }
        }

        CornerBrackets {
            anchors.fill: parent
            anchors.margins: 6
            bracketSize: 10
            restInset: 0
            active: WinnService.busy || WinnService.listening || WinnService.speaking
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // ==================== TOP TELEMETRY HEADER ====================
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                spacing: 12

                // Warmind emblem + title
                Row {
                    spacing: 10
                    Layout.alignment: Qt.AlignVCenter

                    Item {
                        width: 20
                        height: 20
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.centerIn: parent
                            width: 12
                            height: 12
                            rotation: 45
                            color: "transparent"
                            border.width: 1.5
                            border.color: WinnService.listening ? Theme.crit : Theme.accent
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: 5
                            height: 5
                            rotation: 45
                            color: WinnService.listening ? Theme.crit : (WinnService.busy ? Theme.warn : Theme.accent)
                        }
                    }

                    Column {
                        spacing: 1
                        Text {
                            text: "W.I.N.N."
                            color: Theme.textPrimary
                            font.family: Theme.fontDisplay
                            font.pixelSize: 14
                            font.weight: Font.Bold
                            font.letterSpacing: 3.4
                        }
                        Text {
                            text: "WARMIND INTERFACE & NEURAL NODE"
                            color: Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.letterSpacing: 1.4
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Active Brain Status Chip (click -> Neural Link tab)
                Rectangle {
                    Layout.preferredHeight: 26
                    Layout.preferredWidth: brainChipRow.implicitWidth + 16
                    radius: Theme.radiusSm
                    color: brainChipMa.containsMouse ? Theme.bgCardHover : Theme.bgCard
                    border.width: 1
                    border.color: WinnService.config.provider === "offline" ? Theme.borderHairline : Theme.accentBorder

                    Row {
                        id: brainChipRow
                        anchors.centerIn: parent
                        spacing: 6

                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            anchors.verticalCenter: parent.verticalCenter
                            color: {
                                if (WinnService.config.provider === "offline") return Theme.textMuted;
                                if (WinnService.config.provider === "gemini" && !WinnService.config.has_gemini_key) return Theme.warn;
                                return Theme.ok;
                            }
                        }
                        Text {
                            text: WinnService.activeBrainSummary
                            color: Theme.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: brainChipMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: winnWin.activeTab = "neural"
                    }
                }

                // Mode Switcher Pills (CORE | CONSOLE | NEURAL LINK)
                Rectangle {
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: tabRow.implicitWidth + 6
                    radius: Theme.radiusSm
                    color: Theme.bgVoid
                    border.width: 1
                    border.color: Theme.borderHairline

                    Row {
                        id: tabRow
                        anchors.centerIn: parent
                        spacing: 3

                        Repeater {
                            model: [
                                { id: "core",    label: "CORE" },
                                { id: "console", label: "CONSOLE" },
                                { id: "neural",  label: "NEURAL LINK" }
                            ]

                            Rectangle {
                                required property var modelData
                                readonly property bool selected: winnWin.activeTab === modelData.id
                                height: 22
                                width: tabLbl.implicitWidth + 16
                                radius: 4
                                color: selected ? Theme.accentSoft : (tabMa.containsMouse ? Theme.bgCard : "transparent")
                                border.width: selected ? 1 : 0
                                border.color: Theme.accentBorder

                                Text {
                                    id: tabLbl
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: selected ? Theme.accent : Theme.textSecondary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    font.weight: selected ? Font.Bold : Font.Medium
                                    font.letterSpacing: 1.0
                                }

                                MouseArea {
                                    id: tabMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        winnWin.activeTab = modelData.id;
                                        if (modelData.id !== "neural") focusInputTimer.restart();
                                    }
                                }
                            }
                        }
                    }
                }

                // New Session button
                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: Theme.radiusSm
                    color: newMa.containsMouse ? Theme.accentSoft : Theme.bgCard
                    border.width: 1
                    border.color: newMa.containsMouse ? Theme.accentBorder : Theme.borderHairline

                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        color: newMa.containsMouse ? Theme.accent : Theme.textPrimary
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        id: newMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: WinnService.newSession()
                    }
                }

                // Close button
                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: Theme.radiusSm
                    color: closeMa.containsMouse ? "#33F43F5E" : Theme.bgCard
                    border.width: 1
                    border.color: closeMa.containsMouse ? Theme.crit : Theme.borderHairline

                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        color: closeMa.containsMouse ? Theme.crit : Theme.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        id: closeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemState.closeWinn()
                    }
                }
            }

            // Hairline divider
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.borderSubtle
            }

            // Active Timers Strip (shown when timers exist)
            Row {
                visible: WinnService.timers && WinnService.timers.length > 0
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: WinnService.timers

                    Rectangle {
                        required property var modelData
                        height: 22
                        width: tRow.implicitWidth + 14
                        radius: 4
                        color: Theme.accentSoft
                        border.width: 1
                        border.color: Theme.accentBorder

                        Row {
                            id: tRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: "⏱ " + winnWin.fmtTimer(modelData.remaining_s || 0)
                                color: Theme.accent
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }
                            Text {
                                text: modelData.label || ""
                                color: Theme.textPrimary
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                        }
                    }
                }
            }

            // Error banner (dismissible)
            Rectangle {
                visible: WinnService.errorBanner.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: errTxt.implicitHeight + 14
                radius: Theme.radiusSm
                color: "#28F43F5E"
                border.width: 1
                border.color: Theme.crit

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 8
                    Text {
                        id: errTxt
                        Layout.fillWidth: true
                        text: WinnService.errorBanner
                        color: Theme.textPrimary
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        wrapMode: Text.Wrap
                    }
                    Text {
                        text: "×"
                        color: Theme.crit
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WinnService.errorBanner = ""
                        }
                    }
                }
            }

            // ==================== MAIN VIEWPORT STACK ====================
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // ---------------- TAB 1: CORE (HOLOGRAPHIC ORB VIEW) ----------------
                ColumnLayout {
                    anchors.fill: parent
                    visible: winnWin.activeTab === "core"
                    spacing: 12

                    // Centered Holographic Warmind Orb Stage
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 230

                        WinnOrb {
                            id: mainOrb
                            anchors.centerIn: parent
                            width: Math.min(parent.width * 0.56, parent.height * 0.92, 310)
                            height: width
                            stateMode: WinnService.orbState
                            audioLevel: WinnService.audioLevel
                            active: winnWin.visible && winnWin.activeTab === "core"
                            hovered: orbClickMa.containsMouse
                        }

                        MouseArea {
                            id: orbClickMa
                            anchors.centerIn: mainOrb
                            width: mainOrb.width * 0.72
                            height: mainOrb.height * 0.72
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WinnService.toggleVoice()
                        }

                        // Live Telemetry Tag below Orb
                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: mainOrb.bottom
                            anchors.topMargin: -4
                            spacing: 3

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: WinnService.orbState.toUpperCase() + "  //  " + WinnService.stateDetail
                                color: WinnService.listening ? Theme.crit : Theme.accent
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                font.letterSpacing: 1.8
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: WinnService.listening
                                      ? "CLICK ORB OR CTRL+SPACE TO FINISH SPEAKING"
                                      : "CLICK ORB FOR VOICE  ·  TYPE BELOW  ·  /HELP FOR COMMANDS"
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.letterSpacing: 0.9
                            }
                        }
                    }

                    // Live Tool Telemetry Chips (when tools are running)
                    Flow {
                        visible: WinnService.liveTools && WinnService.liveTools.length > 0
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: WinnService.liveTools
                            Rectangle {
                                required property var modelData
                                height: 22
                                width: ltRow.implicitWidth + 14
                                radius: 4
                                color: modelData.done ? (modelData.ok ? "#226EE7B7" : "#22F43F5E") : Theme.accentSoft
                                border.width: 1
                                border.color: modelData.done ? (modelData.ok ? Theme.ok : Theme.crit) : Theme.accentBorder

                                Row {
                                    id: ltRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Text {
                                        text: modelData.done ? (modelData.ok ? "✓" : "✕") : "◈"
                                        color: modelData.done ? (modelData.ok ? Theme.ok : Theme.crit) : Theme.accent
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                    }
                                    Text {
                                        text: (modelData.name || "").toUpperCase()
                                        color: Theme.textPrimary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                    }
                                }
                            }
                        }
                    }

                    // Latest Response Glass Plate OR Quick Starter Prompts
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: WinnService.lastAssistantMessage ? Math.min(165, Math.max(76, coreReplyCol.implicitHeight + 24)) : 74
                        radius: Theme.radiusMd
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderHairline
                        clip: true

                        // Quick Starter Chips when conversation is fresh
                        ColumnLayout {
                            visible: !WinnService.lastAssistantMessage
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            Text {
                                text: "QUICK NEURAL DIRECTIVES"
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.letterSpacing: 1.6
                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 6

                                Repeater {
                                    model: [
                                        "What's playing?",
                                        "System status",
                                        "Weather",
                                        "Random wallpaper",
                                        "Theme cyan",
                                        "Timer 5m",
                                        "/help"
                                    ]

                                    Rectangle {
                                        required property string modelData
                                        height: 24
                                        width: chipTxt.implicitWidth + 16
                                        radius: 4
                                        color: chipMa.containsMouse ? Theme.accentSoft : Theme.bgVoid
                                        border.width: 1
                                        border.color: chipMa.containsMouse ? Theme.accentBorder : Theme.borderSubtle

                                        Text {
                                            id: chipTxt
                                            anchors.centerIn: parent
                                            text: modelData
                                            color: chipMa.containsMouse ? Theme.accent : Theme.textSecondary
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                        }

                                        MouseArea {
                                            id: chipMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: WinnService.sendMessage(modelData)
                                        }
                                    }
                                }
                            }
                        }

                        // Latest Assistant Response
                        Flickable {
                            visible: !!WinnService.lastAssistantMessage
                            anchors.fill: parent
                            anchors.margins: 12
                            contentWidth: width
                            contentHeight: coreReplyCol.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            ColumnLayout {
                                id: coreReplyCol
                                width: parent.width
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: "W.I.N.N. // " + ((WinnService.lastAssistantMessage && WinnService.lastAssistantMessage.route) || "RESPONSE")
                                        color: Theme.accent
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                        font.letterSpacing: 1.4
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: "VIEW FULL CONSOLE →"
                                        color: consoleLinkMa.containsMouse ? Theme.accent : Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        MouseArea {
                                            id: consoleLinkMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: winnWin.activeTab = "console"
                                        }
                                    }
                                }

                                // Executed tools for this reply
                                Flow {
                                    visible: !!(WinnService.lastAssistantMessage && WinnService.lastAssistantMessage.tools && WinnService.lastAssistantMessage.tools.length > 0)
                                    Layout.fillWidth: true
                                    spacing: 5

                                    Repeater {
                                        model: (WinnService.lastAssistantMessage && WinnService.lastAssistantMessage.tools) || []
                                        Rectangle {
                                            required property var modelData
                                            height: 19
                                            width: ctTxt.implicitWidth + 12
                                            radius: 3
                                            color: modelData.ok ? "#1F6EE7B7" : "#1FF43F5E"
                                            border.width: 1
                                            border.color: modelData.ok ? Theme.ok : Theme.crit
                                            Text {
                                                id: ctTxt
                                                anchors.centerIn: parent
                                                text: (modelData.ok ? "✓ " : "✕ ") + (modelData.name || "").toUpperCase()
                                                color: modelData.ok ? Theme.ok : Theme.crit
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                            }
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: (WinnService.lastAssistantMessage && WinnService.lastAssistantMessage.text) || ""
                                    color: Theme.textPrimary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 13
                                    lineHeight: 1.35
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                }

                // ---------------- TAB 2: CONSOLE (CHAT + SESSIONS + MEMORY) ----------------
                RowLayout {
                    anchors.fill: parent
                    visible: winnWin.activeTab === "console"
                    spacing: 12

                    // Left Rail: Sessions + Persistent Memory
                    Rectangle {
                        visible: winnWin.showSidebar
                        Layout.preferredWidth: 220
                        Layout.fillHeight: true
                        radius: Theme.radiusMd
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderHairline
                        clip: true

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "SESSIONS"
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    font.letterSpacing: 1.5
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: "+ NEW"
                                    color: Theme.accent
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: WinnService.newSession()
                                    }
                                }
                            }

                            Flickable {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredHeight: 200
                                contentWidth: width
                                contentHeight: sessCol.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                ColumnLayout {
                                    id: sessCol
                                    width: parent.width
                                    spacing: 4

                                    Repeater {
                                        model: WinnService.sessions

                                        Rectangle {
                                            required property var modelData
                                            readonly property bool isCur: modelData.id === WinnService.activeSessionId
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 30
                                            radius: 5
                                            color: isCur ? Theme.accentSoft : (sMa.containsMouse ? Theme.bgCardHover : "transparent")
                                            border.width: isCur ? 1 : 0
                                            border.color: Theme.accentBorder

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 6
                                                spacing: 4

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.title || "SESSION"
                                                    color: isCur ? Theme.accent : Theme.textPrimary
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 10
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    visible: sMa.containsMouse || delSMa.containsMouse
                                                    text: "×"
                                                    color: delSMa.containsMouse ? Theme.crit : Theme.textMuted
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 12
                                                    MouseArea {
                                                        id: delSMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: WinnService.deleteSession(modelData.id)
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: sMa
                                                anchors.fill: parent
                                                anchors.rightMargin: 20
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: WinnService.loadSession(modelData.id)
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: Theme.borderSubtle
                            }

                            Text {
                                text: "MEMORY BANK (" + WinnService.memory.length + ")"
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                font.letterSpacing: 1.5
                            }

                            Flickable {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 135
                                contentWidth: width
                                contentHeight: memCol.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                ColumnLayout {
                                    id: memCol
                                    width: parent.width
                                    spacing: 4

                                    Text {
                                        visible: WinnService.memory.length === 0
                                        Layout.fillWidth: true
                                        text: "Say 'remember ...' to store persistent facts."
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        wrapMode: Text.Wrap
                                    }

                                    Repeater {
                                        model: WinnService.memory

                                        Rectangle {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: memRow.implicitHeight + 8
                                            radius: 4
                                            color: Theme.bgVoid
                                            border.width: 1
                                            border.color: Theme.borderSubtle

                                            RowLayout {
                                                id: memRow
                                                anchors.fill: parent
                                                anchors.margins: 4
                                                spacing: 4

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.text || ""
                                                    color: Theme.textSecondary
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 9
                                                    wrapMode: Text.Wrap
                                                }
                                                Text {
                                                    text: "×"
                                                    color: Theme.textMuted
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 11
                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: WinnService.removeMemory(modelData.id)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Right Pane: Full Conversation Transcript
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Theme.radiusMd
                        color: Theme.bgCard
                        border.width: 1
                        border.color: Theme.borderHairline
                        clip: true

                        Flickable {
                            id: chatFlick
                            anchors.fill: parent
                            anchors.margins: 12
                            contentWidth: width
                            contentHeight: msgCol.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            onContentHeightChanged: {
                                if (contentHeight > height) {
                                    contentY = contentHeight - height;
                                }
                            }

                            ColumnLayout {
                                id: msgCol
                                width: parent.width
                                spacing: 10

                                Text {
                                    visible: WinnService.messages.length === 0
                                    Layout.fillWidth: true
                                    Layout.topMargin: 40
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "W.I.N.N. CONSOLE READY\nAsk anything, issue a Hyprland/OPTIC directive, or type /help."
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    lineHeight: 1.5
                                }

                                Repeater {
                                    model: WinnService.messages

                                    Rectangle {
                                        required property var modelData
                                        readonly property bool isUser: modelData.role === "user"
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: bubbleCol.implicitHeight + 18
                                        radius: Theme.radiusSm
                                        color: isUser ? Theme.accentSoft : Theme.bgVoid
                                        border.width: 1
                                        border.color: isUser ? Theme.accentBorder : Theme.borderSubtle

                                        ColumnLayout {
                                            id: bubbleCol
                                            anchors.fill: parent
                                            anchors.margins: 9
                                            spacing: 5

                                            RowLayout {
                                                Layout.fillWidth: true
                                                Text {
                                                    text: isUser
                                                          ? "OPERATOR"
                                                          : ("W.I.N.N. // " + (modelData.route || "CORE"))
                                                    color: isUser ? Theme.textPrimary : Theme.accent
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 9
                                                    font.weight: Font.Bold
                                                    font.letterSpacing: 1.3
                                                }
                                                Item { Layout.fillWidth: true }
                                            }

                                            // Inline Tool Telemetry Chips
                                            Flow {
                                                visible: !isUser && modelData.tools && modelData.tools.length > 0
                                                Layout.fillWidth: true
                                                spacing: 5

                                                Repeater {
                                                    model: modelData.tools || []
                                                    Rectangle {
                                                        required property var modelData
                                                        height: 19
                                                        width: mtTxt.implicitWidth + 12
                                                        radius: 3
                                                        color: modelData.ok ? "#1F6EE7B7" : "#1FF43F5E"
                                                        border.width: 1
                                                        border.color: modelData.ok ? Theme.ok : Theme.crit
                                                        Text {
                                                            id: mtTxt
                                                            anchors.centerIn: parent
                                                            text: (modelData.ok ? "✓ " : "✕ ") + (modelData.name || "").toUpperCase()
                                                            color: modelData.ok ? Theme.ok : Theme.crit
                                                            font.family: Theme.fontMono
                                                            font.pixelSize: 9
                                                        }
                                                    }
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.text || ""
                                                color: Theme.textPrimary
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: 13
                                                lineHeight: 1.38
                                                wrapMode: Text.Wrap
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ---------------- TAB 3: NEURAL LINK (GEMINI + MAC MINI HOMELAB + VOICE) ----------------
                Flickable {
                    anchors.fill: parent
                    visible: winnWin.activeTab === "neural"
                    contentWidth: width
                    contentHeight: neuralCol.implicitHeight + 16
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: neuralCol
                        width: parent.width
                        spacing: 14

                        // Section 1: Provider Selection Cards
                        Text {
                            text: "NEURAL ENGINE // SELECT BRAIN PROVIDER"
                            color: Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            font.letterSpacing: 1.6
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 4
                            columnSpacing: 8
                            rowSpacing: 8

                            Repeater {
                                model: [
                                    { id: "gemini",  title: "GEMINI CLOUD",     sub: "Free Google AI Studio\nFast + Built-in Voice STT" },
                                    { id: "ollama",  title: "MAC MINI // OLLAMA", sub: "LAN / Tailscale Ollama\nPrivate Local Homelab" },
                                    { id: "openai",  title: "HOMELAB // OPENAI", sub: "LM Studio · MLX-LM\nllama.cpp · OpenRouter" },
                                    { id: "offline", title: "OFFLINE CORE",     sub: "Zero Latency\nInstant Commands Only" }
                                ]

                                Rectangle {
                                    required property var modelData
                                    readonly property bool activeProv: WinnService.config.provider === modelData.id
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 68
                                    radius: Theme.radiusSm
                                    color: activeProv ? Theme.accentSoft : (pCardMa.containsMouse ? Theme.bgCardHover : Theme.bgCard)
                                    border.width: 1
                                    border.color: activeProv ? Theme.accentBorder : Theme.borderHairline

                                    Column {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 4
                                        Text {
                                            text: modelData.title
                                            color: activeProv ? Theme.accent : Theme.textPrimary
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                            font.letterSpacing: 0.8
                                        }
                                        Text {
                                            width: parent.width
                                            text: modelData.sub
                                            color: Theme.textSecondary
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            wrapMode: Text.Wrap
                                            lineHeight: 1.25
                                        }
                                    }

                                    MouseArea {
                                        id: pCardMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: WinnService.updateConfig({ provider: modelData.id })
                                    }
                                }
                            }
                        }

                        // Section 2: Active Provider Connection Config
                        Rectangle {
                            visible: WinnService.config.provider !== "offline"
                            Layout.fillWidth: true
                            Layout.preferredHeight: connCol.implicitHeight + 24
                            radius: Theme.radiusMd
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderHairline

                            ColumnLayout {
                                id: connCol
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 10

                                // --- GEMINI CONFIG ---
                                ColumnLayout {
                                    visible: WinnService.config.provider === "gemini"
                                    Layout.fillWidth: true
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "GEMINI API KEY  (FREE AT aistudio.google.com/apikey)"
                                            color: Theme.textSecondary
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: winnWin.keySavedFlash ? "✓ SAVED (MODE 600)" : (WinnService.config.has_gemini_key ? "● KEY STORED" : "○ NO KEY SET")
                                            color: (winnWin.keySavedFlash || WinnService.config.has_gemini_key) ? Theme.ok : Theme.warn
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 32
                                            radius: Theme.radiusSm
                                            color: Theme.bgVoid
                                            border.width: 1
                                            border.color: gemKeyInput.activeFocus ? Theme.accentBorder : Theme.borderSubtle

                                            TextInput {
                                                id: gemKeyInput
                                                anchors.fill: parent
                                                anchors.margins: 8
                                                color: Theme.textPrimary
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                                echoMode: TextInput.Password
                                                verticalAlignment: TextInput.AlignVCenter
                                                clip: true
                                                onAccepted: {
                                                    if (text.trim()) {
                                                        WinnService.saveApiKey("gemini", text.trim());
                                                        text = "";
                                                        winnWin.keySavedFlash = true;
                                                        keyFlashTimer.restart();
                                                    }
                                                }
                                            }
                                            Text {
                                                visible: gemKeyInput.text.length === 0
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.left: parent.left
                                                anchors.leftMargin: 8
                                                text: "Paste AIza... key and press Save"
                                                color: Theme.textMuted
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                            }
                                        }

                                        Rectangle {
                                            Layout.preferredHeight: 32
                                            Layout.preferredWidth: 84
                                            radius: Theme.radiusSm
                                            color: saveGemMa.containsMouse ? Theme.accent : Theme.accentSoft
                                            border.width: 1
                                            border.color: Theme.accentBorder

                                            Text {
                                                anchors.centerIn: parent
                                                text: "SAVE KEY"
                                                color: saveGemMa.containsMouse ? Theme.bgVoid : Theme.accent
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                            }
                                            MouseArea {
                                                id: saveGemMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (gemKeyInput.text.trim()) {
                                                        WinnService.saveApiKey("gemini", gemKeyInput.text.trim());
                                                        gemKeyInput.text = "";
                                                        winnWin.keySavedFlash = true;
                                                        keyFlashTimer.restart();
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Repeater {
                                            model: ["gemini-flash-lite-latest", "gemini-3.5-flash-lite", "gemini-flash-latest", "gemini-3.8-flash"]
                                            Rectangle {
                                                required property string modelData
                                                readonly property bool sel: WinnService.config.gemini_model === modelData
                                                height: 24
                                                width: gmTxt.implicitWidth + 16
                                                radius: 4
                                                color: sel ? Theme.accentSoft : Theme.bgVoid
                                                border.width: 1
                                                border.color: sel ? Theme.accentBorder : Theme.borderSubtle
                                                Text {
                                                    id: gmTxt
                                                    anchors.centerIn: parent
                                                    text: modelData
                                                    color: sel ? Theme.accent : Theme.textSecondary
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 10
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: WinnService.updateConfig({ gemini_model: modelData })
                                                }
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        Text {
                                            text: "MODEL ID:"
                                            color: Theme.textMuted
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                        }
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 28
                                            radius: Theme.radiusSm
                                            color: Theme.bgVoid
                                            border.width: 1
                                            border.color: gemModelInput.activeFocus ? Theme.accentBorder : Theme.borderSubtle
                                            TextInput {
                                                id: gemModelInput
                                                anchors.fill: parent
                                                anchors.margins: 6
                                                text: WinnService.config.gemini_model || "gemini-flash-lite-latest"
                                                color: Theme.textPrimary
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                verticalAlignment: TextInput.AlignVCenter
                                                clip: true
                                                onEditingFinished: {
                                                    if (text.trim()) WinnService.updateConfig({ gemini_model: text.trim() });
                                                }
                                            }
                                        }
                                    }
                                }

                                // --- MAC MINI / OLLAMA CONFIG ---
                                ColumnLayout {
                                    visible: WinnService.config.provider === "ollama"
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: "MAC MINI OLLAMA URL  (e.g. http://192.168.1.50:11434 or http://mac-mini.local:11434)"
                                        color: Theme.textSecondary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 32
                                            radius: Theme.radiusSm
                                            color: Theme.bgVoid
                                            border.width: 1
                                            border.color: ollamaUrlInput.activeFocus ? Theme.accentBorder : Theme.borderSubtle

                                            TextInput {
                                                id: ollamaUrlInput
                                                anchors.fill: parent
                                                anchors.margins: 8
                                                text: WinnService.config.ollama_url || "http://localhost:11434"
                                                color: Theme.textPrimary
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                                verticalAlignment: TextInput.AlignVCenter
                                                clip: true
                                                onEditingFinished: WinnService.updateConfig({ ollama_url: text.trim() })
                                            }
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: 200
                                            Layout.preferredHeight: 32
                                            radius: Theme.radiusSm
                                            color: Theme.bgVoid
                                            border.width: 1
                                            border.color: ollamaModelInput.activeFocus ? Theme.accentBorder : Theme.borderSubtle

                                            TextInput {
                                                id: ollamaModelInput
                                                anchors.fill: parent
                                                anchors.margins: 8
                                                text: WinnService.config.ollama_model || "llama3.2"
                                                color: Theme.textPrimary
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                                verticalAlignment: TextInput.AlignVCenter
                                                clip: true
                                                onEditingFinished: WinnService.updateConfig({ ollama_model: text.trim() })
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: "MAC MINI TIP: Run  `OLLAMA_HOST=0.0.0.0 ollama serve`  (or `launchctl setenv OLLAMA_HOST \"0.0.0.0\"` then restart Ollama) so your NixOS PC can reach it over LAN or Tailscale."
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                        wrapMode: Text.Wrap
                                    }
                                }

                                // --- HOMELAB / OPENAI-COMPATIBLE CONFIG ---
                                ColumnLayout {
                                    visible: WinnService.config.provider === "openai"
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: "OPENAI-COMPATIBLE BASE URL  (LM Studio :1234/v1 · MLX-LM / llama.cpp :8080/v1)"
                                        color: Theme.textSecondary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 32
                                            radius: Theme.radiusSm
                                            color: Theme.bgVoid
                                            border.width: 1
                                            border.color: oaiUrlInput.activeFocus ? Theme.accentBorder : Theme.borderSubtle

                                            TextInput {
                                                id: oaiUrlInput
                                                anchors.fill: parent
                                                anchors.margins: 8
                                                text: WinnService.config.openai_url || "http://localhost:1234/v1"
                                                color: Theme.textPrimary
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                                verticalAlignment: TextInput.AlignVCenter
                                                clip: true
                                                onEditingFinished: WinnService.updateConfig({ openai_url: text.trim() })
                                            }
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: 200
                                            Layout.preferredHeight: 32
                                            radius: Theme.radiusSm
                                            color: Theme.bgVoid
                                            border.width: 1
                                            border.color: oaiModelInput.activeFocus ? Theme.accentBorder : Theme.borderSubtle

                                            TextInput {
                                                id: oaiModelInput
                                                anchors.fill: parent
                                                anchors.margins: 8
                                                text: WinnService.config.openai_model || ""
                                                color: Theme.textPrimary
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                                verticalAlignment: TextInput.AlignVCenter
                                                clip: true
                                                onEditingFinished: WinnService.updateConfig({ openai_model: text.trim() })
                                            }
                                            Text {
                                                visible: oaiModelInput.text.length === 0
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.left: parent.left
                                                anchors.leftMargin: 8
                                                text: "auto-detect model"
                                                color: Theme.textMuted
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 30
                                            radius: Theme.radiusSm
                                            color: Theme.bgVoid
                                            border.width: 1
                                            border.color: Theme.borderSubtle

                                            TextInput {
                                                id: oaiKeyInput
                                                anchors.fill: parent
                                                anchors.margins: 7
                                                color: Theme.textPrimary
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                echoMode: TextInput.Password
                                                verticalAlignment: TextInput.AlignVCenter
                                                clip: true
                                            }
                                            Text {
                                                visible: oaiKeyInput.text.length === 0
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.left: parent.left
                                                anchors.leftMargin: 7
                                                text: "Optional Bearer API Key (not needed for local LM Studio / MLX)"
                                                color: Theme.textMuted
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                            }
                                        }

                                        Rectangle {
                                            Layout.preferredHeight: 30
                                            Layout.preferredWidth: 84
                                            radius: Theme.radiusSm
                                            color: Theme.accentSoft
                                            border.width: 1
                                            border.color: Theme.accentBorder
                                            Text {
                                                anchors.centerIn: parent
                                                text: "SAVE KEY"
                                                color: Theme.accent
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                font.weight: Font.Bold
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    WinnService.saveApiKey("openai", oaiKeyInput.text.trim());
                                                    oaiKeyInput.text = "";
                                                }
                                            }
                                        }
                                    }
                                }

                                // Test Connection + Auto-Discover Models Row
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Rectangle {
                                        Layout.preferredHeight: 30
                                        Layout.preferredWidth: testBtnTxt.implicitWidth + 24
                                        radius: Theme.radiusSm
                                        color: testBtnMa.containsMouse ? Theme.accent : Theme.accentSoft
                                        border.width: 1
                                        border.color: Theme.accentBorder

                                        Text {
                                            id: testBtnTxt
                                            anchors.centerIn: parent
                                            text: WinnService.testingConnection ? "PROBING LINK..." : "TEST & FETCH MODELS"
                                            color: testBtnMa.containsMouse ? Theme.bgVoid : Theme.accent
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                            font.letterSpacing: 0.9
                                        }

                                        MouseArea {
                                            id: testBtnMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (WinnService.config.provider === "ollama") {
                                                    WinnService.updateConfig({
                                                        ollama_url: ollamaUrlInput.text.trim(),
                                                        ollama_model: ollamaModelInput.text.trim()
                                                    });
                                                } else if (WinnService.config.provider === "openai") {
                                                    WinnService.updateConfig({
                                                        openai_url: oaiUrlInput.text.trim(),
                                                        openai_model: oaiModelInput.text.trim()
                                                    });
                                                }
                                                WinnService.testConnection();
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: WinnService.testStatus.ok
                                              ? ("✓ " + WinnService.testStatus.message)
                                              : (WinnService.testStatus.error || "")
                                        color: WinnService.testStatus.ok ? Theme.ok : Theme.crit
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        wrapMode: Text.Wrap
                                    }
                                }

                                // Discovered Model Chips (click to select)
                                Flow {
                                    visible: WinnService.availableModels && WinnService.availableModels.length > 0
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Repeater {
                                        model: WinnService.availableModels

                                        Rectangle {
                                            required property string modelData
                                            readonly property bool isSel:
                                                (WinnService.config.provider === "gemini" && WinnService.config.gemini_model === modelData) ||
                                                (WinnService.config.provider === "ollama" && WinnService.config.ollama_model === modelData) ||
                                                (WinnService.config.provider === "openai" && WinnService.config.openai_model === modelData)
                                            height: 24
                                            width: dmTxt.implicitWidth + 14
                                            radius: 4
                                            color: isSel ? Theme.accentSoft : Theme.bgVoid
                                            border.width: 1
                                            border.color: isSel ? Theme.accentBorder : Theme.borderSubtle

                                            Text {
                                                id: dmTxt
                                                anchors.centerIn: parent
                                                text: modelData
                                                color: isSel ? Theme.accent : Theme.textSecondary
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    var p = WinnService.config.provider;
                                                    if (p === "ollama") WinnService.updateConfig({ ollama_model: modelData });
                                                    else if (p === "openai") WinnService.updateConfig({ openai_model: modelData });
                                                    else WinnService.updateConfig({ gemini_model: modelData });
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Section 3: Voice (TTS + STT) Configuration
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: voiceCol.implicitHeight + 24
                            radius: Theme.radiusMd
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderHairline

                            ColumnLayout {
                                id: voiceCol
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 10

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Text {
                                        text: "ACOUSTIC OUTPUT // NEURAL VOICE (TTS)"
                                        color: Theme.textSecondary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }

                                    Item { Layout.fillWidth: true }

                                    // Speak Toggle
                                    Rectangle {
                                        Layout.preferredHeight: 24
                                        Layout.preferredWidth: 70
                                        radius: 4
                                        color: WinnService.config.speak ? Theme.accentSoft : Theme.bgVoid
                                        border.width: 1
                                        border.color: WinnService.config.speak ? Theme.accentBorder : Theme.borderSubtle
                                        Text {
                                            anchors.centerIn: parent
                                            text: WinnService.config.speak ? "SPEAK ON" : "MUTED"
                                            color: WinnService.config.speak ? Theme.accent : Theme.textMuted
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: WinnService.updateConfig({ speak: !WinnService.config.speak })
                                        }
                                    }

                                    // Test Voice button
                                    Rectangle {
                                        Layout.preferredHeight: 24
                                        Layout.preferredWidth: 82
                                        radius: 4
                                        color: Theme.bgVoid
                                        border.width: 1
                                        border.color: Theme.borderHairline
                                        Text {
                                            anchors.centerIn: parent
                                            text: "TEST VOICE"
                                            color: Theme.textPrimary
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: WinnService.testSpeech()
                                        }
                                    }
                                }

                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Repeater {
                                        model: [
                                            { id: "Charon",    label: "CHARON // CALM (JARVIS)" },
                                            { id: "Fenrir",    label: "FENRIR // DEEP (WARMIND)" },
                                            { id: "Orus",      label: "ORUS // FIRM" },
                                            { id: "Kore",      label: "KORE // CRISP (FRIDAY)" },
                                            { id: "Aoede",     label: "AOEDE // WARM" },
                                            { id: "Puck",      label: "PUCK // UPBEAT" },
                                            { id: "espeak-ng", label: "ESPEAK // OFFLINE" }
                                        ]

                                        Rectangle {
                                            required property var modelData
                                            readonly property bool sel: WinnService.config.voice === modelData.id
                                            height: 24
                                            width: vTxt.implicitWidth + 14
                                            radius: 4
                                            color: sel ? Theme.accentSoft : Theme.bgVoid
                                            border.width: 1
                                            border.color: sel ? Theme.accentBorder : Theme.borderSubtle

                                            Text {
                                                id: vTxt
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: sel ? Theme.accent : Theme.textSecondary
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: WinnService.updateConfig({ voice: modelData.id })
                                            }
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: "OPTIONAL HOMELAB WHISPER STT URL (leave blank to use Gemini Audio for Push-to-Talk):"
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 30
                                    radius: Theme.radiusSm
                                    color: Theme.bgVoid
                                    border.width: 1
                                    border.color: sttInput.activeFocus ? Theme.accentBorder : Theme.borderSubtle

                                    TextInput {
                                        id: sttInput
                                        anchors.fill: parent
                                        anchors.margins: 7
                                        text: WinnService.config.stt_url || ""
                                        color: Theme.textPrimary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        verticalAlignment: TextInput.AlignVCenter
                                        clip: true
                                        onEditingFinished: WinnService.updateConfig({ stt_url: text.trim() })
                                    }
                                    Text {
                                        visible: sttInput.text.length === 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 7
                                        text: "e.g. http://192.168.1.50:8000/v1/audio/transcriptions"
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ==================== PERSISTENT BOTTOM COMMAND DOCK ====================
            Rectangle {
                visible: winnWin.activeTab !== "neural"
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                radius: Theme.radiusMd
                color: Theme.bgVoid
                border.width: 1
                border.color: WinnService.listening ? Theme.crit : (promptInput.activeFocus ? Theme.accentBorder : Theme.borderHairline)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 8
                    spacing: 8

                    // Prompt glyph
                    Text {
                        text: WinnService.listening ? "●" : "›"
                        color: WinnService.listening ? Theme.crit : Theme.accent
                        font.family: Theme.fontMono
                        font.pixelSize: 16
                        font.weight: Font.Bold
                    }

                    // Text input
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        TextInput {
                            id: promptInput
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.textPrimary
                            selectionColor: Theme.accentSoft
                            selectedTextColor: Theme.textPrimary
                            font.family: Theme.fontDisplay
                            font.pixelSize: 13
                            clip: true

                            Keys.onReturnPressed: winnWin.submitPrompt()
                            Keys.onEnterPressed: winnWin.submitPrompt()
                            Keys.onUpPressed: {
                                if (text.length === 0 && WinnService.lastUserPrompt.length > 0) {
                                    text = WinnService.lastUserPrompt;
                                }
                            }
                            Keys.onEscapePressed: {
                                if (text.length > 0) {
                                    text = "";
                                } else {
                                    SystemState.closeWinn();
                                }
                            }
                        }

                        Text {
                            visible: promptInput.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: WinnService.listening
                                  ? "Listening... click MIC or press Ctrl+Space to send"
                                  : "Speak or command W.I.N.N.  (Enter to send · Ctrl+Space voice · /help)"
                            color: Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            width: parent.width
                        }
                    }

                    // TTS quick toggle
                    Rectangle {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        radius: Theme.radiusSm
                        color: WinnService.config.speak ? Theme.accentSoft : "transparent"
                        border.width: 1
                        border.color: WinnService.config.speak ? Theme.accentBorder : Theme.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: WinnService.config.speak ? "♪" : "✕"
                            color: WinnService.config.speak ? Theme.accent : Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WinnService.updateConfig({ speak: !WinnService.config.speak })
                        }
                    }

                    // Push-to-Talk Mic button
                    Rectangle {
                        Layout.preferredWidth: 52
                        Layout.preferredHeight: 30
                        radius: Theme.radiusSm
                        color: WinnService.listening ? Theme.crit : (micMa.containsMouse ? Theme.accentSoft : Theme.bgCard)
                        border.width: 1
                        border.color: WinnService.listening ? Theme.crit : Theme.borderHairline

                        Text {
                            anchors.centerIn: parent
                            text: WinnService.listening ? "STOP" : "MIC"
                            color: WinnService.listening ? Theme.bgVoid : (micMa.containsMouse ? Theme.accent : Theme.textPrimary)
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            font.letterSpacing: 0.8
                        }

                        MouseArea {
                            id: micMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WinnService.toggleVoice()
                        }
                    }

                    // Send / Stop button
                    Rectangle {
                        Layout.preferredWidth: 66
                        Layout.preferredHeight: 30
                        radius: Theme.radiusSm
                        color: (WinnService.busy || WinnService.speaking)
                               ? "#33F43F5E"
                               : (sendMa.containsMouse ? Theme.accent : Theme.accentSoft)
                        border.width: 1
                        border.color: (WinnService.busy || WinnService.speaking) ? Theme.crit : Theme.accentBorder

                        Text {
                            anchors.centerIn: parent
                            text: (WinnService.busy || WinnService.speaking) ? "HALT" : "SEND"
                            color: (WinnService.busy || WinnService.speaking)
                                   ? Theme.crit
                                   : (sendMa.containsMouse ? Theme.bgVoid : Theme.accent)
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            font.letterSpacing: 1.0
                        }

                        MouseArea {
                            id: sendMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (WinnService.busy || WinnService.speaking) {
                                    WinnService.stop();
                                } else {
                                    winnWin.submitPrompt();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
