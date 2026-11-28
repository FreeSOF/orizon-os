import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// Quick Share: drop files here (or on the tray icon), pick a phone nearby, and they are sent.
// Incoming files are accepted here or from the notification; the history of the session is at the bottom.
Item {
    id: page
    property var tray
    implicitHeight: col.implicitHeight

    readonly property var qs: tray.qs
    readonly property bool hasFiles: tray.qsPending.length > 0

    function deviceIcon(kind) {
        if (kind === "Tablet") return "tablet"
        if (kind === "Laptop") return "computer-laptop"
        if (kind === "Phone") return "smartphone"
        return "smartphone"
    }
    function fileLine(files) {
        if (!files || files.length === 0) return ""
        var names = files.slice(0, 2).join(", ")
        return files.length > 2 ? names + " +" + (files.length - 2) : names
    }

    Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: col.implicitHeight
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: col
            width: flick.width
            spacing: 2

            // ── title and visibility ──
            ColumnLayout {
                Layout.fillWidth: true
                spacing: PlasmaCore.Units.smallSpacing
                // two ways to send: Quick Share (Android) and AirDrop (iPhone, Mac)
                ModeSwitch {
                    Layout.fillWidth: true
                    options: ["Quick Share", "AirDrop"]
                    current: tray.shareMode === "airdrop" ? 1 : 0
                    onPicked: tray.setShareMode(index === 1 ? "airdrop" : "quickshare")
                }
                RowLayout {
                    Layout.fillWidth: true
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        opacity: 0.6
                        font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                        elide: Text.ElideRight
                        text: tray.shareMode === "airdrop"
                              ? tray.t("iPhone, iPad и Mac поблизости", "iPhones, iPads and Macs nearby")
                              : tray.t("Телефоны Android поблизости", "Android phones nearby")
                    }
                    PlasmaComponents3.Switch {
                        visible: tray.shareMode === "quickshare" && tray.qsAvailable
                        text: page.qs.visible ? tray.t("Виден всем", "Visible to everyone") : tray.t("Скрыт", "Hidden")
                        checked: page.qs.visible
                        onToggled: tray.qsSetVisible(checked)
                    }
                    PlasmaComponents3.Switch {
                        visible: tray.shareMode === "airdrop" && tray.ad.available
                        text: tray.ad.receiving ? tray.t("Принимаю", "Receiving") : tray.t("Не принимаю", "Not receiving")
                        checked: tray.ad.receiving
                        onToggled: tray.adSetReceive(checked)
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

            // ── the drop zone (the same for both) ──
            Rectangle {
                id: zone
                visible: (tray.shareMode === "quickshare" && tray.qsAvailable) || (tray.shareMode === "airdrop" && tray.ad.available)
                Layout.fillWidth: true
                Layout.preferredHeight: PlasmaCore.Units.gridUnit * 5.5
                radius: 10
                color: Qt.rgba(PlasmaCore.Theme.textColor.r, PlasmaCore.Theme.textColor.g, PlasmaCore.Theme.textColor.b,
                               drop.containsDrag ? 0.14 : 0.06)
                border.width: 1
                border.color: drop.containsDrag ? PlasmaCore.Theme.highlightColor
                                                : Qt.rgba(PlasmaCore.Theme.textColor.r, PlasmaCore.Theme.textColor.g, PlasmaCore.Theme.textColor.b, 0.25)
                Behavior on color { ColorAnimation { duration: 100 } }

                DropArea {
                    id: drop
                    anchors.fill: parent
                    onEntered: drag.accept(Qt.CopyAction)
                    onDropped: {
                        if (drop.hasUrls) {
                            drop.accept(Qt.CopyAction)
                            tray.qsDropped(drop.urls)
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tray.qsPick()
                }
                ColumnLayout {
                    anchors.centerIn: parent
                    width: parent.width - PlasmaCore.Units.gridUnit * 2
                    spacing: 2
                    PlasmaCore.IconItem {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: PlasmaCore.Units.iconSizes.medium
                        implicitHeight: implicitWidth
                        source: page.hasFiles ? "document-send" : "document-open"
                        opacity: 0.8
                    }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideMiddle
                        font.bold: page.hasFiles
                        text: page.hasFiles
                              ? (tray.qsPending.length === 1 ? tray.qsFileName(tray.qsPending[0])
                                                              : tray.t("Файлов выбрано: ", "Files chosen: ") + tray.qsPending.length)
                              : tray.t("Перетащите файлы сюда или нажмите, чтобы выбрать", "Drop files here or click to choose")
                    }
                    PlasmaComponents3.Label {
                        visible: page.hasFiles
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        opacity: 0.6
                        font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                        text: tray.t("Выберите, кому отправить, ниже", "Now pick who to send them to")
                    }
                }
            }

                        // ── Quick Share ──
            ColumnLayout {
                id: qsCol
                visible: tray.shareMode === "quickshare"
                Layout.fillWidth: true
                spacing: 2

                // ── the service is not running ──
                ColumnLayout {
                    visible: !tray.qsAvailable
                    Layout.fillWidth: true
                    spacing: PlasmaCore.Units.smallSpacing
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        opacity: 0.7
                        text: tray.t("Служба Quick Share не запущена.", "The Quick Share service is not running.")
                    }
                    PlasmaComponents3.Button {
                        text: tray.t("Запустить", "Start")
                        icon.name: "media-playback-start"
                        onClicked: tray.qsStartService()
                    }
                }

                // ── the drop zone ──
            

                // ── devices nearby ──
                PlasmaComponents3.Label {
                    visible: tray.qsAvailable
                    Layout.topMargin: PlasmaCore.Units.largeSpacing
                    Layout.fillWidth: true
                    font.bold: true
                    text: tray.t("Устройства рядом", "Nearby devices")
                }
                PlasmaComponents3.Label {
                    visible: tray.qsAvailable && page.qs.devices.length === 0
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    opacity: 0.7
                    text: tray.t("Ищем… На телефоне откройте «Поделиться → Quick Share» и разрешите обнаружение всем. Телефон и компьютер должны быть в одной сети Wi-Fi.",
                                 "Looking… On the phone open Share → Quick Share and allow everyone to find it. The phone and this computer must be on the same Wi-Fi.")
                }
                Repeater {
                    model: tray.qsAvailable ? page.qs.devices : []
                    PlasmaComponents3.ItemDelegate {
                        Layout.fillWidth: true
                        enabled: page.hasFiles
                        text: modelData.name
                        icon.name: page.deviceIcon(modelData.kind)
                        onClicked: tray.qsSend(modelData.id)
                        PlasmaComponents3.ToolTip {
                            text: page.hasFiles ? tray.t("Отправить сюда", "Send here") : tray.t("Сначала выберите файлы", "Choose files first")
                        }
                    }
                }

                // ── transfers in progress ──
                PlasmaComponents3.Label {
                    visible: page.qs.transfers.length > 0
                    Layout.topMargin: PlasmaCore.Units.largeSpacing
                    Layout.fillWidth: true
                    font.bold: true
                    text: tray.t("Передачи", "Transfers")
                }
                Repeater {
                    model: page.qs.transfers
                    ColumnLayout {
                        id: tr
                        Layout.fillWidth: true
                        spacing: 2
                        readonly property bool waiting: modelData.direction === "in" && modelData.state === "WaitingForUserConsent"
                        RowLayout {
                            Layout.fillWidth: true
                            PlasmaCore.IconItem {
                                implicitWidth: PlasmaCore.Units.iconSizes.small
                                implicitHeight: implicitWidth
                                source: modelData.direction === "in" ? "go-down" : "go-up"
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                PlasmaComponents3.Label {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: (modelData.peer.length > 0 ? modelData.peer : tray.t("Устройство", "Device")) + " · " + tray.qsStateText(modelData.state)
                                }
                                PlasmaComponents3.Label {
                                    Layout.fillWidth: true
                                    elide: Text.ElideMiddle
                                    opacity: 0.6
                                    font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                                    text: page.fileLine(modelData.files) + (modelData.pin.length > 0 ? "  ·  " + tray.t("код ", "code ") + modelData.pin : "")
                                }
                            }
                            PlasmaComponents3.Button {
                                visible: tr.waiting
                                text: tray.t("Принять", "Accept")
                                onClicked: tray.qsAnswer("Accept", modelData.id)
                            }
                            PlasmaComponents3.Button {
                                visible: tr.waiting
                                flat: true
                                text: tray.t("Отклонить", "Decline")
                                onClicked: tray.qsAnswer("Reject", modelData.id)
                            }
                            PlasmaComponents3.ToolButton {
                                visible: !tr.waiting
                                icon.name: "dialog-cancel"
                                onClicked: tray.qsAnswer("Cancel", modelData.id)
                                PlasmaComponents3.ToolTip { text: tray.t("Отменить", "Cancel") }
                            }
                        }
                        PlasmaComponents3.ProgressBar {
                            visible: modelData.state === "ReceivingFiles" || modelData.state === "SendingFiles"
                            Layout.fillWidth: true
                            from: 0
                            to: Math.max(1, modelData.total)
                            value: modelData.done
                            indeterminate: modelData.total <= 0
                        }
                    }
                }

                PlasmaComponents3.Label {
                    visible: tray.qsMessage.length > 0
                    Layout.fillWidth: true
                    Layout.topMargin: PlasmaCore.Units.smallSpacing
                    wrapMode: Text.WordWrap
                    text: tray.qsMessage
                }

                // ── history of this session ──
                PlasmaComponents3.Label {
                    visible: page.qs.history.length > 0
                    Layout.topMargin: PlasmaCore.Units.largeSpacing
                    Layout.fillWidth: true
                    font.bold: true
                    text: tray.t("Недавние", "Recent")
                }
                Repeater {
                    model: page.qs.history.slice(0, 5)
                    RowLayout {
                        Layout.fillWidth: true
                        PlasmaCore.IconItem {
                            implicitWidth: PlasmaCore.Units.iconSizes.small
                            implicitHeight: implicitWidth
                            source: modelData.direction === "in" ? "go-down" : "go-up"
                            opacity: 0.7
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: (modelData.peer.length > 0 ? modelData.peer : tray.t("Устройство", "Device")) + " · " + tray.qsStateText(modelData.state)
                            }
                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                elide: Text.ElideMiddle
                                opacity: 0.6
                                font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                                text: page.fileLine(modelData.files)
                            }
                        }
                    }
                }

                Rectangle {
                    visible: tray.qsAvailable
                    Layout.fillWidth: true
                    Layout.topMargin: PlasmaCore.Units.smallSpacing
                    Layout.bottomMargin: PlasmaCore.Units.smallSpacing
                    height: 1
                    color: PlasmaCore.Theme.textColor
                    opacity: 0.15
                }
                PlasmaComponents3.Button {
                    visible: tray.qsAvailable
                    Layout.fillWidth: true
                    flat: true
                    icon.name: "folder-download"
                    text: tray.t("Открыть папку с полученными файлами", "Open the folder with received files")
                    onClicked: tray.qsOpenDownloads()
                }

            }

            // ── AirDrop ──
            ColumnLayout {
                id: adCol
                visible: tray.shareMode === "airdrop"
                Layout.fillWidth: true
                spacing: PlasmaCore.Units.smallSpacing

                // AirDrop cannot run yet: what exactly is missing
                ColumnLayout {
                    visible: !tray.ad.available
                    Layout.fillWidth: true
                    spacing: PlasmaCore.Units.smallSpacing

                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        font.bold: true
                        text: tray.ad.reason === "not-installed" || tray.ad.reason === "no-owl" ? tray.t("AirDrop ещё не установлен", "AirDrop is not installed yet")
                            : (tray.ad.reason === "no-adapter" ? tray.t("На этом компьютере AirDrop запустить нельзя", "AirDrop cannot run on this computer")
                            : tray.t("AirDrop готов к включению", "AirDrop is ready to be switched on"))
                    }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        opacity: 0.85
                        text: tray.ad.reason === "not-installed" || tray.ad.reason === "no-owl"
                              ? tray.t("Нужно один раз установить компоненты AirDrop.", "The AirDrop components must be installed once.")
                            : (tray.ad.reason === "no-adapter"
                              ? tray.t("AirDrop у Apple работает не по обычной сети, а через особый режим Wi-Fi (AWDL). Для него нужен адаптер Wi-Fi с режимом монитора, а ни один из ваших адаптеров его не поддерживает. Подойдёт недорогой USB-адаптер на чипе Atheros AR9271 или Ralink RT5370.",
                                       "Apple's AirDrop does not use the ordinary network: it uses a special Wi-Fi mode (AWDL). That needs a Wi-Fi adapter with monitor mode, and none of yours supports it. A cheap USB adapter with an Atheros AR9271 or Ralink RT5370 chip will do.")
                            : (tray.ad.reason === "only-online-adapter"
                              ? tray.t("Ваш адаптер поддерживает AWDL, но он единственный и держит интернет. Пока включён AirDrop, этот адаптер не работает как обычный Wi-Fi.",
                                       "Your adapter supports AWDL, but it is the only one and it carries the internet. While AirDrop is on, this adapter does not work as ordinary Wi-Fi.")
                              : tray.t("AWDL ещё не запущен. Нажмите кнопку ниже: свободный адаптер будет отдан под AirDrop.",
                                       "AWDL is not running yet. Press the button below: the free adapter will be given to AirDrop.")))
                    }
                    PlasmaComponents3.Button {
                        visible: tray.ad.reason === "not-installed" || tray.ad.reason === "no-owl"
                        enabled: !tray.adBusy
                        text: tray.adBusy ? tray.t("Устанавливаю…", "Installing…") : tray.t("Установить AirDrop", "Install AirDrop")
                        icon.name: "system-software-install"
                        onClicked: tray.adInstall()
                    }
                    Repeater {
                        model: tray.ad.reason === "need-start" ? tray.ad.free_adapters : []
                        PlasmaComponents3.Button {
                            enabled: !tray.adBusy
                            text: tray.t("Включить AirDrop на ", "Switch AirDrop on for ") + modelData
                            icon.name: "network-wireless"
                            onClicked: tray.adEnable(modelData)
                        }
                    }
                    Repeater {
                        model: tray.ad.reason === "only-online-adapter" ? tray.ad.adapters.filter(function(a) { return a.monitor }) : []
                        PlasmaComponents3.Button {
                            enabled: !tray.adBusy
                            text: tray.t("Всё равно включить на ", "Switch on anyway for ") + modelData.iface + tray.t(" (интернет через него пропадёт)", " (its internet connection will drop)")
                            icon.name: "dialog-warning"
                            onClicked: tray.adEnable(modelData.iface)
                        }
                    }
                }

                // the Apple devices around
                PlasmaComponents3.Label {
                    visible: tray.ad.available
                    Layout.topMargin: PlasmaCore.Units.largeSpacing
                    Layout.fillWidth: true
                    font.bold: true
                    text: tray.t("Устройства Apple рядом", "Apple devices nearby")
                }
                PlasmaComponents3.Label {
                    visible: tray.ad.available && tray.adDevices.length === 0
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    opacity: 0.7
                    text: (tray.adScanning ? tray.t("Ищем… ", "Looking… ") : "") +
                          tray.t("На iPhone или Mac откройте «Пункт управления» → AirDrop и выберите «Для всех» (на 10 минут).",
                                 "On the iPhone or Mac open Control Centre → AirDrop and choose “Everyone” (for 10 minutes).")
                }
                Repeater {
                    model: tray.ad.available ? tray.adDevices : []
                    PlasmaComponents3.ItemDelegate {
                        Layout.fillWidth: true
                        enabled: page.hasFiles && !tray.adSending
                        text: modelData.name
                        icon.name: "smartphone"
                        onClicked: tray.adSend(modelData.id)
                        PlasmaComponents3.ToolTip {
                            text: page.hasFiles ? tray.t("Отправить сюда", "Send here") : tray.t("Сначала выберите файлы", "Choose files first")
                        }
                    }
                }
                PlasmaComponents3.Label {
                    visible: tray.adMessage.length > 0
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: tray.adMessage
                }
                PlasmaComponents3.Label {
                    visible: tray.ad.available && tray.ad.receiving
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    opacity: 0.7
                    font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                    text: tray.t("Принятые файлы сохраняются в папку «Загрузки».", "Received files are saved to the Downloads folder.")
                }
                RowLayout {
                    visible: tray.ad.available
                    Layout.fillWidth: true
                    PlasmaComponents3.Button {
                        Layout.fillWidth: true
                        flat: true
                        icon.name: "folder-download"
                        text: tray.t("Папка с полученными файлами", "Folder with received files")
                        onClicked: tray.adOpenDownloads()
                    }
                    PlasmaComponents3.Button {
                        visible: tray.ad.owl
                        flat: true
                        enabled: !tray.adBusy
                        text: tray.t("Выключить AirDrop", "Switch AirDrop off")
                        onClicked: tray.adDisable()
                    }
                }
            }
        }
    }
}
