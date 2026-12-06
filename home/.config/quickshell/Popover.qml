import QtQuick
import Quickshell.Widgets

// A panel does not own a shape of its own. The drawer keeps exactly one
// animated form, and every panel just tells it where that form should be and
// how big. Opening unfolds it out of the bar; switching from one panel to
// another morphs the same form across the bar instead of collapsing one and
// growing a second. Contents are held at final size, clipped to the moving
// shape, and faded so they only appear once it has mostly arrived.
Item {
    id: root

    property var shell
    property var host: null
    property bool open: false
    // Only the drawer on the screen that claimed the panel presents. The open
    // flag is the global intent; effectiveOpen is the local licence to show,
    // so exactly one screen draws the panel and claims input. The claim is
    // made when the panel opens and held until it closes, so moving the cursor
    // to another monitor leaves the panel where you opened it.
    property bool presenting: true
    readonly property bool effectiveOpen: open && presenting
    property Item anchorItem: null
    property int cardWidth: 360
    property int cardHeight: 400
    property int barHeight: 46
    property int edgeMargin: 10
    property bool centred: false
    property int border: 12

    signal opened()

    default property alias content: body.data

    anchors.fill: parent

    readonly property bool isActive: host !== null && host.activePanel === root

    // A trigger near the right edge should read as "the top right corner"
    // rather than something poking out of the bar, so its panel runs all the
    // way into the border and fuses with the corner.
    readonly property bool attachRight: anchorCentre > width - cardWidth * 0.75
    readonly property bool attachLeft: anchorCentre < cardWidth * 0.75

    readonly property real targetX: attachRight ? width - cardWidth
                                  : attachLeft ? 0
                                  : Math.min(width - cardWidth - edgeMargin - border,
                                             Math.max(edgeMargin + border, anchorCentre - cardWidth / 2))

    // Where the shape actually is right now.
    readonly property real shapeX: host ? host.shapeX : targetX
    readonly property real shapeY: host ? host.shapeY : barHeight + border
    readonly property real shapeWidth: host ? host.shapeWidth : cardWidth
    readonly property real shapeHeight: host ? host.shapeHeight : cardHeight

    // The contents are already there when the form starts opening: they sit at
    // their final position and the growing shape simply uncovers them, instead
    // of fading in once it has arrived.
    property real contentOpacity: isActive ? 1 : 0
    Behavior on contentOpacity {
        NumberAnimation {
            duration: Theme.durationEffectsFast
            easing.type: Easing.Bezier
            easing.bezierCurve: Theme.curveEffects
        }
    }

    visible: isActive || contentOpacity > 0.001

    // mapToItem() is a plain function call, not a reactive binding: it does not
    // re-evaluate on layout, so binding to it captures pre-layout positions.
    // Panels only open on a click, so resolve it at that moment.
    property real anchorCentre: width / 2
    property real anchorWidth: 120

    function resolveAnchor() {
        if (centred || !anchorItem) {
            anchorCentre = width / 2;
            anchorWidth = cardWidth * 0.4;
            return;
        }
        anchorCentre = anchorItem.mapToItem(root, anchorItem.width / 2, 0).x;
        anchorWidth = anchorItem.width;
    }

    onEffectiveOpenChanged: {
        if (effectiveOpen) {
            resolveAnchor();
            if (host) {
                host.lastAnchorCentre = anchorCentre;
                host.lastAnchorWidth = anchorWidth;
                host.activePanel = root;
            }
            Qt.callLater(keyTarget.forceActiveFocus);
            root.opened();
        } else if (host && host.activePanel === root) {
            host.activePanel = null;
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.shell.closePanels()
    }

    ClippingRectangle {
        id: card
        x: root.shapeX
        y: root.shapeY
        width: root.shapeWidth
        height: root.shapeHeight
        radius: Theme.radius
        color: "transparent"

        Item {
            id: keyTarget
            // Held at final size and pinned to where the panel will end up, so
            // nothing reflows or slides: the shape wipes open to reveal it.
            width: root.cardWidth
            height: root.cardHeight
            x: root.targetX - root.shapeX
            y: 0
            focus: true
            opacity: root.contentOpacity
            Keys.onEscapePressed: root.shell.closePanels()

            MouseArea { anchors.fill: parent }

            // A panel fused into a screen corner runs under the frame on that
            // side, so its contents step in by the frame's width; otherwise
            // the outermost controls sat jammed against the screen edge.
            Item {
                id: body
                anchors.fill: parent
                anchors.rightMargin: root.attachRight ? root.border : 0
                anchors.leftMargin: root.attachLeft && !root.attachRight ? root.border : 0
            }
        }
    }
}
