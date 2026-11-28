import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// ORIZON Language — Windows-style input language indicator.
// Shows the current keyboard layout (РУС / ENG, with RU / US below), click opens
// a list to switch, mouse wheel cycles through the layouts. Talks to KDE's
// keyboard daemon (org.kde.keyboard) over D-Bus.
Item {
    id: root

    readonly property bool ru: Qt.locale().name.indexOf("ru") === 0

    property int current: 0
    property var layouts: []            // [{code, variant, display}]
    property int pollCount: 0

    readonly property string fontFamily: plasmoid.configuration.fontFamily.length > 0
                                         ? plasmoid.configuration.fontFamily
                                         : PlasmaCore.Theme.defaultFont.family
    readonly property bool fontBold: plasmoid.configuration.fontBold

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    Plasmoid.preferredRepresentation: Plasmoid.compactRepresentation
    Plasmoid.icon: "input-keyboard"
    Plasmoid.toolTipMainText: layouts.length > current ? nativeName(layouts[current]) : (ru ? "Язык ввода" : "Input language")
    Plasmoid.toolTipSubText: layouts.length > current ? layouts[current].display : ""

    // ── names ──────────────────────────────────────────────
    // Windows-style three-letter codes / native names for the common layouts
    readonly property var shortCodes: ({
        "ru": "РУС", "us": "ENG", "gb": "ENG", "ua": "УКР", "by": "БЕЛ", "kz": "КАЗ",
        "de": "DEU", "fr": "FRA", "es": "ESP", "it": "ITA", "pt": "POR", "pl": "POL",
        "cz": "CES", "tr": "TUR", "jp": "JPN", "cn": "CHN", "kr": "KOR", "il": "HEB",
        "ara": "ARA", "gr": "ELL", "nl": "NLD", "se": "SWE", "fi": "FIN", "no": "NOR",
        "dk": "DAN", "hu": "HUN", "ro": "RON", "bg": "БЪЛ", "rs": "SRP", "ge": "KAT", "am": "HYE"
    })
    readonly property var nativeNames: ({
        "ru": "Русский", "us": "English (US)", "gb": "English (UK)", "ua": "Українська",
        "by": "Беларуская", "kz": "Қазақ", "de": "Deutsch", "fr": "Français", "es": "Español",
        "it": "Italiano", "pt": "Português", "pl": "Polski", "cz": "Čeština", "tr": "Türkçe",
        "jp": "日本語", "cn": "中文", "kr": "한국어", "il": "עברית", "ara": "العربية",
        "gr": "Ελληνικά", "nl": "Nederlands", "se": "Svenska", "fi": "Suomi", "no": "Norsk",
        "dk": "Dansk", "hu": "Magyar", "ro": "Română", "bg": "Български", "rs": "Српски",
        "ge": "ქართული", "am": "Հայերեն"
    })

    // Two-letter (ISO language) codes; anything not listed uses the layout code itself
    readonly property var twoLetterCodes: ({
        "us": "EN", "gb": "EN", "jp": "JA", "cn": "ZH", "kr": "KO", "il": "HE",
        "gr": "EL", "se": "SV", "dk": "DA", "cz": "CS", "ara": "AR"
    })
    readonly property int codeLength: plasmoid.configuration.codeLength === 2 ? 2 : 3

    function shortCode(l) {
        if (codeLength === 2) {
            var t = twoLetterCodes[l.code]
            return t !== undefined ? t : l.code.toUpperCase().substring(0, 2)
        }
        var c = shortCodes[l.code]
        return c !== undefined ? c : l.code.toUpperCase()
    }
    function secondCode(l) {
        return l.code === "gb" ? "UK" : l.code.toUpperCase()
    }
    function nativeName(l) {
        var n = nativeNames[l.code]
        if (n === undefined) return l.display
        // "English (US)" already carries its variant; for others append a real variant name
        return (l.variant.length > 0 && l.code !== "us" && l.code !== "gb")
               ? n + " (" + l.variant + ")" : n
    }

    // ── D-Bus through the "executable" data engine ─────────
    readonly property string dbusCall: "dbus-send --session --print-reply --dest=org.kde.keyboard /Layouts org.kde.KeyboardLayouts."
    readonly property string cmdGet: dbusCall + "getLayout"
    readonly property string cmdList: dbusCall + "getLayoutsList"

    PlasmaCore.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: {
            root.handle(sourceName, data["stdout"] || "")
            disconnectSource(sourceName)
        }
        function run(cmd) {
            connectSource(cmd)
        }
    }

    function handle(cmd, out) {
        if (cmd === cmdGet) {
            var m = /uint32 (\d+)/.exec(out)
            if (m) {
                var idx = parseInt(m[1])
                if (idx !== current) current = idx
                if (idx >= layouts.length) exec.run(cmdList)       // list is stale
            }
        } else if (cmd === cmdList) {
            var strs = []
            var re = /string "([^"]*)"/g
            var mm
            while ((mm = re.exec(out)) !== null) strs.push(mm[1])
            var list = []
            for (var i = 0; i + 2 < strs.length; i += 3) {
                list.push({ code: strs[i], variant: strs[i + 1], display: strs[i + 2] })
            }
            if (list.length > 0) layouts = list
        }
    }

    function setLayout(i) {
        exec.run("dbus-send --session --type=method_call --dest=org.kde.keyboard /Layouts org.kde.KeyboardLayouts.setLayout uint32:" + i)
        current = i                                                   // instant feedback
    }
    function cycle(delta) {
        if (layouts.length < 2) return
        setLayout((current + delta + layouts.length) % layouts.length)
    }

    Component.onCompleted: {
        exec.run(cmdList)
        exec.run(cmdGet)
    }
    // Layout can also be changed with Alt+Shift etc., so poll lightly
    Timer {
        interval: 700
        running: true
        repeat: true
        onTriggered: {
            exec.run(root.cmdGet)
            root.pollCount++
            if (root.pollCount % 30 === 0) exec.run(root.cmdList)    // pick up layout list changes
        }
    }

    // ── Taskbar representation ─────────────────────────────
    Plasmoid.compactRepresentation: Item {

        // The Plasma shell draws a frame (a "tab" with a coloured line) round an opened widget. ORIZON does not want it:
        // the shell exposes it as `expandedFeedback` of the applet, so it is hidden from here.
        Item {
            id: noShellFrame
            visible: false
            function hide() {
                var p = noShellFrame.parent ? noShellFrame.parent.parent : null
                while (p) {
                    if (p.expandedFeedback) { p.expandedFeedback.opacity = 0; p.expandedFeedback.visible = false; return }
                    p = p.parent
                }
            }
            Connections { target: noShellFrame.parent; function onParentChanged() { noShellFrame.hide() } }
            Timer { interval: 300; running: true; repeat: true; property int n: 0; onTriggered: { noShellFrame.hide(); if (++n > 10) stop() } }
            Component.onCompleted: hide()
        }
        id: compact

        readonly property int cfgSize: plasmoid.configuration.fontSize
        // vertical: the code ("РУС") must fit the panel width
        readonly property int fitPx: Math.max(9, Math.floor((width - 8) / 2.7))
        readonly property int fontPx: root.vertical
                                      ? (cfgSize > 0 ? Math.min(cfgSize, fitPx) : Math.min(14, fitPx))
                                      : (cfgSize > 0 ? cfgSize : (height < 36 ? Math.max(10, Math.round(height * 0.3333)) : 12))
        readonly property bool two: plasmoid.configuration.showSecondLine
        readonly property var cur: root.layouts.length > root.current ? root.layouts[root.current] : null
        readonly property string codeTop: cur ? root.shortCode(cur) : "—"
        readonly property string codeBottom: cur ? root.secondCode(cur) : ""

        readonly property real wantW: Math.max(topMetrics.width, minMetrics.width, (two && codeBottom.toLowerCase() !== codeTop.toLowerCase()) ? bottomMetrics.width : 0) + 18
        Layout.fillHeight: !root.vertical
        Layout.fillWidth: root.vertical
        Layout.minimumWidth: root.vertical ? 0 : wantW
        Layout.preferredWidth: root.vertical ? -1 : wantW
        Layout.minimumHeight: root.vertical ? Math.max(32, langColumn.height + 14) : 0
        Layout.preferredHeight: root.vertical ? Math.max(32, langColumn.height + 14) : -1

        TextMetrics {
            id: topMetrics
            font.family: root.fontFamily
            font.bold: root.fontBold
            font.pixelSize: compact.fontPx
            text: compact.codeTop
        }
        TextMetrics {
            id: bottomMetrics
            font.family: root.fontFamily
            font.bold: root.fontBold
            font.pixelSize: compact.fontPx
            text: compact.codeBottom
        }
        TextMetrics {                       // keeps the widget from collapsing on narrow codes
            id: minMetrics
            font.family: root.fontFamily
            font.bold: root.fontBold
            font.pixelSize: compact.fontPx
            text: root.codeLength === 2 ? "ММ" : "МММ"
        }

        Rectangle {
            anchors.fill: parent
            anchors.topMargin: root.vertical ? 2 : 3
            anchors.bottomMargin: root.vertical ? 2 : 3
            anchors.leftMargin: root.vertical ? 4 : 0
            anchors.rightMargin: root.vertical ? 4 : 0
            radius: 6
            color: PlasmaCore.Theme.textColor
            opacity: area.pressed ? 0.20 : (area.containsMouse ? 0.10 : 0.0)
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }

        Column {
            id: langColumn
            anchors.centerIn: parent
            spacing: 0

            PlasmaComponents3.Label {
                anchors.horizontalCenter: parent.horizontalCenter
                font.family: root.fontFamily
                font.bold: root.fontBold
                font.pixelSize: compact.fontPx
                text: compact.codeTop
            }
            PlasmaComponents3.Label {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: compact.two && compact.codeBottom.length > 0
                         && compact.codeBottom.toLowerCase() !== compact.codeTop.toLowerCase()
                font.family: root.fontFamily
                font.bold: root.fontBold
                font.pixelSize: compact.fontPx
                text: compact.codeBottom
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            property real acc: 0
            onClicked: plasmoid.expanded = !plasmoid.expanded
            onWheel: {
                acc += wheel.angleDelta.y
                while (acc >= 120)  { root.cycle(-1); acc -= 120 }
                while (acc <= -120) { root.cycle(1);  acc += 120 }
            }
        }
    }

    // ── Layout list flyout ─────────────────────────────────
    Plasmoid.fullRepresentation: Item {
        id: flyout

        Layout.minimumWidth: PlasmaCore.Units.gridUnit * 15
        Layout.preferredWidth: PlasmaCore.Units.gridUnit * 15
        Layout.minimumHeight: col.implicitHeight + PlasmaCore.Units.largeSpacing * 2
        Layout.preferredHeight: col.implicitHeight + PlasmaCore.Units.largeSpacing * 2

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: PlasmaCore.Units.largeSpacing
            spacing: 2

            PlasmaComponents3.Label {
                font.family: root.fontFamily
                font.bold: true
                text: root.ru ? "Язык ввода" : "Input language"
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: PlasmaCore.Units.smallSpacing
                Layout.bottomMargin: PlasmaCore.Units.smallSpacing
                height: 1
                color: PlasmaCore.Theme.textColor
                opacity: 0.15
            }

            PlasmaComponents3.Label {
                visible: root.layouts.length === 0
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                font.family: root.fontFamily
                text: root.ru ? "Раскладки не найдены. Добавьте их в настройках клавиатуры."
                              : "No layouts found. Add them in the keyboard settings."
            }

            Repeater {
                model: root.layouts

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: PlasmaCore.Units.gridUnit * 2.3

                    readonly property bool isCurrent: index === root.current

                    Rectangle {
                        anchors.fill: parent
                        radius: 6
                        color: PlasmaCore.Theme.highlightColor
                        opacity: isCurrent ? 0.28 : (rowArea.containsMouse ? 0.14 : 0.0)
                    }
                    // accent bar on the active layout, like the Windows language list
                    Rectangle {
                        visible: isCurrent
                        width: 3
                        height: parent.height * 0.55
                        radius: 2
                        anchors.left: parent.left
                        anchors.leftMargin: 2
                        anchors.verticalCenter: parent.verticalCenter
                        color: PlasmaCore.Theme.highlightColor
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: PlasmaCore.Units.largeSpacing
                        anchors.rightMargin: PlasmaCore.Units.largeSpacing
                        spacing: PlasmaCore.Units.smallSpacing

                        PlasmaComponents3.Label {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            font.family: root.fontFamily
                            font.bold: isCurrent
                            text: root.nativeName(modelData)
                        }
                        PlasmaComponents3.Label {
                            opacity: 0.6
                            font.family: root.fontFamily
                            text: root.shortCode(modelData)
                        }
                    }
                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            root.setLayout(index)
                            plasmoid.expanded = false
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: PlasmaCore.Units.smallSpacing
                Layout.bottomMargin: PlasmaCore.Units.smallSpacing
                height: 1
                color: PlasmaCore.Theme.textColor
                opacity: 0.15
            }

            PlasmaComponents3.Button {
                Layout.fillWidth: true
                flat: true
                font.family: root.fontFamily
                icon.name: "configure"
                text: root.ru ? "Настройки клавиатуры…" : "Keyboard settings…"
                onClicked: {
                    exec.run("kcmshell5 kcm_keyboard")
                    plasmoid.expanded = false
                }
            }
        }
    }
}
