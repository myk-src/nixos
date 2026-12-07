import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import Quickshell.Widgets
import "../theme"
import "../services"
import "../components"

// Top-Right Optical Notification Toast Stack (replaces SwayNC)
PanelWindow {
    id: toastWin

    readonly property var visibleNotifs: {
        var res = [];
        var all = NotifService.notifications.values;
        for (var i = 0; i < all.length; i++) {
            if (NotifService.isToastVisible(all[i].id)) {
                res.push(all[i]);
            }
        }
        return res;
    }

    visible: visibleNotifs.length > 0
    color: "transparent"
    implicitWidth: 360
    implicitHeight: Math.min(540, toastColumn.implicitHeight + 16)

    anchors {
        top: true
        right: true
    }

    margins {
        top: 46
        right: 22
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "optic-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Column {
        id: toastColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 10

        Repeater {
            model: toastWin.visibleNotifs

            delegate: Item {
                id: card
                required property var modelData
                readonly property bool isCrit: modelData.urgency === NotificationUrgency.Critical
                property bool hovered: cardMa.containsMouse

                width: toastColumn.width
                height: cardContent.implicitHeight + 26

                ChamferPlate {
                    anchors.fill: parent
                    cut: 10
                    cutTopLeft: false
                    cutTopRight: true
                    cutBottomLeft: true
                    cutBottomRight: false
                    fillColor: card.hovered ? Theme.bgCardHover : Theme.bgGlassHeavy
                    strokeColor: card.isCrit ? Theme.crit : (card.hovered ? Theme.accentBorder : Theme.borderHairline)
                    accentLeftBar: true
                    accentBarColor: card.isCrit ? Theme.crit : Theme.accent
                }

                CornerBrackets {
                    anchors.fill: parent
                    bracketSize: 6
                    restInset: 4
                    restOpacity: 0.25
                    active: card.hovered
                    activeColor: card.isCrit ? Theme.crit : Theme.accent
                }

                Column {
                    id: cardContent
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 13
                    anchors.leftMargin: 16
                    spacing: 6

                    // Header row: App Name + Dismiss hint
                    RowLayout {
                        width: parent.width
                        spacing: 8

                        Text {
                            text: "// " + (card.modelData.appName || "SYSTEM").toUpperCase()
                            color: card.isCrit ? Theme.crit : Theme.accent
                            font.family: Theme.fontDisplay
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            font.letterSpacing: 2.0
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        Text {
                            text: "[ X ]"
                            color: card.hovered ? Theme.textPrimary : Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                        }
                    }

                    // Summary + Optional Icon
                    RowLayout {
                        width: parent.width
                        spacing: 10

                        IconImage {
                            visible: source.length > 0
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            source: {
                                if (card.modelData.image && card.modelData.image.length > 0) return card.modelData.image;
                                if (card.modelData.appIcon && card.modelData.appIcon.length > 0) return Quickshell.iconPath(card.modelData.appIcon, true);
                                return "";
                            }
                            mipmap: true
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                width: parent.width
                                text: card.modelData.summary || ""
                                color: Theme.textPrimary
                                font.family: Theme.fontDisplay
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: text.length > 0
                                width: parent.width
                                text: card.modelData.body || ""
                                textFormat: Text.PlainText
                                color: Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                wrapMode: Text.WordWrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                            }
                        }
                    }

                    // Action buttons (if notification provides actions)
                    Row {
                        visible: card.modelData.actions && card.modelData.actions.length > 0
                        spacing: 6
                        topPadding: 4

                        Repeater {
                            model: card.modelData.actions || []
                            delegate: Rectangle {
                                required property var modelData
                                height: 22
                                width: actText.implicitWidth + 14
                                color: actMa.containsMouse ? Theme.accentSoft : "transparent"
                                border.width: 1
                                border.color: actMa.containsMouse ? Theme.accent : Theme.borderHairline

                                Text {
                                    id: actText
                                    anchors.centerIn: parent
                                    text: (modelData.text || "OPEN").toUpperCase()
                                    color: Theme.textPrimary
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 9
                                    font.letterSpacing: 1.4
                                }

                                MouseArea {
                                    id: actMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        modelData.invoke();
                                        NotifService.hideToast(card.modelData.id);
                                    }
                                }
                            }
                        }
                    }
                }

                MouseArea {
                    id: cardMa
                    anchors.fill: parent
                    hoverEnabled: true
                    z: -1
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: function(mouse) {
                        if (mouse.button === Qt.RightButton) {
                            NotifService.dismiss(card.modelData);
                        } else {
                            NotifService.hideToast(card.modelData.id);
                        }
                    }
                }
            }
        }
    }
}
