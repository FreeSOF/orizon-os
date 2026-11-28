import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15
import org.kde.kirigami 2.15 as Kirigami

Kirigami.FormLayout {
    id: page

    readonly property bool ru: Qt.locale().name.indexOf("ru") === 0

    property int cfg_fontSize: 0
    property string cfg_fontFamily: ""
    property alias cfg_fontBold: boldBox.checked
    property string cfg_fontFamilyDefault: ""
    property bool cfg_fontBoldDefault: false
    property alias cfg_alignment: alignBox.currentIndex
    property alias cfg_dateFormat: dateBox.currentIndex
    property alias cfg_customDateFormat: customField.text
    property int cfg_dateFormatDefault: 0
    property string cfg_customDateFormatDefault: "dd.MM.yyyy"
    property alias cfg_showSeconds: secondsBox.checked
    property bool cfg_showSecondsDefault: false
    property int cfg_fontSizeDefault: 0
    property int cfg_alignmentDefault: 2

    QQC2.ComboBox {
        id: sizeBox
        Kirigami.FormData.label: page.ru ? "Размер текста:" : "Text size:"

        // 0 = Auto (follows the panel height); a previously saved value that is
        // not in the preset list is kept in the list so nothing gets lost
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

    QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 16
        wrapMode: Text.WordWrap
        opacity: 0.7
        font: Kirigami.Theme.smallFont
        text: page.ru ? "«Авто» — размер подстраивается под высоту панели."
                      : "“Auto” follows the panel height."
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

    QQC2.ComboBox {
        id: alignBox
        Kirigami.FormData.label: page.ru ? "Расположение текста:" : "Text alignment:"
        model: page.ru ? ["Слева", "По центру", "Справа"]
                       : ["Left", "Center", "Right"]
    }

    QQC2.CheckBox {
        id: secondsBox
        Kirigami.FormData.label: page.ru ? "Время:" : "Time:"
        text: page.ru ? "Показывать секунды" : "Show seconds"
    }

    QQC2.ComboBox {
        id: dateBox
        Kirigami.FormData.label: page.ru ? "Формат даты:" : "Date format:"
        // keep the format list in sync with main.qml (dateFormats)
        readonly property var formats: [
            "", "dd.MM.yy", "yyyy-MM-dd", "d MMM yyyy", "d MMMM yyyy",
            "ddd, d MMM", "dddd, d MMMM", "MM/dd/yyyy"
        ]
        function example(i) {
            var d = new Date()
            if (i === 0) {
                var fmt = Qt.locale().dateFormat(Locale.ShortFormat)
                fmt = fmt.replace(/(^|[^y])yy([^y]|$)/, "$1yyyy$2")
                return Qt.formatDate(d, fmt)
            }
            return Qt.formatDate(d, formats[i])
        }
        model: {
            var list = []
            for (var i = 0; i < formats.length; i++) list.push(example(i))
            list.push(page.ru ? "Не показывать дату" : "Hide the date")
            list.push(page.ru ? "Свой формат…" : "Custom format…")
            return list
        }
    }

    QQC2.TextField {
        id: customField
        visible: dateBox.currentIndex === 9
        Kirigami.FormData.label: page.ru ? "Свой формат:" : "Custom format:"
        placeholderText: "dd.MM.yyyy"
    }

    QQC2.Label {
        visible: dateBox.currentIndex === 9
        Layout.maximumWidth: Kirigami.Units.gridUnit * 18
        wrapMode: Text.WordWrap
        opacity: 0.7
        font: Kirigami.Theme.smallFont
        text: page.ru ? "d, dd — день; ddd, dddd — день недели; M, MM, MMM, MMMM — месяц; yy, yyyy — год."
                      : "d, dd — day; ddd, dddd — weekday; M, MM, MMM, MMMM — month; yy, yyyy — year."
    }
}
