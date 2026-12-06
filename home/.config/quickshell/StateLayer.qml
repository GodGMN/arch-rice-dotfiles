import QtQuick
import Quickshell.Widgets

// Hover wash plus a ripple that grows from wherever you pressed. This is the
// single thing that makes a control feel answered rather than merely clicked,
// and it's why the reference shell feels alive. Drop it inside any rounded
// Rectangle and it inherits that rectangle's radius.
MouseArea {
    id: root

    property real radius: parent.radius !== undefined ? parent.radius : Theme.radiusSmall
    property color washColor: Theme.text
    property real washOpacity: 0.07
    property bool rippleEnabled: true

    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    onPressed: event => {
        if (!rippleEnabled) return;
        ripple.x = event.x;
        ripple.y = event.y;
        rippleGrow.restart();
    }

    // Hover wash
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.washColor
        opacity: root.containsMouse ? root.washOpacity : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durationEffects
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.curveEffects
            }
        }
    }

    // Ripple, clipped to the control's own shape
    ClippingRectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"

        Item {
            id: ripple
            property real spread: 0
            Rectangle {
                anchors.centerIn: parent
                width: ripple.spread
                height: ripple.spread
                radius: width / 2
                color: root.washColor
                opacity: 0.10
            }
        }

        SequentialAnimation {
            id: rippleGrow
            PropertyAction { target: ripple; property: "spread"; value: 0 }
            PropertyAction { target: ripple; property: "opacity"; value: 1 }
            NumberAnimation {
                target: ripple
                property: "spread"
                to: Math.max(root.width, root.height) * 2.4
                duration: Theme.durationEffectsSlow * 1.6
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.curveStandard
            }
            NumberAnimation {
                target: ripple
                property: "opacity"
                to: 0
                duration: Theme.durationEffects
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.curveEffects
            }
        }
    }
}
