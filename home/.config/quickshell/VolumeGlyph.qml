import QtQuick
import QtQuick.Shapes

// Speaker whose waves show the level: 0–3 waves; muted is a red speaker
// with a red cross. Drawn on a 24-unit grid and scaled to `size`.
Item {
    id: glyph
    property int percent: 0
    property bool muted: false
    property real size: 13
    property color color: Theme.accent
    readonly property int waves: muted ? 0 : percent > 66 ? 3 : percent > 33 ? 2 : percent > 0 ? 1 : 0
    implicitWidth: size
    implicitHeight: size

    Shape {
        width: 24; height: 24
        scale: glyph.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillColor: glyph.muted ? Theme.critical : glyph.color
            PathSvg { path: "M3 9h4l5-4v14l-5-4H3z" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: glyph.waves >= 1 ? glyph.color : "transparent"
            strokeWidth: 2; capStyle: ShapePath.RoundCap
            PathSvg { path: "M15.5 9.5a3.5 3.5 0 0 1 0 5" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: glyph.waves >= 2 ? glyph.color : "transparent"
            strokeWidth: 2; capStyle: ShapePath.RoundCap
            PathSvg { path: "M17.8 7.2a6.8 6.8 0 0 1 0 9.6" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: glyph.waves >= 3 ? glyph.color : "transparent"
            strokeWidth: 2; capStyle: ShapePath.RoundCap
            PathSvg { path: "M20.1 4.9a10 10 0 0 1 0 14.2" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: glyph.muted ? Theme.critical : "transparent"
            strokeWidth: 2.2; capStyle: ShapePath.RoundCap
            PathSvg { path: "M16 9l6 6M22 9l-6 6" }
        }
    }
}
