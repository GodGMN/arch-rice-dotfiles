import QtQuick

// The one level control: a thick pill track filled in accent with a knob mark
// at the end. Used by output volume, input gain, every mixer row and the OSD,
// so volume looks the same wherever it shows up. Click to jump, drag to
// scrub, scroll to nudge; `interactive: false` makes it a read-only meter.
Item {
    id: fader

    property int value: 0
    property bool muted: false
    property bool interactive: true
    property int step: 5

    signal moved(int value)

    implicitHeight: 14

    function valueAt(x) {
        return Math.round(Math.min(100, Math.max(0, x / track.width * 100)));
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: fader.height
        radius: height / 2
        color: Theme.alpha(Theme.black, 0.28)

        Rectangle {
            width: Math.max(parent.height, parent.width * Math.min(1, Math.max(0, fader.value / 100)))
            height: parent.height
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: fader.muted ? Theme.surfaceRaised : Theme.accentDeep }
                GradientStop { position: 1; color: fader.muted ? Theme.surfaceRaised : Theme.accent }
            }
            Behavior on width { NumberAnimation { duration: Theme.motionMicro; easing.type: Easing.OutCubic } }

            Rectangle {
                anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                width: 4; height: Math.max(4, parent.height - 6); radius: 2
                color: fader.muted ? Theme.textFaint : Theme.switchKnob
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.topMargin: -8; anchors.bottomMargin: -8
        enabled: fader.interactive
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => fader.moved(fader.valueAt(mouse.x))
        onPositionChanged: mouse => { if (pressed) fader.moved(fader.valueAt(mouse.x)); }
        onWheel: wheel => fader.moved(Math.min(100, Math.max(0,
            fader.value + (wheel.angleDelta.y > 0 ? fader.step : -fader.step))))
    }
}
