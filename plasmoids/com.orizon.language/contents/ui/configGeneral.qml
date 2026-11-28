import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15
import org.kde.kirigami 2.15 as Kirigami

Kirigami.FormLayout {
    id: page

    readonly property bool ru: Qt.locale().name.indexOf("ru") === 0

    property int cfg_fontSize: 0
    property int cfg_codeLength: 3
    property int cfg_codeLengthDefault: 3
    property string cfg_fontFamily: ""
    property alias cfg_fontBold: boldBox.checked
    property alias cfg_showSecondLine: secondBox.checked
    property int cfg_fontSizeDefault: 0
    property string cfg_fontFamilyDefault: ""
    property bool cfg_fontBoldDefault: false
    property bool cfg_showSecondLineDefault: false

    QQC2.ComboBox {
        id: lengthBox
        Kirigami.FormData.label: page.ru ? "Код языка:" : "Language code:"
        readonly property var values: [3, 2]
        model: page.ru ? ["3 буквы (РУС / ENG)", "2 буквы (RU / EN)"]
                       : ["3 letters (РУС / ENG)", "2 letters (RU / EN)"]
        currentIndex: Math.max(0, values.indexOf(page.cfg_codeLength))
        onActivated: page.cfg_codeLength = values[index]
    }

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

    QQC2.CheckBox {
        id: secondBox
        Kirigami.FormData.label: page.ru ? "На панели:" : "On the panel:"
        text: page.ru ? "Вторая строка с кодом раскладки (RU / US)" : "Second line with the layout code (RU / US)"
    }

    QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 18
        wrapMode: Text.WordWrap
        opacity: 0.7
        font: Kirigami.Theme.smallFont
        text: page.ru ? "Раскладки добавляются в «Параметры системы → Устройства ввода → Клавиатура → Раскладки»."
                      : "Add layouts in System Settings → Input Devices → Keyboard → Layouts."
    }
}
