import QtQuick
import QtQuick.Layouts

// One rate tile of the local model panel (Prefill or Generation): a label,
// the tok/s as a big number, a sparkline of the engine's last 60 s and a
// footer. The tile of the phase running is tinted and lit; the other one is
// dimmed and shows the last turn's figure.
Platter {
    id: tile
    property string label: ""
    property real rate: -1             // tok/s; <= 0 or NaN shows a dash
    property var samples: []           // 60 values, one per second (nulls ok)
    property bool active: false
    property color tone: Theme.ok
    property string footer: ""
    property real progress: -1         // 0-1 shows a meter above the footer

    implicitHeight: body.implicitHeight + 26
    color: active ? Theme.alpha(tone, 0.12) : Theme.platter
    Behavior on color { ColorAnimation { duration: Theme.durationEffects } }

    ColumnLayout {
        id: body
        anchors { fill: parent; topMargin: 13; bottomMargin: 13; leftMargin: 16; rightMargin: 16 }
        spacing: 0
        opacity: tile.active ? 1 : 0.55
        Behavior on opacity { NumberAnimation { duration: Theme.durationEffects } }

        Text {
            text: tile.label.toUpperCase()
            color: tile.active ? tile.tone : Theme.textFaint
            font.family: Theme.fontSans; font.pixelSize: Theme.fontCaption - 0.5
            font.weight: Font.DemiBold; font.letterSpacing: 0.8
        }
        RowLayout {
            Layout.topMargin: 6
            spacing: 4
            Text {
                text: tile.rate > 0 ? tile.rate.toFixed(1) : "–"
                color: Theme.text
                font.family: Theme.fontMono; font.pixelSize: 26; font.weight: Font.DemiBold
            }
            Text {
                Layout.alignment: Qt.AlignBaseline
                text: "tok/s"
                color: Theme.textDim
                font.family: Theme.fontSans; font.pixelSize: Theme.fontCaption
            }
        }
        Canvas {
            id: spark
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            Layout.topMargin: 8
            readonly property color line: tile.active ? tile.tone : Theme.textFaint
            onLineChanged: requestPaint()
            onWidthChanged: requestPaint()
            Connections { target: tile; function onSamplesChanged() { spark.requestPaint(); } }
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const values = (tile.samples || []).map(v => (typeof v === "number" && isFinite(v)) ? v : 0);
                if (values.length < 2) return;
                const peak = Math.max(1, ...values);
                const step = width / (values.length - 1);
                const y = v => height - 1.5 - v / peak * (height - 4);
                ctx.beginPath();
                ctx.moveTo(0, y(values[0]));
                for (let i = 1; i < values.length; i++) ctx.lineTo(i * step, y(values[i]));
                ctx.lineWidth = 1.6;
                ctx.lineJoin = "round";
                ctx.strokeStyle = line;
                if (!tile.active) ctx.setLineDash([2, 3]);
                ctx.stroke();
                if (!tile.active) return;
                ctx.lineTo(width, height);
                ctx.lineTo(0, height);
                ctx.closePath();
                ctx.fillStyle = Theme.alpha(tile.tone, 0.18);
                ctx.fill();
            }
        }
        Item { Layout.fillHeight: true }
        MeterBar {
            visible: tile.progress >= 0
            Layout.fillWidth: true
            Layout.topMargin: 8
            implicitHeight: 5
            value: tile.progress * 100
            tone: tile.tone
        }
        Text {
            Layout.fillWidth: true
            Layout.topMargin: 6
            elide: Text.ElideRight
            text: tile.footer
            color: Theme.textDim
            font.family: Theme.fontSans; font.pixelSize: Theme.fontLabel - 0.5
        }
    }
}
