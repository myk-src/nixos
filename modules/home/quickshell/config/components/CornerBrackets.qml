import QtQuick
import "../theme"

// Destiny-inspired optical reticle corner brackets (┌ ┐ └ ┘)
// Tightens and illuminates cleanly on hover/active states.
Item {
    id: root

    property bool active: false
    property int bracketSize: 8
    property int thickness: 1
    property int restInset: 3
    property int activeInset: 0
    property color restColor: Theme.borderHairline
    property color activeColor: Theme.accent
    property real restOpacity: 0.45
    property real activeOpacity: 1.0

    readonly property int curInset: active ? activeInset : restInset
    readonly property color curColor: active ? activeColor : restColor

    opacity: active ? activeOpacity : restOpacity
    Behavior on opacity { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }

    // Top-Left
    Rectangle {
        x: root.curInset; y: root.curInset
        width: root.bracketSize; height: root.thickness
        color: root.curColor
        Behavior on x { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }
    Rectangle {
        x: root.curInset; y: root.curInset
        width: root.thickness; height: root.bracketSize
        color: root.curColor
        Behavior on x { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }

    // Top-Right
    Rectangle {
        x: root.width - root.curInset - root.bracketSize; y: root.curInset
        width: root.bracketSize; height: root.thickness
        color: root.curColor
        Behavior on x { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }
    Rectangle {
        x: root.width - root.curInset - root.thickness; y: root.curInset
        width: root.thickness; height: root.bracketSize
        color: root.curColor
        Behavior on x { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }

    // Bottom-Left
    Rectangle {
        x: root.curInset; y: root.height - root.curInset - root.thickness
        width: root.bracketSize; height: root.thickness
        color: root.curColor
        Behavior on x { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }
    Rectangle {
        x: root.curInset; y: root.height - root.curInset - root.bracketSize
        width: root.thickness; height: root.bracketSize
        color: root.curColor
        Behavior on x { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }

    // Bottom-Right
    Rectangle {
        x: root.width - root.curInset - root.bracketSize; y: root.height - root.curInset - root.thickness
        width: root.bracketSize; height: root.thickness
        color: root.curColor
        Behavior on x { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }
    Rectangle {
        x: root.width - root.curInset - root.thickness; y: root.height - root.curInset - root.bracketSize
        width: root.thickness; height: root.bracketSize
        color: root.curColor
        Behavior on x { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }
}
