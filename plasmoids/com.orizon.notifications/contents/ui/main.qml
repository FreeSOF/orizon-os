import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

// ORIZON Notifications — the notification centre as its own taskbar widget (it used to live
// inside the system tray). It hosts KDE's real notification machinery (see notifications/):
//   * the popup windows ("toasts") for new notifications,
//   * the history with jobs, and do-not-disturb,
//   * a bell with the number of unread notifications.
// Put it right after the clock. Left click opens the centre, middle click toggles Do not disturb.
Item {
    id: root

    readonly property bool ru: Qt.locale().name.indexOf("ru") === 0
    readonly property var cfg: plasmoid.configuration
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    readonly property var notif: notifLoader.status === Loader.Ready ? notifLoader.item : null
    readonly property bool failed: notifLoader.status === Loader.Error

    function t(rus, eng) { return ru ? rus : eng }

    // why the notification centre did not load (shown in the tooltip and in the flyout, so it can be reported)
    property string loadError: ""
    function findLoadError() {
        try {
            var c = Qt.createComponent(Qt.resolvedUrl("notifications/NotificationsHost.qml"))
            if (c.status === Component.Error) loadError = c.errorString()
            else if (c.status === Component.Ready) {
                // the file itself is fine: an import / a singleton / a missing system module is the usual cause
                loadError = t("Файл загружается, но центр не создаётся (проверьте журнал plasmashell)", "The file loads but the centre cannot be created (see the plasmashell log)")
            }
        } catch (e) { loadError = String(e) }
    }

    Plasmoid.preferredRepresentation: Plasmoid.compactRepresentation
    Plasmoid.icon: "preferences-desktop-notification"
    Plasmoid.toolTipMainText: t("Уведомления", "Notifications")
    Plasmoid.toolTipSubText: failed ? t("Центр уведомлений не загрузился: нажмите, чтобы увидеть причину", "The notification centre failed to load: click to see why")
                                    : (notif ? notif.tooltipText : "")

    // The host lives for the whole session: it receives the notifications and keeps the counters
    Loader {
        id: notifLoader
        source: "notifications/NotificationsHost.qml"
        width: 0
        height: 0
        visible: false
        onStatusChanged: {
            if (status === Loader.Error) { console.warn("ORIZON notifications: the notification centre failed to load"); root.findLoadError() }
        }
    }
    Connections {
        target: root.notif
        function onCloseRequested() { plasmoid.expanded = false }
    }
    Connections {
        target: plasmoid
        function onExpandedChanged() {
            if (!plasmoid.expanded && root.notif) root.notif.popupClosed()
        }
    }

    // ── taskbar representation ─────────────────────────────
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
        readonly property int iconPx: root.cfg.iconSize > 0
                                      ? Math.max(12, Math.min(root.cfg.iconSize, Math.round(thick) - 4))
                                      : (thick < 36 ? Math.max(14, Math.round(thick * 0.45)) : 18)
        // the cell grows with the icon, so a big bell never gets cramped
        readonly property real cell: Math.max(36, iconPx + 18)
        readonly property bool dnd: root.failed || (root.notif !== null && root.notif.inhibited)

        Layout.fillHeight: !root.vertical
        Layout.fillWidth: root.vertical
        Layout.minimumWidth: root.vertical ? 0 : cell
        Layout.preferredWidth: root.vertical ? -1 : cell
        Layout.maximumWidth: root.vertical ? Number.POSITIVE_INFINITY : cell
        Layout.minimumHeight: root.vertical ? cell : 0
        Layout.preferredHeight: root.vertical ? cell : -1
        Layout.maximumHeight: root.vertical ? cell : Number.POSITIVE_INFINITY

        Rectangle {
            anchors.fill: parent
            anchors.topMargin: root.vertical ? 1 : 3
            anchors.bottomMargin: root.vertical ? 1 : 3
            anchors.leftMargin: root.vertical ? 4 : 0
            anchors.rightMargin: root.vertical ? 4 : 0
            radius: 6
            color: PlasmaCore.Theme.textColor
            opacity: area.pressed ? 0.20 : (area.containsMouse ? 0.10 : 0.0)
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }

        // The bell is centred in the cell and nothing else takes part in that: the counter below
        // is only an overlay. (Before, the counter was counted into the size of the icon's holder,
        // so the bell crept sideways whenever the size changed or a counter appeared.)
        Glyph {
            id: bell
            width: compact.iconPx
            height: compact.iconPx
            anchors.centerIn: parent
            name: compact.dnd ? "bell-off" : "bell"
            opacity: root.failed ? 0.5 : 1.0
        }

        Rectangle {
            id: badge
            visible: root.cfg.showBadge && root.notif !== null && root.notif.unreadCount > 0
            height: Math.max(11, Math.round(compact.iconPx * 0.58))
            width: Math.max(height, badgeText.implicitWidth + 6)
            radius: height / 2
            x: Math.min(compact.width - width - 1, bell.x + bell.width - width * 0.55)
            y: Math.max(1, bell.y - height * 0.3)
            color: PlasmaCore.Theme.highlightColor
            PlasmaComponents3.Label {
                id: badgeText
                anchors.centerIn: parent
                font.pixelSize: Math.round(parent.height * 0.72)
                color: PlasmaCore.Theme.highlightedTextColor
                text: root.notif ? root.notif.unreadCount : ""
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            onClicked: {
                if (mouse.button === Qt.MiddleButton) {
                    if (root.notif) root.notif.toggleDnd()
                } else {
                    plasmoid.expanded = !plasmoid.expanded        // also when the centre did not load: the flyout then says why
                }
            }
        }
    }

    // ── flyout: do not disturb, clear, and the history of this session ──
    Plasmoid.fullRepresentation: Item {
        id: flyout

        Layout.minimumWidth: PlasmaCore.Units.gridUnit * 22
        Layout.preferredWidth: PlasmaCore.Units.gridUnit * 22
        Layout.minimumHeight: PlasmaCore.Units.gridUnit * 30
        Layout.preferredHeight: PlasmaCore.Units.gridUnit * 30

        // The history page belongs to the notification host; show it here, below our header
        function attach() {
            if (root.notif) root.notif.page.parent = slot
        }
        Connections {
            target: root
            function onNotifChanged() { flyout.attach() }
        }
        Component.onCompleted: attach()
        Component.onDestruction: { if (root.notif) root.notif.page.parent = root.notif }

        // "do not disturb" for a while: the same choices as in KDE
        function dndFor(kind) {
            if (!root.notif) return
            var d = new Date()
            if (kind === "1h") d.setHours(d.getHours() + 1)
            else if (kind === "4h") d.setHours(d.getHours() + 4)
            else if (kind === "evening") d.setHours(20, 0, 0, 0)
            else if (kind === "morning") { d.setDate(d.getDate() + 1); d.setHours(6, 0, 0, 0) }
            else d.setFullYear(d.getFullYear() + 1)                  // until switched off (stored as one year ahead)
            d.setSeconds(0, 0)
            root.notif.dndUntil(d)
        }

        QQC2.Menu {
            id: dndMenu
            QQC2.MenuItem { text: root.t("На 1 час", "For 1 hour");  onTriggered: flyout.dndFor("1h") }
            QQC2.MenuItem { text: root.t("На 4 часа", "For 4 hours"); onTriggered: flyout.dndFor("4h") }
            QQC2.MenuItem {
                visible: new Date().getHours() < 20
                height: visible ? implicitHeight : 0
                text: root.t("До вечера", "Until this evening")
                onTriggered: flyout.dndFor("evening")
            }
            QQC2.MenuItem { text: root.t("До завтрашнего утра", "Until tomorrow morning"); onTriggered: flyout.dndFor("morning") }
            QQC2.MenuItem { text: root.t("Пока я не отключу", "Until I turn it off"); onTriggered: flyout.dndFor("manual") }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // header: do not disturb, clear all, settings
            RowLayout {
                Layout.fillWidth: true
                Layout.margins: PlasmaCore.Units.smallSpacing
                spacing: PlasmaCore.Units.smallSpacing

                PlasmaComponents3.Switch {
                    id: dndSwitch
                    Layout.fillWidth: true
                    enabled: root.notif !== null && root.notif.serverValid
                    text: root.t("Не беспокоить", "Do not disturb")
                    checked: root.notif ? root.notif.inhibited : false
                    onToggled: {
                        var wantOn = checked
                        // the real state decides, not the click: restore the binding
                        checked = Qt.binding(function() { return root.notif ? root.notif.inhibited : false })
                        if (!root.notif) return
                        if (wantOn) dndMenu.popup(dndSwitch, 0, dndSwitch.height)    // ask for how long
                        else root.notif.dndOff()
                    }
                }
                PlasmaComponents3.ToolButton {
                    icon.name: "edit-clear-history"
                    text: root.t("Очистить", "Clear all")
                    display: PlasmaComponents3.AbstractButton.TextBesideIcon
                    enabled: root.notif !== null && root.notif.expiredCount > 0
                    onClicked: root.notif.clearHistory()
                    PlasmaComponents3.ToolTip { text: root.t("Очистить всю историю уведомлений", "Clear the whole notification history") }
                }
                PlasmaComponents3.ToolButton {
                    icon.name: "configure"
                    display: PlasmaComponents3.AbstractButton.IconOnly
                    onClicked: { if (root.notif) root.notif.openSettings() }
                    PlasmaComponents3.ToolTip { text: root.t("Настроить уведомления…", "Configure notifications…") }
                }
            }
            PlasmaComponents3.Label {
                visible: root.notif !== null && root.notif.inhibited
                Layout.fillWidth: true
                Layout.leftMargin: PlasmaCore.Units.largeSpacing
                Layout.rightMargin: PlasmaCore.Units.largeSpacing
                Layout.bottomMargin: PlasmaCore.Units.smallSpacing
                wrapMode: Text.WordWrap
                opacity: 0.7
                font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                text: root.notif && root.notif.dndUntilText.length > 0
                      ? root.t("Закончится автоматически: ", "Ends automatically: ") + root.notif.dndUntilText
                      : root.t("Включён, пока вы его не отключите.", "On until you turn it off.")
            }
            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: PlasmaCore.Theme.textColor
                opacity: 0.15
            }

            // the history of everything that arrived in this session
            Item {
                id: slot
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }
        PlasmaComponents3.Label {
            visible: root.failed
            anchors.fill: parent
            anchors.margins: PlasmaCore.Units.largeSpacing
            wrapMode: Text.Wrap
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            text: root.t("Центр уведомлений не загрузился.\n\n", "The notification centre failed to load.\n\n") + root.loadError
        }
        PlasmaComponents3.Label {
            visible: !root.failed && root.notif !== null && !root.notif.serverValid
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: PlasmaCore.Units.largeSpacing
            wrapMode: Text.Wrap
            opacity: 0.7
            text: root.t("Службу уведомлений занимает другая программа (dunst, mako, второй экземпляр виджета…).", "Another program owns the notification service (dunst, mako, a second copy of this widget…).")
        }
    }
}
