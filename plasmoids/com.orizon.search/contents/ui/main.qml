import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3
import org.kde.kirigami 2.15 as Kirigami

// ORIZON Search — the taskbar search with its OWN window (not KRunner, which opens at the top of the
// screen and is easy to miss). Three looks on the panel:
//   0  only the magnifier icon
//   1  magnifier + the word "Search"
//   2  a search box (rounded in Windows 11, flat and solid in Windows 10)
// and two designs (Windows 11 / Windows 10), both switchable in the widget settings.
// A click (or Win+S) opens a window right above / beside the taskbar with a search field and
// live results: applications, System Settings, files, a calculator, links and the web.
// The searching itself is done by contents/code/search.py (plain Python 3, no extra packages).
Item {
    id: root

    readonly property bool ru: Qt.locale().name.indexOf("ru") === 0
    readonly property var cfg: plasmoid.configuration

    readonly property bool win10: cfg.design === 1
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    // a vertical panel has no room for text: always the icon only
    readonly property int mode: vertical ? 0 : Math.max(0, Math.min(2, cfg.displayMode))

    function t(rus, eng) { return ru ? rus : eng }

    // text shown next to the icon / inside the box
    readonly property string labelText: {
        var own = String(cfg.customLabel || "").trim()
        if (own.length > 0) return own
        if (mode === 2 && win10) return t("Введите здесь текст для поиска", "Type here to search")
        return t("Поиск", "Search")
    }

    Plasmoid.preferredRepresentation: Plasmoid.compactRepresentation
    Plasmoid.icon: "edit-find"
    Plasmoid.toolTipMainText: t("Поиск", "Search")
    Plasmoid.toolTipSubText: t("Приложения, файлы, настройки, вычисления", "Applications, files, settings, calculations")

    Plasmoid.activationTogglesExpanded: true
    Plasmoid.hideOnWindowDeactivate: true

    // Copies a text to the clipboard from inside the widget (Qt's own clipboard: it works on Wayland and X11 without klipper,
    // xclip or wl-copy; the "qdbus ... klipper" command alone silently did nothing when klipper was not running).
    TextEdit {
        id: clipHelper
        visible: false
        width: 0
        height: 0
    }
    function copyText(v) {
        clipHelper.text = String(v)
        clipHelper.selectAll()
        clipHelper.copy()
        clipHelper.deselect()
    }

    PlasmaCore.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        property var callbacks: ({})
        onNewData: {
            var cb = callbacks[sourceName]
            delete callbacks[sourceName]
            disconnectSource(sourceName)
            if (cb) cb(data["stdout"] || "", data["stderr"] || "", data["exit code"])
        }
        function run(cmd, cb) {
            if (cb) callbacks[cmd] = cb
            connectSource(cmd)
        }
    }

    function sh(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }

    // ── searching ──────────────────────────────────────────
    readonly property string launchHelper: helperPath.replace(/search\.py$/, "launch.py")
    readonly property string helperPath: decodeURIComponent(Qt.resolvedUrl("../code/search.py").toString().replace(/^file:\/\//, ""))
    property string query: ""
    property int seq: 0
    property bool searching: false
    property string searchError: ""
    ListModel { id: resultsModel }

    function fillModel(list) {
        resultsModel.clear()
        for (var i = 0; i < list.length; i++) {
            var r = list[i]
            resultsModel.append({ group: String(r.group || ""), kind: String(r.kind || ""), title: String(r.title || ""),
                                  subtitle: String(r.subtitle || ""), icon: String(r.icon || ""),
                                  target: String(r.target || ""), extra: String(r.extra || "") })
        }
    }
    function recentList() {
        var l = []
        try { l = JSON.parse(cfg.recent) } catch (e) { l = [] }
        return Object.prototype.toString.call(l) === "[object Array]" ? l : []
    }
    function showRecent() {
        var l = recentList()
        for (var i = 0; i < l.length; i++) l[i].group = t("История", "History")
        fillModel(l)
    }
    function setQuery(text) {
        query = text
        seq++
        if (text.trim().length === 0) {
            searching = false
            searchError = ""
            showRecent()
            return
        }
        searchTimer.restart()
    }
    function runSearch() {
        var my = seq
        var q = query
        searching = true
        var cmd = "python3 " + sh(helperPath) + " --engine " + sh(cfg.engine || "google") +
                  " --files " + (cfg.searchFiles ? "1" : "0") + " -- " + sh(q)
        exec.run(cmd, function(out, err, code) {
            if (my !== seq) return                    // the text changed meanwhile: an old answer
            searching = false
            try {
                fillModel(JSON.parse(out).results)
                searchError = ""
            } catch (e) {
                resultsModel.clear()
                searchError = t("Поиск не сработал. Нужен python3.", "Search failed. python3 is required.") + (err ? "\n" + String(err).split("\n")[0] : "")
            }
        })
    }
    Timer { id: searchTimer; interval: 110; onTriggered: root.runSearch() }

    function resetSearch() {
        query = ""
        seq++
        searching = false
        searchError = ""
        searchTimer.stop()
        showRecent()
    }

    // ── launching ──────────────────────────────────────────
    // Folders, files and links open in the user's DEFAULT application. orizon-open asks KDE for it first
    // (kioclient5), then tries the other ways one after another, and writes what happened to ~/.cache/orizon/open.log
    function openCmd(target) {
        var p = sh(target)
        return "if command -v orizon-open >/dev/null 2>&1; then orizon-open " + p + "; else xdg-open " + p + "; fi"
    }
    function launchCmd(r) {
        if (r.kind === "app") {
            // launch.py starts the program from its .desktop file itself and tries the other launchers if that fails
            return "python3 " + sh(launchHelper) + " " + sh(r.target) + " " + sh(r.extra)
        }
        if (r.kind === "kcm") return "kcmshell5 " + sh(r.target)
        if (r.kind === "file") return openCmd(r.target)                     // a folder, or a file in its own application
        if (r.kind === "url" || r.kind === "web") return openCmd(r.target)    // the default browser
        if (r.kind === "calc") {
            var v = sh(r.target)
            return "v=" + v + "; if command -v qdbus >/dev/null 2>&1; then qdbus org.kde.klipper /klipper setClipboardContents \"$v\"; " +
                   "elif command -v xclip >/dev/null 2>&1; then printf %s \"$v\" | xclip -selection clipboard; " +
                   "elif command -v wl-copy >/dev/null 2>&1; then printf %s \"$v\" | wl-copy; fi"
        }
        return ""
    }
    readonly property int recentCount: recentList().length
    function clearHistory() {
        cfg.recent = "[]"
        if (query.trim().length === 0) showRecent()
    }
    function remember(r) {
        if (r.kind === "calc") return
        var l = recentList(), out = [{ kind: r.kind, title: r.title, subtitle: r.subtitle, icon: r.icon, target: r.target, extra: r.extra }]
        for (var i = 0; i < l.length && out.length < 8; i++) {
            if (!(l[i].kind === r.kind && l[i].target === r.target)) out.push(l[i])
        }
        cfg.recent = JSON.stringify(out)
    }
    function activate(index) {
        if (index < 0 || index >= resultsModel.count) return
        var r = resultsModel.get(index)
        var rec = { kind: r.kind, title: r.title, subtitle: r.subtitle, icon: r.icon, target: r.target, extra: r.extra }
        var cmd = launchCmd(rec)
        if (cmd.length === 0) return
        remember(rec)
        if (rec.kind === "calc") copyText(rec.target)       // the answer of the calculator goes to the clipboard
        exec.run(cmd)
        plasmoid.expanded = false
    }

    Plasmoid.onExpandedChanged: { if (!plasmoid.expanded) resetSearch() }
    Component.onCompleted: {
        showRecent()
        // Win+S, like in Windows — only if no shortcut is set yet (the user can change it in the widget's
        // "Keyboard Shortcuts" tab). A binding cannot assign this property (QKeySequence), a script can.
        try {
            if (String(plasmoid.globalShortcut) === "") plasmoid.globalShortcut = "Meta+S"
        } catch (e) {
            console.warn("ORIZON Search: could not set the Win+S shortcut:", e)
        }
    }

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
        id: btn

        // Windows 11 "icon and label" is a pill, so it gets a little more air inside
        readonly property bool pill: root.mode === 1 && !root.win10
        readonly property real pad: pill ? 14 : 12
        readonly property bool lit: area.containsMouse
        readonly property color fg: PlasmaCore.Theme.textColor
        readonly property real thick: root.vertical ? width : height
        // own size from the settings (never bigger than the panel allows), else follows the panel thickness
        readonly property int iconPx: root.cfg.iconSize > 0
                                      ? Math.max(12, Math.min(root.cfg.iconSize, Math.round(thick) - 4))
                                      : (thick < 36 ? Math.max(14, Math.round(thick * 0.45)) : Math.max(18, Math.min(28, Math.round(thick) - 4)))
        readonly property int fontPx: (thick < 36 ? Math.max(10, Math.round(thick * 0.3333)) : Math.max(12, Math.min(16, Math.round(thick * 0.2727))))
        // the box: Windows 10 fills the whole taskbar height, Windows 11 floats with a margin
        readonly property real boxH: root.win10 ? height : Math.max(24, Math.min(36, height - 10))

        // horizontal panel: as tall as the panel, fixed width; vertical panel: as wide as the panel, square cell
        Layout.fillHeight: !root.vertical
        Layout.fillWidth: root.vertical
        Layout.minimumWidth: root.vertical ? 0 : wantedWidth
        Layout.preferredWidth: root.vertical ? -1 : wantedWidth
        Layout.maximumWidth: root.vertical ? Number.POSITIVE_INFINITY : wantedWidth
        Layout.minimumHeight: root.vertical ? Math.max(36, Math.round(width * 0.9), iconPx + 16) : 0
        Layout.preferredHeight: root.vertical ? Math.max(36, Math.round(width * 0.9), iconPx + 16) : -1
        readonly property real wantedWidth: {
            if (root.mode === 0) return Math.max(thick, 36, iconPx + 16)
            if (root.mode === 1) return Math.ceil(iconPx + 8 + labelItem.implicitWidth + pad * 2)
            return Math.max(120, Math.min(600, root.cfg.fieldWidth))
        }

        // ── icon-only / icon + label (Windows 10): a button that lights up on hover ──
        Rectangle {
            id: hoverPlate
            visible: !(root.mode === 2 || btn.pill)
            anchors.fill: parent
            anchors.topMargin: root.win10 ? 0 : (root.vertical ? 2 : 4)
            anchors.bottomMargin: root.win10 ? 0 : (root.vertical ? 2 : 4)
            anchors.leftMargin: root.win10 ? 0 : (root.vertical ? 4 : 2)
            anchors.rightMargin: root.win10 ? 0 : (root.vertical ? 4 : 2)
            radius: root.win10 ? 0 : 6
            color: btn.fg
            border.width: 0
            opacity: area.pressed ? (root.win10 ? 0.18 : 0.14) : (btn.lit ? (root.win10 ? 0.12 : 0.09) : 0.0)
            Behavior on opacity { NumberAnimation { duration: 110 } }
        }

        // ── search box; also the pill of Windows 11 "icon and label" ──
        Rectangle {
            id: box
            visible: root.mode === 2 || btn.pill
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: root.win10 ? 0 : 2
            anchors.rightMargin: root.win10 ? 0 : 2
            height: btn.boxH
            radius: root.win10 ? 0 : height / 2
            // Windows 10: a solid light (or dark, in dark themes) box; Windows 11: a soft translucent pill
            color: root.win10
                   ? (btn.lit ? Qt.lighter(PlasmaCore.Theme.viewBackgroundColor, 1.04) : PlasmaCore.Theme.viewBackgroundColor)
                   : Qt.rgba(btn.fg.r, btn.fg.g, btn.fg.b, area.pressed ? 0.06 : (btn.lit ? 0.13 : 0.09))
            border.width: 1
            border.color: root.win10
                          ? (btn.lit ? PlasmaCore.Theme.highlightColor
                                                : Qt.rgba(btn.fg.r, btn.fg.g, btn.fg.b, 0.35))
                          : Qt.rgba(btn.fg.r, btn.fg.g, btn.fg.b, btn.lit ? 0.22 : 0.14)
            Behavior on color { ColorAnimation { duration: 110 } }
            Behavior on border.color { ColorAnimation { duration: 110 } }
        }

        // ── icon ──
        Kirigami.Icon {
            id: glyph
            // inside the box / pill the icon must fit the box height
            readonly property int fitPx: (root.mode === 2 || btn.pill) ? Math.min(btn.iconPx, btn.boxH - 8) : btn.iconPx
            width: fitPx
            height: fitPx
            anchors.verticalCenter: parent.verticalCenter
            x: root.mode === 0 ? Math.round((btn.width - width) / 2)
               : root.mode === 1 ? btn.pad
               : (root.win10 ? 10 : 14)
            source: Qt.resolvedUrl(root.win10 ? "../icons/search-10.svg" : "../icons/search-11.svg")
            isMask: true
            smooth: true
            color: (root.mode === 2 && root.win10) ? PlasmaCore.Theme.viewTextColor : btn.fg
            opacity: root.mode === 2 ? 0.75 : 1.0
        }

        // ── text ──
        Text {
            id: labelItem
            visible: root.mode !== 0
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: glyph.right
            anchors.leftMargin: 8
            anchors.right: root.mode === 2 ? parent.right : undefined
            anchors.rightMargin: root.mode === 2 ? (root.win10 ? 8 : 14) : 0
            text: root.labelText
            elide: Text.ElideRight
            font.family: PlasmaCore.Theme.defaultFont.family
            font.pixelSize: btn.fontPx
            color: (root.mode === 2 && root.win10) ? PlasmaCore.Theme.viewTextColor : btn.fg
            opacity: root.mode === 2 ? 0.65 : 0.95
            renderType: Text.NativeRendering
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: plasmoid.expanded = !plasmoid.expanded
        }
    }

    // ── the search window (opens next to the taskbar) ──────
    Plasmoid.fullRepresentation: Item {
        id: flyout

        Layout.minimumWidth: PlasmaCore.Units.gridUnit * 27
        Layout.preferredWidth: PlasmaCore.Units.gridUnit * 27
        Layout.minimumHeight: PlasmaCore.Units.gridUnit * 32
        Layout.preferredHeight: PlasmaCore.Units.gridUnit * 32

        readonly property color fg: PlasmaCore.Theme.textColor
        readonly property int rowH: PlasmaCore.Units.gridUnit * 2.6

        // a freshly opened window needs a moment before it can take the keyboard
        Timer { id: focusTimer; interval: 70; onTriggered: { field.forceActiveFocus(); field.selectAll() } }
        Connections {
            target: plasmoid
            function onExpandedChanged() { if (plasmoid.expanded) focusTimer.restart() }
        }
        Component.onCompleted: focusTimer.restart()

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: PlasmaCore.Units.largeSpacing
            spacing: PlasmaCore.Units.smallSpacing

            // ── the field ──
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: PlasmaCore.Units.gridUnit * 2.5
                radius: root.win10 ? 0 : height / 2
                color: root.win10 ? PlasmaCore.Theme.viewBackgroundColor : Qt.rgba(flyout.fg.r, flyout.fg.g, flyout.fg.b, 0.09)
                border.width: 1
                border.color: field.activeFocus ? PlasmaCore.Theme.highlightColor : Qt.rgba(flyout.fg.r, flyout.fg.g, flyout.fg.b, root.win10 ? 0.35 : 0.14)

                Kirigami.Icon {
                    id: fieldIcon
                    width: PlasmaCore.Units.iconSizes.smallMedium
                    height: width
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    source: Qt.resolvedUrl(root.win10 ? "../icons/search-10.svg" : "../icons/search-11.svg")
                    isMask: true
                    color: root.win10 ? PlasmaCore.Theme.viewTextColor : flyout.fg
                    opacity: 0.75
                }
                TextInput {
                    id: field
                    anchors.left: fieldIcon.right
                    anchors.leftMargin: 10
                    anchors.right: clearBtn.visible ? clearBtn.left : parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true
                    selectByMouse: true
                    font.pixelSize: Math.round(PlasmaCore.Units.gridUnit * 1.0)
                    color: root.win10 ? PlasmaCore.Theme.viewTextColor : flyout.fg
                    selectionColor: PlasmaCore.Theme.highlightColor
                    selectedTextColor: PlasmaCore.Theme.highlightedTextColor
                    onTextChanged: root.setQuery(text)

                    Keys.onPressed: {
                        if (event.key === Qt.Key_Down) {
                            list.currentIndex = Math.min(list.count - 1, list.currentIndex + 1)
                            event.accepted = true
                        } else if (event.key === Qt.Key_Up) {
                            list.currentIndex = Math.max(0, list.currentIndex - 1)
                            event.accepted = true
                        } else if (event.key === Qt.Key_Escape) {
                            if (text.length > 0) text = ""
                            else plasmoid.expanded = false
                            event.accepted = true
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            root.activate(list.currentIndex)
                            event.accepted = true
                        }
                    }
                    Text {
                        visible: field.text.length === 0
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        font: field.font
                        color: root.win10 ? PlasmaCore.Theme.viewTextColor : flyout.fg
                        opacity: 0.5
                        text: root.win10 ? root.t("Введите здесь текст для поиска", "Type here to search")
                                         : root.t("Поиск приложений, файлов, настроек", "Search apps, files and settings")
                        elide: Text.ElideRight
                    }
                }
                MouseArea {
                    id: clearBtn
                    visible: field.text.length > 0
                    width: parent.height * 0.7
                    height: width
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { field.text = ""; field.forceActiveFocus() }
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: PlasmaCore.Units.iconSizes.small
                        height: width
                        source: "edit-clear"
                        isMask: true
                        color: flyout.fg
                        opacity: 0.6
                    }
                }
            }

            // ── results ──
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ListView {
                    id: list
                    anchors.fill: parent
                    clip: true
                    model: resultsModel
                    currentIndex: 0
                    boundsBehavior: Flickable.StopAtBounds
                    highlightMoveDuration: 0
                    keyNavigationEnabled: false
                    onCountChanged: currentIndex = 0

                    section.property: "group"
                    section.criteria: ViewSection.FullString
                    section.delegate: Item {
                        width: list.width
                        height: PlasmaCore.Units.gridUnit * 1.9
                        PlasmaComponents3.Label {
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 3
                            font.bold: true
                            opacity: 0.65
                            text: section
                        }
                    }

                    highlight: Rectangle {
                        radius: root.win10 ? 0 : 8
                        color: PlasmaCore.Theme.highlightColor
                        opacity: 0.22
                    }

                    delegate: Item {
                        width: list.width
                        height: flyout.rowH

                        Kirigami.Icon {
                            id: rowIcon
                            width: PlasmaCore.Units.iconSizes.medium
                            height: width
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            source: model.icon.length > 0 ? model.icon : "application-x-executable"
                            fallback: "application-x-executable"
                        }
                        Column {
                            anchors.left: rowIcon.right
                            anchors.leftMargin: 12
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            PlasmaComponents3.Label {
                                width: parent.width
                                elide: Text.ElideRight
                                font.pixelSize: Math.round(PlasmaCore.Units.gridUnit * 0.95)
                                font.bold: model.kind === "calc"
                                text: model.title
                            }
                            PlasmaComponents3.Label {
                                visible: model.subtitle.length > 0
                                width: parent.width
                                elide: Text.ElideMiddle
                                opacity: 0.6
                                font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                                text: model.subtitle
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onPositionChanged: list.currentIndex = index
                            onClicked: root.activate(index)
                        }
                    }
                }

                // nothing yet
                ColumnLayout {
                    visible: list.count === 0
                    anchors.centerIn: parent
                    width: parent.width - PlasmaCore.Units.gridUnit * 2
                    spacing: PlasmaCore.Units.smallSpacing
                    Kirigami.Icon {
                        Layout.alignment: Qt.AlignHCenter
                        width: PlasmaCore.Units.iconSizes.huge
                        height: width
                        source: Qt.resolvedUrl(root.win10 ? "../icons/search-10.svg" : "../icons/search-11.svg")
                        isMask: true
                        color: flyout.fg
                        opacity: 0.25
                    }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        opacity: 0.6
                        text: root.searchError.length > 0 ? root.searchError
                              : (root.searching ? root.t("Поиск…", "Searching…")
                              : (root.query.trim().length > 0 ? root.t("Ничего не найдено", "Nothing found")
                              : root.t("Начните вводить: приложения, файлы, настройки, вычисления…",
                                       "Start typing: applications, files, settings, calculations…")))
                    }
                }
            }

            PlasmaComponents3.Button {
                Layout.alignment: Qt.AlignHCenter
                visible: root.recentCount > 0
                flat: true
                icon.name: "edit-clear-history"
                text: root.t("Очистить историю поиска", "Clear search history")
                onClicked: { root.clearHistory(); field.forceActiveFocus() }
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                opacity: 0.45
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                text: root.t("Enter — открыть   ↑ ↓ — выбор   Esc — закрыть   Win+S — поиск",
                             "Enter — open   ↑ ↓ — select   Esc — close   Win+S — search")
            }
        }
    }
}
