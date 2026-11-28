import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// ORIZON Clock — compact two-line taskbar clock (time over date,
// right-aligned) with a month-calendar flyout on click.
Item {
    id: root

    property var now: new Date()

    // Font from the widget settings (empty = system default)
    readonly property string fontFamily: plasmoid.configuration.fontFamily.length > 0
                                         ? plasmoid.configuration.fontFamily
                                         : PlasmaCore.Theme.defaultFont.family
    readonly property bool fontBold: plasmoid.configuration.fontBold

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    Plasmoid.preferredRepresentation: Plasmoid.compactRepresentation
    Plasmoid.icon: "preferences-system-time"
    Plasmoid.toolTipMainText: Qt.formatDate(now, Qt.DefaultLocaleLongDate)
    Plasmoid.toolTipSubText: Qt.formatTime(now, "HH:mm:ss")

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    // Short date with a 4-digit year (23.10.2026), following the locale order
    function shortDate(d) {
        var fmt = Qt.locale().dateFormat(Locale.ShortFormat)
        fmt = fmt.replace(/(^|[^y])yy([^y]|$)/, "$1yyyy$2")
        return Qt.formatDate(d, fmt)
    }
    // Date format presets — keep in sync with configGeneral.qml
    //  0 locale short (4-digit year)   1 dd.MM.yy        2 yyyy-MM-dd
    //  3 d MMM yyyy                    4 d MMMM yyyy     5 ddd, d MMM
    //  6 dddd, d MMMM                  7 MM/dd/yyyy
    //  8 hide the date                 9 custom (Qt format string)
    readonly property var dateFormats: [
        "", "dd.MM.yy", "yyyy-MM-dd", "d MMM yyyy", "d MMMM yyyy",
        "ddd, d MMM", "dddd, d MMMM", "MM/dd/yyyy"
    ]
    function dateText(d) {
        var idx = plasmoid.configuration.dateFormat
        if (idx === 8) return ""
        if (idx === 9) {
            var custom = plasmoid.configuration.customDateFormat
            return custom.length ? Qt.formatDate(d, custom) : shortDate(d)
        }
        if (idx > 0 && idx < dateFormats.length) return Qt.formatDate(d, dateFormats[idx])
        return shortDate(d)
    }
    // Widest possible date string for the current format, with digits as "0",
    // so the widget keeps a stable width (no jitter between days/months).
    function widestDateText() {
        if (plasmoid.configuration.dateFormat === 8) return ""
        var best = ""
        for (var m = 0; m < 12; m++) {
            for (var day = 20; day < 27; day++) {
                var t = dateText(new Date(2026, m, day)).replace(/\d/g, "0")
                if (t.length > best.length) best = t
            }
        }
        return best
    }
    function timeText(d) {
        return Qt.formatTime(d, plasmoid.configuration.showSeconds && !vertical ? "HH:mm:ss" : "HH:mm")
    }
    // Vertical panel: day and month only ("10.9", "9/10" ... in the order of the system locale)
    function verticalDateText(d) {
        if (plasmoid.configuration.dateFormat === 8) return ""
        var fmt = Qt.locale().dateFormat(Locale.ShortFormat)
        fmt = fmt.replace(/y+/g, "").replace(/d+/g, "d").replace(/M+/g, "M")
        fmt = fmt.replace(/^[^dM]+|[^dM]+$/g, "")      // no separator left dangling where the year was
        return Qt.formatDate(d, fmt.length > 0 ? fmt : "d.M")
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
        // vertical: the text must fit the panel width ("00:00" is about 2.7 em wide)
        readonly property int fitPx: Math.max(9, Math.floor((width - 8) / 2.8))
        readonly property int fontPx: root.vertical
                                      ? (cfgSize > 0 ? Math.min(cfgSize, fitPx) : Math.min(15, fitPx))
                                      : (cfgSize > 0 ? cfgSize : (height < 36 ? Math.max(10, Math.round(height * 0.3333)) : 12))
        readonly property int textAlign: root.vertical ? Text.AlignHCenter
                                       : plasmoid.configuration.alignment === 0 ? Text.AlignLeft
                                       : (plasmoid.configuration.alignment === 1 ? Text.AlignHCenter
                                                                                  : Text.AlignRight)

        Layout.fillHeight: !root.vertical
        Layout.fillWidth: root.vertical
        Layout.minimumWidth: root.vertical ? 0 : textBox.width + 16
        Layout.preferredWidth: root.vertical ? -1 : textBox.width + 16
        Layout.minimumHeight: root.vertical ? textBox.height + 16 : 0
        Layout.preferredHeight: root.vertical ? textBox.height + 16 : -1

        TextMetrics {
            id: metricsTime
            font.family: root.fontFamily
            font.bold: root.fontBold
            font.pixelSize: compact.fontPx
            text: plasmoid.configuration.showSeconds ? "00:00:00" : "00:00"
        }
        TextMetrics {
            id: metricsDate
            font.family: root.fontFamily
            font.bold: root.fontBold
            font.pixelSize: compact.fontPx
            text: root.widestDateText()
        }

        // hover / pressed highlight (rounded, like the Windows taskbar)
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
            id: textBox
            anchors.centerIn: parent
            width: root.vertical ? compact.width - 8 : Math.max(metricsTime.width, metricsDate.width)
            spacing: 0

            PlasmaComponents3.Label {
                font.family: root.fontFamily
                width: parent.width
                horizontalAlignment: compact.textAlign
                font.bold: root.fontBold
                font.pixelSize: compact.fontPx
                text: root.timeText(root.now)
            }
            PlasmaComponents3.Label {
                font.family: root.fontFamily
                width: parent.width
                horizontalAlignment: compact.textAlign
                font.bold: root.fontBold
                font.pixelSize: compact.fontPx
                visible: text.length > 0
                text: root.vertical ? root.verticalDateText(root.now) : root.dateText(root.now)
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            onClicked: plasmoid.expanded = !plasmoid.expanded
        }
    }

    // ── Calendar flyout ────────────────────────────────────
    Plasmoid.fullRepresentation: Item {
        id: flyout

        property int viewYear: root.now.getFullYear()
        property int viewMonth: root.now.getMonth()
        readonly property int firstDay: Qt.locale().firstDayOfWeek % 7

        Layout.minimumWidth: PlasmaCore.Units.gridUnit * 19
        Layout.minimumHeight: PlasmaCore.Units.gridUnit * 21
        Layout.preferredWidth: PlasmaCore.Units.gridUnit * 19
        Layout.preferredHeight: PlasmaCore.Units.gridUnit * 21

        function shiftMonth(delta) {
            var d = new Date(viewYear, viewMonth + delta, 1)
            viewYear = d.getFullYear()
            viewMonth = d.getMonth()
        }
        // Standalone (nominative) month names: Qt's monthName() returns the
        // genitive form in Russian/Ukrainian ("Октября"), but a calendar header
        // needs "Октябрь". Other languages keep the locale's own names.
        readonly property var monthsNominative: ({
            "ru": ["Январь", "Февраль", "Март", "Апрель", "Май", "Июнь",
                   "Июль", "Август", "Сентябрь", "Октябрь", "Ноябрь", "Декабрь"],
            "uk": ["Січень", "Лютий", "Березень", "Квітень", "Травень", "Червень",
                   "Липень", "Серпень", "Вересень", "Жовтень", "Листопад", "Грудень"]
        })
        function monthTitle(m) {
            var lang = Qt.locale().name.split("_")[0]
            var list = monthsNominative[lang]
            return list ? list[m] : capitalize(Qt.locale().monthName(m, Locale.LongFormat))
        }
        function capitalize(s) {
            return s.length ? s.charAt(0).toUpperCase() + s.slice(1) : s
        }
        function sameDay(a, b) {
            return a.getFullYear() === b.getFullYear()
                && a.getMonth() === b.getMonth()
                && a.getDate() === b.getDate()
        }

        // reset to the current month every time the flyout opens
        Connections {
            target: plasmoid
            function onExpandedChanged() {
                if (plasmoid.expanded) {
                    flyout.viewYear = root.now.getFullYear()
                    flyout.viewMonth = root.now.getMonth()
                }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: PlasmaCore.Units.largeSpacing
            spacing: PlasmaCore.Units.smallSpacing

            // big time + full date
            PlasmaComponents3.Label {
                font.family: root.fontFamily
                Layout.alignment: Qt.AlignLeft
                font.pixelSize: PlasmaCore.Units.gridUnit * 2.2
                text: Qt.formatTime(root.now, "HH:mm:ss")
            }
            PlasmaComponents3.Label {
                font.family: root.fontFamily
                Layout.alignment: Qt.AlignLeft
                opacity: 0.75
                text: flyout.capitalize(Qt.formatDate(root.now, Qt.DefaultLocaleLongDate))
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: PlasmaCore.Units.smallSpacing
                height: 1
                color: PlasmaCore.Theme.textColor
                opacity: 0.15
            }

            // month header with arrows
            RowLayout {
                Layout.fillWidth: true

                PlasmaComponents3.Label {
                    font.family: root.fontFamily
                    Layout.fillWidth: true
                    font.bold: true
                    text: flyout.monthTitle(flyout.viewMonth) + " " + flyout.viewYear
                }
                PlasmaComponents3.ToolButton {
                    icon.name: "go-up"
                    onClicked: flyout.shiftMonth(-1)
                }
                PlasmaComponents3.ToolButton {
                    icon.name: "go-down"
                    onClicked: flyout.shiftMonth(1)
                }
            }

            // weekday names
            RowLayout {
                Layout.fillWidth: true
                spacing: 0
                Repeater {
                    model: 7
                    PlasmaComponents3.Label {
                        font.family: root.fontFamily
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        horizontalAlignment: Text.AlignHCenter
                        opacity: 0.6
                        font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                        text: Qt.locale().dayName((flyout.firstDay + index) % 7, Locale.ShortFormat)
                    }
                }
            }

            // 6 weeks x 7 days
            Item {
                id: daysArea
                Layout.fillWidth: true
                Layout.fillHeight: true

                readonly property real cellW: width / 7
                readonly property real cellH: height / 6
                readonly property int offset:
                    (new Date(flyout.viewYear, flyout.viewMonth, 1).getDay() - flyout.firstDay + 7) % 7

                Grid {
                    anchors.fill: parent
                    columns: 7
                    rows: 6

                    Repeater {
                        model: 42
                        Item {
                            property var cellDate: new Date(flyout.viewYear, flyout.viewMonth, index - daysArea.offset + 1)
                            property bool inMonth: cellDate.getMonth() === flyout.viewMonth
                            property bool isToday: flyout.sameDay(cellDate, root.now)

                            width: daysArea.cellW
                            height: daysArea.cellH

                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.max(0, Math.min(parent.width, parent.height) - 4)
                                height: width
                                radius: width / 2
                                color: PlasmaCore.Theme.highlightColor
                                visible: isToday
                            }
                            PlasmaComponents3.Label {
                                font.family: root.fontFamily
                                anchors.centerIn: parent
                                text: cellDate.getDate()
                                opacity: inMonth ? 1.0 : 0.35
                                color: isToday ? PlasmaCore.Theme.highlightedTextColor : PlasmaCore.Theme.textColor
                            }
                        }
                    }
                }
            }
        }

        // Mouse wheel / touchpad scroll switches months
        MouseArea {
            id: wheelArea
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            property real acc: 0
            onWheel: {
                acc += wheel.angleDelta.y
                while (acc >= 120) {
                    flyout.shiftMonth(-1)
                    acc -= 120
                }
                while (acc <= -120) {
                    flyout.shiftMonth(1)
                    acc += 120
                }
                wheel.accepted = true
            }
        }
    }
}
