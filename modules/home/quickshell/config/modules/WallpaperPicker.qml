import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import "../theme"
import "../services"
import "../components"

// OPTIC // Visual Backdrop Vault (Super + W)
// Compact thumbnail-preview wallpaper picker with instant filter, keyboard nav, and live apply.
PanelWindow {
    id: wpWin

    property bool _mounted: false
    visible: SystemState.wallpaperOpen || _mounted
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "optic-wallpapers"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: SystemState.wallpaperOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: SystemState.wallpaperOpen ? null : wpEmptyMask

    Region { id: wpEmptyMask }

    property real reveal: 0.0
    property string query: ""
    property int selectedIdx: 0
    property var wallpapers: []
    property string activePath: ""

    readonly property var filteredWallpapers: {
        var q = query.trim().toLowerCase();
        var list = wallpapers || [];
        if (q.length === 0) return list;
        var out = [];
        for (var i = 0; i < list.length; i++) {
            var item = list[i];
            if ((item.label || "").toLowerCase().indexOf(q) !== -1 ||
                (item.name || "").toLowerCase().indexOf(q) !== -1) {
                out.push(item);
            }
        }
        return out;
    }

    onQueryChanged: selectedIdx = 0

    Process {
        id: listProc
        command: ["optic-list-wallpapers"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(text.trim());
                    if (Array.isArray(parsed)) {
                        wpWin.wallpapers = parsed;
                        for (var i = 0; i < parsed.length; i++) {
                            if (parsed[i].active) {
                                wpWin.activePath = parsed[i].path;
                                break;
                            }
                        }
                    }
                } catch (e) {}
            }
        }
    }

    function applyWallpaper(item) {
        if (!item || !item.path) return;
        activePath = item.path;
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$HOME/Pictures/wallpapers\" && ln -sf \"$1\" \"$HOME/Pictures/wallpapers/wallpaper\" && wall-change \"$HOME/Pictures/wallpapers/wallpaper\"",
            "_", item.path
        ]);
    }

    function applyRandom() {
        var list = filteredWallpapers;
        if (list.length === 0) return;
        var idx = Math.floor(Math.random() * list.length);
        if (list.length > 1 && list[idx].path === activePath) {
            idx = (idx + 1) % list.length;
        }
        selectedIdx = idx;
        wpGrid.positionViewAtIndex(idx, GridView.Contain);
        applyWallpaper(list[idx]);
    }

    NumberAnimation {
        id: openAnim
        target: wpWin
        property: "reveal"
        to: 1.0
        duration: 210
        easing.type: Easing.OutExpo
    }

    NumberAnimation {
        id: closeAnim
        target: wpWin
        property: "reveal"
        to: 0.0
        duration: 150
        easing.type: Easing.InCubic
        onFinished: {
            if (!SystemState.wallpaperOpen) {
                wpWin._mounted = false;
                SystemState.restoreFocusTarget();
            }
        }
    }

    Timer {
        id: wpFocusTimer
        interval: 40
        repeat: false
        onTriggered: {
            if (SystemState.wallpaperOpen) {
                wpSearch.forceActiveFocus();
            }
        }
    }

    Connections {
        target: SystemState
        function onWallpaperOpenChanged() {
            if (SystemState.wallpaperOpen) {
                closeAnim.stop();
                wpWin._mounted = true;
                wpWin.query = "";
                wpSearch.text = "";
                wpWin.selectedIdx = 0;
                if (!listProc.running) listProc.running = true;
                openAnim.restart();
                wpRootFocus.focus = true;
                wpSearch.focus = true;
                wpSearch.forceActiveFocus();
                wpFocusTimer.restart();
            } else {
                openAnim.stop();
                wpFocusTimer.stop();
                wpSearch.focus = false;
                wpRootFocus.focus = false;
                if (wpWin._mounted) closeAnim.restart();
            }
        }
    }

    FocusScope {
        id: wpRootFocus
        anchors.fill: parent
        focus: SystemState.wallpaperOpen
        Keys.onEscapePressed: SystemState.closeWallpapers()

        // Dim veil (click outside closes)
        Rectangle {
            anchors.fill: parent
            color: "#AA05070A"
            opacity: wpWin.reveal
            MouseArea {
                anchors.fill: parent
                onClicked: SystemState.closeWallpapers()
            }
        }

        // Main Picker Frame
        Item {
            id: pickerFrame
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 980)
            height: Math.min(parent.height - 96, 620)
            opacity: wpWin.reveal
            transform: [
                Translate { y: (1.0 - wpWin.reveal) * 14 },
                Scale {
                    origin.x: pickerFrame.width / 2
                    origin.y: pickerFrame.height / 2
                    xScale: 0.94 + 0.06 * wpWin.reveal
                    yScale: 0.94 + 0.06 * wpWin.reveal
                }
            ]

            MouseArea { anchors.fill: parent }

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusLg
                color: Theme.bgGlassHeavy
                border.width: 1
                border.color: Theme.borderHairline
                clip: true

                // Top Prism / Accent hairline
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 2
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
                bracketSize: 10
                restInset: 5
                active: true
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                // Header Row
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 34
                    spacing: 12

                    Row {
                        spacing: 8
                        Rectangle {
                            width: 7; height: 7
                            rotation: 45
                            color: Theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: "OPTIC // BACKDROP VAULT"
                            color: Theme.textPrimary
                            font.family: Theme.fontDisplay
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            font.letterSpacing: 2.6
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    // Filter Input
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: Theme.radiusSm
                        color: Theme.bgCard
                        border.width: 1
                        border.color: wpSearch.activeFocus ? Theme.accentBorder : Theme.borderHairline

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: "❯"
                                color: Theme.accent
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                font.weight: Font.Bold
                            }

                            TextInput {
                                id: wpSearch
                                Layout.fillWidth: true
                                Layout.preferredHeight: 22
                                verticalAlignment: TextInput.AlignVCenter
                                focus: true
                                color: Theme.textPrimary
                                selectionColor: Theme.accentSoft
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                                clip: true
                                onTextChanged: wpWin.query = text

                                Keys.onEscapePressed: SystemState.closeWallpapers()
                                Keys.onReturnPressed: {
                                    var list = wpWin.filteredWallpapers;
                                    if (list.length > 0 && wpWin.selectedIdx < list.length) {
                                        wpWin.applyWallpaper(list[wpWin.selectedIdx]);
                                    }
                                }
                                Keys.onEnterPressed: {
                                    var list = wpWin.filteredWallpapers;
                                    if (list.length > 0 && wpWin.selectedIdx < list.length) {
                                        wpWin.applyWallpaper(list[wpWin.selectedIdx]);
                                    }
                                }
                                Keys.onRightPressed: function(event) {
                                    if (cursorPosition === text.length && wpWin.filteredWallpapers.length > 0) {
                                        wpWin.selectedIdx = Math.min(wpWin.filteredWallpapers.length - 1, wpWin.selectedIdx + 1);
                                        wpGrid.positionViewAtIndex(wpWin.selectedIdx, GridView.Contain);
                                        event.accepted = true;
                                    } else {
                                        event.accepted = false;
                                    }
                                }
                                Keys.onLeftPressed: function(event) {
                                    if (cursorPosition === 0 && wpWin.filteredWallpapers.length > 0) {
                                        wpWin.selectedIdx = Math.max(0, wpWin.selectedIdx - 1);
                                        wpGrid.positionViewAtIndex(wpWin.selectedIdx, GridView.Contain);
                                        event.accepted = true;
                                    } else {
                                        event.accepted = false;
                                    }
                                }
                                Keys.onDownPressed: {
                                    var cols = Math.max(1, Math.floor(wpGrid.width / wpGrid.cellWidth));
                                    if (wpWin.filteredWallpapers.length > 0) {
                                        wpWin.selectedIdx = Math.min(wpWin.filteredWallpapers.length - 1, wpWin.selectedIdx + cols);
                                        wpGrid.positionViewAtIndex(wpWin.selectedIdx, GridView.Contain);
                                    }
                                }
                                Keys.onUpPressed: {
                                    var cols = Math.max(1, Math.floor(wpGrid.width / wpGrid.cellWidth));
                                    if (wpWin.filteredWallpapers.length > 0) {
                                        wpWin.selectedIdx = Math.max(0, wpWin.selectedIdx - cols);
                                        wpGrid.positionViewAtIndex(wpWin.selectedIdx, GridView.Contain);
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: wpSearch.text.length === 0
                                    text: "FILTER BACKDROPS (FROSTED, AURORA, RETRO, SPACE...)"
                                    color: Theme.textMuted
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 10
                                    font.letterSpacing: 1.4
                                }
                            }

                            Text {
                                text: wpWin.filteredWallpapers.length + " FILES"
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                            }
                        }
                    }

                    // Random Button
                    Rectangle {
                        Layout.preferredWidth: 78
                        Layout.preferredHeight: 30
                        radius: Theme.radiusSm
                        color: randMa.containsMouse ? Theme.accentSoft : Theme.bgCard
                        border.width: 1
                        border.color: randMa.containsMouse ? Theme.accent : Theme.borderHairline

                        Text {
                            anchors.centerIn: parent
                            text: "SHUFFLE"
                            color: randMa.containsMouse ? Theme.accent : Theme.textSecondary
                            font.family: Theme.fontDisplay
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            font.letterSpacing: 1.5
                        }

                        MouseArea {
                            id: randMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wpWin.applyRandom()
                        }
                    }

                    // Close Button
                    Rectangle {
                        Layout.preferredWidth: 62
                        Layout.preferredHeight: 30
                        radius: Theme.radiusSm
                        color: wpClsMa.containsMouse ? "#33F43F5E" : Theme.bgCard
                        border.width: 1
                        border.color: wpClsMa.containsMouse ? Theme.crit : Theme.borderHairline

                        Text {
                            anchors.centerIn: parent
                            text: "ESC ×"
                            color: wpClsMa.containsMouse ? Theme.crit : Theme.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                        }

                        MouseArea {
                            id: wpClsMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemState.closeWallpapers()
                        }
                    }
                }

                // Thumbnail Preview Grid
                GridView {
                    id: wpGrid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    cacheBuffer: 420
                    readonly property int cols: Math.max(3, Math.floor(width / 184))
                    cellWidth: Math.floor(width / cols)
                    cellHeight: 132
                    model: wpWin.filteredWallpapers
                    currentIndex: wpWin.selectedIdx

                    delegate: Item {
                        id: card
                        required property var modelData
                        required property int index
                        readonly property bool isSel: index === wpWin.selectedIdx
                        readonly property bool isActive: wpWin.activePath === modelData.path
                        property bool hovered: cardMa.containsMouse

                        width: wpGrid.cellWidth
                        height: wpGrid.cellHeight

                        Item {
                            anchors.fill: parent
                            anchors.margins: 6

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusMd
                                color: (card.isSel || card.hovered) ? Theme.bgCardHover : Theme.bgCard
                                border.width: (card.isActive || card.isSel) ? 1.5 : 1
                                border.color: card.isActive
                                              ? Theme.accent
                                              : ((card.isSel || card.hovered) ? Theme.accentBorder : Theme.borderSubtle)
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 5

                                // 16:9 Small Preview Thumbnail
                                ClippingRectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: Theme.radiusSm
                                    color: Theme.bgVoid
                                    border.width: 1
                                    border.color: Theme.borderSubtle

                                    Image {
                                        anchors.fill: parent
                                        source: "file://" + card.modelData.path
                                        asynchronous: true
                                        cache: true
                                        sourceSize.width: 320
                                        sourceSize.height: 180
                                        fillMode: Image.PreserveAspectCrop
                                        mipmap: true
                                    }

                                    // Active Pill Badge
                                    Rectangle {
                                        visible: card.isActive
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: 5
                                        width: activeBadgeTxt.implicitWidth + 10
                                        height: 16
                                        radius: 4
                                        color: "#DD080A0D"
                                        border.width: 1
                                        border.color: Theme.accent

                                        Text {
                                            id: activeBadgeTxt
                                            anchors.centerIn: parent
                                            text: "ACTIVE"
                                            color: Theme.accent
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 8
                                            font.weight: Font.Bold
                                            font.letterSpacing: 1.2
                                        }
                                    }
                                }

                                // Clean Renamed Label
                                Text {
                                    Layout.fillWidth: true
                                    text: card.modelData.label
                                    color: (card.isActive || card.isSel || card.hovered) ? Theme.textPrimary : Theme.textSecondary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.weight: card.isActive ? Font.Bold : Font.Normal
                                    elide: Text.ElideRight
                                    horizontalAlignment: Text.AlignHCenter
                                }
                            }

                            CornerBrackets {
                                anchors.fill: parent
                                bracketSize: 5
                                restInset: 2
                                restOpacity: 0.0
                                active: card.isSel || card.hovered
                            }

                            MouseArea {
                                id: cardMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: wpWin.selectedIdx = card.index
                                onClicked: {
                                    wpWin.selectedIdx = card.index;
                                    wpWin.applyWallpaper(card.modelData);
                                }
                            }
                        }
                    }
                }

                // Subtle Footer Hint
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Text {
                        text: "CLICK OR ENTER TO APPLY LIVE  //  ARROWS TO NAVIGATE  //  ESC TO CLOSE"
                        color: Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        Layout.fillWidth: true
                    }
                    Text {
                        text: "~/Pictures/wallpapers/optic"
                        color: Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                    }
                }
            }
        }
    }
}
