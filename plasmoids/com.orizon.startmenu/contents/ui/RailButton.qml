import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// One button of the left column: a line glyph, and its name when the column is wide
Item {
    id: btn
    property string glyph: ""
    property string label: ""
    property bool showLabel: false

    signal clicked()

    height: PlasmaCore.Units.gridUnit * 2.6
    Layout.fillWidth: true

    Rectangle {
        anchors.fill: parent
        color: PlasmaCore.Theme.textColor
        opacity: area.pressed ? 0.22 : (area.containsMouse ? 0.12 : 0)
        Behavior on opacity { NumberAnimation { duration: 100 } }
    }
    GIcon {
        id: ico
        glyph: btn.glyph
        width: PlasmaCore.Units.iconSizes.smallMedium
        anchors.left: parent.left
        anchors.leftMargin: Math.round((PlasmaCore.Units.gridUnit * 2.6 - width) / 2)
        anchors.verticalCenter: parent.verticalCenter
    }
    PlasmaComponents3.Label {
        visible: btn.showLabel
        anchors.left: ico.right
        anchors.leftMargin: PlasmaCore.Units.gridUnit * 0.8
        anchors.right: parent.right
        anchors.rightMargin: PlasmaCore.Units.smallSpacing
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: btn.label
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        onClicked: btn.clicked()
    }
    PlasmaComponents3.ToolTip {
        visible: area.containsMouse && !btn.showLabel && btn.label.length > 0
        text: btn.label
    }
}
