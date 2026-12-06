import QtQuick

// A thick rounded meter: a soft track and a fill that brightens towards its
// end. Used by the System panel for RAM, VRAM and disk.
Rectangle {
    id: meter
    property real value: 0             // 0-100
    property color tone: Theme.accent
    implicitHeight: 12
    radius: height / 2
    color: Theme.alpha(Theme.text, 0.08)
    Rectangle {
        width: Math.max(meter.height, meter.width * Math.min(1, meter.value / 100))
        height: meter.height
        radius: meter.radius
        visible: meter.value > 0
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.alpha(meter.tone, 0.55) }
            GradientStop { position: 1; color: meter.tone }
        }
        Behavior on width { NumberAnimation { duration: Theme.durationEffectsSlow; easing.type: Easing.OutCubic } }
    }
}
