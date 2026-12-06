import QtQuick
import QtQuick.Layouts

// The one header every panel section uses: glyph, caps label, and a right
// slot for meta text or controls (children land after the spacer).
RowLayout {
    id: header
    property string glyph: ""
    property bool glyphActive: true
    property string label: ""
    default property alias trailing: slot.data

    spacing: 8

    Text {
        visible: header.glyph !== ""
        text: header.glyph
        font.family: Theme.fontIcon; font.pixelSize: 15
        color: header.glyphActive ? Theme.accent : Theme.textFaint
    }
    Text {
        text: header.label
        color: Theme.accentText
        font.family: Theme.fontMono; font.pixelSize: Theme.fontCaption; font.letterSpacing: 1.4
    }
    Item { Layout.fillWidth: true }
    Row {
        id: slot
        spacing: 8
        Layout.alignment: Qt.AlignVCenter
    }
}
