import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15
import org.kde.kirigami 2.15 as Kirigami

Kirigami.FormLayout {
    id: page

    readonly property bool ru: Qt.locale().name.indexOf("ru") === 0

    property alias cfg_city: cityField.text
    property int cfg_fontSize: 0
    property int cfg_iconSize: 0
    property int cfg_iconSizeDefault: 0
    property string cfg_fontFamily: ""
    property alias cfg_fontBold: boldBox.checked
    property int cfg_fontSizeDefault: 0
    property string cfg_fontFamilyDefault: ""
    property bool cfg_fontBoldDefault: false
    property alias cfg_units: unitsBox.currentIndex
    property int cfg_updateMinutes: 5
    property alias cfg_showCondition: conditionBox.checked
    property string cfg_cityDefault: ""
    property int cfg_unitsDefault: 0
    property int cfg_updateMinutesDefault: 5
    property bool cfg_showConditionDefault: true

    QQC2.TextField {
        id: cityField
        Kirigami.FormData.label: page.ru ? "Город:" : "City:"
        placeholderText: page.ru ? "Определить автоматически" : "Detect automatically"
    }

    QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 18
        wrapMode: Text.WordWrap
        opacity: 0.7
        font: Kirigami.Theme.smallFont
        text: page.ru ? "Оставьте пустым, чтобы определить местоположение по IP. Или введите название города, например: Москва."
                      : "Leave empty to detect the location by IP, or type a city name, e.g. London."
    }

    QQC2.ComboBox {
        id: unitsBox
        Kirigami.FormData.label: page.ru ? "Единицы:" : "Units:"
        model: page.ru ? ["Градусы Цельсия (°C)", "Градусы Фаренгейта (°F)"]
                       : ["Celsius (°C)", "Fahrenheit (°F)"]
    }

    QQC2.ComboBox {
        id: intervalBox
        Kirigami.FormData.label: page.ru ? "Обновлять каждые:" : "Update every:"
        readonly property var values: [5, 15, 30, 60, 120]
        model: values.map(function(v) {
            return v < 60 ? v + (page.ru ? " мин" : " min")
                          : (v / 60) + (page.ru ? " ч" : " h")
        })
        currentIndex: Math.max(0, values.indexOf(page.cfg_updateMinutes))
        onActivated: page.cfg_updateMinutes = values[index]
    }

    QQC2.CheckBox {
        id: conditionBox
        Kirigami.FormData.label: page.ru ? "На панели:" : "On the panel:"
        text: page.ru ? "Показывать описание погоды" : "Show the condition text"
    }

    // ── Appearance ─────────────────────────────────────────
    QQC2.ComboBox {
        id: sizeBox
        Kirigami.FormData.label: page.ru ? "Размер текста:" : "Text size:"

        // 0 = Auto (follows the panel height); a saved value that is not in the
        // preset list is kept in the list so nothing gets lost
        readonly property var sizes: {
            var list = [0, 10, 11, 12, 13, 14, 15, 16, 18, 20, 22, 24]
            if (page.cfg_fontSize > 0 && list.indexOf(page.cfg_fontSize) < 0) {
                list.push(page.cfg_fontSize)
                list.sort(function(x, y) { return x - y })
            }
            return list
        }
        model: sizes.map(function(v) {
            return v === 0 ? (page.ru ? "Авто" : "Auto") : v + " px"
        })
        currentIndex: Math.max(0, sizes.indexOf(page.cfg_fontSize))
        onActivated: page.cfg_fontSize = sizes[index]
    }

    QQC2.ComboBox {
        id: iconBox
        Kirigami.FormData.label: page.ru ? "Размер иконки:" : "Icon size:"

        // 0 = Auto (follows the panel height); a saved value that is not in the
        // preset list is kept in the list so nothing gets lost
        readonly property var sizes: {
            var list = [0, 16, 20, 24, 28, 32, 36, 40, 48]
            if (page.cfg_iconSize > 0 && list.indexOf(page.cfg_iconSize) < 0) {
                list.push(page.cfg_iconSize)
                list.sort(function(x, y) { return x - y })
            }
            return list
        }
        model: sizes.map(function(v) {
            return v === 0 ? (page.ru ? "Авто" : "Auto") : v + " px"
        })
        currentIndex: Math.max(0, sizes.indexOf(page.cfg_iconSize))
        onActivated: page.cfg_iconSize = sizes[index]
    }

    QQC2.ComboBox {
        id: fontBox
        Kirigami.FormData.label: page.ru ? "Шрифт:" : "Font:"
        editable: true
        implicitWidth: Kirigami.Units.gridUnit * 14

        readonly property string systemLabel: page.ru ? "Системный" : "System default"
        readonly property var families: {
            var list = []
            if (typeof Qt.fontFamilies === "function") {
                list = Qt.fontFamilies()
            } else {
                list = ["Noto Sans", "Ubuntu", "DejaVu Sans", "Liberation Sans", "Roboto", "Open Sans"]
            }
            return [systemLabel].concat(list)
        }
        model: families

        function sync() {
            editText = page.cfg_fontFamily.length > 0 ? page.cfg_fontFamily : systemLabel
        }
        function commit(text) {
            var t = text.trim()
            page.cfg_fontFamily = (t.length === 0 || t === systemLabel) ? "" : t
        }
        Component.onCompleted: sync()
        onActivated: commit(index === 0 ? "" : families[index])
        onAccepted: commit(editText)
        onEditTextChanged: if (activeFocus) commit(editText)
        Connections {
            target: page
            function onCfg_fontFamilyChanged() {
                if (!fontBox.activeFocus) fontBox.sync()
            }
        }
    }

    QQC2.CheckBox {
        id: boldBox
        text: page.ru ? "Жирный шрифт" : "Bold"
    }

    QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 16
        wrapMode: Text.WordWrap
        opacity: 0.7
        font: Kirigami.Theme.smallFont
        text: page.ru ? "Название шрифта можно выбрать из списка или ввести вручную. «Авто» — размер подстраивается под высоту панели."
                      : "Pick a font from the list or type its name. “Auto” follows the panel height."
    }
}
