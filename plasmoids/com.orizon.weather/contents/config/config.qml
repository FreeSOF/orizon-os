import QtQuick 2.15
import org.kde.plasma.configuration 2.0

ConfigModel {
    ConfigCategory {
        name: Qt.locale().name.indexOf("ru") === 0 ? "Погода" : "Weather"
        icon: "weather-few-clouds"
        source: "configGeneral.qml"
    }
}
