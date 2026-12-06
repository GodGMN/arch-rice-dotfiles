import QtQuick

// "PC on a cable", as Windows draws its wired-network icon: a plug on the
// left whose cable runs down, and a monitor open on its left side. Drawn on
// a 16-unit grid with rounded strokes; no icon font has this shape. A badge
// in the bottom-right corner says what is wrong: "!" with no Internet behind
// the link, "x" with no link at all. The badge's mark is drawn, not typed,
// because a font glyph sits on its baseline and never lands in the centre.
Item {
    id: net
    property real size: 20
    property color tone: Theme.textDim
    property string badge: ""          // "" | "!" | "x"
    property color badgeRing: Theme.bar
    implicitWidth: size
    implicitHeight: size

    Canvas {
        id: drawing
        anchors.fill: parent
        onPaint: {
            const c = getContext("2d");
            c.reset();
            const u = net.size / 16;
            c.strokeStyle = net.tone;
            c.lineWidth = 1.15 * u;
            c.lineCap = "round";
            c.lineJoin = "round";
            // plug and its cable
            c.beginPath(); c.roundedRect(1.5 * u, 3 * u, 4 * u, 5 * u, 0.8 * u, 0.8 * u); c.stroke();
            c.beginPath(); c.moveTo(1.5 * u, 5 * u); c.lineTo(5.5 * u, 5 * u); c.stroke();
            c.beginPath(); c.moveTo(3.5 * u, 8 * u); c.lineTo(3.5 * u, 13.5 * u); c.stroke();
            // monitor, stand and foot
            c.beginPath(); c.moveTo(7.5 * u, 3 * u); c.lineTo(14.5 * u, 3 * u); c.lineTo(14.5 * u, 11 * u); c.lineTo(5.5 * u, 11 * u); c.stroke();
            c.beginPath(); c.moveTo(9.5 * u, 11 * u); c.lineTo(9.5 * u, 13 * u); c.stroke();
            c.beginPath(); c.moveTo(6.5 * u, 13.2 * u); c.lineTo(12.5 * u, 13.2 * u); c.stroke();
        }
    }
    onToneChanged: drawing.requestPaint()
    onSizeChanged: drawing.requestPaint()

    Rectangle {
        visible: net.badge !== ""
        width: Math.round(net.size * 0.55); height: width; radius: width / 2
        x: net.size - width * 0.55; y: net.size - width * 0.75
        color: net.badge === "x" ? Theme.critical : Theme.warn
        border.width: 2; border.color: net.badgeRing

        Item {
            anchors.centerIn: parent
            width: parent.width * 0.5; height: width
            visible: net.badge === "!"
            Rectangle { x: (parent.width - width) / 2; y: 0; width: parent.width * 0.26; height: parent.height * 0.56; radius: width / 2; color: Theme.base }
            Rectangle { x: (parent.width - width) / 2; y: parent.height - width; width: parent.width * 0.26; height: width; radius: width / 2; color: Theme.base }
        }
        Repeater {
            model: net.badge === "x" ? [45, -45] : []
            Rectangle {
                required property int modelData
                anchors.centerIn: parent
                width: parent.width * 0.56; height: parent.width * 0.15; radius: height / 2
                rotation: modelData; antialiasing: true; color: Theme.base
            }
        }
    }
}
