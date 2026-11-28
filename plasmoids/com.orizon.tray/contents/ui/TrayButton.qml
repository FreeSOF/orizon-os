import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.core 2.0 as PlasmaCore

// One clickable item of the tray: hover highlight, click, middle click, wheel
Item {
    id: btn

    property bool active: false
    property real padding: 9
    // panel thickness (height on a horizontal panel, width on a vertical one)
    property real thick: 0
    property bool vertical: false
    default property alias content: holder.data

    // Quick Share: files dropped on the icon
    property bool acceptsDrops: false
    signal filesDropped(var urls)

    signal clicked()
    signal middleClicked()
    signal scrolled(int direction)        // +1 = wheel up, -1 = wheel down

    implicitWidth: vertical ? thick : holder.childrenRect.width + padding * 2
    implicitHeight: vertical ? holder.childrenRect.height + padding * 2 : thick
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: implicitHeight

    Rectangle {
        anchors.fill: parent
        anchors.topMargin: btn.vertical ? 1 : 3
        anchors.bottomMargin: btn.vertical ? 1 : 3
        anchors.leftMargin: btn.vertical ? 4 : 0
        anchors.rightMargin: btn.vertical ? 4 : 0
        radius: 6
        color: PlasmaCore.Theme.textColor
        opacity: area.pressed ? 0.20 : ((area.containsMouse || btn.active) ? 0.10 : 0.0)
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }

    DropArea {
        anchors.fill: parent
        enabled: btn.acceptsDrops
        onEntered: drag.accept(Qt.CopyAction)
        onDropped: {
            if (drop.hasUrls) {
                drop.accept(Qt.CopyAction)
                btn.filesDropped(drop.urls)
            }
        }
        Rectangle {                                    // the icon lights up while a file is held over it
            anchors.fill: parent
            anchors.topMargin: btn.vertical ? 1 : 3
            anchors.bottomMargin: btn.vertical ? 1 : 3
            radius: 6
            color: PlasmaCore.Theme.highlightColor
            opacity: parent.containsDrag ? 0.35 : 0.0
            Behavior on opacity { NumberAnimation { duration: 100 } }
        }
    }

    Item {
        id: holder
        anchors.centerIn: parent
        width: childrenRect.width
        height: childrenRect.height
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        property real acc: 0
        onClicked: {
            if (mouse.button === Qt.MiddleButton) btn.middleClicked()
            else btn.clicked()
        }
        onWheel: {
            acc += wheel.angleDelta.y
            while (acc >= 120)  { btn.scrolled(1);  acc -= 120 }
            while (acc <= -120) { btn.scrolled(-1); acc += 120 }
        }
    }
}
