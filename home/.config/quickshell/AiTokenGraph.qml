import QtQuick
import QtQuick.Layouts
import "AiTokenHistory.js" as History

Rectangle {
    id: graph
    required property double now
    readonly property var chart: History.chart(Hyperion.aiSpend, now, label => Brand.keyOf(label).length > 0)
    // Each band in its provider's colour, the same as its tile.
    readonly property var tones: chart.series.map(series => Brand.graphColorOf(series.label))
    property int hovered: -1
    // The day the "Today" strip details: the hovered one, else today.
    readonly property var focusDay: chart.days[hovered >= 0 ? hovered : chart.days.length - 1]
    implicitHeight: 244
    radius: Theme.radiusPlatter
    color: Theme.platter

    onChartChanged: plot.requestPaint()
    onTonesChanged: plot.requestPaint()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            Text {
                textFormat: Text.StyledText
                text: "Tokens <font color='" + Theme.textDim + "'>· 30 days</font>"
                color: Theme.text
                font.family: Theme.fontSans; font.pixelSize: Theme.fontTitle; font.weight: Font.DemiBold
            }
            Item { Layout.fillWidth: true }
            Text {
                text: !Hyperion.aiSpend ? (Hyperion.aiSpendFailed ? "Unavailable" : "Loading…")
                    : (graph.hovered >= 0 ? graph.chart.days[graph.hovered].date.slice(5) + " · "
                        + History.compact(graph.chart.days[graph.hovered].total)
                        : History.compact(graph.chart.total) + " total")
                        + (Hyperion.aiSpendFailed || Hyperion.degraded ? " · cached" : "")
                color: Theme.textDim
                font.family: Theme.fontSans; font.pixelSize: Theme.fontLabel; font.weight: Font.Medium
            }
        }

        Canvas {
            id: plot
            Layout.fillWidth: true
            Layout.fillHeight: true
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                const days = graph.chart.days;
                const peak = graph.chart.peak;
                if (peak <= 0) return;
                const x = i => 1 + i * (width - 2) / (days.length - 1);
                const y = value => height - 1 - value / peak * (height - 5);
                let lower = days.map(() => 0);
                // Small contributors at the baseline, largest at the top.
                for (let s = graph.chart.series.length - 1; s >= 0; s--) {
                    const upper = days.map((day, i) => lower[i] + day.values[s]);
                    ctx.beginPath();
                    ctx.moveTo(x(0), y(upper[0]));
                    // Shared midpoint controls smooth every boundary without
                    // overshooting daily values or crossing stacked bands.
                    for (let i = 1; i < days.length; i++) {
                        const mid = (x(i - 1) + x(i)) / 2;
                        ctx.bezierCurveTo(mid, y(upper[i - 1]), mid, y(upper[i]), x(i), y(upper[i]));
                    }
                    ctx.lineTo(x(days.length - 1), y(lower[days.length - 1]));
                    for (let i = days.length - 2; i >= 0; i--) {
                        const mid = (x(i + 1) + x(i)) / 2;
                        ctx.bezierCurveTo(mid, y(lower[i + 1]), mid, y(lower[i]), x(i), y(lower[i]));
                    }
                    ctx.closePath();
                    ctx.fillStyle = graph.tones[s];
                    ctx.globalAlpha = 0.9;
                    ctx.fill();
                    lower = upper;
                }
                ctx.globalAlpha = 1;
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width; height: 1
                color: Theme.alpha(Theme.text, 0.12)
            }
            Rectangle {
                visible: graph.hovered >= 0 && graph.chart.peak > 0
                x: 1 + graph.hovered * (plot.width - 2) / 29
                width: 1; height: parent.height
                color: Theme.alpha(Theme.text, 0.5)
            }
            Text {
                anchors.centerIn: parent
                visible: Hyperion.aiSpend !== null && graph.chart.peak === 0
                text: "No token usage"
                color: Theme.textFaint
                font.family: Theme.fontSans; font.pixelSize: Theme.fontLabel
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
                onPositionChanged: mouse => graph.hovered = Math.max(0, Math.min(29, Math.round((mouse.x - 1) / Math.max(1, width - 2) * 29)))
                onExited: graph.hovered = -1
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Repeater {
                model: graph.chart.series
                RowLayout {
                    required property var modelData
                    required property int index
                    spacing: 5
                    Rectangle { width: 5; height: 5; radius: 2.5; color: graph.tones[parent.index] }
                    Text {
                        text: parent.modelData.label
                        color: Theme.textDim
                        font.family: Theme.fontSans; font.pixelSize: Theme.fontCaption
                    }
                }
            }
        }

        // Today's tokens, large, with its split by provider.
        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: 2
            implicitHeight: 1
            color: Theme.alpha(Theme.text, 0.08)
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 2
            spacing: 18
            visible: Hyperion.aiSpend !== null
            ColumnLayout {
                spacing: 2
                Text {
                    text: graph.hovered >= 0 ? graph.focusDay.date.slice(5) : "TODAY"
                    color: Theme.textDim
                    font.family: Theme.fontSans; font.pixelSize: Theme.fontCaption
                    font.weight: Font.Medium; font.letterSpacing: 1.1
                }
                Row {
                    readonly property string value: History.compact(graph.focusDay.total)
                    readonly property string unit: /[KMB]$/.test(value) ? value.slice(-1) : ""
                    spacing: 1
                    Text {
                        text: parent.value.slice(0, parent.value.length - parent.unit.length)
                        color: Theme.text
                        font.family: Theme.fontSans; font.pixelSize: Theme.fontDisplay
                        font.weight: Font.Bold; font.letterSpacing: -0.5
                    }
                    Text {
                        anchors.baseline: parent.children[0].baseline
                        text: parent.unit
                        color: Theme.textDim
                        font.family: Theme.fontSans; font.pixelSize: Theme.fontTitle
                        font.weight: Font.DemiBold
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 8
                Row {
                    id: split
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    spacing: 2
                    readonly property var shown: graph.focusDay.values
                        .map((v, i) => ({ value: v, index: i })).filter(e => e.value > 0)
                    Repeater {
                        model: split.shown
                        Rectangle {
                            required property var modelData
                            height: 6; radius: 2
                            width: Math.max(2, (split.width - 2 * (split.shown.length - 1))
                                * modelData.value / Math.max(1, graph.focusDay.total))
                            color: graph.tones[modelData.index]
                        }
                    }
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 12
                    Repeater {
                        model: split.shown
                        Row {
                            required property var modelData
                            spacing: 5
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 5; height: 5; radius: 2.5
                                color: graph.tones[parent.modelData.index]
                            }
                            Text {
                                text: graph.chart.series[parent.modelData.index].label
                                color: Theme.textDim
                                font.family: Theme.fontSans; font.pixelSize: Theme.fontCaption
                            }
                            Text {
                                text: History.compact(parent.modelData.value)
                                color: Theme.text
                                font.family: Theme.fontMono; font.pixelSize: Theme.fontCaption
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }
            }
        }
    }
}
