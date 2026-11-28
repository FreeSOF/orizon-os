/*
    ORIZON adaptation of org.kde.plasma.notifications (KDE Plasma 5.27)

    SPDX-FileCopyrightText: 2018-2019 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL

    The original applet only loads inside KDE's own system tray (it declares
    FormFactors "desktop"), so it cannot sit on a panel by itself. Here the same
    notification centre — history, jobs, do-not-disturb and the popup windows — is
    hosted by the ORIZON tray instead. The host stays alive for the whole session:
    it receives notifications (popups) and keeps the unread counters for the bell.
*/

import QtQuick 2.8
import QtQml 2.15

import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.kquickcontrolsaddons 2.0 as KQCAddons
import org.kde.kcoreaddons 1.0 as KCoreAddons

import org.kde.notificationmanager 1.0 as NotificationManager
import "stubs" as Notifications

import "global"

Item {
    id: root

    // for the widget: counters and state of the bell
    readonly property int unreadCount: Math.min(99, historyModel.unreadNotificationsCount)
    readonly property int activeCount: Globals.popupNotificationsModel.activeNotificationsCount
    readonly property int jobsCount: historyModel.activeJobsCount
    readonly property int jobsPercentage: historyModel.jobsPercentage
    readonly property bool inhibited: Globals.inhibited || !NotificationManager.Server.valid
    readonly property bool serverValid: NotificationManager.Server.valid

    // the history page; the widget moves it into its flyout
    readonly property Item page: fullRep
    signal closeRequested()

    readonly property string tooltipText: {
        var lines = []
        if (jobAggregator.count > 0) {
            lines.push(i18ndp("plasma_applet_org.kde.plasma.notifications", "%1 running job", "%1 running jobs", jobAggregator.count))
        }
        if (!NotificationManager.Server.valid) {
            lines.push(i18nd("plasma_applet_org.kde.plasma.notifications", "Notification service not available"))
        } else {
            // Any notification newer than "lastRead" counts as unread, even when its popup is on screen
            var actualUnread = historyModel.unreadNotificationsCount - Globals.popupNotificationsModel.activeNotificationsCount
            if (actualUnread > 0) {
                lines.push(i18ndp("plasma_applet_org.kde.plasma.notifications", "%1 unread notification", "%1 unread notifications", actualUnread))
            }
            if (Globals.inhibited) {
                lines.push(i18nd("plasma_applet_org.kde.plasma.notifications", "Do not disturb mode active; middle-click to exit"))
            } else {
                if (lines.length === 0) {
                    lines.push(i18nd("plasma_applet_org.kde.plasma.notifications", "No unread notifications"))
                }
                lines.push(i18nd("plasma_applet_org.kde.plasma.notifications", "Middle-click to enter do not disturb mode"))
            }
        }
        return lines.join("\n")
    }

    // for the flyout header: history size, do not disturb
    readonly property int historyCount: historyModel.count
    readonly property int expiredCount: historyModel.expiredNotificationsCount
    // when an automatic "do not disturb" ends ("" for a manual one)
    readonly property string dndUntilText: {
        if (!Globals.inhibited) return ""
        var until = notificationSettings.notificationsInhibitedUntil
        var ms = until ? until.getTime() : NaN
        if (isNaN(ms) || ms <= Date.now()) return ""
        var d = new Date(ms), now = new Date()
        if (ms - now.getTime() > 300 * 24 * 3600 * 1000) return ""       // "until manually disabled" is stored as one year ahead
        var sameDay = d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth() && d.getDate() === now.getDate()
        return Qt.formatDateTime(d, sameDay ? "HH:mm" : "ddd HH:mm")
    }
    function dndUntil(date) {
        notificationSettings.notificationsInhibitedUntil = date
        notificationSettings.save()
    }
    function dndOff() { Globals.revokeInhibitions() }
    function clearHistory() { historyModel.clear(NotificationManager.Notifications.ClearExpired) }

    function toggleDnd() { Globals.toggleDoNotDisturbMode() }
    function popupClosed() {
        historyModel.lastRead = undefined          // everything shown counts as read now
        historyModel.collapseAllGroups()
    }
    function openSettings() { KQCAddons.KCMShell.openSystemSettings("kcm_notifications") }

    // used by the history page
    function closePlasmoid() { root.closeRequested() }
    function action_clearHistory() {
        historyModel.clear(NotificationManager.Notifications.ClearExpired)
    }
    function action_configure() { openSettings() }

    NotificationManager.Settings {
        id: notificationSettings
    }

    NotificationManager.Notifications {
        id: historyModel
        showExpired: true
        showDismissed: true
        showJobs: notificationSettings.jobsInNotifications
        sortMode: NotificationManager.Notifications.SortByTypeAndUrgency
        groupMode: NotificationManager.Notifications.GroupApplicationsFlat
        groupLimit: 2
        expandUnread: true
        blacklistedDesktopEntries: notificationSettings.historyBlacklistedApplications
        blacklistedNotifyRcNames: notificationSettings.historyBlacklistedServices
        urgencies: {
            var urgencies = NotificationManager.Notifications.CriticalUrgency
                          | NotificationManager.Notifications.NormalUrgency;
            if (notificationSettings.lowPriorityHistory) {
                urgencies |= NotificationManager.Notifications.LowUrgency;
            }
            return urgencies;
        }

        // (the stock applet closed its popup when the history became empty; here the flyout also holds
        //  the do-not-disturb switch, so it stays open)
    }

    Notifications.JobAggregator {
        id: jobAggregator
        sourceModel: NotificationManager.Notifications {
            id: jobAggregatorModel
            showExpired: historyModel.showExpired
            showDismissed: historyModel.showDismissed
            showJobs: historyModel.showJobs
            showNotifications: false
            blacklistedDesktopEntries: historyModel.blacklistedDesktopEntries
            blacklistedNotifyRcNames: historyModel.blacklistedNotifyRcNames
            urgencies: historyModel.urgencies
        }
    }

    FullRepresentation {
        id: fullRep
        showHeader: false
        anchors.fill: parent          // re-evaluated when the tray reparents the page into its flyout
    }

    Component.onCompleted: {
        // Makes the popups follow the tray (position, screen) — see Globals.qml
        Globals.adopt(Plasmoid.self);
    }
}
