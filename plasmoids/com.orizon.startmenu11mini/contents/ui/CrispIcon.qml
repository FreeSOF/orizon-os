import QtQuick 2.15
import QtQuick.Window 2.15
import org.kde.plasma.core 2.0 as PlasmaCore

// A drop-in for PlasmaCore.IconItem for the start menus. The menu is sized with Item.scale (the layout is drawn once and
// stretched), and a plain icon is a picture of its LOGICAL size that gets stretched with it: soft, "soapy". Here the icon is
// made at the real pixel size it has on the screen and shrunk back by 1/scale, so after the menu's scale it is 1:1 and sharp.
Item {
    id: ci
    property alias source: ico.source
    property real k: 1                     // the scale of this item on the screen (1 = the menu is not scaled)

    function measure() {
        var a = ci.mapToItem(null, 0, 0)
        var b = ci.mapToItem(null, 1, 0)
        var v = Math.abs(b.x - a.x)
        if (v > 0.2 && v < 8 && Math.abs(v - ci.k) > 0.005)
            ci.k = v
    }
    onWidthChanged: measure()
    onVisibleChanged: if (visible) measure()
    Component.onCompleted: measure()
    // the menu window changes its size when the size is set in the settings: measure again
    Connections { target: ci.Window.window; ignoreUnknownSignals: true; function onWidthChanged() { ci.measure() } function onHeightChanged() { ci.measure() } }
    Timer { interval: 300; running: ci.visible; repeat: false; onTriggered: ci.measure() }

    PlasmaCore.IconItem {
        id: ico
        width: ci.width * ci.k
        height: ci.height * ci.k
        scale: 1 / ci.k
        transformOrigin: Item.TopLeft
        smooth: true
    }
}
