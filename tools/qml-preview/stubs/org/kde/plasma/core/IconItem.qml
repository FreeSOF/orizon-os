import QtQuick 2.15
Rectangle {
    property var source
    implicitWidth: 32; implicitHeight: 32
    radius: width * 0.2
    color: Qt.hsla((String(source).length * 37 % 100) / 100, 0.55, 0.55, 1)
}
