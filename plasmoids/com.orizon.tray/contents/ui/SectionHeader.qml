import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// "Output devices", "Applications", ... — a small caption with a thin line above
ColumnLayout {
    property alias text: caption.text
    Layout.fillWidth: true
    Layout.topMargin: PlasmaCore.Units.smallSpacing
    spacing: PlasmaCore.Units.smallSpacing

    Rectangle {
        Layout.fillWidth: true
        height: 1
        color: PlasmaCore.Theme.textColor
        opacity: 0.15
    }
    PlasmaComponents3.Label {
        id: caption
        opacity: 0.7
    }
}
