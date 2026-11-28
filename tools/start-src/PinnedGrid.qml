import QtQuick 2.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// The pinned apps of the Windows 11 menus: a grid in which the icons can be dragged to another place, and
// dropped on the middle of another icon to make a folder. An open folder is shown by FolderPopup (a window on top of the menu).
Column {
    id: pg
    property var host          // the Core of the menu (named `host`: a property called `core` would hide the id `core`)
    property int cols: 8
    property int maxItems: 100000                    // how many icons are shown (the rest is behind "More")
    property real labelPx: 12
    signal appMenuRequested(var app, var scenePos)
    signal folderMenuRequested(int g, int i, var scenePos)

    property int openG: -1
    property int openI: -1
    readonly property var entries: host.tileEntries.slice(0, maxItems)
    readonly property real cell: Math.floor(width / cols)
    readonly property real cellH: Math.round(cell * 1.05)
    readonly property var openItem: {
        for (var k = 0; k < host.tileEntries.length; k++)
            if (host.tileEntries[k].g === openG && host.tileEntries[k].i === openI && host.tileEntries[k].type === "folder") return host.tileEntries[k]
        return null
    }
    function closeFolder() { openG = -1; openI = -1 }
    function openFolderAt(g, i) { openG = g; openI = i }

    Item {
        id: area
        width: pg.width
        height: Math.max(1, Math.ceil(pg.entries.length / pg.cols)) * pg.cellH

        // a tile was let go: put it at the position under it, or make a folder when it landed in the middle of another icon
        function dropped(tile, entry, from) {
            var cx = tile.x + tile.width / 2, cy = tile.y + tile.height / 2
            var col = Math.max(0, Math.min(pg.cols - 1, Math.floor(cx / pg.cell)))
            var row = Math.max(0, Math.floor(cy / pg.cellH))
            var to = Math.max(0, Math.min(pg.entries.length - 1, row * pg.cols + col))
            tile.resetPos()
            if (to === from) return
            var inMiddle = Math.abs(cx - (col + 0.5) * pg.cell) < pg.cell * 0.26 && Math.abs(cy - (row + 0.5) * pg.cellH) < pg.cellH * 0.26
            var target = pg.entries[to]
            if (inMiddle && entry.type === "app" && target) { pg.closeFolder(); host.mergeTiles(entry.g, entry.i, target.g, target.i); host.packLinear(entry.g) }
            else host.reorderLinear(entry.g, entry.i, to)
        }

        Repeater {
            model: pg.entries
            Item {
                id: tile
                readonly property bool isFolder: modelData.type === "folder"
                readonly property real homeX: (index % pg.cols) * pg.cell
                readonly property real homeY: Math.floor(index / pg.cols) * pg.cellH
                function resetPos() {
                    x = Qt.binding(function() { return tile.homeX })
                    y = Qt.binding(function() { return tile.homeY })
                }
                x: homeX
                y: homeY
                width: pg.cell
                height: pg.cellH
                z: ma.drag.active ? 50 : 0
                Behavior on x { enabled: !ma.drag.active; NumberAnimation { duration: 120 } }
                Behavior on y { enabled: !ma.drag.active; NumberAnimation { duration: 120 } }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: 8
                    color: PlasmaCore.Theme.textColor
                    opacity: ma.drag.active ? 0.16 : (ma.containsMouse ? 0.1 : 0)
                    Behavior on opacity { NumberAnimation { duration: 90 } }
                }
                CrispIcon {
                    visible: !tile.isFolder
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: Math.round(pg.cell * 0.1)
                    width: Math.round(pg.cell * 0.46); height: width
                    source: tile.isFolder ? "" : modelData.app.icon
                }
                // a folder: four small icons
                Rectangle {
                    visible: tile.isFolder
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: Math.round(pg.cell * 0.1)
                    width: Math.round(pg.cell * 0.5); height: width
                    radius: 8
                    color: PlasmaCore.Theme.textColor
                    opacity: 0.0
                }
                Grid {
                    visible: tile.isFolder
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: Math.round(pg.cell * 0.1)
                    columns: 2
                    spacing: 3
                    Repeater {
                        model: tile.isFolder ? modelData.apps.slice(0, 4) : []
                        CrispIcon { width: Math.round(pg.cell * 0.22); height: width; source: modelData.icon }
                    }
                }
                PlasmaComponents3.Label {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Math.round(pg.cell * 0.06)
                    anchors.leftMargin: 4
                    anchors.rightMargin: 4
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    font.pixelSize: pg.labelPx
                    text: tile.isFolder ? modelData.name : modelData.app.name
                }
                MouseArea {
                    id: ma
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    drag.target: tile
                    drag.threshold: 8
                    onReleased: { if (drag.active) area.dropped(tile, modelData, index) }
                    onClicked: {
                        if (mouse.button === Qt.RightButton) {
                            if (tile.isFolder) pg.folderMenuRequested(modelData.g, modelData.i, mapToItem(null, mouse.x, mouse.y))
                            else pg.appMenuRequested(modelData.app, mapToItem(null, mouse.x, mouse.y))
                        } else if (tile.isFolder) {
                            var same = pg.openG === modelData.g && pg.openI === modelData.i
                            pg.openG = same ? -1 : modelData.g
                            pg.openI = same ? -1 : modelData.i
                        } else {
                            host.launchApp(modelData.id)
                        }
                    }
                }
                PlasmaComponents3.ToolTip { visible: ma.containsMouse && !ma.drag.active; text: tile.isFolder ? modelData.name : modelData.app.name }
            }
        }
    }
}
