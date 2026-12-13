import QtQuick
import QtQuick.Layouts
import Quickshell

// Contention Box: the security-audit machines.
// State comes from ContentionBox (torboxd's event stream). The model's state
// is not repeated here: the robot button beside it already shows it.
Popover {
    id: panel
    required property var shellState

    open: shell.contentionOpen
    cardWidth: 460
    cardHeight: Math.min(720, Math.ceil(column.implicitHeight + 36))

    property bool creating: false
    property bool createSubmitting: false
    property string newName: ""
    readonly property bool nameValid: /^[a-z][a-z0-9-]{1,30}$/.test(newName) && newName !== "main" && newName !== "shared"
    property string editing: ""        // machine whose allowlist is open
    property string armed: ""          // "delete:<name>" / "purge:<id>" waiting for a second click
    property string allowlistError: ""
    property bool allowlistSaving: false

    onOpened: { if (!createSubmitting) creating = false; editing = ""; armed = ""; }

    function arm(key) { armed = key; disarm.restart(); }
    Timer { id: disarm; interval: 3000; onTriggered: panel.armed = "" }

    function stateTone(state) {
        return state === "running" ? Theme.ok
            : state === "starting" || state === "stopping" ? Theme.warn
            : state === "error" ? Theme.critical : Theme.textFaint;
    }
    function egressLabel(m) {
        if (!m.egress) return "";
        return m.egress.open ? "open" : m.egress.rules + (m.egress.rules === 1 ? " rule" : " rules");
    }
    function daysLeft(iso) {
        const days = Math.max(0, Math.ceil((Date.parse(iso) - Date.now()) / 86400000));
        return days === 1 ? "1 day" : days + " days";
    }

    function openAllowlist(name) {
        if (editing === name) { editing = ""; return; }
        editing = name;
        allowlistError = "";
        allowlistEdit.text = "";
        Qt.callLater(() => allowlistEdit.forceActiveFocus());
        ContentionBox.allowlist(name, (ok, body) => {
            if (panel.editing !== name) return;
            if (ok) {
                allowlistEdit.text = body.text;
                allowlistEdit.cursorPosition = allowlistEdit.length;
                allowlistEdit.forceActiveFocus();
            } else {
                panel.allowlistError = ContentionBox.lastError;
            }
        });
    }
    function saveAllowlist() {
        const name = editing;
        allowlistSaving = true;
        ContentionBox.saveAllowlist(name, allowlistEdit.text, (ok, body) => {
            panel.allowlistSaving = false;
            if (ok) { panel.editing = ""; return; }
            panel.allowlistError = body && body.line ? "Line " + body.line + ": " + body.error : ContentionBox.lastError;
        });
    }
    function submitNew() {
        if (!nameValid || createSubmitting) return;
        const name = newName;
        createSubmitting = true;
        ContentionBox.create(name, ok => {
            panel.createSubmitting = false;
            if (ok) { panel.creating = false; panel.newName = ""; }
        });
    }

    // The allowlist editor is one item, reparented into the card being edited.
    TextEdit {
        id: allowlistEdit
        visible: false
        padding: 8
        color: Theme.text
        selectionColor: Theme.alpha(Theme.accent, 0.35)
        font.family: Theme.fontMono; font.pixelSize: Theme.fontLabel
        wrapMode: TextEdit.NoWrap
        selectByMouse: true
        onTextChanged: panel.allowlistError = ""
        Keys.onEscapePressed: panel.editing = ""
        onCursorRectangleChanged: {
            const flick = parent ? parent.parent : null;
            if (!flick || flick.contentX === undefined || flick.contentY === undefined) return;
            const r = cursorRectangle;
            if (r.x < flick.contentX) flick.contentX = Math.max(0, r.x - 8);
            else if (r.x + r.width > flick.contentX + flick.width)
                flick.contentX = Math.max(0, r.x + r.width - flick.width + 8);
            if (r.y < flick.contentY) flick.contentY = Math.max(0, r.y - 8);
            else if (r.y + r.height > flick.contentY + flick.height)
                flick.contentY = Math.max(0, r.y + r.height - flick.height + 8);
        }
    }

    Flickable {
        id: scroller
        anchors.fill: parent
        anchors.margins: 18
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: column
            width: scroller.width
            spacing: 10

            PanelHeader {
                Layout.fillWidth: true
                glyph: Icons.contentionBox
                label: "CONTENTION BOX"
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: ContentionBox.disk !== null
                    text: ContentionBox.disk ? ContentionBox.bytes(ContentionBox.disk.freeBytes) + " free" : ""
                    color: Theme.textFaint
                    font.family: Theme.fontSans; font.pixelSize: Theme.fontCaption
                }
                HeaderButton {
                    label: "New machine"
                    active: panel.creating
                    visible: ContentionBox.reachable
                    enabled: !panel.createSubmitting
                    opacity: enabled ? 1 : 0.45
                    onTriggered: {
                        panel.creating = !panel.creating;
                        panel.newName = "";
                        ContentionBox.lastError = "";
                        if (panel.creating) Qt.callLater(() => nameInput.forceActiveFocus());
                    }
                }
            }

            // ---- torboxd down ----
            Platter {
                visible: !ContentionBox.reachable
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                ColumnLayout {
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                    spacing: 2
                    Text {
                        text: "torboxd not reachable"
                        color: Theme.critical
                        font.family: Theme.fontSans; font.pixelSize: Theme.fontBody; font.weight: Font.DemiBold
                    }
                    Text {
                        text: "systemctl status torboxd srv-contention.mount"
                        color: Theme.textDim
                        font.family: Theme.fontMono; font.pixelSize: Theme.fontCaption
                    }
                }
            }

            // ---- New machine ----
            Platter {
                visible: panel.creating
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                RowLayout {
                    anchors { fill: parent; leftMargin: 14; rightMargin: 8 }
                    spacing: 8
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        TextInput {
                            id: nameInput
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            selectByMouse: true
                            readOnly: panel.createSubmitting
                            opacity: panel.createSubmitting ? 0.6 : 1
                            text: panel.newName
                            // Live-sanitize to the allowed name charset: spaces/underscores
                            // become "-", anything else invalid is dropped, cursor kept.
                            onTextEdited: {
                                const clean = s => s.toLowerCase().replace(/[\s_]+/g, "-")
                                    .replace(/[^a-z0-9-]/g, "").replace(/-{2,}/g, "-").replace(/^[^a-z]+/, "");
                                const out = clean(text);
                                if (out !== text) {
                                    const pos = clean(text.slice(0, cursorPosition)).length;
                                    text = out;
                                    cursorPosition = Math.min(pos, out.length);
                                }
                                panel.newName = out;
                                // assigning text dropped the binding; restore it so resets clear the field
                                text = Qt.binding(() => panel.newName);
                            }
                            color: Theme.text
                            font.family: Theme.fontMono; font.pixelSize: Theme.fontBody
                            maximumLength: 31
                            clip: true
                            onAccepted: panel.submitNew()
                            Keys.onEscapePressed: if (!panel.createSubmitting) panel.creating = false
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: nameInput.text === ""
                            text: "machine name, like recon-acme"
                            color: Theme.textFaint
                            font.family: Theme.fontMono; font.pixelSize: Theme.fontBody
                        }
                    }
                    HeaderButton {
                        label: panel.createSubmitting ? "Creating…" : "Create"
                        active: panel.nameValid || panel.createSubmitting
                        enabled: panel.nameValid && !panel.createSubmitting
                        opacity: panel.createSubmitting ? 0.75 : panel.nameValid ? 1 : 0.45
                        onTriggered: panel.submitNew()
                    }
                }
            }

            Text {
                visible: ContentionBox.lastError !== ""
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: ContentionBox.lastError
                color: Theme.critical
                font.family: Theme.fontSans; font.pixelSize: Theme.fontLabel
            }

            Text {
                visible: ContentionBox.reachable && ContentionBox.machines.length === 0
                Layout.fillWidth: true
                Layout.topMargin: 6
                horizontalAlignment: Text.AlignHCenter
                text: "No machines"
                color: Theme.textDim
                font.family: Theme.fontSans; font.pixelSize: Theme.fontBody
            }

            // ---- Machines ----
            Repeater {
                model: ContentionBox.machines
                Platter {
                    id: card
                    required property var modelData
                    readonly property var m: modelData
                    readonly property bool running: m.state === "running"
                    readonly property bool stopped: m.state === "stopped" || m.state === "error"
                    readonly property bool editingThis: panel.editing === m.name
                    readonly property real diskFraction: m.disk && m.disk.limitBytes ? m.disk.usedBytes / m.disk.limitBytes : 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: cardColumn.implicitHeight + 26
                    color: running ? Theme.alpha(Theme.ok, 0.08) : Theme.platter
                    Behavior on color { ColorAnimation { duration: Theme.durationEffects } }

                    ColumnLayout {
                        id: cardColumn
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 13; leftMargin: 14; rightMargin: 14 }
                        spacing: 9

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Rectangle {
                                width: 8; height: 8; radius: 4
                                color: panel.stateTone(card.m.state)
                            }
                            Text {
                                text: card.m.name
                                color: Theme.text
                                font.family: Theme.fontMono; font.pixelSize: Theme.fontBody; font.weight: Font.DemiBold
                            }
                            Text {
                                text: card.m.state
                                color: panel.stateTone(card.m.state)
                                font.family: Theme.fontSans; font.pixelSize: Theme.fontLabel
                            }
                            Item { Layout.fillWidth: true }
                            // Egress: open or the rule count; opens the allowlist editor.
                            Rectangle {
                                visible: card.m.egress !== null
                                implicitWidth: egressText.implicitWidth + 16
                                implicitHeight: 22
                                radius: 11
                                color: card.m.egress && !card.m.egress.open ? Theme.alpha(Theme.warn, 0.16) : Theme.alpha(Theme.text, 0.07)
                                Text {
                                    id: egressText
                                    anchors.centerIn: parent
                                    text: "egress " + panel.egressLabel(card.m)
                                    color: card.m.egress && !card.m.egress.open ? Theme.warn : Theme.textDim
                                    font.family: Theme.fontSans; font.pixelSize: Theme.fontCaption
                                }
                                StateLayer { onClicked: panel.openAllowlist(card.m.name) }
                            }
                        }

                        Text {
                            visible: card.m.error !== null && card.m.error !== undefined && card.m.state === "error"
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: card.m.error || ""
                            color: Theme.critical
                            font.family: Theme.fontMono; font.pixelSize: Theme.fontCaption
                        }

                        RowLayout {
                            visible: card.m.disk !== null
                            Layout.fillWidth: true
                            spacing: 10
                            MeterBar {
                                Layout.fillWidth: true
                                implicitHeight: 6
                                value: card.diskFraction * 100
                                tone: card.diskFraction >= 0.9 ? Theme.critical : card.diskFraction >= 0.7 ? Theme.warn : "#e3b363"
                            }
                            Text {
                                text: card.m.disk ? ContentionBox.bytes(card.m.disk.usedBytes) + " / " + ContentionBox.bytes(card.m.disk.limitBytes) : ""
                                color: Theme.textDim
                                font.family: Theme.fontMono; font.pixelSize: Theme.fontCaption
                            }
                        }

                        // Allowlist editor (one at a time).
                        ColumnLayout {
                            visible: card.editingThis
                            Layout.fillWidth: true
                            spacing: 6
                            Rectangle {
                                id: editorFrame
                                Layout.fillWidth: true
                                Layout.preferredHeight: 128
                                radius: Theme.radiusSmall
                                color: Theme.alpha(Theme.black, 0.18)
                                border.width: 1
                                border.color: panel.allowlistError ? Theme.alpha(Theme.critical, 0.6) : Theme.cardBorder
                                Flickable {
                                    id: editorFlick
                                    anchors.fill: parent
                                    contentWidth: Math.max(width, allowlistEdit.contentWidth + 16)
                                    contentHeight: Math.max(height, allowlistEdit.contentHeight + 16)
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds
                                    MouseArea {
                                        width: editorFlick.contentWidth
                                        height: editorFlick.contentHeight
                                        cursorShape: Qt.IBeamCursor
                                        onPressed: mouse => {
                                            const p = mapToItem(allowlistEdit, mouse.x, mouse.y);
                                            allowlistEdit.cursorPosition = allowlistEdit.positionAt(p.x, p.y);
                                            allowlistEdit.forceActiveFocus();
                                        }
                                    }
                                }
                                // Reparent the single editor into whichever card is being edited.
                                states: State {
                                    when: card.editingThis
                                    // x/y: ParentChange otherwise keeps the old scene position, outside the clip.
                                    ParentChange { target: allowlistEdit; parent: editorFlick.contentItem; x: 0; y: 0 }
                                    PropertyChanges {
                                        allowlistEdit.visible: true
                                        allowlistEdit.width: Math.max(editorFlick.width, allowlistEdit.contentWidth + 16)
                                        allowlistEdit.height: Math.max(editorFlick.height, allowlistEdit.contentHeight + 16)
                                    }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Text {
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                    text: panel.allowlistError || "Applies in about 2 s"
                                    color: panel.allowlistError ? Theme.critical : Theme.textFaint
                                    font.family: Theme.fontSans; font.pixelSize: Theme.fontCaption
                                }
                                HeaderButton { label: "Cancel"; onTriggered: panel.editing = "" }
                                HeaderButton {
                                    label: panel.allowlistSaving ? "Saving" : "Save"
                                    active: true
                                    onTriggered: if (!panel.allowlistSaving) panel.saveAllowlist()
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            HeaderButton {
                                label: card.running || card.m.state === "starting" ? "Stop" : "Start"
                                enabled: card.m.state !== "stopping"
                                opacity: enabled ? 1 : 0.45
                                onTriggered: card.running || card.m.state === "starting"
                                    ? ContentionBox.stop(card.m.name) : ContentionBox.start(card.m.name)
                            }
                            HeaderButton {
                                label: "Attach"
                                active: card.running
                                enabled: card.running
                                opacity: enabled ? 1 : 0.45
                                onTriggered: { ContentionBox.attach(card.m.name); panel.shell.closePanels(); }
                            }
                            HeaderButton {
                                label: "Files"
                                onTriggered: { ContentionBox.openExchange(card.m.name); panel.shell.closePanels(); }
                            }
                            HeaderButton {
                                label: "Allowlist"
                                active: card.editingThis
                                onTriggered: panel.openAllowlist(card.m.name)
                            }
                            Item { Layout.fillWidth: true }
                            HeaderButton {
                                readonly property bool isArmed: panel.armed === "delete:" + card.m.name
                                label: isArmed ? "Move to trash?" : "Delete"
                                active: isArmed
                                onTriggered: isArmed ? (panel.armed = "", ContentionBox.trashMachine(card.m.name))
                                                     : panel.arm("delete:" + card.m.name)
                            }
                        }
                    }
                }
            }

            // ---- Trash: kept 7 days ----
            PanelHeader {
                visible: ContentionBox.trash.length > 0
                Layout.fillWidth: true
                Layout.topMargin: 6
                label: "TRASH"
            }
            Repeater {
                model: ContentionBox.trash
                Platter {
                    id: trashRow
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    RowLayout {
                        anchors { fill: parent; leftMargin: 14; rightMargin: 8 }
                        spacing: 8
                        Text {
                            text: trashRow.modelData.name
                            color: Theme.textDim
                            font.family: Theme.fontMono; font.pixelSize: Theme.fontLabel
                        }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: ContentionBox.bytes(trashRow.modelData.usageBytes) + " · purged in " + panel.daysLeft(trashRow.modelData.purgeAt)
                            color: Theme.textFaint
                            font.family: Theme.fontSans; font.pixelSize: Theme.fontCaption
                        }
                        HeaderButton { label: "Restore"; onTriggered: ContentionBox.restore(trashRow.modelData.id) }
                        HeaderButton {
                            readonly property bool isArmed: panel.armed === "purge:" + trashRow.modelData.id
                            label: isArmed ? "Erase for good?" : "Purge"
                            active: isArmed
                            onTriggered: isArmed ? (panel.armed = "", ContentionBox.purge(trashRow.modelData.id, trashRow.modelData.name))
                                                 : panel.arm("purge:" + trashRow.modelData.id)
                        }
                    }
                }
            }
        }
    }
}
