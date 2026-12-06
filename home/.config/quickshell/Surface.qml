import QtQuick
import QtQuick.Effects

// The one floating-panel shape in the shell. It scales out of an origin point
// (the module that opened it) on an overshooting spatial curve, fades on the
// effects curve, and carries a real shadow so it reads as lifted above the
// desktop rather than pasted onto it.
Item {
    id: root

    property int radius: Theme.radius
    property color surfaceColor: Theme.surface
    property color borderColor: Theme.border
    property bool shown: true
    property real originX: width / 2
    property real originY: 0
    property int elevation: 12

    default property alias content: card.data

    opacity: shown ? 1 : 0

    transform: Scale {
        origin.x: root.originX
        origin.y: root.originY
        xScale: root.shown ? 1 : 0.86
        yScale: root.shown ? 1 : 0.86

        Behavior on xScale {
            NumberAnimation {
                duration: Theme.durationSpatial
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.curveSpatial
            }
        }
        Behavior on yScale {
            NumberAnimation {
                duration: Theme.durationSpatial
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.curveSpatial
            }
        }
    }

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.durationEffects
            easing.type: Easing.Bezier
            easing.bezierCurve: Theme.curveEffects
        }
    }

    RectangularShadow {
        anchors.fill: card
        radius: card.radius
        // Tinted with the palette and lighter than pure black: a 0.55 black
        // shadow read as a hole on dark themes.
        color: Theme.alpha(Theme.mix(Theme.seedBase, Theme.black, 0.8), 0.38)
        blur: root.elevation * 2.2
        spread: -root.elevation * 0.25
        offset.y: root.elevation * 0.45
        opacity: root.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durationEffects
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.curveEffects
            }
        }
    }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: root.radius
        color: root.surfaceColor
        border.width: 1
        border.color: root.borderColor
        antialiasing: true

        Rectangle {
            anchors { top: parent.top; left: parent.left; right: parent.right }
            anchors.margins: 1
            height: parent.radius
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.alpha(Theme.white, 0.05) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }
}
