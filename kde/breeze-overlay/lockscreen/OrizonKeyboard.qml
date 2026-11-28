import QtQuick 2.15

// ORIZON on-screen keyboard — our own, for the login screen (SDDM) and the lock screen.
// It does not use Qt Virtual Keyboard or any input-method plugin: it types straight into the text field
// `target`, so it works the same on X11 and Wayland and needs nothing to be installed.
//
//   activated       show / hide (set by the Loader of the screen)
//   target          the TextField that gets the characters (password, user name)
//   s               the scale of the screen (1.0 = 1920x1080)
//   enterPressed()  the Enter key: the screen runs its own "accepted" action
Item {
    id: kb
    property bool activated: false
    readonly property bool active: activated
    property Item target: null
    property real s: 1.0
    signal enterPressed()

    property int lang: 0            // 0 = EN, 1 = RU: only the letters on the keys (the system layout is not touched)
    property bool shift: false      // one capital letter
    property bool caps: false       // caps lock
    property bool symbols: false    // numbers and signs

    readonly property int pad: Math.round(12 * s)
    readonly property int gap: Math.max(4, Math.round(6 * s))
    readonly property real kw: Math.floor((width - 2 * pad - 12 * gap) / 13)    // a row is 13 key widths
    readonly property real kh: Math.round(Math.max(34, 46 * s))
    readonly property real fontPx: Math.round(Math.max(15, 22 * s))
    readonly property bool upper: shift || caps

    readonly property var rowsEN: ["1234567890", "qwertyuiop", "asdfghjkl", "zxcvbnm"]
    readonly property var rowsRU: ["1234567890", "йцукенгшщзхъ", "фывапролджэ", "ячсмитьбюё"]
    readonly property var rowsSym: ["1234567890", "!@#$%^&*()", "-_=+[]{};:\\", "'\",.<>/?|`~"]
    readonly property var rows: symbols ? rowsSym : (lang === 0 ? rowsEN : rowsRU)

    visible: activated
    implicitHeight: panel.height + Math.round(10 * s)      // floats a little above the screen edge
    height: implicitHeight

    function typeChar(ch) {
        if (!target) return
        if (target.selectedText.length > 0) target.remove(target.selectionStart, target.selectionEnd)
        target.insert(target.cursorPosition, ch)
        if (shift && !caps) shift = false
    }
    function backspace() {
        if (!target) return
        if (target.selectedText.length > 0) target.remove(target.selectionStart, target.selectionEnd)
        else if (target.cursorPosition > 0) target.remove(target.cursorPosition - 1, target.cursorPosition)
    }
    // shift: one capital letter -> caps lock -> off
    function cycleShift() {
        if (caps) { caps = false; shift = false }
        else if (shift) caps = true
        else shift = true
    }

    Rectangle {
        id: panel
        width: parent.width
        height: col.height + 2 * kb.pad
        radius: Math.round(16 * kb.s)
        color: "#e6101820"
        border.width: 1
        border.color: "#26ffffff"

        // a click between the keys does nothing (and does not reach the screen below)
        MouseArea { anchors.fill: parent }

        Column {
            id: col
            x: kb.pad
            y: kb.pad
            width: kb.width - 2 * kb.pad
            spacing: kb.gap

            // number row and three letter rows
            Repeater {
                model: 4
                Row {
                    id: keyRow
                    property int r: index
                    spacing: kb.gap
                    anchors.horizontalCenter: parent.horizontalCenter

                    OrizonKey {                       // shift: left of the last letter row
                        visible: keyRow.r === 3 && !kb.symbols
                        width: kb.kw * 1.5; height: kb.kh; fontPx: kb.fontPx
                        label: "⇧"
                        highlighted: kb.upper
                        strong: kb.caps
                        onActivated: kb.cycleShift()
                    }
                    Repeater {
                        model: kb.rows[keyRow.r].length
                        OrizonKey {
                            readonly property string ch: kb.rows[keyRow.r].charAt(index)
                            width: kb.kw; height: kb.kh; fontPx: kb.fontPx
                            label: (!kb.symbols && kb.upper && keyRow.r > 0) ? ch.toUpperCase() : ch
                            onActivated: kb.typeChar(label)
                        }
                    }
                    OrizonKey {                       // backspace: right of the last letter row
                        visible: keyRow.r === 3
                        width: kb.kw * 1.5; height: kb.kh; fontPx: kb.fontPx
                        label: "⌫"
                        repeatable: true
                        onActivated: kb.backspace()
                    }
                }
            }

            // bottom row: numbers/letters, language, space, Enter
            Row {
                spacing: kb.gap
                anchors.horizontalCenter: parent.horizontalCenter
                OrizonKey {
                    width: kb.kw * 2; height: kb.kh; fontPx: Math.round(kb.fontPx * 0.8)
                    label: kb.symbols ? "ABC" : "?123"
                    highlighted: kb.symbols
                    onActivated: kb.symbols = !kb.symbols
                }
                OrizonKey {
                    width: kb.kw * 1.5; height: kb.kh; fontPx: Math.round(kb.fontPx * 0.8)
                    label: kb.lang === 0 ? "EN" : "RU"
                    onActivated: { kb.lang = 1 - kb.lang; kb.symbols = false }
                }
                OrizonKey {
                    width: (13 * kb.kw + 12 * kb.gap) - (2 + 1.5 + 2.5) * kb.kw - 3 * kb.gap
                    height: kb.kh; fontPx: kb.fontPx
                    label: ""
                    onActivated: kb.typeChar(" ")
                }
                OrizonKey {
                    width: kb.kw * 2.5; height: kb.kh; fontPx: kb.fontPx
                    label: "↵"
                    onActivated: kb.enterPressed()
                }
            }
        }
    }
}
