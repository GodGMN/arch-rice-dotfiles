import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

PopupWindow {
    id: root
    property var menu: null
    property var history: []
    property int selectedIndex: -1
    readonly property var entries: opener.children.values

    anchor.rect.y: anchor.item ? anchor.item.height + 5 : 0
    implicitWidth: 260
    implicitHeight: Math.min(content.implicitHeight + 16, screen ? screen.height - 60 : 600)
    color: "transparent"
    visible: false
    grabFocus: true

    function open() {
        history = [];
        selectedIndex = -1;
        visible = true;
        Qt.callLater(() => content.forceActiveFocus());
    }
    function close() { visible = false; }
    function enter(entry) {
        if (!entry || entry.isSeparator || !entry.enabled) return;
        if (entry.hasChildren) {
            history = history.concat([{ menu: opener.menu }]);
            opener.menu = entry;
            selectedIndex = -1;
        } else {
            entry.triggered();
            close();
        }
    }
    function back() {
        if (!history.length) return;
        const previous = history[history.length - 1];
        history = history.slice(0, -1);
        opener.menu = previous.menu;
        selectedIndex = -1;
    }
    function moveSelection(direction) {
        const start = selectedIndex < 0 ? (direction > 0 ? -1 : 0) : selectedIndex;
        for (let step = 1; step <= entries.length; step++) {
            const index = (start + direction * step + entries.length) % entries.length;
            if (!entries[index].isSeparator && entries[index].enabled) {
                selectedIndex = index;
                const row = menuRepeater.itemAt(index);
                if (row) {
                    if (row.y < scroll.contentY) scroll.contentY = row.y;
                    else if (row.y + row.height > scroll.contentY + scroll.height)
                        scroll.contentY = row.y + row.height - scroll.height;
                }
                return;
            }
        }
    }

    onVisibleChanged: {
        if (!visible) history = [];
        opener.menu = visible ? menu : null;
    }
    onMenuChanged: { if (visible) close(); }

    QsMenuOpener { id: opener }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusMedium
        color: Theme.bar
        border.width: 1
        border.color: Theme.border

        Flickable {
            id: scroll
            anchors.fill: parent
            anchors.margins: 8
            contentHeight: content.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: content
                width: parent.width
                spacing: 3
                focus: true
                Keys.onEscapePressed: root.close()
                Keys.onDownPressed: root.moveSelection(1)
                Keys.onUpPressed: root.moveSelection(-1)
                Keys.onRightPressed: {
                    const entry = root.entries[root.selectedIndex];
                    if (entry && entry.hasChildren) root.enter(entry);
                }
                Keys.onLeftPressed: root.back()
                Keys.onReturnPressed: root.enter(root.entries[root.selectedIndex])
                Keys.onEnterPressed: root.enter(root.entries[root.selectedIndex])

                Rectangle {
                    visible: root.history.length > 0
                    width: parent.width
                    height: 32
                    radius: Theme.radiusSmall
                    color: backHover.containsMouse && root.history.length ? Theme.surfaceHover : "transparent"
                    Text {
                        id: heading
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        text: root.history.length && opener.menu ? "‹  " + opener.menu.text.replace(/&(.)/g, "$1") : ""
                        elide: Text.ElideRight
                        font.family: Theme.fontSans
                        font.pixelSize: Theme.fontLabel
                        font.weight: Font.Medium
                        color: Theme.textDim
                    }
                    MouseArea {
                        id: backHover
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: root.history.length > 0
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.back()
                    }
                }
                Rectangle {
                    visible: root.history.length > 0
                    width: parent.width - 16
                    x: 8
                    height: 1
                    color: Theme.border
                }
                Repeater {
                    id: menuRepeater
                    model: opener.children
                    Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool highlighted: root.selectedIndex === index
                        width: content.width
                        height: modelData.isSeparator ? 9 : 34
                        radius: Theme.radiusSmall
                        color: highlighted && modelData.enabled ? Theme.accentSoft : "transparent"
                        Behavior on color { enabled: !Theme.switching; ColorAnimation { duration: Theme.durationEffectsFast } }

                        Rectangle {
                            visible: row.modelData.isSeparator
                            anchors.centerIn: parent
                            width: parent.width - 16
                            height: 1
                            color: Theme.border
                        }
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8
                            visible: !row.modelData.isSeparator
                            opacity: row.modelData.enabled ? 1 : 0.45
                            Item {
                                Layout.preferredWidth: 16
                                Layout.preferredHeight: 16
                                visible: row.modelData.buttonType !== QsMenuButtonType.None || row.modelData.icon !== ""
                                IconImage {
                                    anchors.fill: parent
                                    visible: row.modelData.buttonType === QsMenuButtonType.None
                                    source: row.modelData.icon
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: row.modelData.buttonType !== QsMenuButtonType.None
                                    text: row.modelData.checkState === Qt.Checked ? (row.modelData.buttonType === QsMenuButtonType.RadioButton ? "●" : "✓") : (row.modelData.checkState === Qt.PartiallyChecked ? "−" : "")
                                    color: Theme.accent
                                    font.pixelSize: 13
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: row.modelData.text.replace(/&(.)/g, "$1")
                                elide: Text.ElideRight
                                font.family: Theme.fontSans
                                font.pixelSize: Theme.fontBody
                                color: row.highlighted ? Theme.accentText : Theme.text
                            }
                            Text {
                                visible: row.modelData.hasChildren
                                text: "›"
                                color: Theme.textDim
                                font.pixelSize: 18
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: !row.modelData.isSeparator && row.modelData.enabled
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selectedIndex = row.index
                            onClicked: root.enter(row.modelData)
                        }
                    }
                }
            }
        }
    }
}
