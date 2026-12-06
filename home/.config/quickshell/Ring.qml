import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

// The shell's gauge: dark track, arc for the value, optional red pace tick.
// Lifted out of the AI panel so every panel reads with the same instrument.
// `value` is 0–100 or null (empty track).
Item {
    id: ring
    property var value: null
    property var pace: null
    property real radius: width * 0.42
    property real thickness: width * 0.092
    property color tone: Theme.accent
    // A soft blurred copy of the arc under it (off by default; the AI
    // panel's rings stay crisp).
    property bool glow: false
    property real sweep: value === null || value === undefined ? 0
        : 360 * Math.max(0, Math.min(100, value)) / 100
    Behavior on sweep { NumberAnimation { duration: Theme.durationSpatial; easing.type: Easing.OutCubic } }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        visible: ring.glow && ring.sweep > 0
        opacity: 0.7
        layer.enabled: visible
        layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 26; blurMultiplier: 0.6 }
        ShapePath {
            fillColor: "transparent"
            strokeColor: ring.tone
            strokeWidth: ring.thickness
            PathAngleArc {
                centerX: ring.width / 2; centerY: ring.height / 2
                radiusX: ring.radius; radiusY: ring.radius
                startAngle: -90; sweepAngle: Math.max(0.01, ring.sweep)
            }
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.alpha(Theme.black, ring.glow ? 0.22 : 0.28)
            strokeWidth: ring.thickness
            PathAngleArc {
                centerX: ring.width / 2; centerY: ring.height / 2
                radiusX: ring.radius; radiusY: ring.radius
                startAngle: 0; sweepAngle: 360
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: ring.sweep > 0 ? ring.tone : "transparent"
            strokeWidth: ring.thickness
            capStyle: ring.sweep >= 359.5 ? ShapePath.FlatCap : ShapePath.RoundCap
            Behavior on strokeColor { enabled: !Theme.switching; ColorAnimation { duration: Theme.durationEffects } }
            PathAngleArc {
                centerX: ring.width / 2; centerY: ring.height / 2
                radiusX: ring.radius; radiusY: ring.radius
                startAngle: -90; sweepAngle: Math.max(0.01, ring.sweep)
            }
        }
    }
    Item {
        visible: ring.pace !== null && ring.pace !== undefined
        anchors.fill: parent
        rotation: 360 * (ring.pace || 0) / 100
        Rectangle {
            width: 3; height: ring.thickness + 5; radius: 1.5
            x: ring.width / 2 - width / 2
            y: ring.height / 2 - ring.radius - height / 2
            color: Theme.critical
        }
    }
}
