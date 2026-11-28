import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15
import org.kde.kirigami 2.15 as Kirigami

Kirigami.FormLayout {
    id: page

    readonly property bool ru: Qt.locale().name.indexOf("ru") === 0

    property string cfg_pinnedIds: ""
    property string cfg_onlyNotifIds: ""
    property string cfg_knownApps: "[]"
    property int cfg_panelIconSize: 0
    property int cfg_popupIconSize: 28
    property int cfg_popupColumns: 5
    property int cfg_itemSpacing: 2
    property alias cfg_attentionOnPanel: attentionBox.checked
    property alias cfg_showPassive: passiveBox.checked
    property string cfg_pinnedIdsDefault: ""
    property string cfg_onlyNotifIdsDefault: ""
    property string cfg_knownAppsDefault: "[]"
    property int cfg_panelIconSizeDefault: 0
    property int cfg_popupIconSizeDefault: 28
    property int cfg_popupColumnsDefault: 5
    property int cfg_itemSpacingDefault: 2
    property bool cfg_attentionOnPanelDefault: true
    property bool cfg_showPassiveDefault: true

    readonly property var pinnedList: cfg_pinnedIds.length > 0 ? cfg_pinnedIds.split(",") : []
    readonly property var onlyList: cfg_onlyNotifIds.length > 0 ? cfg_onlyNotifIds.split(",") : []

    // every application that ever had a tray icon (plus any pinned / "only notifications" id that is not known yet)
    readonly property var knownList: {
        var list = []
        try { list = JSON.parse(cfg_knownApps) } catch (e) { list = [] }
        if (Object.prototype.toString.call(list) !== "[object Array]") list = []
        var have = {}
        for (var i = 0; i < list.length; i++) have[list[i].id] = true
        var extra = pinnedList.concat(onlyList)
        for (var j = 0; j < extra.length; j++) {
            if (!have[extra[j]]) { list.push({ id: extra[j], name: extra[j], icon: "" }); have[extra[j]] = true }
        }
        list.sort(function(a, b) { return String(a.name).toLowerCase() < String(b.name).toLowerCase() ? -1 : 1 })
        return list
    }
    // 0 = on the panel, 1 = in the tray (hidden icons), 2 = only notifications
    function modeOf(id) { return pinnedList.indexOf(id) >= 0 ? 0 : (onlyList.indexOf(id) >= 0 ? 2 : 1) }
    function setMode(id, mode) {
        var p = pinnedList.slice(), o = onlyList.slice()
        var pi = p.indexOf(id); if (pi >= 0) p.splice(pi, 1)
        var oi = o.indexOf(id); if (oi >= 0) o.splice(oi, 1)
        if (mode === 0) p.push(id)
        if (mode === 2) o.push(id)
        cfg_pinnedIds = p.join(",")
        cfg_onlyNotifIds = o.join(",")
    }

    QQC2.ComboBox {
        id: panelSizeBox
        Kirigami.FormData.label: page.ru ? "Размер значков на панели:" : "Icon size on the panel:"
        // 0 = Auto (follows the panel height); a saved value not in the list is kept
        readonly property var sizes: {
            var list = [0, 14, 16, 18, 20, 22, 24, 28, 32]
            if (page.cfg_panelIconSize > 0 && list.indexOf(page.cfg_panelIconSize) < 0) {
                list.push(page.cfg_panelIconSize)
                list.sort(function(x, y) { return x - y })
            }
            return list
        }
        model: sizes.map(function(v) { return v === 0 ? (page.ru ? "Авто" : "Auto") : v + " px" })
        currentIndex: Math.max(0, sizes.indexOf(page.cfg_panelIconSize))
        onActivated: page.cfg_panelIconSize = sizes[index]
    }

    QQC2.ComboBox {
        id: popupSizeBox
        Kirigami.FormData.label: page.ru ? "Размер значков в окне трея:" : "Icon size in the popup:"
        readonly property var sizes: {
            var list = [20, 24, 28, 32, 36, 40, 48]
            if (list.indexOf(page.cfg_popupIconSize) < 0) {
                list.push(page.cfg_popupIconSize)
                list.sort(function(x, y) { return x - y })
            }
            return list
        }
        model: sizes.map(function(v) { return v + " px" })
        currentIndex: Math.max(0, sizes.indexOf(page.cfg_popupIconSize))
        onActivated: page.cfg_popupIconSize = sizes[index]
    }

    QQC2.ComboBox {
        id: columnsBox
        Kirigami.FormData.label: page.ru ? "Столбцов в окне трея:" : "Columns in the popup:"
        readonly property var values: [3, 4, 5, 6, 7, 8]
        model: values.map(function(v) { return String(v) })
        currentIndex: Math.max(0, values.indexOf(page.cfg_popupColumns))
        onActivated: page.cfg_popupColumns = values[index]
    }

    QQC2.ComboBox {
        id: spacingBox
        Kirigami.FormData.label: page.ru ? "Расстояние между значками:" : "Space between icons:"
        readonly property var values: [0, 2, 4, 6, 8]
        model: values.map(function(v) { return v + " px" })
        currentIndex: Math.max(0, values.indexOf(page.cfg_itemSpacing))
        onActivated: page.cfg_itemSpacing = values[index]
    }

    QQC2.CheckBox {
        id: attentionBox
        Kirigami.FormData.label: page.ru ? "Поведение:" : "Behaviour:"
        text: page.ru ? "Показывать на панели приложения, которым что-то нужно" : "Show applications that need attention on the panel"
    }
    QQC2.CheckBox {
        id: passiveBox
        text: page.ru ? "Показывать неактивные приложения" : "Also show idle applications"
    }

    Item { Kirigami.FormData.isSection: true }

    ColumnLayout {
        Kirigami.FormData.label: page.ru ? "Значки приложений:" : "Application icons:"
        Kirigami.FormData.labelAlignment: Qt.AlignTop
        spacing: Kirigami.Units.smallSpacing

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 26
            wrapMode: Text.WordWrap
            opacity: 0.7
            text: page.ru ? "Как в Windows: выберите, где показывать значок каждого приложения. Список пополняется сам, когда приложение впервые появляется в трее."
                          : "Like in Windows: choose where each application's icon appears. The list fills up by itself the first time an application shows up in the tray."
        }
        QQC2.Label {
            visible: page.knownList.length === 0
            opacity: 0.7
            text: page.ru ? "Пока ни одно приложение не показывало значок в трее." : "No application has shown a tray icon yet."
        }
        Repeater {
            model: page.knownList
            RowLayout {
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    source: modelData.icon && modelData.icon.length > 0 ? modelData.icon : "application-x-executable"
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: Kirigami.Units.gridUnit * 8
                    elide: Text.ElideRight
                    text: modelData.name
                }
                QQC2.ComboBox {
                    readonly property string appId: modelData.id
                    implicitWidth: Kirigami.Units.gridUnit * 12
                    model: page.ru ? ["Показывать на панели", "Скрытые значки (в трее)", "Только уведомления"]
                                   : ["Show on the panel", "Hidden icons (in the tray)", "Only notifications"]
                    currentIndex: page.modeOf(appId)
                    onActivated: page.setMode(appId, index)
                }
            }
        }
        QQC2.Button {
            visible: page.pinnedList.length > 0
            text: page.ru ? "Убрать всё с панели в трей" : "Move everything from the panel to the tray"
            onClicked: page.cfg_pinnedIds = ""
        }
        QQC2.Button {
            visible: page.knownList.length > 0
            text: page.ru ? "Очистить список" : "Clear the list"
            onClicked: page.cfg_knownApps = "[]"
        }
    }
}
