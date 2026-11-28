import QtQuick 2.15
Item {
    property string engine
    property var connectedSources: []
    signal newData(string sourceName, var data)
    function connectSource(cmd) {
        var out = ""
        if (cmd.indexOf("apps.py") >= 0) {
            var x = new XMLHttpRequest()
            x.open("GET", "file:///tmp/qt/apps.json", false)
            x.send()
            out = x.responseText
        } else console.log("RUN " + cmd)
        var self = this, cmdCopy = cmd, o = out
        Qt.callLater(function() { self.newData(cmdCopy, { "stdout": o, "stderr": "", "exit code": 0 }) })
    }
    function disconnectSource(cmd) {}
}
