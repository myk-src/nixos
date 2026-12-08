import QtQuick
import "../theme"

// Rounded optical obsidian plate with 1px hairline border and optional gradient left accent rail
Rectangle {
    id: root

    property real cut: Theme.radiusMd
    property bool cutTopLeft: true
    property bool cutTopRight: true
    property bool cutBottomLeft: true
    property bool cutBottomRight: true
    property color fillColor: Theme.bgGlassHeavy
    property color strokeColor: Theme.borderHairline
    property real strokeWidth: 1
    property bool accentLeftBar: false
    property color accentBarColor: Theme.accent

    color: fillColor
    radius: cut
    border.width: strokeWidth
    border.color: strokeColor
    clip: true

    Rectangle {
        visible: root.accentLeftBar
        anchors.left: parent.left
        anchors.leftMargin: 4
        anchors.top: parent.top
        anchors.topMargin: 10
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 10
        width: 2
        radius: 1
        color: root.accentBarColor

        Rectangle {
            visible: Theme.isGradient && Qt.colorEqual(root.accentBarColor, Theme.accent)
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.accent }
                GradientStop { position: 0.5; color: Theme.accentMid }
                GradientStop { position: 1.0; color: Theme.accentEnd }
            }
        }
    }
}
