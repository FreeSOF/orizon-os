import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15
import org.kde.kirigami 2.15 as Kirigami

Kirigami.FormLayout {
    id: page

    readonly property bool ru: Qt.locale().name.indexOf("ru") === 0

    property alias cfg_showBluetooth: btBox.checked
    property alias cfg_showNetwork: netBox.checked
    property alias cfg_showVolume: volBox.checked
    property alias cfg_showBattery: batBox.checked
    property alias cfg_showUsb: usbBox.checked
    property alias cfg_showQuickShare: qsBox.checked
    property alias cfg_autoHideUsb: autoUsbBox.checked
    property alias cfg_autoHideBluetooth: autoBtBox.checked
    property int cfg_iconSize: 0
    property int cfg_itemSpacing: 2
    property bool cfg_showBluetoothDefault: true
    property bool cfg_showNetworkDefault: true
    property bool cfg_showVolumeDefault: true
    property bool cfg_showBatteryDefault: true
    property bool cfg_showUsbDefault: true
    property bool cfg_showQuickShareDefault: true
    property bool cfg_autoHideUsbDefault: true
    property bool cfg_autoHideBluetoothDefault: true
    property int cfg_iconSizeDefault: 0
    property int cfg_itemSpacingDefault: 2

    QQC2.CheckBox {
        id: btBox
        text: "Bluetooth"
    }
    QQC2.CheckBox {
        id: netBox
        text: page.ru ? "Сеть (интернет)" : "Network (internet)"
    }
    QQC2.CheckBox {
        id: volBox
        text: page.ru ? "Звук" : "Sound"
    }
    QQC2.CheckBox {
        id: batBox
        text: page.ru ? "Батарея (если есть)" : "Battery (if present)"
    }
    QQC2.CheckBox {
        id: usbBox
        text: page.ru ? "USB и накопители" : "USB and drives"
    }
    QQC2.CheckBox {
        id: qsBox
        text: page.ru ? "Quick Share (отправка файлов на телефон)" : "Quick Share (send files to a phone)"
    }

    QQC2.CheckBox {
        id: autoBtBox
        Kirigami.FormData.label: " "
        enabled: btBox.checked
        text: page.ru ? "Скрывать Bluetooth, если нет адаптера" : "Hide Bluetooth when there is no adapter"
    }
    QQC2.CheckBox {
        id: autoUsbBox
        Kirigami.FormData.label: " "
        enabled: usbBox.checked
        text: page.ru ? "Показывать только когда подключён накопитель" : "Show only while a USB drive is plugged in"
    }

    Item { Kirigami.FormData.isSection: true }

    QQC2.ComboBox {
        id: sizeBox
        Kirigami.FormData.label: page.ru ? "Размер значков:" : "Icon size:"

        // 0 = Auto (follows the panel height); a saved value that is not in the
        // preset list is kept in the list so nothing gets lost
        readonly property var sizes: {
            var list = [0, 14, 16, 18, 20, 22, 24, 28, 32]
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
        id: spacingBox
        Kirigami.FormData.label: page.ru ? "Расстояние между значками:" : "Space between icons:"
        readonly property var values: [0, 2, 4, 6, 8, 12, 16]
        model: values.map(function(v) { return v + " px" })
        currentIndex: Math.max(0, values.indexOf(page.cfg_itemSpacing))
        onActivated: page.cfg_itemSpacing = values[index]
    }

    QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 20
        wrapMode: Text.WordWrap
        opacity: 0.7
        font: Kirigami.Theme.smallFont
        text: page.ru ? "«Авто» — размер значков подстраивается под высоту панели. Колесо мыши над значком звука меняет громкость, средняя кнопка — выключает звук; над языком — переключает раскладку. Настройки текста языка — на вкладке «Язык ввода»."
                      : "“Auto” follows the panel height. Mouse wheel over the sound icon changes the volume, middle click mutes; over the language it switches the layout. Language text options are on the “Input language” tab."
    }
}
