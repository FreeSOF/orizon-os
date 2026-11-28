import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15
import org.kde.kirigami 2.15 as Kirigami

Kirigami.FormLayout {
    id: page

    readonly property bool ru: Qt.locale().name.indexOf("ru") === 0

    property alias cfg_displayMode: modeBox.currentIndex
    property alias cfg_design: designBox.currentIndex
    property alias cfg_customLabel: labelField.text
    property int cfg_iconSize: 28
    property string cfg_engine: "google"
    property alias cfg_searchFiles: filesBox.checked
    property string cfg_recent: "[]"
    property alias cfg_fieldWidth: widthSpin.value
    property int cfg_displayModeDefault: 0
    property int cfg_designDefault: 0
    property string cfg_customLabelDefault: ""
    property int cfg_iconSizeDefault: 28
    property string cfg_engineDefault: "google"
    property bool cfg_searchFilesDefault: true
    property string cfg_recentDefault: "[]"
    property int cfg_fieldWidthDefault: 190

    QQC2.ComboBox {
        id: modeBox
        Kirigami.FormData.label: page.ru ? "Вид:" : "Appearance:"
        model: page.ru ? ["Только значок поиска", "Значок и метка поиска", "Поле поиска"]
                       : ["Search icon only", "Icon and search label", "Search box"]
    }

    QQC2.ComboBox {
        id: designBox
        Kirigami.FormData.label: page.ru ? "Дизайн:" : "Design:"
        model: ["Windows 11", "Windows 10"]
    }

    QQC2.ComboBox {
        id: sizeBox
        Kirigami.FormData.label: page.ru ? "Размер значка:" : "Icon size:"
        // 0 = Auto (follows the panel thickness); a saved value that is not in the preset list is kept
        readonly property var sizes: {
            var list = [0, 14, 16, 18, 20, 22, 24, 28, 32]
            if (page.cfg_iconSize > 0 && list.indexOf(page.cfg_iconSize) < 0) {
                list.push(page.cfg_iconSize)
                list.sort(function(x, y) { return x - y })
            }
            return list
        }
        model: sizes.map(function(v) { return v === 0 ? (page.ru ? "Авто" : "Auto") : v + " px" })
        currentIndex: Math.max(0, sizes.indexOf(page.cfg_iconSize))
        onActivated: page.cfg_iconSize = sizes[index]
    }

    QQC2.TextField {
        id: labelField
        Kirigami.FormData.label: page.ru ? "Текст метки:" : "Label text:"
        visible: modeBox.currentIndex !== 0
        implicitWidth: Kirigami.Units.gridUnit * 14
        placeholderText: page.ru ? "Авто" : "Auto"
    }

    QQC2.SpinBox {
        id: widthSpin
        Kirigami.FormData.label: page.ru ? "Ширина поля, px:" : "Box width, px:"
        visible: modeBox.currentIndex === 2
        from: 120
        to: 600
        stepSize: 10
        editable: true
    }

    QQC2.ComboBox {
        id: engineBox
        Kirigami.FormData.label: page.ru ? "Поисковик:" : "Search engine:"
        readonly property var ids: ["google", "yandex", "yahoo", "ecosia", "ddg", "mailru", "perplexity", "bing", "yep", "brave", "qwant"]
        model: ["Google", page.ru ? "Яндекс" : "Yandex", "Yahoo", "Ecosia", "DuckDuckGo", "Mail.ru", "Perplexity", "Bing", "Yep", "Brave Search", "Qwant"]
        currentIndex: Math.max(0, ids.indexOf(page.cfg_engine))
        onActivated: page.cfg_engine = ids[index]
    }
    QQC2.CheckBox {
        id: filesBox
        Kirigami.FormData.label: page.ru ? "Файлы:" : "Files:"
        text: page.ru ? "Искать файлы" : "Search files"
    }
    QQC2.Button {
        text: page.ru ? "Очистить историю поиска" : "Clear search history"
        onClicked: page.cfg_recent = "[]"
    }

    QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 18
        wrapMode: Text.WordWrap
        opacity: 0.7
        font: Kirigami.Theme.smallFont
        text: page.ru ? "Нажатие (или Win+S) открывает окно поиска рядом с панелью. На вертикальной панели всегда показывается только значок."
                      : "Clicking (or Win+S) opens the search window next to the panel. On a vertical panel only the icon is shown."
    }
}
