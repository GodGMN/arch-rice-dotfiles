import QtQuick 2.0
import SddmComponents 2.0

Rectangle {
    id: container
    width: 1920
    height: 1080
    color: config.backgroundColor

    LayoutMirroring.enabled: Qt.locale().textDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    property int sessionIndex: session.index
    property bool authenticationFailed: false

    // Derived once from the generated backgroundColor so neutral backings can
    // adapt (dark themes vs light ones) without extra config keys.
    readonly property bool isLight: {
        let c = Qt.color(config.backgroundColor);
        return c.r * 0.299 + c.g * 0.587 + c.b * 0.114 > 0.5;
    }

    TextConstants { id: textConstants }

    // Keep the login screen in the same visual world as the lock screen: the
    // wallpaper stays clearly visible behind a palette-derived scrim, with
    // enough of it (0.68) to keep text readable over bright spots.
    Image {
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: status !== Image.Error
    }

    Rectangle {
        anchors.fill: parent
        color: config.backgroundColor
        opacity: 0.68
    }

    Column {
        anchors.centerIn: parent
        width: Math.min(360, parent.width - 48)
        spacing: 6

        Clock {
            id: clock
            anchors.horizontalCenter: parent.horizontalCenter
            color: config.clockColor
            timeFont.family: config.font
            timeFont.pixelSize: Math.min(68, parent.height * 0.11)
            timeFont.weight: Font.Medium
            dateFont.family: config.fontSans || config.font
            dateFont.pixelSize: 14
        }

        Item { width: 1; height: 28 }

        Text {
            width: parent.width
            text: "SIGN IN AS"
            color: config.primaryColor
            horizontalAlignment: Text.AlignHCenter
            font.family: config.font
            font.pixelSize: 10
            font.letterSpacing: 1.5
        }

        Rectangle {
            width: parent.width
            height: 38
            radius: 9
            color: config.color
            border.width: 1
            border.color: name.activeFocus ? config.primaryColor : config.disabledColor

            TextBox {
                id: name
                anchors.fill: parent
                anchors.margins: 12
                // userModel.lastUser is only set after a real login (and never
                // in --test-mode); empty until then.
                text: userModel.lastUser || ""
                font.family: config.font
                font.pixelSize: config.fontSize
                // TextBox.color is its BACKGROUND; the card Rectangle behind
                // already paints it, so anything but transparent shows up as
                // a solid bar inside the field.
                color: "transparent"
                textColor: config.normalTextColor
                borderColor: "transparent"
                focusColor: "transparent"
                hoverColor: "transparent"
                KeyNavigation.backtab: password
                KeyNavigation.tab: password
            }
        }

        Item { width: 1; height: 8 }

        Rectangle {
            width: parent.width
            height: 50
            radius: 9
            color: config.color
            border.width: 1
            border.color: container.authenticationFailed ? config.errorTextColor
                : password.activeFocus ? config.primaryColor : config.disabledColor

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                text: "LOCK"
                color: container.authenticationFailed ? config.errorTextColor : config.primaryColor
                font.family: config.font
                font.pixelSize: 10
                font.letterSpacing: 1.2
            }

            PasswordBox {
                id: password
                anchors.left: parent.left
                anchors.leftMargin: 70
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                height: parent.height
                font.family: config.font
                font.pixelSize: 16
                // Same trap as the name field: PasswordBox.color is the
                // TextBox background, transparent lets the card show through.
                color: "transparent"
                textColor: config.normalTextColor
                borderColor: "transparent"
                focusColor: "transparent"
                hoverColor: "transparent"
                tooltipBG: config.color
                focus: true
                KeyNavigation.backtab: name
                KeyNavigation.tab: session

                Keys.onPressed: {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        container.authenticationFailed = false
                        sddm.login(name.text, password.text, container.sessionIndex)
                        event.accepted = true
                    }
                }
            }
        }

        Item { width: 1; height: 2 }

        Text {
            width: parent.width
            text: container.authenticationFailed ? "Incorrect password" : "Enter to sign in"
            color: container.authenticationFailed ? config.errorTextColor : config.normalTextColor
            opacity: container.authenticationFailed ? 1 : 0.68
            horizontalAlignment: Text.AlignHCenter
            font.family: config.fontSans || config.font
            font.pixelSize: 12
        }
    }

    ComboBox {
        id: session
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 20
        width: 200
        arrowIcon: "images/ic_arrow_drop_down_red_24px.svg"
        model: sessionModel
        index: sessionModel.lastIndex
        font.pixelSize: config.fontSize
        color: config.color
        // The dropdown menu defaults to white; keep it in the palette.
        menuColor: config.color
        textColor: config.normalTextColor
        borderColor: config.disabledColor
        focusColor: config.focusColor
        hoverColor: config.activeColor
        arrowColor: config.primaryColor
        KeyNavigation.backtab: password
    }

    // The stock ComboBox paints its arrow strip with Rectangle's default
    // (white) and exposes no way to change it, so cap it: this overlay matches
    // the field colour and draws a themed chevron. Neither a Rectangle nor a
    // Text takes mouse input, so clicks still reach the ComboBox beneath.
    Rectangle {
        anchors.right: session.right
        anchors.top: session.top
        anchors.bottom: session.bottom
        width: 22
        color: config.color
        border.width: 1
        border.color: config.disabledColor

        Text {
            anchors.centerIn: parent
            text: "▾"
            color: config.primaryColor
            font.family: config.font
            font.pixelSize: 14
        }
    }

    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 20
        spacing: 10

        // The icons are white-only SVGs: on a dark theme a translucent black
        // pill is enough, on a light one the deep accent keeps them visible.
        Rectangle {
            width: 40
            height: 40
            radius: 20
            color: container.isLight ? config.activeColor : Qt.rgba(0, 0, 0, 0.30)
            border.width: 1
            border.color: config.disabledColor

            ImageButton {
                id: rebootButton
                anchors.centerIn: parent
                width: 22
                height: 22
                source: "images/ic_refresh_white_24px.svg"
                onClicked: sddm.reboot()
                KeyNavigation.backtab: shutdownButton
                KeyNavigation.tab: shutdownButton
            }
        }

        Rectangle {
            width: 40
            height: 40
            radius: 20
            color: container.isLight ? config.activeColor : Qt.rgba(0, 0, 0, 0.30)
            border.width: 1
            border.color: config.disabledColor

            ImageButton {
                id: shutdownButton
                anchors.centerIn: parent
                width: 22
                height: 22
                source: "images/ic_power_settings_new_white_24px.svg"
                onClicked: sddm.powerOff()
                KeyNavigation.backtab: rebootButton
                KeyNavigation.tab: rebootButton
            }
        }
    }

    Connections {
        target: sddm
        onLoginSucceeded: container.authenticationFailed = false
        onLoginFailed: {
            password.selectAll()
            password.forceActiveFocus()
            container.authenticationFailed = true
        }
    }
}
