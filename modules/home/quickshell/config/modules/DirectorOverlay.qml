import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import "../theme"
import "../services"
import "../components"

// Destiny 1/2 "Director" Full-Screen Frosted Command Overlay
// Unifies: App Launcher + JARVIS Telemetry Rings + Workspace Map + Media Deck + Notifications + Power Matrix
PanelWindow {
    id: dirWin

    visible: SystemState.directorOpen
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
    WlrLayershell.keyboardFocus: SystemState.directorOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string searchQuery: ""
    property int selectedAppIdx: 0

    // Filtered desktop entries (live reactive to query)
    readonly property var filteredApps: {
        var all = DesktopEntries.applications.values;
        var q = searchQuery.trim().toLowerCase();
        var scored = [];

        for (var i = 0; i < all.length; i++) {
            var e = all[i];
            if (!e || e.noDisplay) continue;
            var name = (e.name || "").toLowerCase();
            var gen = (e.genericName || "").toLowerCase();
            var com = (e.comment || "").toLowerCase();
            var score = 0;

            if (q.length === 0) {
                score = 1;
            } else if (name.indexOf(q) === 0) {
                score = 100;
            } else if (name.indexOf(q) !== -1) {
                score = 60;
            } else if (gen.indexOf(q) !== -1 || com.indexOf(q) !== -1) {
                score = 30;
            } else {
                continue;
            }
            scored.push({ entry: e, score: score, name: name });
        }

        scored.sort(function(a, b) {
            if (b.score !== a.score) return b.score - a.score;
            return a.name.localeCompare(b.name);
        });

        var out = [];
        var limit = Math.min(scored.length, 48);
        for (var j = 0; j < limit; j++) {
            out.push(scored[j].entry);
        }
        return out;
    }

    onSearchQueryChanged: selectedAppIdx = 0

    onVisibleChanged: {
        if (visible) {
            searchQuery = "";
            selectedAppIdx = 0;
            searchField.text = "";
            searchField.forceActiveFocus();
        }
    }

    function launchSelected() {
        if (filteredApps.length > 0 && selectedAppIdx >= 0 && selectedAppIdx < filteredApps.length) {
            var app = filteredApps[selectedAppIdx];
            SystemState.closeDirector();
            app.execute();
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
    Rectangle {
        anchors.fill: parent
        color: Theme.bgOverlay

        Canvas {
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);

                // Subtle architectural crosshair grid lines
                ctx.strokeStyle = Theme.borderSubtle.toString();
                ctx.lineWidth = 1;
                var step = 120;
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

                // Fine intersection plus reticles
                ctx.strokeStyle = Theme.borderHairline.toString();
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

        // Click outside content column closes Director
        MouseArea {
            anchors.fill: parent
            onClicked: SystemState.closeDirector()
        }

        // Main Centered Command Frame
        Item {
            id: frame
            anchors.centerIn: parent
            width: Math.min(parent.width - 96, 1340)
            height: Math.min(parent.height - 96, 780)

            // Block click-through inside frame
            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                spacing: 18

                // ==================== TOP HEADER BAR ====================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16

                    // System Designation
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

                    // Live HUD Controls (Accent Toggle, Rulers Toggle, DND Toggle, Close)
                    Row {
                        spacing: 8

                        // Accent Mode Pill (Cyan <-> Amber)
                        Item {
                            width: 112; height: 28
                            property bool hov: accMa.containsMouse
                            Rectangle {
                                anchors.fill: parent
                                color: parent.hov ? Theme.accentSoft : Theme.bgCard
                                border.width: 1
                                border.color: parent.hov ? Theme.accent : Theme.borderHairline
                            }
                            Row {
                                anchors.centerIn: parent
                                spacing: 6
                                Rectangle { width: 6; height: 6; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
                                Text {
                                    text: Theme.accentMode === "cyan" ? "OPTIC CYAN" : "TUNGSTEN"
                                    color: Theme.textPrimary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    font.letterSpacing: 1.4
                                }
                            }
                            MouseArea {
                                id: accMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Theme.toggleAccent()
                            }
                        }

                        // Edge Rulers Toggle
                        Item {
                            width: 98; height: 28
                            property bool hov: rulMa.containsMouse
                            Rectangle {
                                anchors.fill: parent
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
                                id: rulMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SystemState.edgeRulersVisible = !SystemState.edgeRulersVisible
                            }
                        }

                        // DND Toggle
                        Item {
                            width: 82; height: 28
                            property bool hov: dndMa.containsMouse
                            Rectangle {
                                anchors.fill: parent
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
                                id: dndMa
                                anchors.fill: parent
                                hoverEnabled: true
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

                // ==================== COMMAND SEARCH INPUT ====================
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.bgCard
                        border.width: 1
                        border.color: searchField.activeFocus ? Theme.accentBorder : Theme.borderHairline
                    }

                    CornerBrackets {
                        anchors.fill: parent
                        bracketSize: 10
                        restInset: 0
                        active: searchField.activeFocus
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

                        TextInput {
                            id: searchField
                            Layout.fillWidth: true
                            color: Theme.textPrimary
                            selectionColor: Theme.accentSoft
                            selectedTextColor: Theme.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 15
                            clip: true
                            onTextChanged: dirWin.searchQuery = text

                            Keys.onEscapePressed: SystemState.closeDirector()
                            Keys.onReturnPressed: dirWin.launchSelected()
                            Keys.onEnterPressed: dirWin.launchSelected()
                            Keys.onDownPressed: {
                                if (dirWin.filteredApps.length > 0) {
                                    dirWin.selectedAppIdx = Math.min(dirWin.filteredApps.length - 1, dirWin.selectedAppIdx + 1);
                                    appList.positionViewAtIndex(dirWin.selectedAppIdx, ListView.Contain);
                                }
                            }
                            Keys.onUpPressed: {
                                if (dirWin.filteredApps.length > 0) {
                                    dirWin.selectedAppIdx = Math.max(0, dirWin.selectedAppIdx - 1);
                                    appList.positionViewAtIndex(dirWin.selectedAppIdx, ListView.Contain);
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: searchField.text.length === 0
                                text: "EXECUTE APPLICATION OR FILTER COMMAND MATRIX..."
                                color: Theme.textMuted
                                font.family: Theme.fontDisplay
                                font.pixelSize: 12
                                font.letterSpacing: 2.0
                            }
                        }

                        Text {
                            text: dirWin.filteredApps.length + " NODES"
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
                    spacing: 18

                    // ---------- LEFT WING: JARVIS TELEMETRY RINGS + MEDIA ----------
                    ColumnLayout {
                        Layout.preferredWidth: 340
                        Layout.fillHeight: true
                        spacing: 14

                        // Telemetry Ring Panel
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 330

                            ChamferPlate {
                                anchors.fill: parent
                                cut: 14
                                cutTopLeft: false
                                cutTopRight: true
                                cutBottomLeft: true
                                cutBottomRight: false
                                fillColor: Theme.bgCard
                                strokeColor: Theme.borderHairline
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 12

                                RowLayout {
                                    Layout.fillWidth: true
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
                                        text: SystemState.netLabel
                                        color: SystemState.netConnected ? Theme.accent : Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                    }
                                }

                                // 2x2 Concentric JARVIS Rings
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
                                        value: SystemState.memPercent
                                        label: "MEM"
                                        subText: SystemState.memDetail
                                        arcColor: SystemState.memPercent > 0.85 ? Theme.warn : Theme.textPrimary
                                    }

                                    RadialArc {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        value: SystemState.diskPercent
                                        label: "DISK"
                                        arcColor: Theme.textSecondary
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
                            Layout.preferredHeight: 68

                            Rectangle {
                                anchors.fill: parent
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

                        // Media Deck (MPRIS)
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Rectangle {
                                anchors.fill: parent
                                color: Theme.bgCard
                                border.width: 1
                                border.color: Theme.borderHairline
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 10

                                Text {
                                    text: "AUDIO // SIGNAL DECK"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    font.letterSpacing: 2.0
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    Rectangle {
                                        Layout.preferredWidth: 56
                                        Layout.preferredHeight: 56
                                        color: Theme.bgVoid
                                        border.width: 1
                                        border.color: Theme.borderHairline
                                        clip: true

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
                                            color: Theme.textMuted
                                            font.pixelSize: 20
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
                                            font.pixelSize: 13
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            width: parent.width
                                            text: SystemState.mediaArtist.length > 0 ? SystemState.mediaArtist : "NO ACTIVE STREAM"
                                            color: Theme.textSecondary
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                Item { Layout.fillHeight: true }

                                // Transport Controls
                                RowLayout {
                                    Layout.fillWidth: true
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
                                            Layout.preferredHeight: 28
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

                    // ---------- CENTER STAGE: APPLICATION MATRIX ----------
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Rectangle {
                            anchors.fill: parent
                            color: Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderHairline
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "SEC-02 // APPLICATION MATRIX"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    font.letterSpacing: 2.0
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: "↑↓ SELECT   ↵ LAUNCH"
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                }
                            }

                            ListView {
                                id: appList
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 4
                                model: dirWin.filteredApps
                                currentIndex: dirWin.selectedAppIdx

                                delegate: Item {
                                    id: appRow
                                    required property var modelData
                                    required property int index
                                    readonly property bool isSel: index === dirWin.selectedAppIdx
                                    property bool hovered: rowMa.containsMouse

                                    width: appList.width
                                    height: 46

                                    Rectangle {
                                        anchors.fill: parent
                                        color: appRow.isSel ? Theme.accentSoft : (appRow.hovered ? Theme.bgCardHover : "transparent")
                                        border.width: appRow.isSel ? 1 : 0
                                        border.color: Theme.accentBorder
                                    }

                                    CornerBrackets {
                                        anchors.fill: parent
                                        bracketSize: 6
                                        restInset: 2
                                        restOpacity: 0.0
                                        active: appRow.isSel || appRow.hovered
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        spacing: 12

                                        IconImage {
                                            Layout.preferredWidth: 24
                                            Layout.preferredHeight: 24
                                            source: appRow.modelData.icon ? Quickshell.iconPath(appRow.modelData.icon, true) : ""
                                            mipmap: true
                                        }

                                        Column {
                                            Layout.fillWidth: true
                                            spacing: 1

                                            Text {
                                                width: parent.width
                                                text: appRow.modelData.name || ""
                                                color: appRow.isSel ? Theme.textPrimary : Theme.textPrimary
                                                font.family: Theme.fontDisplay
                                                font.pixelSize: 13
                                                font.weight: appRow.isSel ? Font.Bold : Font.Medium
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                width: parent.width
                                                visible: text.length > 0
                                                text: appRow.modelData.genericName || appRow.modelData.comment || ""
                                                color: Theme.textMuted
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                                elide: Text.ElideRight
                                            }
                                        }

                                        Text {
                                            visible: appRow.isSel
                                            text: "EXEC ↵"
                                            color: Theme.accent
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }

                                    MouseArea {
                                        id: rowMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: dirWin.selectedAppIdx = appRow.index
                                        onClicked: {
                                            dirWin.selectedAppIdx = appRow.index;
                                            dirWin.launchSelected();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ---------- RIGHT WING: WORKSPACE MAP + NOTIF LOG + POWER ----------
                    ColumnLayout {
                        Layout.preferredWidth: 340
                        Layout.fillHeight: true
                        spacing: 14

                        // Workspace Sector Map
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 148

                            Rectangle {
                                anchors.fill: parent
                                color: Theme.bgCard
                                border.width: 1
                                border.color: Theme.borderHairline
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
                                                color: isCur ? Theme.accentSoft : (hov ? Theme.bgCardHover : "transparent")
                                                border.width: 1
                                                border.color: isCur ? Theme.accent : (hasWin ? Theme.borderActive : Theme.borderSubtle)
                                            }

                                            CornerBrackets {
                                                anchors.fill: parent
                                                bracketSize: 4
                                                restInset: 2
                                                restOpacity: 0.0
                                                active: isCur || hov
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

                            Rectangle {
                                anchors.fill: parent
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
                                        color: nMa.containsMouse ? Theme.bgCardHover : "#66080A0D"
                                        border.width: 1
                                        border.color: Theme.borderSubtle

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: 2
                                            color: Theme.accent
                                        }

                                        Column {
                                            id: nCol
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.margins: 8
                                            anchors.leftMargin: 10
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
                            Layout.preferredHeight: 38
                            spacing: 6

                            Repeater {
                                model: [
                                    { label: "LOCK",    cmd: ["hyprlock"], danger: false },
                                    { label: "SUSPEND", cmd: ["sh", "-c", "hyprlock & systemctl suspend"], danger: false },
                                    { label: "REBOOT",  cmd: ["systemctl", "reboot"], danger: true },
                                    { label: "HALT",    cmd: ["systemctl", "poweroff"], danger: true }
                                ]

                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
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
