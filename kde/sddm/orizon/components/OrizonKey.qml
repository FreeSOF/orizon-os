import QtQuick 2.15

// One key of the ORIZON on-screen keyboard.
Rectangle {
    id: key
    property string label: ""
    property bool highlighted: false      // shift / caps lock / symbols page is on
    property bool strong: false           // caps lock: brighter than a one-shot shift
    property bool repeatable: false       // a held key repeats (backspace)
    property real fontPx: 20
    signal activated()

    radius: Math.max(5, Math.round(height * 0.18))
    color: highlighted ? (strong ? "#e6ffffff" : "#b3ffffff")
                       : (area.pressed ? "#59ffffff" : (area.containsMouse ? "#40ffffff" : "#2dffffff"))
    border.width: 1
    border.color: "#38ffffff"
    Behavior on color { ColorAnimation { duration: 90 } }

    Text {
        anchors.centerIn: parent
        text: key.label
        color: key.highlighted ? "#0d1117" : "#ffffff"
        font.pixelSize: key.fontPx
        font.weight: Font.DemiBold
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        // a MouseArea does not take the keyboard focus: the text field keeps it
        onPressed: {
            key.activated()
            if (key.repeatable) delayTimer.restart()
        }
        onReleased: { delayTimer.stop(); repeatTimer.stop() }
        onCanceled: { delayTimer.stop(); repeatTimer.stop() }
    }
    Timer { id: delayTimer; interval: 420; onTriggered: repeatTimer.start() }
    Timer { id: repeatTimer; interval: 55; repeat: true; onTriggered: key.activated() }
}
