import QtQuick 2.15
import QtQuick.Window 2.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.kirigami 2.15 as Kirigami

// A line glyph of the start menu (../icons/<name>.svg) painted in the theme's text colour. Like CrispIcon it is drawn at the
// real pixel size on the screen (the menu is stretched with Item.scale), so it stays sharp at every menu size.
Item {
    id: gi
    property string glyph: ""
    property color tint: PlasmaCore.Theme.textColor
    property real k: 1
    width: PlasmaCore.Units.iconSizes.smallMedium
    height: width

    function measure() {
        var a = gi.mapToItem(null, 0, 0)
        var b = gi.mapToItem(null, 1, 0)
        var v = Math.abs(b.x - a.x)
        if (v > 0.2 && v < 8 && Math.abs(v - gi.k) > 0.005)
            gi.k = v
    }
    onWidthChanged: measure()
    onVisibleChanged: if (visible) measure()
    Component.onCompleted: measure()
    Connections { target: gi.Window.window; ignoreUnknownSignals: true; function onWidthChanged() { gi.measure() } function onHeightChanged() { gi.measure() } }
    Timer { interval: 300; running: gi.visible; repeat: false; onTriggered: gi.measure() }

    Kirigami.Icon {
        width: gi.width * gi.k
        height: gi.height * gi.k
        scale: 1 / gi.k
        transformOrigin: Item.TopLeft
        source: gi.glyph.length > 0 ? Qt.resolvedUrl("../icons/" + gi.glyph + ".svg") : ""
        isMask: true
        color: gi.tint
        smooth: true
    }
}
