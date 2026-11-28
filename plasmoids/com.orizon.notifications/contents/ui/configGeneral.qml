import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15
import org.kde.kirigami 2.15 as Kirigami

Kirigami.FormLayout {
    id: page

    readonly property bool ru: Qt.locale().name.indexOf("ru") === 0

    property int cfg_iconSize: 0
    property alias cfg_showBadge: badgeBox.checked
    property int cfg_iconSizeDefault: 0
    property bool cfg_showBadgeDefault: true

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

    QQC2.CheckBox {
        id: badgeBox
        Kirigami.FormData.label: page.ru ? "Счётчик:" : "Counter:"
        text: page.ru ? "Показывать число непрочитанных" : "Show the number of unread notifications"
    }

    QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 18
        wrapMode: Text.WordWrap
        opacity: 0.7
        font: Kirigami.Theme.smallFont
        text: page.ru ? "Нажатие открывает центр уведомлений, средняя кнопка мыши включает и выключает режим «Не беспокоить»."
                      : "Click opens the notification centre, middle click toggles Do not disturb."
    }
}
