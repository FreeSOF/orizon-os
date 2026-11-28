pragma Singleton
import QtQuick 2.15
QtObject {
    property color textColor: "#202020"
    property color backgroundColor: "#f0f0f0"
    property color highlightColor: "#3daee9"
    property color highlightedTextColor: "#ffffff"
    property color viewBackgroundColor: "#ffffff"
    property color viewTextColor: "#202020"
    property var smallestFont: ({ pixelSize: 10 })
}
