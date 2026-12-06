import QtQuick

// The shell's switch (same as the Wi-Fi radio in the network panel).
Rectangle {
    id: toggle
    property bool checked: false
    signal toggled()
    implicitWidth: 40; implicitHeight: 22
    radius: Theme.radiusSmall
    color: toggle.checked ? Theme.alpha(Theme.accent, 0.9) : Theme.alpha(Theme.base, 0.8)
    border.width: 1
    border.color: toggle.checked ? Theme.accent : Theme.alpha(Theme.border, 0.8)
    Behavior on color { enabled: !Theme.switching; ColorAnimation { duration: Theme.motionMicro } }
    Rectangle {
        width: 16; height: 16; radius: Theme.radiusTiny
        y: 2
        x: toggle.checked ? parent.width - width - 3 : 3
        color: toggle.checked ? Theme.switchKnob : Theme.textDim
        Behavior on x { NumberAnimation { duration: Theme.motionMicro; easing.type: Easing.OutCubic } }
        Behavior on color { enabled: !Theme.switching; ColorAnimation { duration: Theme.motionMicro } }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: toggle.toggled()
    }
}
