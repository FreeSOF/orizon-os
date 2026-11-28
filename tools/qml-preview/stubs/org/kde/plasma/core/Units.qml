pragma Singleton
import QtQuick 2.15
QtObject {
    property real gridUnit: 18
    property real smallSpacing: 4
    property real largeSpacing: 8
    property var iconSizes: ({ small: 16, smallMedium: 22, medium: 32, large: 48, huge: 64 })
}
