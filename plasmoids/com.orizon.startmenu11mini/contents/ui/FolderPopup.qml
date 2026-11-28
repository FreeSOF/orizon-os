import QtQuick 2.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// An open pinned folder of the Windows 11 menus: a window ON TOP of the start menu (centred), with the name of
// the folder (editable) and its applications. A click outside the window closes it.
Item {
    id: fp
    property var host                 // the Core of the menu
    property var item: null           // the entry of the open folder (null = closed)
    property int g: -1
    property int i: -1
    property real cell: 90            // size of a pinned cell of the grid below
    property real labelPx: 12
    property bool linearPack: true    // Windows 11: the pinned apps are one list, re-packed after taking one out; Windows 10 keeps free tile places
    signal closeRequested()

    readonly property color fg: PlasmaCore.Theme.textColor
    readonly property int cols: 4
    readonly property real cw: Math.round(cell * 1.15)

    anchors.fill: parent
    visible: item !== null
    z: 900

    function focusName() { nameInput.forceActiveFocus(); nameInput.selectAll() }
    // save a changed name (called before the window closes)
    function commit() {
        if (item && nameInput.text.trim().length > 0 && nameInput.text !== item.name) host.renameFolder(g, i, nameInput.text)
    }

    // the dimmed layer: a click outside the window closes the folder
    Rectangle { anchors.fill: parent; color: "black"; opacity: 0.28 }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onPressed: { mouse.accepted = true; fp.closeRequested() }
        onWheel: wheel.accepted = true
    }

    Rectangle {
        id: panel
        anchors.centerIn: parent
        width: Math.min(fp.width - 32, fp.cw * fp.cols + 24)
        height: Math.min(fp.height * 0.72, nameInput.height + flick.contentHeight + 44)
        radius: 12
        color: PlasmaCore.Theme.backgroundColor
        border.width: 1
        border.color: Qt.rgba(fp.fg.r, fp.fg.g, fp.fg.b, 0.2)

        MouseArea { anchors.fill: parent; hoverEnabled: true }

        TextInput {
            id: nameInput
            anchors.top: parent.top
            anchors.topMargin: 14
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            horizontalAlignment: Text.AlignHCenter
            color: fp.fg
            selectionColor: PlasmaCore.Theme.highlightColor
            selectedTextColor: PlasmaCore.Theme.highlightedTextColor
            font.bold: true
            font.pixelSize: Math.round(PlasmaCore.Units.gridUnit * 1.0)
            selectByMouse: true
            clip: true
            text: fp.item ? fp.item.name : ""
            onEditingFinished: fp.commit()
        }

        Flickable {
            id: flick
            anchors.top: nameInput.bottom
            anchors.topMargin: 10
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            clip: true
            contentWidth: width
            contentHeight: flow.height
            boundsBehavior: Flickable.StopAtBounds

            Flow {
                id: flow
                width: flick.width
                Repeater {
                    model: fp.item ? fp.item.apps : []
                    Item {
                        width: Math.floor(flick.width / fp.cols)
                        height: Math.round(width * 0.86)
                        Rectangle { anchors.fill: parent; anchors.margins: 2; radius: 8; color: fp.fg; opacity: fm.containsMouse ? 0.1 : 0 }
                        CrispIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            anchors.topMargin: 8
                            width: Math.round(parent.width * 0.46); height: width
                            source: modelData.icon
                        }
                        PlasmaComponents3.Label {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 6
                            anchors.leftMargin: 4
                            anchors.rightMargin: 4
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            font.pixelSize: fp.labelPx
                            text: modelData.name
                        }
                        MouseArea {
                            id: fm
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: {
                                if (mouse.button === Qt.RightButton) { fp.host.takeOutOfFolder(fp.g, fp.i, modelData.id); if (fp.linearPack) fp.host.packLinear(fp.g) }
                                else fp.host.launchApp(modelData.id)
                            }
                        }
                        PlasmaComponents3.ToolTip { visible: fm.containsMouse; text: modelData.name + "\n" + fp.host.t("Правый клик — вынести из папки", "Right-click: take out of the folder") }
                    }
                }
            }
        }
    }
}
