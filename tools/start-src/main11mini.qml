import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15
import QtQuick.Window 2.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// ORIZON Start 11 (compact) — the small Windows 11 start menu: search, big pinned icons (6 in a row),
// recommended, and "All apps" on a second page; the user, your folders and power at the bottom.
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
        // The sizes are multiples of the grid unit (the height of the font line): a big font / DPI must not make the menu
        // bigger than the screen it opens on. `avail` is the free area of that screen (the panel is not in it).
        readonly property rect avail: plasmoid.availableScreenRect !== undefined ? plasmoid.availableScreenRect : Qt.rect(0, 0, 0, 0)
        readonly property real maxW: avail.width > 200 ? avail.width - gu * 2 : 100000
        readonly property real maxH: avail.height > 200 ? avail.height - gu * 2 : 100000
        readonly property real baseW: gu * 35
        readonly property real baseH: gu * 43
        readonly property real s: Math.max(0.5, Math.min(1, maxW / baseW, maxH / baseH))
        readonly property color fg: PlasmaCore.Theme.textColor
        property var menuApp: null
        // The right click on an empty place: ORIZON's own small menu (the plain Plasma menu of the widget popped up beside the
        // start menu and stayed open when the start menu closed). CtxMenu closes together with the start menu.
        function openWidgetMenu() {
            ctx.show(function () {
                return [ { text: core.t("Настроить виджет…", "Configure the widget…"), glyph: "ctx-edit",
                           run: function () { var a = plasmoid.action("configure"); if (a) a.trigger() } } ]
            })
        }
        property alias ctxMenu: ctx                       // (the tests of the menu use it)
        function openAppMenu(app) { outer.menuApp = app; core.refreshTaskPins(); ctx.show(function () { return core.appMenuItems(outer.menuApp) }) }
        function openFolderMenu() {
            ctx.show(function () {
                return [
                    { text: core.t("Переименовать", "Rename"), glyph: "ctx-edit", run: function () { pinned.openFolderAt(outer.menuG, outer.menuI); focusName.restart() } },
                    { text: core.t("Распустить папку", "Dissolve the folder"), glyph: "ctx-unfolder",
                      run: function () { pinned.closeFolder(); core.removeFolder(outer.menuG, outer.menuI); core.packLinear(outer.menuG) } }
                ]
            })
        }
        function viewItems() {
            var v = core.cfg.allView
            return [
                { text: core.t("Сетка", "Grid"), glyph: "ctx-grid", checked: v === 0, run: function () { core.cfg.allView = 0 } },
                { text: core.t("Список", "List"), glyph: "ctx-list", checked: v === 1, run: function () { core.cfg.allView = 1 } },
                { text: core.t("Категории", "Categories"), glyph: "ctx-categories", checked: v === 2, run: function () { core.cfg.allView = 2 } }
            ]
        }
        property int menuG: -1
        property int menuI: -1
        property bool allApps: false
        readonly property bool searching: core.query.trim().length > 0
        readonly property bool listMode: allApps || searching
        readonly property real pad: gu * 1.4

        Layout.minimumWidth: baseW * s
        Layout.preferredWidth: baseW * s
        Layout.minimumHeight: baseH * s
        Layout.preferredHeight: baseH * s

        Timer { id: focusTimer; interval: 70; onTriggered: searchInput.forceActiveFocus() }
        Connections {
            target: plasmoid
            function onExpandedChanged() { outer.dropFrame(); if (plasmoid.expanded) focusTimer.restart(); else { outer.allApps = false; pinned.closeFolder(); powerPop.open = false } }
        }
        Component.onCompleted: { dropFrame(); focusTimer.restart() }

        // an own background colour and transparency (an option in the settings)
        Rectangle {
            anchors.fill: parent
            color: core.cfg.customBg ? core.bgFill : Qt.rgba(PlasmaCore.Theme.backgroundColor.r, PlasmaCore.Theme.backgroundColor.g, PlasmaCore.Theme.backgroundColor.b, 0.97)
            radius: 12
        }

        Item {
            id: ui
            width: outer.baseW
            height: outer.baseH
            scale: outer.s
            transformOrigin: Item.TopLeft

            // the context menu (right click): ORIZON's own, themed, closes when clicked away or when the menu closes
            // right click on an empty place (nothing above takes it): our menu, not the plain Plasma one
            MouseArea {
                anchors.fill: parent
                z: -10
                acceptedButtons: Qt.RightButton
                onClicked: { core.noteMouse(mapToItem(null, mouse.x, mouse.y)); outer.openWidgetMenu() }
            }
            CtxMenu { id: ctx; hint: core.mouseHint }
            Connections { target: core; function onTaskPinsChanged() { ctx.rebuild() } }
            Timer { id: focusName; interval: 60; onTriggered: folderPop.focusName() }

            Rectangle {
                id: sbox
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: outer.pad
                anchors.topMargin: outer.gu * 1.2
                height: outer.gu * 2.5
                radius: height / 2
                color: Qt.rgba(outer.fg.r, outer.fg.g, outer.fg.b, 0.08)
                border.width: 1
                border.color: searchInput.activeFocus ? PlasmaCore.Theme.highlightColor : Qt.rgba(outer.fg.r, outer.fg.g, outer.fg.b, 0.14)
                GIcon { id: sIcon; glyph: "search"; anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter; opacity: 0.65 }
                TextInput {
                    id: searchInput
                    anchors.left: sIcon.right
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true
                    selectByMouse: true
                    color: outer.fg
                    selectionColor: PlasmaCore.Theme.highlightColor
                    selectedTextColor: PlasmaCore.Theme.highlightedTextColor
                    font.pixelSize: Math.round(outer.gu * 0.95)
                    text: core.query
                    onTextChanged: core.query = text
                    Keys.onPressed: {
                        if (event.key === Qt.Key_Escape) {
                            if (powerPop.open) powerPop.open = false
                            else if (pinned.openItem !== null) pinned.closeFolder()
                            else if (text.length > 0) text = ""; else if (outer.allApps) outer.allApps = false; else plasmoid.expanded = false
                            event.accepted = true
                        } else if (event.key === Qt.Key_Down) { list.currentIndex = Math.min(list.count - 1, list.currentIndex + 1); event.accepted = true }
                        else if (event.key === Qt.Key_Up) { list.currentIndex = Math.max(0, list.currentIndex - 1); event.accepted = true }
                        else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && outer.listMode && list.count > 0) {
                            core.launchApp(core.model.get(Math.max(0, list.currentIndex)).id); event.accepted = true
                        }
                    }
                    Text {
                        visible: searchInput.text.length === 0
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        font: searchInput.font
                        color: outer.fg
                        opacity: 0.5
                        text: core.t("Поиск приложений", "Search for applications")
                    }
                }
            }

            Item {
                id: mid
                anchors.top: sbox.bottom
                anchors.topMargin: outer.gu * 0.8
                anchors.bottom: bar.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: outer.pad
                anchors.rightMargin: outer.pad

                // page 1: pinned and recommended
                Flickable {
                    id: home
                    visible: !outer.listMode
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: homeCol.height
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: homeCol
                        width: home.width
                        spacing: outer.gu * 0.5
                        readonly property real cellW: Math.floor(width / 6)

                        RowLayout {
                            width: parent.width
                            height: outer.gu * 2.4
                            PlasmaComponents3.Label { Layout.fillWidth: true; font.bold: true; text: core.t("Закреплённые", "Pinned") }
                            PlasmaComponents3.Button { visible: !core.cfg.allOnePage; flat: true; text: core.t("Все приложения  ›", "All apps  ›"); onClicked: outer.allApps = true }
                        }
                        PinnedGrid {
                            id: pinned
                            width: parent.width
                            host: core
                            cols: 6
                            labelPx: Math.max(10, Math.round(homeCol.cellW * 0.125))
                            onAppMenuRequested: { core.noteMouse(scenePos); outer.openAppMenu(app) }
                            onFolderMenuRequested: { core.noteMouse(scenePos); outer.menuG = g; outer.menuI = i; outer.openFolderMenu() }
                        }
                        PlasmaComponents3.Label {
                            visible: core.tileEntries.length === 0
                            width: parent.width
                            wrapMode: Text.WordWrap
                            opacity: 0.6
                            text: core.t("Правый клик по приложению → «Закрепить на начальном экране». Значки можно перетаскивать; если бросить один на другой, получится папка.", "Right-click an application → “Pin to Start”. Icons can be dragged; drop one on another to make a folder.")
                        }
                        PlasmaComponents3.Label { topPadding: outer.gu; font.bold: true; text: core.t("Рекомендуемые", "Recommended") }
                        Grid {
                            width: parent.width
                            columns: 2
                            readonly property real cw: Math.floor(width / 2)
                            Repeater {
                                model: core.recentApps.slice(0, 6)
                                Item {
                                    width: parent.cw
                                    height: outer.gu * 3
                                    Rectangle { anchors.fill: parent; anchors.margins: 2; radius: 8; color: outer.fg; opacity: rm.containsMouse ? 0.1 : 0 }
                                    CrispIcon {
                                        id: rIcon
                                        anchors.left: parent.left; anchors.leftMargin: 10
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: PlasmaCore.Units.iconSizes.medium; height: width
                                        source: modelData.app.icon
                                    }
                                    PlasmaComponents3.Label {
                                        anchors.left: rIcon.right; anchors.leftMargin: 10
                                        anchors.right: parent.right; anchors.rightMargin: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        elide: Text.ElideRight
                                        text: modelData.app.name
                                    }
                                    MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: core.launchApp(modelData.app.id) }
                                }
                            }
                        }
                        PlasmaComponents3.Label {
                            visible: core.recentApps.length === 0
                            width: parent.width
                            wrapMode: Text.WordWrap
                            opacity: 0.6
                            text: core.t("Здесь появятся недавно запущенные приложения.", "Recently started applications will show up here.")
                        }

                        // "All apps" on the same page, below the recommended ones (like the big menu); the old variant has a page of its own
                        AllApps {
                            visible: core.cfg.allOnePage
                            width: parent.width
                            topPadding: outer.gu
                            title: core.t("Все приложения", "All apps")
                            host: core
                            onViewMenuRequested: ctx.showBelow(function () { return outer.viewItems() }, anchorItem)
                            cellW: homeCol.cellW
                            unit: outer.gu
                            onMenuRequested: { core.noteMouse(scenePos); outer.openAppMenu(app) }
                        }
                    }
                }

                // page 2, big-menu style: letters or categories, as a grid / list (the view button is on the page)
                Flickable {
                    id: bigAll
                    visible: outer.allApps && !outer.searching && core.cfg.allStyle === 1
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: bigCol.height + outer.gu
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: bigCol
                        width: bigAll.width
                        AllApps {
                            width: parent.width
                            title: core.t("Все приложения", "All apps")
                            withBack: true
                            host: core
                            onViewMenuRequested: ctx.showBelow(function () { return outer.viewItems() }, anchorItem)
                            cellW: Math.floor(width / 6)
                            unit: outer.gu
                            onBackRequested: outer.allApps = false
                            onMenuRequested: { core.noteMouse(scenePos); outer.openAppMenu(app) }
                        }
                    }
                }

                // page 2: all applications / search results
                ColumnLayout {
                    visible: outer.listMode && (core.cfg.allStyle === 0 || outer.searching)
                    anchors.fill: parent
                    spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        PlasmaComponents3.Label { Layout.fillWidth: true; font.bold: true; text: outer.searching ? core.t("Результаты", "Results") : core.t("Все приложения", "All apps") }
                        PlasmaComponents3.Button { visible: !outer.searching; flat: true; text: core.t("‹  Назад", "‹  Back"); onClicked: outer.allApps = false }
                    }
                    ListView {
                        id: list
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        model: core.model
                        boundsBehavior: Flickable.StopAtBounds
                        highlightMoveDuration: 0
                        currentIndex: 0
                        onCountChanged: currentIndex = 0
                        section.property: "group"
                        section.criteria: ViewSection.FullString
                        section.delegate: Item {
                            width: list.width
                            height: outer.gu * 2
                            PlasmaComponents3.Label { anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter; opacity: 0.75; font.bold: true; text: section }
                        }
                        highlight: Rectangle { radius: 6; color: outer.fg; opacity: 0.1 }
                        delegate: Item {
                            width: list.width
                            height: outer.gu * 2.5
                            CrispIcon {
                                id: lIcon
                                width: PlasmaCore.Units.iconSizes.smallMedium; height: width
                                anchors.left: parent.left; anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                source: model.icon
                            }
                            PlasmaComponents3.Label {
                                anchors.left: lIcon.right; anchors.leftMargin: 12
                                anchors.right: parent.right; anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: model.name
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onPositionChanged: list.currentIndex = index
                                onClicked: {
                                    if (mouse.button === Qt.RightButton) { core.noteMouse(mapToItem(null, mouse.x, mouse.y)); outer.openAppMenu(core.byId[model.id]) }
                                    else core.launchApp(model.id)
                                }
                            }
                        }
                        PlasmaComponents3.Label {
                            visible: list.count === 0
                            anchors.centerIn: parent
                            opacity: 0.6
                            text: core.loaded ? core.t("Ничего не найдено", "Nothing found") : core.t("Загрузка…", "Loading…")
                        }
                    }
                }
            }

            Rectangle {
                id: bar
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: outer.gu * 3.6
                color: Qt.rgba(outer.fg.r, outer.fg.g, outer.fg.b, 0.07)
                Rectangle {
                    id: avatar
                    anchors.left: parent.left
                    anchors.leftMargin: outer.pad
                    anchors.verticalCenter: parent.verticalCenter
                    width: outer.gu * 2
                    height: width
                    radius: width / 2
                    color: PlasmaCore.Theme.highlightColor
                    GIcon { anchors.centerIn: parent; glyph: "user"; tint: PlasmaCore.Theme.highlightedTextColor }
                }
                PlasmaComponents3.Label {
                    anchors.left: avatar.right
                    anchors.leftMargin: 10
                    anchors.right: tools.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: core.userName
                }
                Row {
                    id: tools
                    anchors.right: parent.right
                    anchors.rightMargin: outer.pad * 0.6
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Repeater {
                        model: core.railItems
                        ToolGlyph {
                            glyph: modelData.glyph
                            label: modelData.name
                            onClicked: modelData.kind === "settings" ? core.openSettings() : core.openFolder(modelData.path)
                        }
                    }
                    ToolGlyph {
                        id: powerBtn
                        visible: core.powerItems.length > 0
                        glyph: "power"
                        label: core.t("Выключение", "Power")
                        onClicked: powerPop.open = !powerPop.open
                    }
                }
            }

            // an open folder: a window on top of the menu
            FolderPopup {
                id: folderPop
                host: core
                item: pinned.openItem
                g: pinned.openG
                i: pinned.openI
                cell: pinned.cell
                labelPx: pinned.labelPx
                onCloseRequested: { folderPop.commit(); pinned.closeFolder() }
            }
            // the power window: above the bottom bar, inside the menu
            PowerPopup { id: powerPop; host: core; barHeight: bar.height; margin: outer.pad * 0.7 }
        }
    }
}
