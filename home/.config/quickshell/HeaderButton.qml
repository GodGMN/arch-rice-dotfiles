import QtQuick

// Small outlined text button for panel headers (Notifications, AI usage).
Rectangle {
    property string label: ""
    property bool active: false
    signal triggered()
    implicitWidth: headerLabel.implicitWidth + 24
    implicitHeight: 30
    radius: Theme.radiusSmall
    color: active ? Theme.alpha(Theme.accent, 0.18)
         : headerHover.containsMouse ? Theme.alpha(Theme.surfaceHover, 0.9) : "transparent"
    border.width: 1
    border.color: active ? Theme.alpha(Theme.accent, 0.5) : Theme.cardBorder
    Behavior on color { enabled: !Theme.switching; ColorAnimation { duration: Theme.motionMicro } }
    Behavior on border.color { enabled: !Theme.switching; ColorAnimation { duration: Theme.motionMicro } }
    Text {
        id: headerLabel
        anchors.centerIn: parent
        text: parent.label
        color: parent.active ? Theme.accentText
             : headerHover.containsMouse ? Theme.text : Theme.textDim
        font.family: Theme.fontSans; font.pixelSize: Theme.fontLabel; font.weight: Font.Medium
        Behavior on color { enabled: !Theme.switching; ColorAnimation { duration: Theme.motionMicro } }
    }
    MouseArea {
        id: headerHover
        anchors.fill: parent; hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: parent.triggered()
    }
}
