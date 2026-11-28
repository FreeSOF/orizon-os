import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15
import QtQuick.Window 2.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// ORIZON Start — Windows 10 style: a column on the left (names on / off, your folders, power),
// the application list in the middle (all A-Z or by category), pinned tiles on the right that can be
// moved with the mouse and dropped on each other to make a folder.
Item {
    id: root
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    Core { id: core }

    Plasmoid.preferredRepresentation: Plasmoid.compactRepresentation
    // No frame of the Plasma theme at all (its grey outline made sharp corners around the rounded menu): the menu draws its own
    // rounded background below, in the theme colour or in the colour chosen in the settings.
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.activationTogglesExpanded: true
    Plasmoid.hideOnWindowDeactivate: true
    Plasmoid.icon: "start-here-kde"
    Plasmoid.toolTipMainText: core.t("Пуск", "Start")

    Plasmoid.compactRepresentation: StartButton { cfg: core.cfg; vertical: root.vertical }

    Plasmoid.fullRepresentation: Item {
        id: outer

        // The popup of a panel applet is drawn by Plasma with a frame (thin outline, sharp corners); Plasma ignores
        // Plasmoid.backgroundHints for it. So the window of the popup is told to have no background at all, and the menu draws
        // its own rounded one (below). If the window has no such property nothing changes.
        function dropFrame() {
            var w = outer.Window.window
            if (w && w.backgroundHints !== undefined && w.backgroundHints !== 0)
                w.backgroundHints = 0                       // PlasmaCore.Dialog.NoBackground
        }
        Window.onWindowChanged: dropFrame()
        onVisibleChanged: dropFrame()

        readonly property real gu: PlasmaCore.Units.gridUnit
        readonly property real s: Math.max(0.6, Math.min(1.6, core.cfg.menuSize / 100))
        readonly property real baseW: gu * 40
        readonly property real baseH: gu * 38
        readonly property color fg: PlasmaCore.Theme.textColor
        readonly property color accent: PlasmaCore.Theme.highlightColor
        readonly property real railNarrow: gu * 2.6
        // The sizes are multiples of the grid unit (the height of the font line): a big font / DPI must not make the menu
        // bigger than the screen it opens on. `avail` is the free area of that screen (the panel is not in it).
        readonly property rect avail: plasmoid.availableScreenRect !== undefined ? plasmoid.availableScreenRect : Qt.rect(0, 0, 0, 0)
        readonly property real screenW: avail.width > 200 ? avail.width - gu * 2 : 100000
        readonly property real screenH: avail.height > 200 ? avail.height - gu * 2 : 100000
        readonly property real railWide: gu * 13
        property var menuApp: null
        // The right click on an empty place: ORIZON's own small menu (the plain Plasma menu of the widget popped up beside the
        // start menu and stayed open when the start menu closed). CtxMenu closes together with the start menu.
        function openWidgetMenu() {
            ctx.show(function () {
                return [ { text: core.t("Настроить виджет…", "Configure the widget…"), glyph: "ctx-edit",
                           run: function () { var a = plasmoid.action("configure"); if (a) a.trigger() } } ]
            })
        }
        // the mouse was released: the dragged size is saved (once) and the dragging state ends
        function finishResize() {
            if (dragW >= 0) core.cfg.menuW = Math.round(dragW)
            if (dragH >= 0) core.cfg.menuH = Math.round(dragH)
            dragW = -1
            dragH = -1
        }
        property alias ctxMenu: ctx                       // (the tests of the menu use it)
        function openAppMenu(app) { outer.menuApp = app; core.refreshTaskPins(); ctx.show(function () { return core.appMenuItems(outer.menuApp) }) }
        function openTileMenu() { core.refreshTaskPins(); ctx.show(function () { return outer.tileItems() }) }
        // a pinned tile: unpin, taskbar, size and the picture of the tile (the "tile settings")
        function tileItems() {
            var a = outer.menuApp, onBar = core.isTaskPinned(a), sz = outer.menuSize
            function sizeItem(key, ru, en) { return { text: core.t(ru, en), checked: sz === key, run: function () { core.resizeTile(outer.menuG, outer.menuI, key) } } }
            return [
                { text: core.t("Открыть", "Open"), glyph: "ctx-play", run: function () { core.launchApp(a.id) } },
                { sep: true },
                { text: core.t("Открепить от начального экрана", "Unpin from Start"), glyph: "ctx-unpin", run: function () { core.unpin(a.id) } },
                { text: onBar ? core.t("Открепить от панели задач", "Unpin from taskbar") : core.t("Закрепить на панели задач", "Pin to taskbar"),
                  glyph: onBar ? "ctx-taskbar-unpin" : "ctx-taskbar-pin", run: function () { core.toggleTaskPin(a) } },
                { sep: true },
                { text: core.t("Размер", "Resize"), glyph: "ctx-resize", sub: [
                    sizeItem("tiny", "Маленький", "Small"), sizeItem("small", "Обычный", "Medium"),
                    sizeItem("wide", "Широкий", "Wide"), sizeItem("large", "Большой", "Large") ] },
                { sep: true },
                { text: core.t("Фото на плитку…", "Picture for the tile…"), glyph: "ctx-image", run: function () { core.pickTileImage(a.id) } },
                { text: core.t("Убрать фото с плитки", "Remove the picture"), glyph: "ctx-trash", enabled: outer.menuImage.length > 0,
                  run: function () { core.setTileImage(a.id, "") } }
            ]
        }
        function openFolderMenu() {
            ctx.show(function () {
                return [
                    { text: core.t("Переименовать", "Rename"), glyph: "ctx-edit", run: function () { outer.openG = outer.menuG; outer.openI = outer.menuI; renameTimer.restart() } },
                    { text: core.t("Распустить папку", "Dissolve the folder"), glyph: "ctx-unfolder", run: function () { outer.openG = -1; outer.openI = -1; core.removeFolder(outer.menuG, outer.menuI) } }
                ]
            })
        }
        function openGroupMenu() {
            ctx.show(function () {
                return [
                    { text: core.t("Переименовать группу", "Rename the group"), glyph: "ctx-edit", run: function () { outer.editGroup = outer.menuGroup } },
                    { text: core.t("Удалить группу", "Delete the group"), glyph: "ctx-trash", danger: true, run: function () { outer.openG = -1; outer.openI = -1; core.removeGroup(outer.menuGroup) } }
                ]
            })
        }
        property int menuG: -1                            // which group / tile a context menu belongs to
        property int menuI: -1
        property string menuSize: "small"                 // the size of the tile of the context menu
        property string menuImage: ""                     // its picture (if any)
        property int menuGroup: -1
        property int editGroup: -1                        // the group whose name is being edited
        property int openG: -1                            // the tile folder that is open below the tiles
        property int openI: -1
        readonly property var openItem: {
            var g = core.tileGroups[openG]
            if (!g) return null
            for (var k = 0; k < g.items.length; k++) if (g.items[k].i === openI && g.items[k].type === "folder") return g.items[k]
            return null
        }
        // the colour and transparency of the tiles (settings)
        readonly property color tileBase: core.cfg.tileColor.length > 0 ? Qt.darker(core.cfg.tileColor, 1.0) : accent
        readonly property real tileAlpha: Math.max(0.05, Math.min(1.0, core.cfg.tileOpacity / 100))

        // the size: what was dragged with the mouse (menuW / menuH), else the default one times the "menu size" setting
        readonly property real tileCell: Math.round(gu * 5)           // a tile has ONE size, whatever the size of the menu
        readonly property int minCols: 4
        readonly property real minW: railNarrow + gu * 15.5 + gu * 1.6 + minCols * tileCell
        readonly property real maxW: gu * 90
        readonly property real minH: gu * 24
        readonly property real maxH: gu * 70
        // While dragging, the size is kept in dragW / dragH (NOT written to the settings on every mouse move: that made the
        // resizing jerky); the real window follows it through a short animation, and the size is saved when the mouse is released.
        property real dragW: -1
        property real dragH: -1
        readonly property bool resizing: dragW >= 0 || dragH >= 0
        readonly property real goalW: Math.min(screenW, Math.max(minW, Math.min(maxW, dragW >= 0 ? dragW : (core.cfg.menuW > 0 ? core.cfg.menuW : baseW * s))))
        readonly property real goalH: Math.min(screenH, (dragH >= 0 || core.cfg.menuH > 0) ? Math.max(minH, Math.min(maxH, dragH >= 0 ? dragH : core.cfg.menuH)) : baseH * s)
        property real curW: goalW
        property real curH: goalH
        Behavior on curW { NumberAnimation { duration: outer.resizing ? 70 : 180; easing.type: Easing.OutCubic } }
        Behavior on curH { NumberAnimation { duration: outer.resizing ? 70 : 180; easing.type: Easing.OutCubic } }
        // a wide menu has room for more tile columns: tiles can be put to the right (the menu tells Core how many columns there are)
        readonly property int wantCols: Math.max(minCols, Math.min(10, Math.floor((goalW - railNarrow - gu * 15.5 - gu * 1.6) / tileCell)))
        Binding { target: core; property: "tileCols"; value: outer.wantCols }
        onWantColsChanged: reflowTimer.restart()
        // the menu got narrower: the tiles that no longer fit move to free cells (after the dragging has paused)
        Timer { id: reflowTimer; interval: 300; onTriggered: core.reflowGroups() }
        Timer { id: renameTimer; interval: 80; onTriggered: folderPop.focusName() }
        Layout.minimumWidth: curW
        Layout.preferredWidth: curW
        Layout.minimumHeight: curH
        Layout.preferredHeight: curH

        Timer { id: focusTimer; interval: 70; onTriggered: typer.forceActiveFocus() }
        Connections {
            target: plasmoid
            function onExpandedChanged() { outer.dropFrame();
                if (plasmoid.expanded) { focusTimer.restart(); appList.positionViewAtBeginning() }
                else { letterPane.visible = false; outer.openG = -1; outer.openI = -1; outer.editGroup = -1; powerPop.open = false; core.cfg.railExpanded = false }
            }
        }
        Component.onCompleted: { dropFrame(); focusTimer.restart(); reflowTimer.restart() }

        // ── grab an edge and drag: the menu follows (screen coordinates, because the window moves while it grows) ──
        Repeater {
            model: [
                { side: "right",  cur: Qt.SizeHorCursor },
                { side: "left",   cur: Qt.SizeHorCursor },
                { side: "top",    cur: Qt.SizeVerCursor },
                { side: "bottom", cur: Qt.SizeVerCursor }
            ]
            MouseArea {
                id: edge
                readonly property bool horizontal: modelData.side === "left" || modelData.side === "right"
                z: 30
                width: horizontal ? 6 : outer.width
                height: horizontal ? outer.height : 6
                x: modelData.side === "right" ? outer.width - 6 : 0
                y: modelData.side === "bottom" ? outer.height - 6 : 0
                cursorShape: modelData.cur
                property real start: 0
                property real startSize: 0
                function pos() { var p = edge.mapToGlobal(mouseX, mouseY); return horizontal ? p.x : p.y }
                onPressed: { start = pos(); startSize = horizontal ? outer.goalW : outer.goalH }
                onPositionChanged: {
                    if (!pressed) return
                    var d = pos() - start
                    if (modelData.side === "left" || modelData.side === "top") d = -d
                    if (horizontal) outer.dragW = Math.max(outer.minW, Math.min(outer.maxW, startSize + d))
                    else outer.dragH = Math.max(outer.minH, Math.min(outer.maxH, startSize + d))
                }
                onReleased: outer.finishResize()
                onCanceled: outer.finishResize()
            }
        }

        // ── the four corners: width and height are changed at the same time ──
        Repeater {
            model: [
                { h: "right", v: "top",    cur: Qt.SizeBDiagCursor },
                { h: "left",  v: "bottom", cur: Qt.SizeBDiagCursor },
                { h: "left",  v: "top",    cur: Qt.SizeFDiagCursor },
                { h: "right", v: "bottom", cur: Qt.SizeFDiagCursor }
            ]
            MouseArea {
                id: corner
                z: 31
                width: 16
                height: 16
                x: modelData.h === "right" ? outer.width - width : 0
                y: modelData.v === "bottom" ? outer.height - height : 0
                cursorShape: modelData.cur
                property point start: Qt.point(0, 0)
                property real startW: 0
                property real startH: 0
                onPressed: { start = corner.mapToGlobal(mouseX, mouseY); startW = outer.goalW; startH = outer.goalH }
                onPositionChanged: {
                    if (!pressed) return
                    var p = corner.mapToGlobal(mouseX, mouseY)
                    var dx = p.x - start.x, dy = p.y - start.y
                    if (modelData.h === "left") dx = -dx
                    if (modelData.v === "top") dy = -dy
                    outer.dragW = Math.max(outer.minW, Math.min(outer.maxW, startW + dx))
                    outer.dragH = Math.max(outer.minH, Math.min(outer.maxH, startH + dy))
                }
                onReleased: outer.finishResize()
                onCanceled: outer.finishResize()
            }
        }

        Rectangle {
            anchors.fill: parent
            color: core.cfg.customBg ? core.bgFill : Qt.rgba(PlasmaCore.Theme.backgroundColor.r, PlasmaCore.Theme.backgroundColor.g, PlasmaCore.Theme.backgroundColor.b, 0.97)
            radius: 4
        }

        Item {
            id: ui
            anchors.fill: parent

            // ── the context menu (right click): ORIZON's own, themed, closes when clicked away or when the menu closes ──
            // right click on an empty place (nothing above takes it): our menu, not the plain Plasma one
            MouseArea {
                anchors.fill: parent
                z: -10
                acceptedButtons: Qt.RightButton
                onClicked: { core.noteMouse(mapToItem(null, mouse.x, mouse.y)); outer.openWidgetMenu() }
            }
            CtxMenu { id: ctx; hint: core.mouseHint }
            Connections { target: core; function onTaskPinsChanged() { ctx.rebuild() } }

            // typing anywhere searches (like Windows 10: there is no search box in the menu itself)
            TextInput {
                id: typer
                width: 1
                height: 1
                opacity: 0
                text: core.query
                onTextChanged: core.query = text
                Keys.onPressed: {
                    if (event.key === Qt.Key_Escape) {
                        if (powerPop.open) powerPop.open = false
                        else if (letterPane.visible) letterPane.visible = false
                        else if (text.length > 0) text = ""
                        else plasmoid.expanded = false
                        event.accepted = true
                    } else if (event.key === Qt.Key_Down) { appList.currentIndex = Math.min(appList.count - 1, appList.currentIndex + 1); event.accepted = true }
                    else if (event.key === Qt.Key_Up) { appList.currentIndex = Math.max(0, appList.currentIndex - 1); event.accepted = true }
                    else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && appList.count > 0) {
                        core.launchApp(core.model.get(Math.max(0, appList.currentIndex)).id); event.accepted = true
                    }
                }
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                Item { Layout.preferredWidth: outer.railNarrow; Layout.fillHeight: true }

                // ── the application list ──
                Item {
                    Layout.preferredWidth: outer.gu * 15.5
                    Layout.fillHeight: true

                    // what is being typed
                    Rectangle {
                        id: queryBar
                        visible: core.query.length > 0
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: visible ? outer.gu * 2.2 : 0
                        color: Qt.rgba(outer.fg.r, outer.fg.g, outer.fg.b, 0.08)
                        PlasmaComponents3.Label {
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: core.t("Поиск: ", "Search: ") + core.query
                        }
                    }

                    ListView {
                        id: appList
                        anchors.top: queryBar.bottom
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        clip: true
                        model: core.model
                        boundsBehavior: Flickable.StopAtBounds
                        highlightMoveDuration: 0
                        currentIndex: 0
                        onCountChanged: currentIndex = 0

                        // "Most used" (what was started lately)
                        header: Column {
                            width: appList.width
                            visible: core.query.length === 0 && core.recentApps.length > 0
                            height: visible ? implicitHeight : 0
                            PlasmaComponents3.Label {
                                x: 10
                                height: outer.gu * 2
                                verticalAlignment: Text.AlignVCenter
                                opacity: 0.7
                                text: core.t("Часто используемые", "Most used")
                            }
                            Repeater {
                                model: core.recentApps.slice(0, 4)
                                Item {
                                    width: appList.width
                                    height: outer.gu * 2.4
                                    Rectangle { anchors.fill: parent; color: outer.fg; opacity: hm.containsMouse ? 0.1 : 0 }
                                    CrispIcon {
                                        id: hIcon
                                        width: PlasmaCore.Units.iconSizes.smallMedium; height: width
                                        anchors.left: parent.left; anchors.leftMargin: 10
                                        anchors.verticalCenter: parent.verticalCenter
                                        source: modelData.app.icon
                                    }
                                    PlasmaComponents3.Label {
                                        anchors.left: hIcon.right; anchors.leftMargin: 12
                                        anchors.right: parent.right; anchors.rightMargin: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        elide: Text.ElideRight
                                        text: modelData.app.name
                                    }
                                    MouseArea {
                                        id: hm
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        onClicked: {
                                            if (mouse.button === Qt.RightButton) { core.noteMouse(mapToItem(null, mouse.x, mouse.y)); outer.openAppMenu(modelData.app) }
                                            else core.launchApp(modelData.app.id)
                                        }
                                    }
                                }
                            }
                        }

                        section.property: "group"
                        section.criteria: ViewSection.FullString
                        section.delegate: Item {
                            width: appList.width
                            height: outer.gu * 2.4
                            Rectangle { anchors.fill: parent; color: outer.fg; opacity: sm.containsMouse ? 0.1 : 0 }
                            PlasmaComponents3.Label {
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                color: outer.accent
                                font.bold: true
                                text: section
                            }
                            MouseArea {
                                id: sm
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: core.query.length === 0
                                onClicked: letterPane.visible = true
                            }
                        }
                        highlight: Rectangle { color: outer.fg; opacity: 0.1 }
                        delegate: Item {
                            width: appList.width
                            height: outer.gu * 2.4
                            CrispIcon {
                                id: rowIcon
                                width: PlasmaCore.Units.iconSizes.smallMedium; height: width
                                anchors.left: parent.left; anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                source: model.icon
                            }
                            PlasmaComponents3.Label {
                                anchors.left: rowIcon.right; anchors.leftMargin: 12
                                anchors.right: parent.right; anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: model.name
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onPositionChanged: appList.currentIndex = index
                                onClicked: {
                                    if (mouse.button === Qt.RightButton) { core.noteMouse(mapToItem(null, mouse.x, mouse.y)); outer.openAppMenu(core.byId[model.id]) }
                                    else core.launchApp(model.id)
                                }
                            }
                        }
                        PlasmaComponents3.Label {
                            visible: appList.count === 0
                            anchors.centerIn: parent
                            opacity: 0.6
                            text: core.loaded ? core.t("Ничего не найдено", "Nothing found") : core.t("Загрузка…", "Loading…")
                        }
                    }

                    // the jump grid: click a letter (or a category) to go there, like in Windows 10
                    Rectangle {
                        id: letterPane
                        visible: false
                        anchors.fill: parent
                        color: PlasmaCore.Theme.backgroundColor
                        z: 3
                        Flow {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6
                            Repeater {
                                model: core.groupTitles
                                Rectangle {
                                    readonly property bool wide: core.cfg.viewMode === 1
                                    width: wide ? letterPane.width - 20 : outer.gu * 3.4
                                    height: outer.gu * 3
                                    color: outer.fg
                                    opacity: lm.containsMouse ? 0.22 : 0.1
                                    PlasmaComponents3.Label {
                                        anchors.centerIn: parent
                                        color: outer.accent
                                        font.bold: true
                                        text: modelData
                                    }
                                    MouseArea {
                                        id: lm
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: {
                                            appList.positionViewAtIndex(core.letterFirst[modelData], ListView.Beginning)
                                            letterPane.visible = false
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ── tiles: groups, each a grid where a tile can sit on any free cell ──
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.leftMargin: outer.gu * 0.8
                    Layout.rightMargin: outer.gu * 0.8
                    spacing: 0

                    Flickable {
                        id: tileFlick
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.topMargin: outer.gu * 0.6
                        clip: true
                        contentWidth: width
                        contentHeight: groupsCol.height + outer.gu
                        boundsBehavior: Flickable.StopAtBounds

                        // after a new group was made: show it
                        Timer { id: toEnd; interval: 80; onTriggered: tileFlick.contentY = Math.max(0, tileFlick.contentHeight - tileFlick.height) }
                        // a dragged tile near the top / bottom edge scrolls the tiles
                        Timer {
                            interval: 30
                            repeat: true
                            running: groupsCol.dragging
                            onTriggered: {
                                var t = groupsCol.dragTile
                                if (!t) return
                                var p = t.mapToItem(tileFlick, 0, 0)
                                var step = 0
                                if (p.y + t.height > tileFlick.height - 6) step = 10
                                else if (p.y < 6) step = -10
                                if (step === 0) return
                                var maxY = Math.max(0, tileFlick.contentHeight - tileFlick.height)
                                var ny = Math.max(0, Math.min(maxY, tileFlick.contentY + step))
                                var d = ny - tileFlick.contentY
                                if (d !== 0) { tileFlick.contentY = ny; t.y += d; groupsCol.dragMoved(t) }
                            }
                        }

                        Column {
                            id: groupsCol
                            width: tileFlick.width
                            spacing: outer.gu * 0.5
                            property var boxes: ({})

                            property bool dragging: false          // a tile is being dragged
                            property bool newZone: false           // ... and it is far enough below the last group to start a new one
                            property Item dragTile: null

                            // far below the last group (about one and a half tiles under its last row): a new group
                            function newZoneFor(tile) {
                                var n = core.tileGroups.length
                                var box = n > 0 ? boxes[n - 1] : null
                                if (!box) return false
                                var p = tile.mapToItem(box, tile.width / 2, tile.height / 2)
                                return p.y - box.headH > box.used * box.cell + box.cell * 1.5
                            }
                            function dragMoved(tile) {
                                dragTile = tile
                                dragging = true
                                newZone = newZoneFor(tile)
                            }

                            // a tile was let go: which group and cell is it over? a middle of a taken small cell makes a folder
                            function dropped(tile, g, i) {
                                var n = core.tileGroups.length, best = -1, bp = null
                                for (var k = 0; k < n; k++) {
                                    var box = boxes[k]
                                    if (!box) continue
                                    var p = tile.mapToItem(box, tile.width / 2, tile.height / 2)
                                    if (p.y >= 0 && p.y < box.height) { best = k; bp = p; break }
                                    if (k === 0 && p.y < 0) { best = 0; bp = p }
                                    if (k === n - 1 && p.y >= box.height) { best = k; bp = p }
                                }
                                var wantNew = newZoneFor(tile)
                                var target = best >= 0 ? boxes[best] : null
                                var src = null
                                var from = core.tileGroups[g].items
                                for (var q = 0; q < from.length; q++) if (from[q].i === i) src = from[q]
                                // a tiny tile sits on a grid of half cells; the cell under the top-left corner of the tile is where it lands
                                var step = src && (src.cw < 1 || src.ch < 1) ? 0.5 : 1
                                var unit = target ? target.cell * step : 1
                                var tl = target ? tile.mapToItem(target, unit * 0.5, unit * 0.5) : null
                                dragging = false
                                newZone = false
                                dragTile = null
                                tile.resetPos()
                                if (!src) return
                                if (wantNew) {
                                    var ng = core.moveToNewGroup(g, i)
                                    if (ng >= 0) { outer.editGroup = ng; toEnd.restart() }
                                    return
                                }
                                if (best < 0) return
                                var cell = target.cell
                                var py = Math.max(0, tl.y - target.headH)
                                var col = Math.max(0, Math.min(core.tileCols - src.cw, Math.floor(tl.x / unit) * step))
                                var row = Math.max(0, Math.floor(py / unit) * step)
                                var items = core.tileGroups[best].items, occ = -1
                                for (var m = 0; m < items.length; m++)
                                    if (col >= items[m].col && col < items[m].col + items[m].cw && row >= items[m].row && row < items[m].row + items[m].ch
                                            && !(best === g && items[m].i === i)) occ = m
                                var inMiddle = Math.abs(tl.x - (col + 0.5) * cell) < cell * 0.28 && Math.abs(py - (row + 0.5) * cell) < cell * 0.28
                                var smallTarget = occ >= 0 && items[occ].cw === 1 && items[occ].ch === 1 && items[occ].image.length === 0
                                if (occ >= 0 && inMiddle && smallTarget && src.type === "app" && src.cw === 1 && src.ch === 1 && src.image.length === 0)
                                    core.mergeTiles(g, i, best, items[occ].i)
                                else if (occ >= 0 || best !== g || col !== src.col || row !== src.row) core.moveTile(g, i, best, col, row)
                            }

                            Repeater {
                                model: core.tileGroups
                                Column {
                                    id: groupBox
                                    readonly property int gi: index
                                    readonly property real cell: outer.tileCell
                                    readonly property real headH: outer.gu * 2
                                    readonly property int used: {                 // rows taken by the tiles
                                        var r = 0
                                        for (var k = 0; k < modelData.items.length; k++) r = Math.max(r, Math.ceil(modelData.items[k].row + modelData.items[k].ch))
                                        return r
                                    }
                                    readonly property int rows: used + 1          // an empty row below, to drop a tile on
                                    width: groupsCol.width
                                    Component.onCompleted: groupsCol.boxes[gi] = groupBox

                                    // the name of the group
                                    Item {
                                        width: parent.width
                                        height: groupBox.headH
                                        PlasmaComponents3.Label {
                                            visible: outer.editGroup !== groupBox.gi
                                            anchors.left: parent.left
                                            anchors.leftMargin: 4
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            elide: Text.ElideRight
                                            opacity: 0.8
                                            text: modelData.name
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            acceptedButtons: Qt.RightButton | Qt.LeftButton
                                            onClicked: { core.noteMouse(mapToItem(null, mouse.x, mouse.y)); outer.menuGroup = groupBox.gi; outer.openGroupMenu() }
                                        }
                                        TextInput {
                                            id: groupName
                                            visible: outer.editGroup === groupBox.gi
                                            anchors.left: parent.left
                                            anchors.leftMargin: 4
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: outer.fg
                                            selectionColor: outer.accent
                                            selectByMouse: true
                                            text: modelData.name
                                            onVisibleChanged: if (visible) { forceActiveFocus(); selectAll() }
                                            onEditingFinished: { if (outer.editGroup === groupBox.gi) { outer.editGroup = -1; core.renameGroup(groupBox.gi, text) } }
                                            Keys.onEscapePressed: outer.editGroup = -1
                                        }
                                    }

                                    // the cells
                                    Item {
                                        id: grid
                                        width: parent.width
                                        height: groupBox.rows * groupBox.cell

                                        Repeater {
                                            model: modelData.items
                                            Item {
                                                id: tile
                                                readonly property bool isFolder: modelData.type === "folder"
                                                readonly property real homeX: modelData.col * groupBox.cell
                                                readonly property real homeY: modelData.row * groupBox.cell
                                                function resetPos() {
                                                    x = Qt.binding(function() { return tile.homeX })
                                                    y = Qt.binding(function() { return tile.homeY })
                                                }
                                                x: homeX
                                                y: homeY
                                                readonly property bool big: modelData.cw > 1 || modelData.ch > 1
                                                readonly property bool tiny: modelData.cw < 1
                                                // a picture instead of the background and the icon
                                                readonly property bool photo: !isFolder && modelData.image.length > 0 && photoImg.status !== Image.Error
                                                readonly property real iconPx: modelData.ch > 1 ? groupBox.cell * 0.8 : (modelData.cw > 1 ? groupBox.cell * 0.5 : (tiny ? groupBox.cell * 0.32 : groupBox.cell * 0.42))
                                                width: groupBox.cell * modelData.cw
                                                height: groupBox.cell * modelData.ch
                                                z: ma.drag.active ? 50 : 0
                                                onXChanged: if (ma.drag.active) groupsCol.dragMoved(tile)
                                                onYChanged: if (ma.drag.active) groupsCol.dragMoved(tile)
                                                Behavior on x { enabled: !ma.drag.active; NumberAnimation { duration: 130 } }
                                                Behavior on y { enabled: !ma.drag.active; NumberAnimation { duration: 130 } }

                                                Rectangle {
                                                    anchors.fill: parent
                                                    anchors.margins: 3
                                                    color: Qt.rgba(outer.tileBase.r, outer.tileBase.g, outer.tileBase.b,
                                                                   ma.containsMouse || ma.drag.active ? Math.min(1, outer.tileAlpha + 0.18) : outer.tileAlpha)
                                                    border.width: ma.containsMouse ? 1 : 0
                                                    border.color: outer.fg
                                                    opacity: ma.drag.active ? 0.85 : 1
                                                }
                                                Image {
                                                    id: photoImg
                                                    visible: tile.photo
                                                    anchors.fill: parent
                                                    anchors.margins: 3
                                                    source: !tile.isFolder && modelData.image.length > 0 ? core.fileUrl(modelData.image) : ""
                                                    fillMode: Image.PreserveAspectCrop
                                                    asynchronous: true
                                                    smooth: true
                                                    sourceSize.width: Math.round(width * 2)
                                                    sourceSize.height: Math.round(height * 2)
                                                    opacity: ma.drag.active ? 0.85 : 1
                                                }
                                                Rectangle {
                                                    visible: tile.photo
                                                    anchors.fill: parent
                                                    anchors.margins: 3
                                                    color: "transparent"
                                                    border.width: ma.containsMouse ? 1 : 0
                                                    border.color: outer.fg
                                                }
                                                // an application: its icon and name
                                                CrispIcon {
                                                    visible: !tile.isFolder && !tile.photo
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    anchors.top: parent.top
                                                    anchors.topMargin: tile.tiny ? (parent.height - tile.iconPx) / 2 : Math.max(6, (parent.height - 24 - tile.iconPx) / 2)
                                                    width: tile.iconPx; height: width
                                                    source: tile.isFolder ? "" : modelData.app.icon
                                                }
                                                PlasmaComponents3.Label {
                                                    visible: !tile.isFolder && !tile.photo && !tile.tiny
                                                    anchors.left: parent.left; anchors.right: parent.right
                                                    anchors.bottom: parent.bottom; anchors.bottomMargin: 7
                                                    anchors.leftMargin: tile.big ? 10 : 6; anchors.rightMargin: 6
                                                    horizontalAlignment: tile.big ? Text.AlignLeft : Text.AlignHCenter
                                                    elide: Text.ElideRight
                                                    font.pixelSize: tile.big ? Math.round(PlasmaCore.Theme.smallestFont.pixelSize * 1.2) : PlasmaCore.Theme.smallestFont.pixelSize
                                                    text: tile.isFolder ? "" : modelData.app.name
                                                }
                                                // a folder: four small icons and its name
                                                Grid {
                                                    visible: tile.isFolder
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    anchors.top: parent.top
                                                    anchors.topMargin: parent.height * 0.16
                                                    columns: 2
                                                    spacing: 3
                                                    Repeater {
                                                        model: tile.isFolder ? modelData.apps.slice(0, 4) : []
                                                        CrispIcon { width: groupBox.cell * 0.25; height: width; source: modelData.icon }
                                                    }
                                                }
                                                PlasmaComponents3.Label {
                                                    visible: tile.isFolder
                                                    anchors.left: parent.left; anchors.right: parent.right
                                                    anchors.bottom: parent.bottom; anchors.bottomMargin: 7
                                                    anchors.leftMargin: 6; anchors.rightMargin: 6
                                                    horizontalAlignment: Text.AlignHCenter
                                                    elide: Text.ElideRight
                                                    font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                                                    text: tile.isFolder ? modelData.name : ""
                                                }
                                                MouseArea {
                                                    id: ma
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                    drag.target: tile
                                                    drag.threshold: 8
                                                    onReleased: { if (drag.active) groupsCol.dropped(tile, modelData.g, modelData.i) }
                                                    onCanceled: { groupsCol.dragging = false; groupsCol.newZone = false }
                                                    onClicked: {
                                                        if (mouse.button === Qt.RightButton) {
                                                            core.noteMouse(mapToItem(null, mouse.x, mouse.y))
                                                            if (tile.isFolder) { outer.menuG = modelData.g; outer.menuI = modelData.i; outer.openFolderMenu() }
                                                            else {
                                                                outer.menuApp = modelData.app
                                                                outer.menuG = modelData.g
                                                                outer.menuI = modelData.i
                                                                outer.menuSize = modelData.size
                                                                outer.menuImage = modelData.image
                                                                outer.openTileMenu()
                                                            }
                                                        } else if (tile.isFolder) {
                                                            var same = outer.openG === modelData.g && outer.openI === modelData.i
                                                            outer.openG = same ? -1 : modelData.g
                                                            outer.openI = same ? -1 : modelData.i
                                                        } else {
                                                            core.launchApp(modelData.id)
                                                        }
                                                    }
                                                }
                                                PlasmaComponents3.ToolTip { visible: ma.containsMouse && !ma.drag.active; text: tile.isFolder ? modelData.name : modelData.app.name }
                                            }
                                        }
                                    }
                                }
                            }

                            // shown while a tile is dragged: let it go here (about one and a half tiles below the last row) to start a new group
                            // The place for a new group stays where it was (the drop works as before) but is INVISIBLE:
                            // no frame, no fill, no "New group" label.
                            Item {
                                visible: groupsCol.dragging
                                width: parent.width
                                height: outer.tileCell
                            }
                            PlasmaComponents3.Label {
                                visible: core.tileGroups.length === 0
                                width: parent.width
                                wrapMode: Text.WordWrap
                                opacity: 0.6
                                text: core.t("Правый клик по приложению → «Закрепить на начальном экране».", "Right-click an application → “Pin to Start”.")
                            }
                        }
                    }
                }
            }

            // ── the left column (floats over the list when it is wide) ──
            Rectangle {
                id: rail
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                width: core.cfg.railExpanded ? outer.railWide : outer.railNarrow
                color: core.cfg.railExpanded ? PlasmaCore.Theme.backgroundColor : "transparent"
                z: 5
                clip: true
                Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    RailButton { glyph: "menu"; label: core.t("Показать названия", "Show names"); showLabel: core.cfg.railExpanded; onClicked: core.cfg.railExpanded = !core.cfg.railExpanded }
                    Item { Layout.fillHeight: true }
                    RailButton { glyph: "user"; label: core.userName; showLabel: core.cfg.railExpanded; onClicked: core.openFolder(core.folderDefs.length > 0 ? core.folderDefs[0].path : "~") }
                    Repeater {
                        model: core.railItems
                        RailButton {
                            glyph: modelData.glyph
                            label: modelData.name
                            showLabel: core.cfg.railExpanded
                            onClicked: modelData.kind === "settings" ? core.openSettings() : core.openFolder(modelData.path)
                        }
                    }
                    RailButton {
                        visible: core.powerItems.length > 0
                        glyph: "power"
                        label: core.t("Выключение", "Power")
                        showLabel: core.cfg.railExpanded
                        onClicked: powerPop.open = !powerPop.open
                    }
                    Item { Layout.preferredHeight: outer.gu * 0.3 }
                }
            }

            // an open tile folder: a window on top of the menu, like in the Windows 11 menus
            FolderPopup {
                id: folderPop
                host: core
                item: outer.openItem
                g: outer.openG
                i: outer.openI
                cell: outer.tileCell
                labelPx: Math.max(11, Math.round(outer.gu * 0.72))
                linearPack: false
                onCloseRequested: { folderPop.commit(); outer.openG = -1; outer.openI = -1 }
            }
            // the power window: next to the left column, inside the menu; a click anywhere else closes it
            PowerPopup {
                id: powerPop
                host: core
                alignLeft: true
                leftOffset: outer.railNarrow + 4
                bottomOffset: outer.gu * 2.6
                panelRadius: 0
            }
        }
    }
}
