import QtQuick
import QtQuick.Shapes

// Sun that shows brightness: the disc grows and fills past half, the rays
// lengthen with the level. Drawn on a 24-unit grid and scaled to `size`.
Item {
    id: glyph
    property int percent: 0
    property real size: 13
    property color color: Theme.accent
    readonly property real level: Math.max(0, Math.min(100, percent)) / 100
    readonly property real disc: 3 + level * 1.6
    readonly property real ray: 1.2 + level * 2.4
    implicitWidth: size
    implicitHeight: size

    Shape {
        width: 24; height: 24
        scale: glyph.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: glyph.level > 0.5 ? glyph.color : "transparent"
            strokeColor: glyph.color
            strokeWidth: 2.2
            PathAngleArc { centerX: 12; centerY: 12; radiusX: glyph.disc; radiusY: glyph.disc; startAngle: 0; sweepAngle: 360 }
        }
    }
    Repeater {
        model: 8
        Item {
            required property int index
            width: glyph.size; height: glyph.size
            rotation: index * 45
            Rectangle {
                readonly property real unit: glyph.size / 24
                width: 2.2 * unit
                height: glyph.ray * unit
                radius: width / 2
                x: glyph.size / 2 - width / 2
                y: (12 - 7.2 - glyph.ray) * unit
                color: glyph.color
            }
        }
    }
}
