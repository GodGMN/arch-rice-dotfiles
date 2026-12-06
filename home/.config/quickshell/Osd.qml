import QtQuick

// Volume, brightness, caps lock and layout feedback as a tab that drops out
// of the bar under the clock, the same fused shape the panels unfold from.
// This item only sizes the tab (Drawers hands tabWidth/tabHeight to the
// shader) and draws the contents on top of it. It takes no input.
Item {
    id: osd
    required property var shellState
    property int barHeight: 46
    // Focused monitor only, and not while a panel is open on it.
    property bool presenting: true

    readonly property string kind: shellState.osdKind
    readonly property bool shown: shellState.osdVisible && presenting
    readonly property bool isLevel: kind === "Volume" || kind === "Brightness"
        || kind === "Keyboard Backlight"
    readonly property bool isMuted: kind === "Volume" && shellState.osdValue === "Muted"
    readonly property bool capsOn: shellState.osdValue === "On"

    readonly property int openWidth: 340
    readonly property int openHeight: 50
    // Retracts into roughly the clock's footprint, as a panel does into its module.
    readonly property int closedWidth: 120

    property real tabWidth: shown ? openWidth : closedWidth
    property real tabHeight: shown ? openHeight : 0
    Behavior on tabHeight {
        NumberAnimation {
            duration: osd.shown ? Theme.durationSpatial : Theme.durationSpatialFast
            easing.type: osd.shown ? Easing.Bezier : Easing.InCubic
            easing.bezierCurve: Theme.curveSpatial
        }
    }
    Behavior on tabWidth {
        NumberAnimation {
            duration: osd.shown ? Theme.durationSpatial : Theme.durationSpatialFast
            easing.type: osd.shown ? Easing.Bezier : Easing.InCubic
            easing.bezierCurve: Theme.curveSpatial
        }
    }

    anchors.fill: parent

    readonly property var layouts: [
        { short: "ES", name: "Español" },
        { short: "日本", name: "日本語" }
    ]
    readonly property var layout: layouts.find(entry => entry.name === shellState.osdValue)
        ?? { short: shellState.osdValue.slice(0, 2).toUpperCase(), name: shellState.osdValue }

    Item {
        id: tab
        x: (osd.width - osd.tabWidth) / 2
        y: osd.barHeight
        width: osd.tabWidth
        height: Math.max(0, osd.tabHeight)
        clip: true
        visible: height > 1

        Item {
            id: content
            width: osd.openWidth
            height: osd.openHeight
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            opacity: osd.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionMicro } }

            Row {
                anchors { left: parent.left; right: parent.right; leftMargin: 22; rightMargin: 22 }
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -2
                spacing: 14

                // ---- Leading glyph
                Item {
                    width: 24; height: 24
                    anchors.verticalCenter: parent.verticalCenter
                    VolumeGlyph {
                        anchors.centerIn: parent
                        visible: osd.kind === "Volume"
                        size: 24
                        percent: osd.shellState.osdPercent
                        muted: osd.isMuted
                        color: Theme.accent
                    }
                    SunGlyph {
                        anchors.centerIn: parent
                        visible: osd.kind === "Brightness"
                        size: 22
                        percent: osd.shellState.osdPercent
                        color: Theme.accent
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: osd.kind === "Keyboard Backlight" || osd.kind === "Caps Lock"
                        text: osd.kind === "Caps Lock" ? Icons.caps : Icons.keyboard
                        font.family: Theme.fontIcon; font.pixelSize: 18
                        color: osd.kind === "Caps Lock" && !osd.capsOn ? Theme.textDim : Theme.accent
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: osd.kind === "Keyboard"
                        text: osd.layout.short
                        font.family: Theme.fontSans; font.pixelSize: Theme.fontHeading; font.weight: Font.ExtraBold
                        color: Theme.accent
                    }
                }

                // ---- Level: the shared fader for volume and brightness;
                // the two-step keyboard backlight keeps discrete segments.
                Fader {
                    visible: osd.isLevel && osd.kind !== "Keyboard Backlight"
                    anchors.verticalCenter: parent.verticalCenter
                    width: meter.width
                    interactive: false
                    value: Math.max(0, Math.min(100, osd.shellState.osdPercent))
                    muted: osd.isMuted
                }
                Row {
                    id: meter
                    visible: osd.isLevel && osd.kind === "Keyboard Backlight"
                    anchors.verticalCenter: parent.verticalCenter
                    readonly property int count: osd.kind === "Keyboard Backlight" ? 2 : 20
                    readonly property int lit: Math.round(Math.max(0, Math.min(100, osd.shellState.osdPercent)) / 100 * count)
                    readonly property real gap: osd.kind === "Keyboard Backlight" ? 6 : 3
                    width: content.width - 44 - 24 - 14 - 14 - number.width
                    spacing: gap
                    Repeater {
                        model: meter.count
                        Rectangle {
                            required property int index
                            width: (meter.width - meter.gap * (meter.count - 1)) / meter.count
                            height: 14
                            radius: 2
                            color: index < meter.lit
                                ? (osd.isMuted ? Theme.alpha(Theme.textFaint, 0.55) : Theme.accent)
                                : Theme.alpha(Theme.black, 0.32)
                            Behavior on color { enabled: !Theme.switching; ColorAnimation { duration: Theme.motionMicro } }
                        }
                    }
                }
                Text {
                    id: number
                    visible: osd.isLevel
                    width: 54
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    text: osd.isMuted ? "Muted"
                        : osd.kind === "Keyboard Backlight" && osd.shellState.osdPercent === 0 ? "off"
                        : osd.shellState.osdPercent + "%"
                    color: osd.isMuted ? Theme.critical : Theme.text
                    font.family: Theme.fontSans
                    font.pixelSize: osd.isMuted || text === "off" ? Theme.fontBody : Theme.fontHeading
                    font.weight: Font.ExtraBold
                }

                // ---- Caps Lock / layout: name + badge
                Text {
                    visible: !osd.isLevel
                    width: content.width - 44 - 24 - 14 - 14 - badge.width
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: osd.kind === "Keyboard" ? osd.layout.name : osd.kind
                    color: Theme.text
                    font.family: Theme.fontSans; font.pixelSize: Theme.fontTitle; font.weight: Font.Bold
                }
                Item {
                    id: badge
                    visible: !osd.isLevel
                    anchors.verticalCenter: parent.verticalCenter
                    width: osd.kind === "Caps Lock" ? capsBadge.width : layoutRow.width
                    height: 26

                    Rectangle {
                        id: capsBadge
                        visible: osd.kind === "Caps Lock"
                        width: capsText.implicitWidth + 20; height: 26
                        radius: Theme.radiusTiny
                        color: osd.capsOn ? Theme.accent : "transparent"
                        border.width: osd.capsOn ? 0 : 1
                        border.color: Theme.alpha(Theme.border, 0.9)
                        Behavior on color { enabled: !Theme.switching; ColorAnimation { duration: Theme.motionMicro } }
                        Text {
                            id: capsText
                            anchors.centerIn: parent
                            text: osd.capsOn ? "ON" : "OFF"
                            color: osd.capsOn ? Theme.base : Theme.textFaint
                            font.family: Theme.fontMono; font.pixelSize: Theme.fontBody
                            font.weight: Font.ExtraBold; font.letterSpacing: 1
                        }
                    }

                    // Every layout you cycle through, the current one lit.
                    Row {
                        id: layoutRow
                        visible: osd.kind === "Keyboard"
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Repeater {
                            model: osd.layouts
                            Text {
                                required property var modelData
                                readonly property bool current: modelData.name === osd.layout.name
                                text: modelData.short
                                color: current ? Theme.text : Theme.alpha(Theme.textFaint, 0.6)
                                font.family: Theme.fontMono; font.pixelSize: Theme.fontLabel
                                font.weight: current ? Font.Bold : Font.Normal
                                font.letterSpacing: 0.8
                            }
                        }
                    }
                }
            }
        }
    }
}
