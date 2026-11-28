import QtQuick 2.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// A round glyph button of the bottom bar (folders, settings, power)
Item {
    id: btn
    property string glyph: ""
    property string label: ""
    signal clicked()

    width: PlasmaCore.Units.gridUnit * 2.5
    height: width

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: PlasmaCore.Theme.textColor
        opacity: area.pressed ? 0.2 : (area.containsMouse ? 0.11 : 0)
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }
    GIcon { anchors.centerIn: parent; glyph: btn.glyph; width: PlasmaCore.Units.iconSizes.smallMedium }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: btn.clicked() }
    PlasmaComponents3.ToolTip { visible: area.containsMouse && btn.label.length > 0; text: btn.label }
}
