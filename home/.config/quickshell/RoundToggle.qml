import QtQuick

// Round icon button / toggle in the macOS Control Center style: accent fill
// when on, a white veil when off. Used by the Settings panel.
Rectangle {
    id: toggle
    property string glyph: ""
    property bool on: false
    property real diameter: 34
    property color tint: Theme.text
    signal clicked()
    implicitWidth: diameter; implicitHeight: diameter
    radius: diameter / 2
    color: toggle.on ? Theme.accent : Theme.veil
    Behavior on color { enabled: !Theme.switching; ColorAnimation { duration: Theme.durationEffects } }
    Text {
        anchors.centerIn: parent
        text: toggle.glyph
        color: toggle.on ? Theme.base : toggle.tint
        font.family: Theme.fontIcon; font.pixelSize: Math.round(toggle.diameter * 0.42)
    }
    StateLayer { radius: toggle.radius; onClicked: toggle.clicked() }
}
