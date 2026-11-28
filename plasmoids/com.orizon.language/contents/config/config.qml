import QtQuick 2.15
import org.kde.plasma.configuration 2.0

ConfigModel {
    ConfigCategory {
        name: Qt.locale().name.indexOf("ru") === 0 ? "Язык ввода" : "Input language"
        icon: "input-keyboard"
        source: "configGeneral.qml"
    }
}
