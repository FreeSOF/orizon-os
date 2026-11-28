import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// Volume mixer: master volume, every output device, every playing application, microphones
Item {
    id: page
    property var tray

    implicitHeight: content.implicitHeight

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: content.implicitHeight
        clip: true
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds

        QQC2.ScrollBar.vertical: QQC2.ScrollBar {}

        ColumnLayout {
            id: content
            width: flick.width - (flick.interactive ? PlasmaCore.Units.largeSpacing : 0)
            spacing: PlasmaCore.Units.smallSpacing

            PlasmaComponents3.Label {
                font.bold: true
                text: tray.t("Звук", "Sound")
            }

            PlasmaComponents3.Label {
                visible: !tray.volAvailable
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                text: tray.t("Звуковое устройство не найдено.", "No sound device found.")
            }

            // master volume (default output device)
            MixerRow {
                visible: tray.volAvailable
                tray: page.tray
                title: tray.t("Общая громкость", "Master volume")
                volume: tray.volume
                muted: tray.muted
                onVolumeSet: tray.queueVolume(value)
                onMuteToggled: tray.toggleMute()
            }

            PlasmaComponents3.Label {
                visible: tray.volAvailable && tray.mixerLoaded && tray.sinks.length === 0
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.6
                text: tray.t("Не удалось получить список устройств (pactl).", "Could not read the device list (pactl).")
                      + (tray.mixerError.length > 0 ? "\n" + tray.mixerError : "")
            }

            // ── output devices ────────────────────────────
            SectionHeader {
                visible: tray.sinks.length > 0
                text: tray.t("Устройства вывода", "Output devices")
            }
            Repeater {
                model: tray.sinks
                MixerRow {
                    tray: page.tray
                    title: modelData.description
                    volume: modelData.volume
                    muted: modelData.muted
                    current: modelData.name === tray.defaultSink
                    selectable: true
                    onSelected: tray.setDefaultSink(modelData.name)
                    onVolumeSet: tray.setMixerVolume("sink", modelData.name, value)
                    onMuteToggled: tray.toggleMixerMute("sink", modelData.name)
                }
            }

            // ── applications ──────────────────────────────
            SectionHeader {
                text: tray.t("Приложения", "Applications")
                visible: tray.volAvailable
            }
            PlasmaComponents3.Label {
                visible: tray.volAvailable && tray.apps.length === 0
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.6
                text: tray.t("Сейчас ни одно приложение не воспроизводит звук.", "No application is playing sound right now.")
            }
            Repeater {
                model: tray.apps
                MixerRow {
                    tray: page.tray
                    title: modelData.name
                    subtitle: modelData.media
                    themeIcon: modelData.icon
                    volume: modelData.volume
                    muted: modelData.muted
                    onVolumeSet: tray.setMixerVolume("app", modelData.index, value)
                    onMuteToggled: tray.toggleMixerMute("app", modelData.index)
                }
            }

            // ── microphones ───────────────────────────────
            SectionHeader {
                visible: tray.sources.length > 0
                text: tray.t("Микрофоны", "Microphones")
            }
            Repeater {
                model: tray.sources
                MixerRow {
                    tray: page.tray
                    title: modelData.description
                    volume: modelData.volume
                    muted: modelData.muted
                    normalGlyph: "microphone"
                    mutedGlyph: "microphone-muted"
                    onVolumeSet: tray.setMixerVolume("source", modelData.name, value)
                    onMuteToggled: tray.toggleMixerMute("source", modelData.name)
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: PlasmaCore.Units.smallSpacing
                height: 1
                color: PlasmaCore.Theme.textColor
                opacity: 0.15
            }
            PlasmaComponents3.Button {
                Layout.fillWidth: true
                flat: true
                icon.name: "configure"
                text: tray.t("Настройки звука…", "Sound settings…")
                onClicked: tray.openKcm("kcm_pulseaudio")
            }
        }
    }
}
