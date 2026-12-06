import QtQuick
import QtQuick.Layouts

// The heading of every audio level row (output, input, each mixer app): the
// name, an optional faint detail, and the level or "Muted" on the right. The
// shared Fader sits under it.
RowLayout {
    id: heading
    property string name: ""
    property string detail: ""
    property int percent: 0
    property bool muted: false
    Layout.fillWidth: true
    spacing: 8
    Text {
        Layout.fillWidth: true
        text: heading.name
        color: heading.muted ? Theme.textFaint : Theme.text
        elide: Text.ElideRight
        font.family: Theme.fontSans; font.pixelSize: Theme.fontTitle; font.weight: Font.DemiBold
    }
    Text {
        visible: heading.detail !== ""
        text: heading.detail
        color: Theme.textDim
        font.family: Theme.fontSans; font.pixelSize: Theme.fontLabel; font.weight: Font.Medium
    }
    Text {
        Layout.minimumWidth: 40
        horizontalAlignment: Text.AlignRight
        text: heading.muted ? "Muted" : heading.percent + "%"
        color: heading.muted ? Theme.critical : Theme.text
        font.family: Theme.fontSans; font.pixelSize: Theme.fontBody; font.weight: Font.Bold
    }
}
