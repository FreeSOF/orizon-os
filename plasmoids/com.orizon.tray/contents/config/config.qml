import QtQuick 2.15
import org.kde.plasma.configuration 2.0

ConfigModel {
    ConfigCategory {
        name: Qt.locale().name.indexOf("ru") === 0 ? "Значки лотка" : "Tray icons"
        icon: "preferences-system-network"
        source: "configIcons.qml"
    }
}
