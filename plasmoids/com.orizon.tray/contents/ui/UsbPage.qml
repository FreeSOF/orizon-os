import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// USB and removable drives: every drive with its volumes (open / mount / unmount), safe removal,
// and the other USB devices that are plugged in (read-only list).
Item {
    id: page
    property var tray
    implicitHeight: col.implicitHeight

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

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                font.bold: true
                text: tray.t("USB и накопители", "USB and drives")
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
                visible: tray.usbDisks.length === 0
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                text: tray.t("Нет подключённых USB-накопителей.", "No USB drives connected.")
            }

            // ── drives ──
            Repeater {
                model: tray.usbDisks

                ColumnLayout {
                    id: driveItem
                    Layout.fillWidth: true
                    Layout.topMargin: PlasmaCore.Units.smallSpacing
                    spacing: 0
                    readonly property var disk: modelData
                    readonly property bool diskBusy: tray.usbBusy === disk.path

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: PlasmaCore.Units.smallSpacing

                        Glyph {
                            Layout.preferredWidth: PlasmaCore.Units.iconSizes.small
                            Layout.preferredHeight: PlasmaCore.Units.iconSizes.small
                            name: "usb"
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                font.bold: true
                                text: driveItem.disk.title
                            }
                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                opacity: 0.6
                                font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                                text: driveItem.diskBusy ? tray.t("Выполняется…", "Working…")
                                      : (driveItem.disk.size + (driveItem.disk.system ? " · " + tray.t("системный диск", "system disk") : ""))
                            }
                        }
                        PlasmaComponents3.Button {
                            visible: !driveItem.disk.system
                            enabled: tray.usbBusy === ""
                            flat: true
                            icon.name: "media-eject"
                            text: tray.t("Извлечь", "Eject")
                            onClicked: tray.usbEject(driveItem.disk)
                        }
                    }

                    PlasmaComponents3.Label {
                        visible: driveItem.disk.volumes.length === 0
                        Layout.fillWidth: true
                        Layout.leftMargin: PlasmaCore.Units.gridUnit * 1.6
                        opacity: 0.6
                        font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                        text: tray.t("Нет доступных разделов", "No usable partitions")
                    }

                    Repeater {
                        model: driveItem.disk.volumes

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: PlasmaCore.Units.gridUnit * 1.6
                            spacing: PlasmaCore.Units.smallSpacing
                            readonly property bool busy: tray.usbBusy === modelData.path || driveItem.diskBusy

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                PlasmaComponents3.Label {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData.name
                                }
                                PlasmaComponents3.Label {
                                    Layout.fillWidth: true
                                    elide: Text.ElideMiddle
                                    opacity: 0.6
                                    font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                                    text: (modelData.mounted ? modelData.mountpoint : tray.t("Не подключён", "Not mounted"))
                                          + (modelData.fstype.length > 0 ? " · " + modelData.fstype : "")
                                          + (modelData.size.length > 0 ? " · " + modelData.size : "")
                                }
                            }
                            PlasmaComponents3.Button {
                                visible: modelData.mounted
                                enabled: !parent.busy
                                flat: true
                                icon.name: "folder-open"
                                text: tray.t("Открыть", "Open")
                                onClicked: tray.usbOpen(modelData)
                            }
                            PlasmaComponents3.Button {
                                visible: !modelData.system && modelData.fstype.length > 0
                                enabled: !parent.busy && tray.usbBusy === ""
                                flat: true
                                text: modelData.mounted ? tray.t("Отключить", "Unmount") : tray.t("Подключить", "Mount")
                                onClicked: modelData.mounted ? tray.usbUnmount(modelData) : tray.usbMount(modelData)
                            }
                        }
                    }
                }
            }

            PlasmaComponents3.Label {
                visible: tray.usbMessage.length > 0
                Layout.fillWidth: true
                Layout.topMargin: PlasmaCore.Units.smallSpacing
                wrapMode: Text.WordWrap
                text: tray.usbMessage
            }

            // ── other USB devices ──
            Rectangle {
                visible: tray.usbOthers.length > 0
                Layout.fillWidth: true
                Layout.topMargin: PlasmaCore.Units.smallSpacing
                Layout.bottomMargin: PlasmaCore.Units.smallSpacing
                height: 1
                color: PlasmaCore.Theme.textColor
                opacity: 0.15
            }
            PlasmaComponents3.Label {
                visible: tray.usbOthers.length > 0
                Layout.fillWidth: true
                font.bold: true
                text: tray.t("Другие USB-устройства", "Other USB devices")
            }
            Repeater {
                model: tray.usbOthers

                RowLayout {
                    Layout.fillWidth: true
                    spacing: PlasmaCore.Units.smallSpacing
                    Glyph {
                        Layout.preferredWidth: PlasmaCore.Units.iconSizes.small * 0.8
                        Layout.preferredHeight: PlasmaCore.Units.iconSizes.small * 0.8
                        name: "usb"
                        opacity: 0.7
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        PlasmaComponents3.Label {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: modelData.name
                        }
                        PlasmaComponents3.Label {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            opacity: 0.6
                            font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                            text: (modelData.vendor.length > 0 ? modelData.vendor + " · " : "") + modelData.id
                        }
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
                icon.name: "drive-removable-media"
                text: tray.t("Открыть папку накопителей…", "Open the drives folder…")
                onClicked: tray.openDevices()
            }
        }
    }
}
