import QtQuick

// The shell's single continuous surface, drawn by one shader.
//
// The border frame, the bar and the open panel are three signed distance
// fields merged with a circular smooth minimum, so where they meet you get a
// true tangent fillet rather than two rectangles sitting on top of each other.
// Everything visible in the shell chrome is this one shape; text and icons are
// ordinary QML items drawn on top of it.
ShaderEffect {
    id: shape

    property int border: 5
    property int barHeight: 46
    property real smoothing: 22
    // The drawer's single animated form.
    property real panelX: 0
    property real panelY: 0
    property real panelWidth: 0
    property real panelHeight: 0

    readonly property bool hasPanel: panelHeight > 0.5
    // The OSD's tab, centred on the clock.
    property real osdWidth: 0
    property real osdHeight: 0

    anchors.fill: parent
    fragmentShader: Qt.resolvedUrl("shaders/blob.frag.qsb")

    property vector4d resolution: Qt.vector4d(width, height, 0, 0)

    // The bar is the top of the frame, not a rectangle sitting inside it. It
    // runs past every edge except the bottom one, so its own corners round
    // off-screen and the only visible junction is where its underside meets
    // the side strips — which the smooth minimum fillets into a single
    // continuous corner instead of leaving two roundings back to back.
    readonly property real barTop: -Theme.radius
    readonly property real barBottom: barHeight
    property vector4d barRect: Qt.vector4d(
        width / 2,
        (barTop + barBottom) / 2,
        width / 2 + Theme.radius,
        (barBottom - barTop) / 2)

    property vector4d panelRect: hasPanel
        ? Qt.vector4d(panelX + panelWidth / 2,
                      panelY + panelHeight / 2,
                      Math.max(1, panelWidth / 2),
                      Math.max(1, panelHeight / 2))
        : Qt.vector4d(0, 0, 1, 1)

    property vector4d osdRect: osdHeight > 0.5
        ? Qt.vector4d(width / 2, barHeight + osdHeight / 2,
                      Math.max(1, osdWidth / 2), osdHeight / 2)
        : Qt.vector4d(0, 0, 1, 0)

    property vector4d frameInner: Qt.vector4d(
        width / 2,
        height / 2,
        Math.max(1, width / 2 - border),
        Math.max(1, height / 2 - border))

    // The inner corner radius is what actually reads as a border: it visibly
    // cuts the wallpaper into a rounded rectangle, which 5px of near-black
    // along a straight edge never will on its own.
    property vector4d radii: Qt.vector4d(Theme.radiusMedium, Theme.radius, frameRadius, strokeWidth)
    property real strokeWidth: 1.25
    property int frameRadius: 16

    property vector4d params: Qt.vector4d(smoothing, hasPanel ? 1 : 0, border > 0 ? 1 : 0, border)

    // One colour for the whole fused shape. The bar tone, not a raised
    // surface: lifted that far toward the text colour the chrome read as a
    // neutral grey slab over the palette. It also means cards inside panels
    // sit a step above it rather than the panel being the lightest thing on
    // screen. Opaque: even at 0.97 the terminal text behind an open panel was
    // legible through it.
    property color fillColor: Theme.bar

    // Same tone as the rest of the chrome: a frame in a different colour reads
    // as a window border around the bar rather than one continuous surface.
    // The border earns its keep by insetting windows and rounding the screen's
    // corners, not by shouting against the wallpaper.
    property color frameColor: fillColor

    // Follows the theme like everything else.
    property color strokeColor: Theme.alpha(Theme.borderStrong, 0.85)

    // ---- Theme wipe ----------------------------------------------------
    // On a theme switch the old fill is captured and the new one sweeps in
    // along the same line as the wallpaper (awww: wipe, 30°, 0.8 s), so the
    // chrome and the desktop behind it change together.
    property color fromFill: Theme.bar
    property real wipe: 1
    readonly property real wipeAngle: 30 * Math.PI / 180
    property vector4d wipeParams: Qt.vector4d(wipe, wipeAngle, 0.035, wipe < 1 ? 1 : 0)

    Connections {
        target: Theme
        function onAboutToSwitch() {
            shape.fromFill = Theme.bar;
            wipeAnim.restart();
        }
    }
    NumberAnimation {
        id: wipeAnim
        target: shape; property: "wipe"
        from: 0; to: 1
        duration: 800
        easing.type: Easing.InOutQuad
    }
}
