import QtQuick 2.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// An application as it is drawn in the Windows 11 grids: a big icon, its name below
Item {
    id: cell
    property var app
    property real size: 90                    // the cell is size x size*1.05
    property int lines: 2
    signal launched()
    signal menuRequested(var scenePos)

    width: size
    height: Math.round(size * 1.05)

    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        radius: 8
        color: PlasmaCore.Theme.textColor
        opacity: area.containsMouse ? 0.1 : 0
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }
    // the icon and its name are one group, centred in the cell: the name sits right under the icon
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - 8
        spacing: 0
        CrispIcon {
            id: cellIcon
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(cell.size * 0.42)
            height: width
            source: cell.app ? cell.app.icon : ""
        }
        PlasmaComponents3.Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            wrapMode: Text.Wrap
            maximumLineCount: cell.lines
            font.pixelSize: Math.max(10, Math.round(cell.size * 0.125))
            text: cell.app ? cell.app.name : ""
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: { if (mouse.button === Qt.RightButton) cell.menuRequested(mapToItem(null, mouse.x, mouse.y)); else cell.launched() }
    }
    PlasmaComponents3.ToolTip { visible: area.containsMouse; text: cell.app ? cell.app.name : "" }
}
