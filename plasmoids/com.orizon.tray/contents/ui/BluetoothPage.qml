import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

ColumnLayout {
    id: page
    property var tray
    spacing: 2

    RowLayout {
        Layout.fillWidth: true
        PlasmaComponents3.Label {
            Layout.fillWidth: true
            font.bold: true
            text: "Bluetooth"
        }
        PlasmaComponents3.Switch {
            visible: tray.btAvailable
            checked: tray.btPowered
            onToggled: tray.setBtPower(checked)
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: PlasmaCore.Units.smallSpacing
        Layout.bottomMargin: PlasmaCore.Units.smallSpacing
        height: 1
        color: PlasmaCore.Theme.textColor
        opacity: 0.15
    }

    PlasmaComponents3.Label {
        visible: !tray.btAvailable
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        opacity: 0.7
        text: tray.t("Bluetooth-адаптер не найден.", "No Bluetooth adapter found.")
    }
    PlasmaComponents3.Label {
        visible: tray.btAvailable && !tray.btPowered
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        opacity: 0.7
        text: tray.t("Bluetooth выключен.", "Bluetooth is off.")
    }
    PlasmaComponents3.Label {
        visible: tray.btAvailable && tray.btPowered && tray.btPaired.length === 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        opacity: 0.7
        text: tray.t("Нет сопряжённых устройств. Добавьте устройство в настройках Bluetooth.",
                     "No paired devices. Add one in the Bluetooth settings.")
    }

    Repeater {
        model: tray.btAvailable && tray.btPowered ? tray.btPaired : []

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: PlasmaCore.Units.gridUnit * 2.6
            readonly property bool busy: tray.btBusy === modelData.mac

            Rectangle {
                anchors.fill: parent
                radius: 6
                color: PlasmaCore.Theme.highlightColor
                opacity: modelData.connected ? 0.26 : (devArea.containsMouse ? 0.14 : 0.0)
            }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: PlasmaCore.Units.largeSpacing
                anchors.rightMargin: PlasmaCore.Units.largeSpacing
                spacing: PlasmaCore.Units.smallSpacing

                Glyph {
                    Layout.preferredWidth: PlasmaCore.Units.iconSizes.small
                    Layout.preferredHeight: PlasmaCore.Units.iconSizes.small
                    name: modelData.connected ? "bluetooth-connected" : "bluetooth"
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        font.bold: modelData.connected
                        text: modelData.name
                    }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        opacity: 0.6
                        font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                        text: busy ? tray.t("Подключение…", "Working…")
                                   : (modelData.connected ? tray.t("Подключено", "Connected")
                                                          : tray.t("Не подключено", "Not connected"))
                    }
                }
            }
            MouseArea {
                id: devArea
                anchors.fill: parent
                hoverEnabled: true
                enabled: !busy
                onClicked: tray.toggleBtDevice(modelData)
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: PlasmaCore.Units.smallSpacing
        Layout.bottomMargin: PlasmaCore.Units.smallSpacing
        height: 1
        color: PlasmaCore.Theme.textColor
        opacity: 0.15
    }
    PlasmaComponents3.Button {
        Layout.fillWidth: true
        flat: true
        icon.name: "configure"
        text: tray.t("Настройки Bluetooth…", "Bluetooth settings…")
        onClicked: tray.openKcm("kcm_bluetooth")
    }
}
