pragma Singleton
import QtQuick 2.15
QtObject {
    property bool dragActive: false
    property size dragPixmapSize: Qt.size(0, 0)
    function isDrag(oldX, oldY, newX, newY) { return false }
    function startDrag(item, url, pixmap) { }
}
