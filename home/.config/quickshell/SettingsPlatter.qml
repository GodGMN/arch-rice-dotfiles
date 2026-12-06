import QtQuick
import QtQuick.Layouts

// A borderless translucent platter (macOS Control Center) holding one round
// toggle, a title and a status line. The circle toggles; with `opens`, the
// rest of the platter opens that tool's window instead.
Rectangle {
    id: platter
    property string glyph: ""
    property string title: ""
    property string subtitle: ""
    property bool on: false
    property bool opens: false
    signal toggled()
    signal opened()
    Layout.fillWidth: true
    Layout.preferredHeight: 62
    radius: Theme.radiusPlatter
    color: Theme.platter
    // Faint top highlight, the glass edge macOS platters have.
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 14; rightMargin: 14 }
        height: 1
        color: Theme.platterEdge
    }
    StateLayer {
        radius: platter.radius
        onClicked: platter.opens ? platter.opened() : platter.toggled()
    }
    RoundToggle {
        id: circle
        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
        glyph: platter.glyph
        on: platter.on
        onClicked: platter.toggled()
    }
    Column {
        anchors { left: circle.right; leftMargin: 11; right: parent.right; rightMargin: platter.opens ? 26 : 12; verticalCenter: parent.verticalCenter }
        spacing: 2
        Text {
            width: parent.width
            text: platter.title
            elide: Text.ElideRight
            color: Theme.text
            font.family: Theme.fontSans; font.pixelSize: Theme.fontTitle; font.weight: Font.DemiBold
        }
        Text {
            width: parent.width
            text: platter.subtitle
            elide: Text.ElideRight
            color: Theme.textDim
            font.family: Theme.fontSans; font.pixelSize: Theme.fontLabel; font.weight: Font.Medium
        }
    }
    Text {
        visible: platter.opens
        anchors { right: parent.right; rightMargin: 13; verticalCenter: parent.verticalCenter }
        text: Icons.chevron
        color: Theme.textFaint
        font.family: Theme.fontIcon; font.pixelSize: 9
    }
}
