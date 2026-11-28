import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// ORIZON App Tray — the tray of background applications, Windows style:
//   * a chevron opens a popup grid with every application that lives in the tray
//   * any application can be pinned to the panel and moved back to the tray
//     (right-click menu, or drag and drop between the popup and the panel)
//   * every application has one of three modes, also in the settings list of all known apps:
//       on the panel  /  in the tray (hidden icons)  /  only notifications (shown only when it needs attention)
//   * every icon has its own actions: open, application menu, close, force quit
// Applications come from the StatusNotifier ("tray icon") protocol through Plasma's
// "statusnotifieritem" data engine — the same source the standard tray uses.
Item {
    id: root

    readonly property bool ru: Qt.locale().name.indexOf("ru") === 0
    readonly property var cfg: plasmoid.configuration

    property var items: []                 // every listed application
    property bool dragging: false          // an icon is being dragged right now
    property bool dragPinned: false        // ... and it came from the panel
    property bool overChevron: false       // a pinned icon is being dragged right now over the tray chevron
    property Item chevronItem: null        // the chevron on the panel (drop target for pinned icons)

    readonly property var pinnedIds: cfg.pinnedIds.length > 0 ? cfg.pinnedIds.split(",") : []
    function isPinned(id) { return pinnedIds.indexOf(id) >= 0 }
    readonly property var onlyNotifIds: cfg.onlyNotifIds.length > 0 ? cfg.onlyNotifIds.split(",") : []
    function isOnlyNotif(id) { return onlyNotifIds.indexOf(id) >= 0 }

    // what is shown on the panel: pinned applications, in the order they were pinned,
    // plus (optionally) applications that currently ask for attention
    readonly property var panelItems: {
        var out = [], used = {}
        for (var i = 0; i < pinnedIds.length; i++) {
            for (var j = 0; j < items.length; j++) {
                if (items[j].id === pinnedIds[i] && !used[items[j].id]) { out.push(items[j]); used[items[j].id] = true }
            }
        }
        // applications that ask for attention come to the panel (all of them, or only the "only notifications" ones)
        for (var k = 0; k < items.length; k++) {
            if (!cfg.attentionOnPanel && !isOnlyNotif(items[k].id)) continue
            if (items[k].status === "NeedsAttention" && !used[items[k].id]) { out.push(items[k]); used[items[k].id] = true }
        }
        return out
    }
    readonly property var popupItems: {
        var onPanel = {}
        for (var i = 0; i < panelItems.length; i++) onPanel[panelItems[i].id] = true
        var out = []
        for (var j = 0; j < items.length; j++) if (!onPanel[items[j].id] && !isOnlyNotif(items[j].id)) out.push(items[j])
        return out
    }

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property int chevronAngle: {
        switch (Plasmoid.location) {
        case PlasmaCore.Types.TopEdge: return 180
        case PlasmaCore.Types.LeftEdge: return 90
        case PlasmaCore.Types.RightEdge: return -90
        default: return 0
        }
    }

    Plasmoid.preferredRepresentation: Plasmoid.compactRepresentation
    Plasmoid.icon: "preferences-system-tray"
    Plasmoid.toolTipMainText: ru ? "Трей приложений" : "App tray"
    Plasmoid.hideOnWindowDeactivate: !root.dragging       // keep the popup alive while an icon is dragged out of it

    function t(rus, eng) { return ru ? rus : eng }
    function sh(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }

    // ── application list (StatusNotifier items) ────────────
    PlasmaCore.DataSource {
        id: sni
        engine: "statusnotifieritem"
        interval: 0
        onSourceAdded: connectSource(source)
        onSourceRemoved: { disconnectSource(source); root.rebuild() }
        onNewData: root.rebuild()
        Component.onCompleted: { connectedSources = sources; root.rebuild() }
    }

    function rebuild() {
        var list = []
        var srcs = sni.connectedSources
        for (var i = 0; i < srcs.length; i++) {
            var d = sni.data[srcs[i]]
            if (!d) continue
            var status = d["Status"] || "Active"
            if (status === "Passive" && !cfg.showPassive) continue
            list.push({
                source: srcs[i],
                id: String(d["Id"] || srcs[i]).replace(/,/g, "_"),
                title: d["Title"] || "",
                tip: d["ToolTipTitle"] || d["Title"] || d["Id"] || "",
                tipSub: d["ToolTipSubTitle"] || "",
                icon: d["Icon"],
                iconName: d["IconName"] || "",
                attentionIcon: d["AttentionIcon"],
                attentionIconName: d["AttentionIconName"] || "",
                status: status
            })
        }
        list.sort(function(a, b) { return a.id < b.id ? -1 : (a.id > b.id ? 1 : 0) })
        items = list
        rememberApps(list)
    }

    // Like Windows, remember every application that ever had an icon: the settings page lists them all,
    // also when they are not running right now, so their mode can be chosen in advance.
    function rememberApps(list) {
        var known = []
        try { known = JSON.parse(cfg.knownApps) } catch (e) { known = [] }
        if (Object.prototype.toString.call(known) !== "[object Array]") known = []
        var byId = {}
        for (var i = 0; i < known.length; i++) byId[known[i].id] = known[i]
        var changed = false
        for (var j = 0; j < list.length; j++) {
            var it = list[j], k = byId[it.id]
            var name = it.title || it.tip || it.id
            if (!k) {
                known.push({ id: it.id, name: name, icon: it.iconName })
                changed = true
            } else if (!k.icon && it.iconName) {      // names stay as first seen: a tooltip changes all the time
                k.icon = it.iconName
                changed = true
            }
        }
        if (changed) cfg.knownApps = JSON.stringify(known)
    }
    Connections {
        target: root.cfg
        function onShowPassiveChanged() { root.rebuild() }
    }

    // ── actions on an application ──────────────────────────
    function op(info, name, params) {
        var service = sni.serviceForSource(info.source)
        if (!service) return null
        var operation = service.operationDescription(name)
        for (var k in params) operation[k] = params[k]
        return service.startOperationCall(operation)
    }
    function activate(info, pos) {
        var job = op(info, "Activate", { x: pos.x, y: pos.y })
        if (job) job.finished.connect(function() {
            // on failure (e.g. libappindicator apps) fall back to the application's own menu
            if (!job.result) root.appMenu(info, pos)
        })
        plasmoid.expanded = false
    }
    function secondaryActivate(info, pos) {
        op(info, "SecondaryActivate", { x: pos.x, y: pos.y })
    }
    function scroll(info, dx, dy) {
        if (dy !== 0) op(info, "Scroll", { delta: dy, direction: "Vertical" })
        if (dx !== 0) op(info, "Scroll", { delta: dx, direction: "Horizontal" })
    }
    // The application's own menu: the service hands us a native menu object; show it where asked.
    function appMenu(info, pos) {
        var job = op(info, "ContextMenu", { x: pos.x, y: pos.y })
        if (!job) return
        job.finished.connect(function() {
            var menu = job.result
            if (!menu) return
            try { menu.pos = Qt.point(pos.x, pos.y) } catch (e) {}
            try { menu.visible = true } catch (e2) {}
        })
    }
    // "End task": find the process behind the tray icon through D-Bus and stop it
    function terminateApp(info, force) {
        var bus = String(info.source).split("/")[0]
        exec.run("pid=$(dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus " +
                 "org.freedesktop.DBus.GetConnectionUnixProcessID string:" + sh(bus) + " 2>/dev/null | awk '/uint32/ {print $2}'); " +
                 "[ -n \"$pid\" ] && kill " + (force ? "-KILL" : "-TERM") + " \"$pid\"")
    }
    PlasmaCore.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: disconnectSource(sourceName)
        function run(cmd) { connectSource(cmd) }
    }

    // ── pin / unpin ────────────────────────────────────────
    function setPinned(id, on) {
        var list = pinnedIds.slice()
        var idx = list.indexOf(id)
        if (on && idx < 0) list.push(id)
        if (!on && idx >= 0) list.splice(idx, 1)
        plasmoid.configuration.pinnedIds = list.join(",")
        if (on) setOnlyNotif(id, false)                 // the modes exclude each other
    }
    function setOnlyNotif(id, on) {
        var list = onlyNotifIds.slice()
        var idx = list.indexOf(id)
        if (on && idx < 0) list.push(id)
        if (!on && idx >= 0) list.splice(idx, 1)
        plasmoid.configuration.onlyNotifIds = list.join(",")
        if (on) setPinned(id, false)
    }
    function dropId(drop) {
        var text = drop.text || ""
        return text.indexOf("orizon-tray:") === 0 ? text.substring(12) : ""
    }

    // ── panel representation ───────────────────────────────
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
        readonly property int iconPx: cfg.panelIconSize > 0 ? cfg.panelIconSize
                                                            : (thick < 36 ? Math.max(14, Math.round(thick * 0.45)) : 18)

        Layout.fillHeight: !root.vertical
        Layout.fillWidth: root.vertical
        Layout.minimumWidth: root.vertical ? 0 : row.implicitWidth + 4
        Layout.preferredWidth: root.vertical ? -1 : row.implicitWidth + 4
        Layout.minimumHeight: root.vertical ? row.implicitHeight + 8 : 0
        Layout.preferredHeight: root.vertical ? row.implicitHeight + 8 : -1

        // a row on a horizontal panel, a column on a vertical one
        GridLayout {
            id: row
            anchors.centerIn: parent
            flow: root.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
            rows: root.vertical ? 99 : 1
            columns: root.vertical ? 1 : 99
            rowSpacing: cfg.itemSpacing
            columnSpacing: cfg.itemSpacing

            // chevron: opens the popup; dropping a pinned icon on it moves the application back to the tray
            Item {
                id: chevron
                Component.onCompleted: root.chevronItem = chevron
                width: root.vertical ? compact.width : compact.iconPx + 14
                height: root.vertical ? compact.iconPx + 14 : compact.height
                Layout.preferredWidth: width
                Layout.preferredHeight: height

                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: root.vertical ? 1 : 3
                    anchors.bottomMargin: root.vertical ? 1 : 3
                    anchors.leftMargin: root.vertical ? 4 : 0
                    anchors.rightMargin: root.vertical ? 4 : 0
                    radius: 6
                    color: (root.dragging && root.dragPinned) ? PlasmaCore.Theme.highlightColor : PlasmaCore.Theme.textColor
                    opacity: (root.dragging && root.dragPinned) ? ((chevDrop.containsDrag || root.overChevron) ? 0.55 : 0.28)
                             : (chevArea.pressed ? 0.20 : (chevArea.containsMouse ? 0.10 : 0.0))
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                }
                Glyph {
                    anchors.centerIn: parent
                    width: compact.iconPx * 0.85
                    height: compact.iconPx * 0.85
                    name: "chevron"
                    // the arrow points where the popup opens: up for a bottom panel, down for a top one,
                    // sideways for a panel on the left / right; it turns around while the popup is open
                    rotation: root.chevronAngle + (plasmoid.expanded ? 180 : 0)
                    Behavior on rotation { NumberAnimation { duration: 150 } }
                }
                PlasmaCore.ToolTipArea {
                    anchors.fill: parent
                    mainText: root.t("Скрытые значки", "Hidden icons")
                    subText: (root.dragging && root.dragPinned) ? root.t("Отпустите, чтобы убрать в трей", "Drop to move to the tray") : ""
                }
                MouseArea {
                    id: chevArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: plasmoid.expanded = !plasmoid.expanded
                }
                DropArea {
                    id: chevDrop
                    anchors.fill: parent
                    keys: ["text/plain"]
                    onDropped: {
                        var id = root.dropId(drop)
                        if (id.length > 0) { root.setPinned(id, false); drop.acceptProposedAction() }
                    }
                }
            }

            // pinned applications
            Repeater {
                model: root.panelItems
                AppIcon {
                    tray: root
                    info: modelData
                    size: compact.iconPx
                    pinned: root.isPinned(modelData.id)
                    width: root.vertical ? compact.width : cell
                    height: root.vertical ? cell : compact.height
                    Layout.preferredWidth: width
                    Layout.preferredHeight: height
                }
            }

            // appears while an icon is dragged out of the popup: drop here to pin
            Item {
                visible: root.dragging && !root.dragPinned
                width: root.vertical ? compact.width : compact.iconPx + 14
                height: root.vertical ? compact.iconPx + 14 : compact.height
                Layout.preferredWidth: width
                Layout.preferredHeight: height

                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: root.vertical ? 1 : 3
                    anchors.bottomMargin: root.vertical ? 1 : 3
                    anchors.leftMargin: root.vertical ? 4 : 0
                    anchors.rightMargin: root.vertical ? 4 : 0
                    radius: 6
                    color: PlasmaCore.Theme.highlightColor
                    opacity: pinDrop.containsDrag ? 0.55 : 0.28
                }
                PlasmaComponents3.Label {
                    anchors.centerIn: parent
                    text: "+"
                    font.pixelSize: compact.iconPx
                }
                DropArea {
                    id: pinDrop
                    anchors.fill: parent
                    keys: ["text/plain"]
                    onDropped: {
                        var id = root.dropId(drop)
                        if (id.length > 0) { root.setPinned(id, true); drop.acceptProposedAction() }
                    }
                }
            }
        }
    }

    // ── popup: everything that lives in the tray ───────────
    Plasmoid.fullRepresentation: Item {
        id: flyout

        readonly property int cols: Math.max(1, cfg.popupColumns)
        readonly property int cell: cfg.popupIconSize + 18
        readonly property int rows: Math.max(1, Math.ceil(root.popupItems.length / cols))
        readonly property real margin: PlasmaCore.Units.largeSpacing
        readonly property real wantW: cols * cell + margin * 2
        readonly property real wantH: (root.popupItems.length === 0 ? PlasmaCore.Units.gridUnit * 3 : rows * cell) + margin * 2

        Layout.minimumWidth: wantW
        Layout.preferredWidth: wantW
        Layout.minimumHeight: wantH
        Layout.preferredHeight: wantH

        Grid {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: flyout.margin
            columns: flyout.cols
            spacing: 0

            Repeater {
                model: root.popupItems
                AppIcon {
                    tray: root
                    info: modelData
                    size: cfg.popupIconSize
                    cell: flyout.cell
                    pinned: false
                }
            }
        }

        PlasmaComponents3.Label {
            visible: root.popupItems.length === 0
            anchors.fill: parent
            anchors.margins: flyout.margin
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.WordWrap
            opacity: 0.7
            text: root.t("Нет фоновых приложений", "No background applications")
        }
    }
}
