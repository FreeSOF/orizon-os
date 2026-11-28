import QtQuick 2.15
QtObject {
    property var url: ""
    property size size: Qt.size(0, 0)
    readonly property var pixmap: null
    readonly property bool hasPreview: false
    readonly property string iconName: ""
    readonly property size pixmapSize: Qt.size(0, 0)
}
