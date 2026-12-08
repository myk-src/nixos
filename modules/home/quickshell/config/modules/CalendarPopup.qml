import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

// OPTIC // Chronometer & Interactive Calendar Popup
// Opens directly beneath the center clock in HudBar when clicked.
PanelWindow {
    id: calWin

    visible: SystemState.calendarOpen || calCard.opacity > 0.01
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "optic-calendar"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: SystemState.calendarOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: SystemState.calendarOpen ? null : calEmptyMask

    Region { id: calEmptyMask }

    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth() // 0..11

    readonly property var monthNames: [
        "JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE",
        "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"
    ]
    readonly property var dayHeaders: ["SU", "MO", "TU", "WE", "TH", "FR", "SA"]

    // Build 42-cell (6x7) calendar grid
    readonly property var calendarCells: {
        var y = viewYear;
        var m = viewMonth;
        var now = new Date();
        var todayY = now.getFullYear();
        var todayM = now.getMonth();
        var todayD = now.getDate();

        var firstDow = new Date(y, m, 1).getDay();
        var daysInMonth = new Date(y, m + 1, 0).getDate();
        var daysInPrev = new Date(y, m, 0).getDate();

        var cells = [];
        for (var i = 0; i < 42; i++) {
            var dayNum = i - firstDow + 1;
            var inMonth = true;
            var isToday = false;
            if (dayNum <= 0) {
                dayNum = daysInPrev + dayNum;
                inMonth = false;
            } else if (dayNum > daysInMonth) {
                dayNum = dayNum - daysInMonth;
                inMonth = false;
            } else {
                isToday = (y === todayY && m === todayM && dayNum === todayD);
            }
            cells.push({
                day: dayNum,
                inMonth: inMonth,
                isToday: isToday
            });
        }
        return cells;
    }

    function jumpToday() {
        var now = new Date();
        viewYear = now.getFullYear();
        viewMonth = now.getMonth();
    }

    function prevMonth() {
        if (viewMonth === 0) {
            viewMonth = 11;
            viewYear -= 1;
        } else {
            viewMonth -= 1;
        }
    }

    function nextMonth() {
        if (viewMonth === 11) {
            viewMonth = 0;
            viewYear += 1;
        } else {
            viewMonth += 1;
        }
    }

    onVisibleChanged: {
        if (SystemState.calendarOpen) {
            jumpToday();
            calFocus.forceActiveFocus();
        }
    }

    FocusScope {
        id: calFocus
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: SystemState.closeCalendar()
        Keys.onLeftPressed: calWin.prevMonth()
        Keys.onRightPressed: calWin.nextMonth()

        // Click outside popup dismisses cleanly
        MouseArea {
            anchors.fill: parent
            onClicked: SystemState.closeCalendar()
        }

        // Centered Dropdown Card beneath HudBar
        Item {
            id: calCard
            width: 344
            height: 368
            anchors.horizontalCenter: parent.horizontalCenter
            y: SystemState.calendarOpen ? 52 : 36
            opacity: SystemState.calendarOpen ? 1.0 : 0.0
            scale: SystemState.calendarOpen ? 1.0 : 0.96

            Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }

            // Absorb clicks inside card
            MouseArea { anchors.fill: parent }

            ChamferPlate {
                anchors.fill: parent
                cut: Theme.radiusMd
                fillColor: Theme.bgGlassHeavy
                strokeColor: Theme.accentBorder
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                // Top Chronometer Readout + TODAY Button
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    spacing: 10

                    Column {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: SystemState.timeHMS
                            color: Theme.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 22
                            font.weight: Font.Bold
                            font.letterSpacing: 1.8
                        }
                        Text {
                            text: SystemState.dateUpper
                            color: Theme.accent
                            font.family: Theme.fontDisplay
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            font.letterSpacing: 1.8
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 62
                        Layout.preferredHeight: 26
                        radius: Theme.radiusSm
                        color: todayMa.containsMouse ? Theme.accentSoft : "transparent"
                        border.width: 1
                        border.color: todayMa.containsMouse ? Theme.accent : Theme.borderHairline

                        Text {
                            anchors.centerIn: parent
                            text: "TODAY"
                            color: todayMa.containsMouse ? Theme.accent : Theme.textSecondary
                            font.family: Theme.fontDisplay
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            font.letterSpacing: 1.4
                        }

                        MouseArea {
                            id: todayMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: calWin.jumpToday()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.borderHairline
                }

                // Month Switcher Row
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false

                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 26
                        radius: Theme.radiusSm
                        color: prevMa.containsMouse ? Theme.accentSoft : "transparent"
                        border.width: 1
                        border.color: prevMa.containsMouse ? Theme.accent : Theme.borderSubtle
                        Text {
                            anchors.centerIn: parent
                            text: "‹"
                            color: Theme.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 14
                        }
                        MouseArea {
                            id: prevMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: calWin.prevMonth()
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: calWin.monthNames[calWin.viewMonth] + " // " + calWin.viewYear
                        color: Theme.textPrimary
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        font.letterSpacing: 2.2
                    }

                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 26
                        radius: Theme.radiusSm
                        color: nextMa.containsMouse ? Theme.accentSoft : "transparent"
                        border.width: 1
                        border.color: nextMa.containsMouse ? Theme.accent : Theme.borderSubtle
                        Text {
                            anchors.centerIn: parent
                            text: "›"
                            color: Theme.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 14
                        }
                        MouseArea {
                            id: nextMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: calWin.nextMonth()
                        }
                    }
                }

                // Weekday Header Row
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    columns: 7
                    columnSpacing: 4

                    Repeater {
                        model: calWin.dayHeaders
                        delegate: Text {
                            required property var modelData
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            color: Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }
                }

                // 6x7 Day Grid
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 7
                    rowSpacing: 4
                    columnSpacing: 4

                    Repeater {
                        model: calWin.calendarCells
                        delegate: Item {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusSm
                                color: modelData.isToday
                                       ? Theme.accentSoft
                                       : (dayMa.containsMouse && modelData.inMonth ? Theme.bgCardHover : "transparent")
                                border.width: modelData.isToday ? 1 : 0
                                border.color: Theme.accent
                            }

                            CornerBrackets {
                                anchors.fill: parent
                                visible: modelData.isToday
                                bracketSize: 4
                                restInset: 0
                                active: true
                            }

                            Text {
                                anchors.centerIn: parent
                                text: String(modelData.day)
                                color: modelData.isToday
                                       ? Theme.accent
                                       : (modelData.inMonth ? Theme.textPrimary : Theme.textMuted)
                                opacity: modelData.inMonth ? 1.0 : 0.35
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.weight: modelData.isToday ? Font.Bold : Font.Normal
                            }

                            MouseArea {
                                id: dayMa
                                anchors.fill: parent
                                hoverEnabled: true
                            }
                        }
                    }
                }
            }
        }
    }
}
