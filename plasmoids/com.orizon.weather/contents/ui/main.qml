import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3
import org.kde.kirigami 2.15 as Kirigami

// ORIZON Weather — taskbar weather (icon + temperature + condition) with a
// 7-day forecast flyout. Data: Open-Meteo (no API key). Location: the city set
// in the widget settings, or detected by IP when it is left empty.
Item {
    id: root

    readonly property bool ru: Qt.locale().name.indexOf("ru") === 0
    readonly property string cfgCity: plasmoid.configuration.city
    readonly property int cfgUnits: plasmoid.configuration.units
    readonly property bool fahrenheit: cfgUnits === 1

    // Font from the widget settings (empty = system default)
    readonly property string fontFamily: plasmoid.configuration.fontFamily.length > 0
                                         ? plasmoid.configuration.fontFamily
                                         : PlasmaCore.Theme.defaultFont.family
    readonly property bool fontBold: plasmoid.configuration.fontBold

    property bool loading: false
    property bool refreshAgain: false
    property bool failed: false
    property string lastError: ""       // why the last request failed (shown in the flyout and the tooltip)
    property var current: null          // {temp, feels, humidity, wind, code, isDay}
    property var daily: []              // [{date, code, max, min, pop}]
    property string placeName: ""
    property real lat: NaN
    property real lon: NaN
    property string resolvedFor: "|"
    property var updated: null

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    Plasmoid.preferredRepresentation: Plasmoid.compactRepresentation
    Plasmoid.icon: current ? iconName(current.code, current.isDay) : "weather-few-clouds"
    Plasmoid.toolTipMainText: placeName.length ? placeName : (ru ? "Погода" : "Weather")
    Plasmoid.toolTipSubText: current ? (tempText(current.temp) + ", " + conditionText(current.code)) : (failed ? lastError : "")

    // ── WMO weather code → text / icon ─────────────────────
    readonly property var conditionsRu: ({
        0: "Ясно", 1: "Преимущественно ясно", 2: "Переменная облачность", 3: "Пасмурно",
        45: "Туман", 48: "Изморозь", 51: "Лёгкая морось", 53: "Морось", 55: "Сильная морось",
        56: "Ледяная морось", 57: "Ледяная морось", 61: "Небольшой дождь", 63: "Дождь",
        65: "Сильный дождь", 66: "Ледяной дождь", 67: "Ледяной дождь", 71: "Небольшой снег",
        73: "Снег", 75: "Сильный снег", 77: "Снежные зёрна", 80: "Ливень", 81: "Ливень",
        82: "Сильный ливень", 85: "Снегопад", 86: "Сильный снегопад", 95: "Гроза",
        96: "Гроза с градом", 99: "Сильная гроза с градом"
    })
    readonly property var conditionsEn: ({
        0: "Clear", 1: "Mostly clear", 2: "Partly cloudy", 3: "Overcast",
        45: "Fog", 48: "Rime fog", 51: "Light drizzle", 53: "Drizzle", 55: "Heavy drizzle",
        56: "Freezing drizzle", 57: "Freezing drizzle", 61: "Light rain", 63: "Rain",
        65: "Heavy rain", 66: "Freezing rain", 67: "Freezing rain", 71: "Light snow",
        73: "Snow", 75: "Heavy snow", 77: "Snow grains", 80: "Showers", 81: "Showers",
        82: "Heavy showers", 85: "Snow showers", 86: "Heavy snow showers", 95: "Thunderstorm",
        96: "Thunderstorm with hail", 99: "Severe thunderstorm with hail"
    })

    function conditionText(code) {
        var t = (ru ? conditionsRu : conditionsEn)[code]
        return t !== undefined ? t : (ru ? "Нет данных" : "Unknown")
    }
    function widestCondition() {
        var list = ru ? conditionsRu : conditionsEn
        var best = ""
        for (var k in list) {
            if (list[k].length > best.length) best = list[k]
        }
        return best
    }
    function iconName(code, isDay) {
        var night = isDay === 0
        switch (code) {
        case 0:  return night ? "weather-clear-night" : "weather-clear"
        case 1:  return night ? "weather-few-clouds-night" : "weather-few-clouds"
        case 2:  return night ? "weather-clouds-night" : "weather-clouds"
        case 3:  return "weather-overcast"
        case 45: case 48: return "weather-fog"
        case 51: case 53: case 55: return "weather-showers-scattered"
        case 56: case 57: case 66: case 67: return "weather-freezing-rain"
        case 61: return "weather-showers-scattered"
        case 63: case 65: return "weather-showers"
        case 71: case 73: case 75: case 77: return "weather-snow"
        case 80: case 81: case 82: return "weather-showers"
        case 85: case 86: return "weather-snow-scattered"
        case 95: return "weather-storm"
        case 96: case 99: return "weather-hail"
        }
        return "weather-none-available"
    }
    // Own monochrome glyphs (SVG): drawn as a mask in the panel's text colour, so they
    // are white on dark themes and black on light ones, and stay sharp at any size.
    function iconUrl(code, isDay) {
        return Qt.resolvedUrl("../icons/" + iconName(code, isDay) + ".svg")
    }
    function tempText(t) {
        return Math.round(t) + "°" + (fahrenheit ? "F" : "C")
    }
    function capitalize(s) {
        return s.length ? s.charAt(0).toUpperCase() + s.slice(1) : s
    }

    // ── Networking ─────────────────────────────────────────
    // Runs a command (curl) through Plasma's "executable" engine. The first try of every request is Qt's own
    // XMLHttpRequest; when it fails (an SSL / certificate problem of the system's Qt, no IPv6 route, a proxy...)
    // the same request is made with curl, which has its own TLS and certificate store.
    PlasmaCore.DataSource {
        id: shell
        engine: "executable"
        property var callbacks: ({})
        onNewData: {
            disconnectSource(sourceName)
            var cb = callbacks[sourceName]
            delete callbacks[sourceName]
            if (cb) cb(data["exit code"], data["stdout"] || "", (data["stderr"] || "").trim())
        }
        function run(cmd, cb) {
            callbacks[cmd] = cb
            connectSource(cmd)
        }
    }

    function getJson(url, ok, fail) {
        var viaCurl = function(why) {
            var cmd = "curl -sS -L --max-time 20 -H 'Accept: application/json' '" + url.replace(/'/g, "%27") + "'"
            shell.run(cmd, function(code, out, err) {
                var data = null
                if (code === 0) { try { data = JSON.parse(out) } catch (e) { data = null } }
                if (data !== null) {
                    lastError = ""
                    ok(data)
                } else {
                    lastError = why + "; curl: " + (err.length ? err : ("exit " + code))
                    fail()
                }
            })
        }
        var xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (xhr.status === 200) {
                var data = null
                try { data = JSON.parse(xhr.responseText) } catch (e) { data = null }
                if (data !== null) { lastError = ""; ok(data) } else viaCurl("unreadable answer")
            } else {
                viaCurl("Qt request failed (status " + xhr.status + ")")
            }
        }
        xhr.open("GET", url)
        xhr.send()
    }

    function locate(done, fail) {
        var city = cfgCity.trim()
        if (!isNaN(lat) && resolvedFor === city) {
            done()
            return
        }
        if (city.length) {
            getJson("https://geocoding-api.open-meteo.com/v1/search?count=1&format=json&language="
                    + (ru ? "ru" : "en") + "&name=" + encodeURIComponent(city),
                function(r) {
                    if (r.results && r.results.length) {
                        var x = r.results[0]
                        lat = x.latitude
                        lon = x.longitude
                        placeName = x.name
                        resolvedFor = city
                        done()
                    } else {
                        fail()
                    }
                }, fail)
        } else {
            // Automatic: by IP (two services, in case one is unreachable)
            getJson("https://ipwho.is/" + (ru ? "?lang=ru" : ""),
                function(r) {
                    if (r.success !== false && r.latitude !== undefined) {
                        lat = r.latitude
                        lon = r.longitude
                        placeName = r.city || ""
                        resolvedFor = ""
                        done()
                    } else {
                        locateFallback(done, fail)
                    }
                },
                function() { locateFallback(done, fail) })
        }
    }

    function locateFallback(done, fail) {
        getJson("https://get.geojs.io/v1/ip/geo.json",
            function(r) {
                var la = parseFloat(r.latitude)
                var lo = parseFloat(r.longitude)
                if (isNaN(la) || isNaN(lo)) { fail(); return }
                lat = la
                lon = lo
                placeName = r.city || ""
                resolvedFor = ""
                done()
            }, fail)
    }

    function finish(ok) {
        loading = false
        failed = !ok && current === null
        if (refreshAgain) {
            refreshAgain = false
            refresh()
        }
    }

    function refresh() {
        if (loading) {
            refreshAgain = true
            return
        }
        loading = true
        locate(function() {
            var url = "https://api.open-meteo.com/v1/forecast?latitude=" + lat + "&longitude=" + lon
                + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,is_day,weather_code,wind_speed_10m"
                + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"
                + "&timezone=auto&forecast_days=7"
                + "&temperature_unit=" + (fahrenheit ? "fahrenheit" : "celsius")
                + "&wind_speed_unit=" + (fahrenheit ? "mph" : "ms")
            getJson(url, function(r) {
                if (!r.current || !r.daily) { finish(false); return }
                current = {
                    temp: r.current.temperature_2m,
                    feels: r.current.apparent_temperature,
                    humidity: r.current.relative_humidity_2m,
                    wind: r.current.wind_speed_10m,
                    code: r.current.weather_code,
                    isDay: r.current.is_day
                }
                var days = []
                for (var i = 0; i < r.daily.time.length; i++) {
                    var p = r.daily.time[i].split("-")
                    days.push({
                        date: new Date(parseInt(p[0]), parseInt(p[1]) - 1, parseInt(p[2])),
                        code: r.daily.weather_code[i],
                        max: r.daily.temperature_2m_max[i],
                        min: r.daily.temperature_2m_min[i],
                        pop: r.daily.precipitation_probability_max[i]
                    })
                }
                daily = days
                updated = new Date()
                finish(true)
            }, function() { finish(false) })
        }, function() { finish(false) })
    }

    Timer {
        interval: Math.max(5, plasmoid.configuration.updateMinutes) * 60 * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    // no data yet (offline at login, etc.): retry quickly
    Timer {
        interval: 60 * 1000
        running: root.failed
        repeat: true
        onTriggered: root.refresh()
    }

    onCfgCityChanged: {
        lat = NaN
        resolvedFor = "|"
        refresh()
    }
    onCfgUnitsChanged: refresh()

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

        // panel thickness: height on a horizontal panel, width on a vertical one
        readonly property real thick: root.vertical ? width : height
        readonly property int cfgSize: plasmoid.configuration.fontSize
        readonly property int fontPx: cfgSize > 0
                                      ? cfgSize
                                      : (thick < 36 ? Math.max(10, Math.round(thick * 0.3333)) : 12)
        readonly property bool showText: plasmoid.configuration.showCondition && !root.vertical
        readonly property int cfgIcon: plasmoid.configuration.iconSize
        // chosen size, but never larger than the panel (it would be clipped)
        readonly property int iconPx: cfgIcon > 0
                                      ? Math.max(12, Math.min(cfgIcon, Math.round(thick) - 2))
                                      : (root.vertical ? Math.max(16, Math.round(thick * 0.5))
                                                       : (thick < 36 ? Math.max(18, Math.round(thick * 0.7)) : Math.min(28, Math.round(thick) - 2)))
        readonly property real textW: Math.min(Math.round(fontPx * 10.5), Math.max(metricsTemp.width,
                                                             showText ? metricsCond.width : 0))

        Layout.fillHeight: !root.vertical
        Layout.fillWidth: root.vertical
        Layout.minimumWidth: root.vertical ? 0 : row.width + 20
        Layout.preferredWidth: root.vertical ? -1 : row.width + 20
        // vertical panel: a square cell with the icon and a small temperature badge
        Layout.minimumHeight: root.vertical ? Math.max(36, Math.round(thick * 0.9)) : 0
        Layout.preferredHeight: root.vertical ? Math.max(36, Math.round(thick * 0.9)) : -1

        TextMetrics {
            id: metricsTemp
            font.family: root.fontFamily
            font.bold: root.fontBold
            font.pixelSize: compact.fontPx
            text: "-00°C"
        }
        TextMetrics {
            id: metricsCond
            font.family: root.fontFamily
            font.bold: root.fontBold
            font.pixelSize: compact.fontPx
            text: root.widestCondition()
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

        // ── vertical panel: icon + temperature badge in the corner ──
        Item {
            id: vcell
            visible: root.vertical
            anchors.fill: parent

            Kirigami.Icon {
                id: vicon
                width: compact.iconPx
                height: compact.iconPx
                anchors.centerIn: parent
                source: root.current ? root.iconUrl(root.current.code, root.current.isDay)
                                     : Qt.resolvedUrl("../icons/" + (root.failed ? "weather-none-available" : "weather-few-clouds") + ".svg")
                isMask: true
                color: PlasmaCore.ColorScope.textColor
                smooth: true
                opacity: root.current || root.failed ? 1.0 : 0.5
            }
            Rectangle {
                // the "20°" badge, top right (just the number and the degree sign)
                readonly property int bPx: Math.max(10, Math.min(13, Math.round(compact.thick * 0.19)))
                height: bPx + 6
                width: Math.max(height, badgeLabel.implicitWidth + 8)
                radius: height / 2
                anchors.top: parent.top
                anchors.topMargin: Math.max(1, Math.round(parent.height * 0.06))
                anchors.right: parent.right
                anchors.rightMargin: Math.max(2, Math.round(parent.width * 0.08))
                color: Qt.rgba(PlasmaCore.Theme.backgroundColor.r, PlasmaCore.Theme.backgroundColor.g,
                               PlasmaCore.Theme.backgroundColor.b, 0.88)
                border.width: 1
                border.color: Qt.rgba(PlasmaCore.Theme.textColor.r, PlasmaCore.Theme.textColor.g,
                                      PlasmaCore.Theme.textColor.b, 0.18)
                PlasmaComponents3.Label {
                    id: badgeLabel
                    anchors.centerIn: parent
                    font.family: root.fontFamily
                    font.bold: root.fontBold
                    font.pixelSize: parent.bPx
                    text: root.current ? Math.round(root.current.temp) + "°" : "—"
                }
            }
        }

        Row {
            id: row
            visible: !root.vertical
            anchors.centerIn: parent
            spacing: 7

            Kirigami.Icon {
                width: compact.iconPx
                height: compact.iconPx
                anchors.verticalCenter: parent.verticalCenter
                source: root.current ? root.iconUrl(root.current.code, root.current.isDay)
                                     : Qt.resolvedUrl("../icons/" + (root.failed ? "weather-none-available" : "weather-few-clouds") + ".svg")
                isMask: true
                color: PlasmaCore.ColorScope.textColor
                smooth: true
                opacity: root.current || root.failed ? 1.0 : 0.5
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: compact.textW
                spacing: 0

                PlasmaComponents3.Label {

                    font.family: root.fontFamily
                    width: parent.width
                    elide: Text.ElideRight
                    font.bold: root.fontBold
                    font.pixelSize: compact.fontPx
                    text: root.current ? root.tempText(root.current.temp) : "—"
                }
                PlasmaComponents3.Label {
                    font.family: root.fontFamily
                    width: parent.width
                    visible: compact.showText
                    elide: Text.ElideRight
                    font.bold: root.fontBold
                    font.pixelSize: compact.fontPx
                    text: root.current ? root.conditionText(root.current.code)
                                       : (root.failed ? (root.ru ? "Нет данных" : "No data")
                                                      : (root.ru ? "Загрузка…" : "Loading…"))
                }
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

    // ── Forecast flyout ────────────────────────────────────
    Plasmoid.fullRepresentation: Item {
        id: flyout

        Layout.minimumWidth: PlasmaCore.Units.gridUnit * 20
        Layout.minimumHeight: PlasmaCore.Units.gridUnit * 25
        Layout.preferredWidth: PlasmaCore.Units.gridUnit * 20
        Layout.preferredHeight: PlasmaCore.Units.gridUnit * 25

        function windText(w) {
            return Math.round(w) + (root.fahrenheit ? " mph" : (root.ru ? " м/с" : " m/s"))
        }
        function dayLabel(i, d) {
            if (i === 0) return root.ru ? "Сегодня" : "Today"
            if (i === 1) return root.ru ? "Завтра" : "Tomorrow"
            return root.capitalize(Qt.locale().dayName(d.getDay(), Locale.LongFormat))
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: PlasmaCore.Units.largeSpacing
            spacing: PlasmaCore.Units.smallSpacing

            // location + refresh
            RowLayout {
                Layout.fillWidth: true
                PlasmaComponents3.Label {
                    font.family: root.fontFamily
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.bold: true
                    text: root.placeName.length ? root.placeName : (root.ru ? "Погода" : "Weather")
                }
                PlasmaComponents3.ToolButton {
                    icon.name: "view-refresh"
                    enabled: !root.loading
                    onClicked: root.refresh()
                }
            }

            // no data
            PlasmaComponents3.Label {
                font.family: root.fontFamily
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.current === null
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.WordWrap
                opacity: 0.7
                text: root.failed
                      ? ((root.ru ? "Не удалось получить данные о погоде.\nПроверьте подключение к интернету."
                                  : "Couldn't load the weather.\nCheck your internet connection.")
                         + (root.lastError.length ? "\n\n" + root.lastError : ""))
                      : (root.ru ? "Загрузка…" : "Loading…")
            }

            // current conditions
            RowLayout {
                Layout.fillWidth: true
                visible: root.current !== null
                spacing: PlasmaCore.Units.largeSpacing

                Kirigami.Icon {
                    Layout.preferredWidth: PlasmaCore.Units.gridUnit * 4
                    Layout.preferredHeight: PlasmaCore.Units.gridUnit * 4
                    source: root.current ? root.iconUrl(root.current.code, root.current.isDay) : ""
                    isMask: true
                    color: PlasmaCore.Theme.textColor
                    smooth: true
                }
                ColumnLayout {
                    spacing: 0
                    PlasmaComponents3.Label {
                        font.family: root.fontFamily
                        font.pixelSize: PlasmaCore.Units.gridUnit * 2.6
                        text: root.current ? root.tempText(root.current.temp) : ""
                    }
                    PlasmaComponents3.Label {
                        font.family: root.fontFamily
                        text: root.current ? root.conditionText(root.current.code) : ""
                    }
                }
            }

            PlasmaComponents3.Label {

                font.family: root.fontFamily
                visible: root.current !== null
                opacity: 0.75
                text: root.current
                      ? ((root.ru ? "Ощущается как " : "Feels like ") + root.tempText(root.current.feels)
                         + "   •   " + (root.ru ? "Влажность " : "Humidity ") + Math.round(root.current.humidity) + "%"
                         + "   •   " + (root.ru ? "Ветер " : "Wind ") + flyout.windText(root.current.wind))
                      : ""
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            Rectangle {
                visible: root.current !== null
                Layout.fillWidth: true
                Layout.topMargin: PlasmaCore.Units.smallSpacing
                height: 1
                color: PlasmaCore.Theme.textColor
                opacity: 0.15
            }

            // 7-day forecast
            Repeater {
                model: root.current !== null ? root.daily : []

                RowLayout {
                    Layout.fillWidth: true
                    spacing: PlasmaCore.Units.smallSpacing

                    PlasmaComponents3.Label {

                        font.family: root.fontFamily
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: flyout.dayLabel(index, modelData.date)
                    }
                    PlasmaComponents3.Label {
                        font.family: root.fontFamily
                        visible: modelData.pop !== undefined && modelData.pop !== null && modelData.pop >= 20
                        opacity: 0.6
                        font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                        text: modelData.pop + "%"
                    }
                    Kirigami.Icon {
                        Layout.preferredWidth: PlasmaCore.Units.iconSizes.smallMedium
                        Layout.preferredHeight: PlasmaCore.Units.iconSizes.smallMedium
                        source: root.iconUrl(modelData.code, 1)
                        isMask: true
                        color: PlasmaCore.Theme.textColor
                        smooth: true
                    }
                    PlasmaComponents3.Label {
                        font.family: root.fontFamily
                        Layout.preferredWidth: PlasmaCore.Units.gridUnit * 2.5
                        horizontalAlignment: Text.AlignRight
                        text: Math.round(modelData.max) + "°"
                    }
                    PlasmaComponents3.Label {
                        font.family: root.fontFamily
                        Layout.preferredWidth: PlasmaCore.Units.gridUnit * 2.5
                        horizontalAlignment: Text.AlignRight
                        opacity: 0.6
                        text: Math.round(modelData.min) + "°"
                    }
                }
            }

            Item {
                Layout.fillHeight: true
                visible: root.current !== null
            }

            PlasmaComponents3.Label {

                font.family: root.fontFamily
                visible: root.current !== null
                Layout.fillWidth: true
                opacity: 0.5
                font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                text: (root.ru ? "Обновлено " : "Updated ")
                      + (root.updated ? Qt.formatTime(root.updated, "HH:mm") : "")
                      + "  •  Open-Meteo"
            }
        }
    }
}
