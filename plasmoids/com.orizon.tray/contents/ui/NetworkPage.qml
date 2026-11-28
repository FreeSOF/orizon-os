import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3
import "parse.js" as Parse

ColumnLayout {
    id: page
    property var tray
    property string askSsid: ""
    spacing: 2

    readonly property bool hasWifi: tray.netWifi !== null

    PlasmaComponents3.Label {
        font.bold: true
        text: tray.t("Сеть", "Network")
    }
    PlasmaComponents3.Label {
        Layout.fillWidth: true
        elide: Text.ElideRight
        opacity: 0.7
        text: tray.netTitle()
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: PlasmaCore.Units.smallSpacing
        Layout.bottomMargin: PlasmaCore.Units.smallSpacing
        height: 1
        color: PlasmaCore.Theme.textColor
        opacity: 0.15
    }

    // wired connection
    RowLayout {
        Layout.fillWidth: true
        visible: tray.netEth !== null && tray.netEth.state === "connected"
        spacing: PlasmaCore.Units.smallSpacing
        Glyph {
            Layout.preferredWidth: PlasmaCore.Units.iconSizes.small
            Layout.preferredHeight: PlasmaCore.Units.iconSizes.small
            name: "network-ethernet"
        }
        PlasmaComponents3.Label {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: tray.netEth ? (tray.t("Кабель", "Wired") + " — " + tray.netEth.connection) : ""
        }
    }

    // Wi-Fi switch
    RowLayout {
        Layout.fillWidth: true
        visible: page.hasWifi
        PlasmaComponents3.Label {
            Layout.fillWidth: true
            text: "Wi-Fi"
        }
        PlasmaComponents3.Switch {
            checked: tray.wifiRadio === true
            onToggled: tray.setWifi(checked)
        }
    }
    PlasmaComponents3.Label {
        visible: !page.hasWifi
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        opacity: 0.7
        text: tray.t("Wi-Fi адаптер не найден.", "No Wi-Fi adapter found.")
    }

    // list of networks
    ListView {
        id: list
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, PlasmaCore.Units.gridUnit * 14)
        visible: page.hasWifi && tray.wifiRadio === true && count > 0
        clip: true
        interactive: contentHeight > height
        model: tray.wifiList
        spacing: 1

        delegate: Item {
            width: list.width
            height: PlasmaCore.Units.gridUnit * 2.4
            readonly property bool busy: tray.netBusy === modelData.ssid

            Rectangle {
                anchors.fill: parent
                radius: 6
                color: PlasmaCore.Theme.highlightColor
                opacity: modelData.inUse ? 0.26 : (rowArea.containsMouse ? 0.14 : 0.0)
            }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: PlasmaCore.Units.largeSpacing
                anchors.rightMargin: PlasmaCore.Units.largeSpacing
                spacing: PlasmaCore.Units.smallSpacing

                Glyph {
                    Layout.preferredWidth: PlasmaCore.Units.iconSizes.small
                    Layout.preferredHeight: PlasmaCore.Units.iconSizes.small
                    name: "network-wifi-" + Parse.signalLevel(modelData.signal)
                }
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.bold: modelData.inUse
                    text: modelData.ssid
                }
                PlasmaComponents3.Label {
                    visible: busy || modelData.inUse
                    opacity: 0.65
                    text: busy ? tray.t("Подключение…", "Connecting…") : tray.t("Подключено", "Connected")
                }
                Glyph {
                    visible: modelData.secured
                    opacity: 0.7
                    Layout.preferredWidth: PlasmaCore.Units.iconSizes.small * 0.8
                    Layout.preferredHeight: PlasmaCore.Units.iconSizes.small * 0.8
                    name: "lock"
                }
            }
            MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    if (modelData.inUse) {
                        tray.disconnectWifi()
                    } else if (modelData.secured && tray.savedWifi.indexOf(modelData.ssid) < 0) {
                        page.askSsid = modelData.ssid
                        passField.text = ""
                        passField.forceActiveFocus()
                    } else {
                        page.askSsid = ""
                        tray.connectWifi(modelData.ssid, "")
                    }
                }
            }
        }
    }

    PlasmaComponents3.Label {
        visible: page.hasWifi && tray.wifiRadio === true && list.count === 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        opacity: 0.7
        text: tray.t("Сети не найдены. Идёт поиск…", "No networks found. Scanning…")
    }

    // password prompt for a new secured network
    ColumnLayout {
        Layout.fillWidth: true
        visible: page.askSsid.length > 0
        spacing: PlasmaCore.Units.smallSpacing

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: tray.t("Пароль для «", "Password for “") + page.askSsid + tray.t("»", "”")
        }
        PlasmaComponents3.TextField {
            id: passField
            Layout.fillWidth: true
            echoMode: TextInput.Password
            placeholderText: tray.t("Пароль", "Password")
            onAccepted: connectBtn.clicked()
        }
        RowLayout {
            Layout.fillWidth: true
            PlasmaComponents3.Button {
                id: connectBtn
                Layout.fillWidth: true
                text: tray.t("Подключиться", "Connect")
                enabled: passField.text.length >= 8 || passField.text.length === 0
                onClicked: {
                    var ssid = page.askSsid
                    page.askSsid = ""
                    tray.connectWifi(ssid, passField.text)
                    passField.text = ""
                }
            }
            PlasmaComponents3.Button {
                text: tray.t("Отмена", "Cancel")
                onClicked: { page.askSsid = ""; passField.text = "" }
            }
        }
    }

    PlasmaComponents3.Label {
        visible: tray.netMessage.length > 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        color: PlasmaCore.Theme.negativeTextColor
        text: tray.netMessage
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
        text: tray.t("Настройки сети…", "Network settings…")
        onClicked: tray.openKcm("kcm_networkmanagement")
    }
}
