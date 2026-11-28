import QtQuick 2.15
QtObject {
    property var url: ""
    property var visualParent: null
    property bool visible: false
    signal actionTriggered(var action)
    function open(x, y) { }
}
