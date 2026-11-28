import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15
import org.kde.kirigami 2.15 as Kirigami
import QtQuick.Dialogs 1.3
import org.kde.plasma.core 2.0 as PlasmaCore

Kirigami.FormLayout {
    id: page

    readonly property bool ru: Qt.locale().name.indexOf("ru") === 0
    readonly property string variant: "@VARIANT@"            // 10 | 11 | 11mini

    property alias cfg_menuSize: sizeSlider.value
    property alias cfg_customBg: customBgBox.checked
    property alias cfg_bgOpacity: bgOpacitySlider.value
    property string cfg_bgColor: ""
    property alias cfg_tileOpacity: tileOpacitySlider.value
    property string cfg_tileColor: ""
    property string cfg_tileGroups: "[]"
    property bool cfg_customBgDefault: false
    property int cfg_bgOpacityDefault: 100
    property string cfg_bgColorDefault: ""
    property int cfg_tileOpacityDefault: 35
    property string cfg_tileColorDefault: ""
    property string cfg_tileGroupsDefault: "[]"
    property int cfg_iconSize: 28
    property int cfg_menuW: 0
    property int cfg_menuH: 0
    property alias cfg_viewMode: viewBox.currentIndex
    property alias cfg_allView: allViewBox.currentIndex
    property alias cfg_allStyle: styleBox.currentIndex
    property alias cfg_allOnePage: onePageBox.checked
    property string cfg_folders: ""
    property string cfg_customFolders: "[]"
    property string cfg_power: ""
    property string cfg_tiles: "[]"
    property bool cfg_tilesSeeded: true
    property bool cfg_railExpanded: false
    property string cfg_icon: ""
    property string cfg_recentApps: "[]"
    property int cfg_menuSizeDefault: 100
    property int cfg_iconSizeDefault: 28
    property int cfg_menuWDefault: 0
    property int cfg_menuHDefault: 0
    property int cfg_viewModeDefault: 0
    property int cfg_allViewDefault: 0
    property int cfg_allStyleDefault: 1
    property bool cfg_allOnePageDefault: true
    property string cfg_foldersDefault: "documents,downloads,pictures,videos,settings"
    property string cfg_customFoldersDefault: "[]"
    property string cfg_powerDefault: "lock,sleep,shutdown,restart,logout"
    property string cfg_tilesDefault: "[]"
    property bool cfg_tilesSeededDefault: false
    property bool cfg_railExpandedDefault: false
    property string cfg_iconDefault: ""
    property string cfg_recentAppsDefault: "[]"

    function has(list, id) { return list.length > 0 && list.split(",").indexOf(id) >= 0 }
    function toggled(list, id, on) {
        var l = list.length > 0 ? list.split(",") : [], i = l.indexOf(id)
        if (on && i < 0) l.push(id)
        if (!on && i >= 0) l.splice(i, 1)
        return l.join(",")
    }
    readonly property var customList: {
        var l = []
        try { l = JSON.parse(cfg_customFolders) } catch (e) { l = [] }
        return Object.prototype.toString.call(l) === "[object Array]" ? l : []
    }

    PlasmaCore.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        property var callbacks: ({})
        onNewData: {
            var cb = callbacks[sourceName]
            delete callbacks[sourceName]
            disconnectSource(sourceName)
            if (cb) cb(data["stdout"] || "")
        }
        function run(cmd, cb) { if (cb) callbacks[cmd] = cb; connectSource(cmd) }
    }

    // ── size ──
    RowLayout {
        visible: page.variant === "10"                  // Windows 11 and compact 11: one fixed size
        Kirigami.FormData.label: page.ru ? "Размер меню:" : "Menu size:"
        QQC2.Slider {
            id: sizeSlider
            from: 70
            to: 150
            stepSize: 5
            snapMode: QQC2.Slider.SnapAlways
            Layout.preferredWidth: Kirigami.Units.gridUnit * 12
        }
        QQC2.Label { text: Math.round(sizeSlider.value) + " %"; Layout.minimumWidth: Kirigami.Units.gridUnit * 3 }
    }
    QQC2.Button {
        visible: page.variant === "10"
        Kirigami.FormData.label: page.ru ? "Размер мышью:" : "Size by mouse:"
        text: page.ru ? "Сбросить размер меню" : "Reset the menu size"
        onClicked: { page.cfg_menuW = 0; page.cfg_menuH = 0 }
    }
    QQC2.Label {
        visible: page.variant === "10"
        Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        wrapMode: Text.WordWrap
        opacity: 0.7
        font: Kirigami.Theme.smallFont
        text: page.ru ? "В Windows 10 размер меню можно менять и мышью: потяните за край открытого меню."
                      : "The Windows 10 menu can also be resized with the mouse: drag an edge of the open menu."
    }

    QQC2.ComboBox {
        id: iconBox
        Kirigami.FormData.label: page.ru ? "Размер значка «Пуск»:" : "Start button icon size:"
        readonly property var sizes: {
            var list = [0, 16, 20, 22, 24, 28, 32, 36, 40]
            if (page.cfg_iconSize > 0 && list.indexOf(page.cfg_iconSize) < 0) { list.push(page.cfg_iconSize); list.sort(function(a, b) { return a - b }) }
            return list
        }
        model: sizes.map(function(v) { return v === 0 ? (page.ru ? "Авто" : "Auto") : v + " px" })
        currentIndex: Math.max(0, sizes.indexOf(page.cfg_iconSize))
        onActivated: page.cfg_iconSize = sizes[index]
    }

    // ── background (the same for the three menus) ──
    QQC2.CheckBox {
        id: customBgBox
        Kirigami.FormData.label: page.ru ? "Фон:" : "Background:"
        text: page.ru ? "Свой цвет и прозрачность" : "Own colour and transparency"
    }
    RowLayout {
        enabled: customBgBox.checked
        Kirigami.FormData.label: page.ru ? "Цвет фона:" : "Background colour:"
        Rectangle {
            width: Kirigami.Units.gridUnit * 3
            height: Kirigami.Units.gridUnit * 1.6
            radius: 4
            border.width: 1
            border.color: Kirigami.Theme.textColor
            color: page.cfg_bgColor.length > 0 ? page.cfg_bgColor : Kirigami.Theme.backgroundColor
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: bgDialog.open() }
        }
        QQC2.Button { text: page.ru ? "Выбрать…" : "Choose…"; onClicked: bgDialog.open() }
        QQC2.Button { text: page.ru ? "Как в теме" : "As the theme"; onClicked: page.cfg_bgColor = "" }
    }
    RowLayout {
        enabled: customBgBox.checked
        Kirigami.FormData.label: page.ru ? "Прозрачность фона:" : "Background opacity:"
        QQC2.Slider {
            id: bgOpacitySlider
            from: 20
            to: 100
            stepSize: 5
            snapMode: QQC2.Slider.SnapAlways
            Layout.preferredWidth: Kirigami.Units.gridUnit * 12
        }
        QQC2.Label { text: Math.round(bgOpacitySlider.value) + " %"; Layout.minimumWidth: Kirigami.Units.gridUnit * 3 }
    }
    QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        wrapMode: Text.WordWrap
        opacity: 0.7
        font: Kirigami.Theme.smallFont
        text: page.ru ? "Если выбрать светлый фон в тёмной теме (или наоборот), текст может плохо читаться."
                      : "A light background in a dark theme (or the other way round) can make the text hard to read."
    }
    ColorDialog {
        id: bgDialog
        title: page.ru ? "Цвет фона" : "Background colour"
        color: page.cfg_bgColor.length > 0 ? page.cfg_bgColor : Kirigami.Theme.backgroundColor
        onAccepted: page.cfg_bgColor = color.toString()
    }
    ColorDialog {
        id: tileDialog
        title: page.ru ? "Цвет плиток" : "Tile colour"
        color: page.cfg_tileColor.length > 0 ? page.cfg_tileColor : Kirigami.Theme.highlightColor
        onAccepted: page.cfg_tileColor = color.toString()
    }

    // ── application list ──
    QQC2.ComboBox {
        id: viewBox
        visible: page.variant !== "11"
        Kirigami.FormData.label: page.ru ? "Список приложений:" : "Application list:"
        model: page.ru ? ["Все приложения", "По категориям"] : ["All applications", "By category"]
    }
    QQC2.CheckBox {
        id: onePageBox
        visible: page.variant === "11mini"
        Kirigami.FormData.label: page.ru ? "Все приложения:" : "All apps:"
        text: page.ru ? "На одной странице с закреплёнными (как в Windows 11)" : "On the same page as the pinned apps (like Windows 11)"
    }
    QQC2.ComboBox {
        id: styleBox
        visible: page.variant === "11mini" && !onePageBox.checked
        Kirigami.FormData.label: page.ru ? "Старый вариант, страница «Все приложения»:" : "The old variant, the “All apps” page:"
        model: page.ru ? ["Старый вариант (простой список)", "Как в большом меню Windows 11"] : ["The old one (a plain list)", "As in the big Windows 11 menu"]
    }
    QQC2.ComboBox {
        id: allViewBox
        visible: page.variant === "11" || (page.variant === "11mini" && (onePageBox.checked || styleBox.currentIndex === 1))
        Kirigami.FormData.label: page.ru ? "Раздел «Все»:" : "The “All” section:"
        model: page.ru ? ["Сетка", "Список", "Категории"] : ["Grid", "List", "Categories"]
    }

    // ── folders ──
    ColumnLayout {
        Kirigami.FormData.label: page.ru ? "Папки:" : "Folders:"
        Kirigami.FormData.labelAlignment: Qt.AlignTop
        Repeater {
            model: [
                { id: "home",      ru: "Личная папка", en: "Home" },
                { id: "documents", ru: "Документы",    en: "Documents" },
                { id: "downloads", ru: "Загрузки",     en: "Downloads" },
                { id: "music",     ru: "Музыка",       en: "Music" },
                { id: "pictures",  ru: "Изображения",  en: "Pictures" },
                { id: "videos",    ru: "Видео",        en: "Videos" },
                { id: "desktop",   ru: "Рабочий стол", en: "Desktop" },
                { id: "settings",  ru: "Параметры",    en: "Settings" }
            ]
            QQC2.CheckBox {
                text: page.ru ? modelData.ru : modelData.en
                checked: page.has(page.cfg_folders, modelData.id)
                onToggled: page.cfg_folders = page.toggled(page.cfg_folders, modelData.id, checked)
            }
        }
        Repeater {
            model: page.customList
            RowLayout {
                QQC2.Label { text: modelData.name; elide: Text.ElideRight; Layout.maximumWidth: Kirigami.Units.gridUnit * 12 }
                QQC2.ToolButton {
                    icon.name: "list-remove"
                    onClicked: {
                        var l = page.customList.slice(); l.splice(index, 1)
                        page.cfg_customFolders = JSON.stringify(l)
                    }
                }
            }
        }
        QQC2.Button {
            icon.name: "folder-add"
            text: page.ru ? "Добавить папку…" : "Add a folder…"
            onClicked: exec.run("kdialog --getexistingdirectory \"$HOME\" --title " + "'" + (page.ru ? "Выберите папку" : "Choose a folder") + "'", function(out) {
                var path = String(out).trim()
                if (path.length === 0) return
                var l = page.customList.slice()
                l.push({ name: path.split("/").filter(function(x) { return x.length > 0 }).pop() || path, path: path })
                page.cfg_customFolders = JSON.stringify(l)
            })
        }
    }

    // ── power ──
    ColumnLayout {
        Kirigami.FormData.label: page.ru ? "Кнопки выключения:" : "Power buttons:"
        Kirigami.FormData.labelAlignment: Qt.AlignTop
        Repeater {
            model: [
                { id: "lock",      ru: "Заблокировать",     en: "Lock" },
                { id: "sleep",     ru: "Спящий режим",      en: "Sleep" },
                { id: "hibernate", ru: "Гибернация",        en: "Hibernate" },
                { id: "shutdown",  ru: "Завершение работы", en: "Shut down" },
                { id: "restart",   ru: "Перезагрузка",      en: "Restart" },
                { id: "logout",    ru: "Выйти из системы",  en: "Sign out" }
            ]
            QQC2.CheckBox {
                text: page.ru ? modelData.ru : modelData.en
                checked: page.has(page.cfg_power, modelData.id)
                onToggled: page.cfg_power = page.toggled(page.cfg_power, modelData.id, checked)
            }
        }
    }

    // ── tiles (Windows 10) ──
    RowLayout {
        visible: page.variant === "10"
        Kirigami.FormData.label: page.ru ? "Цвет плиток:" : "Tile colour:"
        Rectangle {
            width: Kirigami.Units.gridUnit * 3
            height: Kirigami.Units.gridUnit * 1.6
            radius: 4
            border.width: 1
            border.color: Kirigami.Theme.textColor
            color: page.cfg_tileColor.length > 0 ? page.cfg_tileColor : Kirigami.Theme.highlightColor
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tileDialog.open() }
        }
        QQC2.Button { text: page.ru ? "Выбрать…" : "Choose…"; onClicked: tileDialog.open() }
        QQC2.Button { text: page.ru ? "Цвет акцента" : "Accent colour"; onClicked: page.cfg_tileColor = "" }
    }
    RowLayout {
        visible: page.variant === "10"
        Kirigami.FormData.label: page.ru ? "Прозрачность плиток:" : "Tile opacity:"
        QQC2.Slider {
            id: tileOpacitySlider
            from: 10
            to: 100
            stepSize: 5
            snapMode: QQC2.Slider.SnapAlways
            Layout.preferredWidth: Kirigami.Units.gridUnit * 12
        }
        QQC2.Label { text: Math.round(tileOpacitySlider.value) + " %"; Layout.minimumWidth: Kirigami.Units.gridUnit * 3 }
    }
    // ── tiles ──
    RowLayout {
        Kirigami.FormData.label: page.ru ? "Закреплённые:" : "Pinned:"
        QQC2.Button {
            text: page.ru ? "Вернуть по умолчанию" : "Restore the defaults"
            onClicked: { page.cfg_tiles = "[]"; page.cfg_tileGroups = "[]"; page.cfg_tilesSeeded = false }
        }
        QQC2.Button {
            text: page.ru ? "Убрать все" : "Remove all"
            onClicked: { page.cfg_tiles = "[]"; page.cfg_tileGroups = "[]"; page.cfg_tilesSeeded = true }
        }
    }
    QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        wrapMode: Text.WordWrap
        opacity: 0.7
        font: Kirigami.Theme.smallFont
        text: page.variant === "10"
              ? (page.ru ? "Закрепить: правый клик по приложению → «Закрепить на начальном экране». Плитки можно ставить на любую свободную клетку и в любую группу; если бросить плитку на середину другой, получится папка. Правый клик по названию группы — переименовать или удалить, по папке — переименовать или распустить. Размер меню меняется перетаскиванием его края."
                         : "Pin: right-click an application → “Pin to Start”. Tiles can be put on any free cell and into any group; drop one on the middle of another to make a folder. Right-click a group name to rename or delete it, a folder to rename or dissolve it. Drag an edge of the menu to resize it.")
              : (page.ru ? "Закрепить: правый клик по приложению → «Закрепить на начальном экране»."
                         : "Pin: right-click an application → “Pin to Start”.")
    }
}
