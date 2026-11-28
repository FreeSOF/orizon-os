import QtQuick 2.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// The power window of the Windows 10 and 11 menus. It is drawn INSIDE the start menu, right above the bottom bar
// (not as a separate popup), and covers the menu with an invisible layer: a click anywhere outside the window
// closes it. The menu closes it too (see onExpandedChanged in main11*.qml).
Item {
    id: pp
    property var host                 // the Core of the menu
    property bool open: false
    property real barHeight: 0        // height of the bottom bar: the window sits right above it
    property real margin: 12
    property bool alignLeft: false    // Windows 10: the window sits next to the left column instead of the right edge
    property real leftOffset: 12
    property real bottomOffset: barHeight + 6
    property real panelRadius: 10
    readonly property color fg: PlasmaCore.Theme.textColor
    readonly property real gu: PlasmaCore.Units.gridUnit

    anchors.fill: parent
    visible: open
    z: 1000
    focus: open
    onOpenChanged: if (open) forceActiveFocus()
    Keys.onEscapePressed: pp.open = false

    // the invisible layer: any click outside the window closes it and does nothing else
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onPressed: { pp.open = false; mouse.accepted = true }
        onWheel: wheel.accepted = true
    }

    Rectangle {
        id: panel
        x: pp.alignLeft ? pp.leftOffset : pp.width - width - pp.margin
        y: pp.height - height - pp.bottomOffset
        width: pp.gu * 13
        height: col.height + 12
        radius: pp.panelRadius
        color: PlasmaCore.Theme.backgroundColor
        border.width: 1
        border.color: Qt.rgba(pp.fg.r, pp.fg.g, pp.fg.b, 0.2)

        // clicks inside the window must not reach the layer below
        MouseArea { anchors.fill: parent; hoverEnabled: true }

        Column {
            id: col
            x: 6
            y: 6
            width: parent.width - 12
            Repeater {
                model: pp.host ? pp.host.powerItems : []
                Item {
                    width: col.width
                    height: pp.gu * 2.5
                    Rectangle {
                        anchors.fill: parent
                        radius: 6
                        color: pp.fg
                        opacity: pm.pressed ? 0.18 : (pm.containsMouse ? 0.1 : 0)
                    }
                    GIcon {
                        id: pIcon
                        glyph: modelData.glyph
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    PlasmaComponents3.Label {
                        anchors.left: pIcon.right
                        anchors.leftMargin: 10
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: pp.host.ru ? modelData.ru : modelData.en
                    }
                    MouseArea {
                        id: pm
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: { pp.open = false; pp.host.doPower(modelData.cmd) }
                    }
                }
            }
        }
    }
}
