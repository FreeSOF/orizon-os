import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

ColumnLayout {
    id: page
    property var tray
    spacing: 2

    PlasmaComponents3.Label {
        font.bold: true
        text: tray.t("Батарея", "Battery")
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: PlasmaCore.Units.smallSpacing
        Layout.bottomMargin: PlasmaCore.Units.smallSpacing
        height: 1
        color: PlasmaCore.Theme.textColor
        opacity: 0.15
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: PlasmaCore.Units.largeSpacing

        Glyph {
            Layout.preferredWidth: PlasmaCore.Units.gridUnit * 3
            Layout.preferredHeight: PlasmaCore.Units.gridUnit * 3
            name: tray.batIconName()
        }
        ColumnLayout {
            spacing: 0
            PlasmaComponents3.Label {
                font.pixelSize: PlasmaCore.Units.gridUnit * 2.2
                text: tray.batPercent + "%"
            }
            PlasmaComponents3.Label {
                opacity: 0.75
                text: tray.batStateText()
            }
        }
    }

    PlasmaComponents3.Label {
        visible: tray.batDetail().length > 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        opacity: 0.75
        text: tray.batDetail()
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
        text: tray.t("Параметры электропитания…", "Power settings…")
        onClicked: tray.openKcm("kcm_powerdevilprofilesconfig")
    }
}
