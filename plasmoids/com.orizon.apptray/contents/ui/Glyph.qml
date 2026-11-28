import QtQuick 2.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.kirigami 2.15 as Kirigami

// A monochrome SVG glyph drawn in the panel's text colour (white on dark, black on light)
Kirigami.Icon {
    property string name: ""
    source: name.length > 0 ? Qt.resolvedUrl("../icons/" + name + ".svg") : ""
    isMask: true
    color: PlasmaCore.ColorScope.textColor
    smooth: true
}
