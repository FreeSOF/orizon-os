import QtQuick 2.15
import org.kde.plasma.configuration 2.0

ConfigModel {
    ConfigCategory {
        name: Qt.locale().name.indexOf("ru") === 0 ? "Меню «Пуск»" : "Start menu"
        icon: "start-here-kde"
        source: "configGeneral.qml"
    }
}
