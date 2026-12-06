import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications

Popover {
    id: center
    required property var shellState

    open: shell.notificationsOpen
    cardWidth: 540
    // Full height down the right edge (it opens with a right-click on the gear, or
    // Super+N, and attaches to the right corner): the history gets the whole
    // column instead of a box that grows and then scrolls.
    // It runs past the frame's bottom edge so the shape fuses with it, like
    // it does with the right edge; the contents step in by the frame there.
    cardHeight: height - shapeY

    property bool menuOpen: false
    onOpened: menuOpen = false

    // Four durations, asked in one place: the menu under the header button,
    // (the bar's gear right-click opens the centre itself).
    readonly property var quietOptions: [
        { "label": "30 minutes", "minutes": 30 },
        { "label": "1 hour", "minutes": 60 },
        { "label": "2 hours", "minutes": 120 },
        { "label": "Until reboot", "minutes": 0 }
    ]

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        anchors.topMargin: 28
        anchors.bottomMargin: 18 + center.border
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                text: center.shellState.doNotDisturb ? Icons.bellOff : Icons.bell
                font.family: Theme.fontIcon; font.pixelSize: 12
                color: Theme.accent
            }
            Text {
                text: "NOTIFICATIONS"
                color: Theme.accentText
                font.family: Theme.fontMono; font.pixelSize: Theme.fontCaption; font.letterSpacing: 1.4
            }
            Item { Layout.fillWidth: true }
            HeaderButton {
                label: center.shellState.doNotDisturb ? "Quiet on" : "Quiet"
                active: center.shellState.doNotDisturb
                onTriggered: center.menuOpen = !center.menuOpen
            }
            HeaderButton {
                visible: center.shellState.notificationCount > 0
                label: "Clear all"
                onTriggered: center.shellState.dismissAllNotifications()
            }
        }

        // What Quiet actually promises, stated plainly.
        Text {
            Layout.fillWidth: true
            visible: center.shellState.doNotDisturb
            text: "Quiet " + center.shellState.quietRemaining
                + " — nothing pops up except critical alerts, but everything still lands here."
            color: Theme.textFaint
            wrapMode: Text.Wrap
            font.family: Theme.fontSans; font.pixelSize: Theme.fontCaption
        }

        ListView {
            id: notificationList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 8
            model: center.shellState.trackedNotifications

            delegate: Rectangle {
                id: item
                required property var modelData
                readonly property bool critical: item.modelData.urgency === NotificationUrgency.Critical
                readonly property bool appMuted: center.shellState.notificationAppMuted(item.modelData)
                width: ListView.view.width
                height: notificationContent.implicitHeight + 32
                radius: Theme.radiusSmall
                color: Theme.card
                border.width: 1
                border.color: item.critical ? Theme.alpha(Theme.critical, 0.75) : Theme.cardBorder

                Column {
                    id: notificationContent
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                    spacing: 6

                    Row {
                        width: parent.width
                        spacing: 8
                        Text {
                            width: parent.width - muteButton.width - dismissButton.width - 16
                            height: 28
                            verticalAlignment: Text.AlignVCenter
                            text: (item.critical ? "! " : "") + (item.modelData.appName || "Notification")
                            color: item.critical ? Theme.critical : Theme.textFaint
                            elide: Text.ElideRight
                            font.family: Theme.fontMono; font.pixelSize: Theme.fontLabel; font.letterSpacing: 0.6
                        }
                        Rectangle {
                            id: muteButton
                            width: 28; height: 28; radius: Theme.radiusTiny
                            color: muteHover.containsMouse ? Theme.alpha(Theme.surfaceHover, 0.9) : "transparent"
                            Behavior on color { enabled: !Theme.switching; ColorAnimation { duration: Theme.motionMicro } }
                            Text {
                                anchors.centerIn: parent
                                text: item.appMuted ? Icons.bellOff : Icons.bell
                                color: item.appMuted ? Theme.accent : Theme.textFaint
                                font.family: Theme.fontIcon; font.pixelSize: 14
                            }
                            MouseArea {
                                id: muteHover
                                anchors.fill: parent; hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: center.shellState.toggleNotificationAppMuted(item.modelData)
                            }
                        }
                        Rectangle {
                            id: dismissButton
                            width: 28; height: 28; radius: Theme.radiusTiny
                            color: dismissHover.containsMouse ? Theme.alpha(Theme.surfaceHover, 0.9) : "transparent"
                            Behavior on color { enabled: !Theme.switching; ColorAnimation { duration: Theme.motionMicro } }
                            Text {
                                anchors.centerIn: parent; text: "×"
                                color: dismissHover.containsMouse ? Theme.text : Theme.textFaint
                                font.pixelSize: 19
                            }
                            MouseArea {
                                id: dismissHover
                                anchors.fill: parent; hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: item.modelData.dismiss()
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        text: item.modelData.summary
                        color: Theme.text
                        wrapMode: Text.Wrap
                        font.family: Theme.fontSans; font.pixelSize: Theme.fontTitle; font.weight: Font.DemiBold
                    }
                    Text {
                        width: parent.width
                        visible: text.length > 0
                        text: item.modelData.body
                        color: Theme.textDim
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                        font.family: Theme.fontSans; font.pixelSize: Theme.fontBody
                    }
                    Row {
                        topPadding: 4
                        spacing: 8
                        Repeater {
                            model: center.shellState.buttonActions(item.modelData)
                            Rectangle {
                                id: action
                                required property var modelData
                                width: actionText.implicitWidth + 28
                                height: 36
                                radius: Theme.radiusSmall
                                color: actionHover.containsMouse
                                    ? Theme.alpha(Theme.accent, 0.2) : Theme.alpha(Theme.surfaceRaised, 0.9)
                                border.width: 1
                                border.color: Theme.alpha(Theme.accent, actionHover.containsMouse ? 0.55 : 0.28)
                                Behavior on color { enabled: !Theme.switching; ColorAnimation { duration: Theme.motionMicro } }
                                Text {
                                    id: actionText
                                    anchors.centerIn: parent
                                    text: action.modelData.text
                                    color: Theme.accentText
                                    font.family: Theme.fontSans; font.pixelSize: Theme.fontBody; font.weight: Font.Medium
                                }
                                MouseArea {
                                    id: actionHover
                                    anchors.fill: parent; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: action.modelData.invoke()
                                }
                            }
                        }
                    }
                }
            }

            // Style book §11: a deliberate empty state, not a blank panel.
            Column {
                anchors.centerIn: parent
                width: parent.width - 40
                spacing: 10
                visible: center.shellState.notificationCount === 0

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 56; height: 56; radius: Theme.radiusMedium
                    color: Theme.alpha(Theme.accent, 0.1)
                    border.width: 1; border.color: Theme.alpha(Theme.accent, 0.25)
                    Text {
                        anchors.centerIn: parent
                        text: center.shellState.doNotDisturb ? Icons.bellOff : Icons.bell
                        font.family: Theme.fontIcon; font.pixelSize: 24
                        color: Theme.alpha(Theme.accent, 0.8)
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: center.shellState.doNotDisturb ? "All quiet, on purpose" : "Nothing needs you"
                    color: Theme.text
                    font.family: Theme.fontSans; font.pixelSize: Theme.fontHeading; font.weight: Font.DemiBold
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "Anything that arrives will wait for you here"
                    color: Theme.textFaint
                    wrapMode: Text.Wrap
                    font.family: Theme.fontSans; font.pixelSize: Theme.fontBody
                }
            }
        }
    }

    // The quiet menu. A context menu, not a row of chips: it drops from the
    // header button, ticks the option
    // in force, and dismisses on any click elsewhere.
    MouseArea {
        z: 40
        anchors.fill: parent
        visible: center.menuOpen
        onClicked: center.menuOpen = false
    }

    Rectangle {
        id: quietMenu
        z: 41
        visible: center.menuOpen
        x: parent.width - width - 18
        y: 54
        width: 244
        height: menuColumn.implicitHeight + 16
        radius: Theme.radiusSmall
        color: Theme.alpha(Theme.base, 0.97)
        border.width: 1
        border.color: Theme.alpha(Theme.border, 0.8)

        ColumnLayout {
            id: menuColumn
            anchors.fill: parent
            anchors.margins: 8
            spacing: 2

            Text {
                Layout.leftMargin: 8
                Layout.bottomMargin: 2
                text: "QUIET FOR"
                color: Theme.textFaint
                font.family: Theme.fontMono; font.pixelSize: Theme.fontLabel; font.letterSpacing: 1
            }

            Repeater {
                model: center.quietOptions
                Rectangle {
                    id: option
                    required property var modelData
                    readonly property bool chosen: center.shellState.doNotDisturb
                        && center.shellState.quietFor === option.modelData.minutes

                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    radius: Theme.radiusTiny
                    color: optionHover.containsMouse
                        ? Theme.alpha(Theme.surfaceHover, 0.95) : "transparent"
                    Behavior on color { enabled: !Theme.switching; ColorAnimation { duration: Theme.motionMicro } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8; anchors.rightMargin: 8
                        Text {
                            text: option.modelData.label
                            color: option.chosen ? Theme.accentText : Theme.textDim
                            font.family: Theme.fontSans; font.pixelSize: Theme.fontBody
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            visible: option.chosen
                            text: Icons.check
                            font.family: Theme.fontIcon; font.pixelSize: 13
                            color: Theme.accent
                        }
                    }

                    MouseArea {
                        id: optionHover
                        anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            center.shellState.setQuiet(option.modelData.minutes);
                            center.menuOpen = false;
                        }
                    }
                }
            }

            // The way back out, offered only while quiet is on.
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                Layout.topMargin: 4; Layout.bottomMargin: 4
                visible: center.shellState.doNotDisturb
                color: Theme.cardBorder
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                radius: Theme.radiusTiny
                visible: center.shellState.doNotDisturb
                color: offHover.containsMouse
                    ? Theme.alpha(Theme.surfaceHover, 0.95) : "transparent"
                Behavior on color { enabled: !Theme.switching; ColorAnimation { duration: Theme.motionMicro } }

                Text {
                    anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                    text: "Turn off quiet"
                    color: Theme.textDim
                    font.family: Theme.fontSans; font.pixelSize: Theme.fontBody
                }
                MouseArea {
                    id: offHover
                    anchors.fill: parent; hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        center.shellState.clearQuiet();
                        center.menuOpen = false;
                    }
                }
            }
        }
    }

    // The bar's bell right-click lands here.
    Connections {
        target: center.shellState
        function onQuietMenuRequested() { center.menuOpen = true }
    }
}
