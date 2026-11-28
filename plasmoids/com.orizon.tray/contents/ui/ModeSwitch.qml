import QtQuick 2.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// A two-part switch with a sliding highlight (Quick Share | AirDrop)
Item {
    id: sw
    property var options: []
    property int current: 0
    signal picked(int index)

    implicitHeight: PlasmaCore.Units.gridUnit * 2.4

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: Qt.rgba(PlasmaCore.Theme.textColor.r, PlasmaCore.Theme.textColor.g, PlasmaCore.Theme.textColor.b, 0.09)
        border.width: 1
        border.color: Qt.rgba(PlasmaCore.Theme.textColor.r, PlasmaCore.Theme.textColor.g, PlasmaCore.Theme.textColor.b, 0.12)
    }
    Rectangle {
        id: thumb
        readonly property real seg: (sw.width - 6) / Math.max(1, sw.options.length)
        y: 3
        width: seg
        height: sw.height - 6
        x: 3 + sw.current * seg
        radius: height / 2
        color: PlasmaCore.Theme.highlightColor
        Behavior on x { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
    }
    Row {
        anchors.fill: parent
        anchors.margins: 3
        Repeater {
            model: sw.options
            Item {
                width: thumb.seg
                height: parent.height
                PlasmaComponents3.Label {
                    anchors.centerIn: parent
                    font.bold: sw.current === index
                    color: sw.current === index ? PlasmaCore.Theme.highlightedTextColor : PlasmaCore.Theme.textColor
                    opacity: sw.current === index ? 1 : 0.8
                    text: modelData
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sw.picked(index) }
            }
        }
    }
}
