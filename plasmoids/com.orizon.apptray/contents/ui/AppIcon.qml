import QtQuick 2.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 2.0 as PlasmaComponents2

// One application icon of the tray. Used both on the panel (pinned) and in the popup.
//   left click   : open / activate the application
//   middle click : secondary action of the application
//   wheel        : scroll action (e.g. volume of a player)
//   right click  : menu — open, application menu, pin / unpin, close, force quit
//   drag         : pick it up and drop it on the panel (pin) or into the popup (unpin)
Item {
    id: ai

    property var tray                 // main.qml root
    property var info: ({})           // item description (see main.qml rebuild())
    property int size: 22
    property bool pinned: false
    property real cell: size + 12

    // Pinned (panel) icons are dragged "by hand", without the system drag-and-drop, because that is
    // not reliable inside a panel: the icon simply follows the pointer, and letting go over the
    // chevron (the tray icon) moves the application back to the tray.
    property bool manualDrag: false
    property real dragDx: 0
    property real dragDy: 0
    property bool suppressClick: false

    width: cell
    height: cell
    z: manualDrag ? 100 : 0

    readonly property bool attention: info.status === "NeedsAttention"
    readonly property var iconSource: {
        if (attention) {
            if (info.attentionIcon) return info.attentionIcon
            if (info.attentionIconName) return info.attentionIconName
        }
        return info.icon || info.iconName
    }
    readonly property string label: info.tip || info.title || info.id || ""

    // is the point (x, y) of the mouse area over the tray chevron?
    function overChevron(mx, my) {
        var c = tray ? tray.chevronItem : null
        if (!c) return false
        var p = c.mapFromItem(area, mx, my)
        return p.x >= 0 && p.y >= 0 && p.x <= c.width && p.y <= c.height
    }

    function globalPoint(dx, dy) {
        return ai.mapToGlobal(dx === undefined ? width / 2 : dx, dy === undefined ? height / 2 : dy)
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: 6
        color: PlasmaCore.Theme.textColor
        opacity: area.pressed ? 0.20 : (area.containsMouse ? 0.12 : 0.0)
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }
    // small dot under an application that wants attention
    Rectangle {
        visible: ai.attention
        width: 6; height: 6; radius: 3
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 1
        color: PlasmaCore.Theme.highlightColor
    }

    PlasmaCore.IconItem {
        id: img
        anchors.centerIn: parent
        width: ai.size
        height: ai.size
        source: ai.iconSource
        active: area.containsMouse
        opacity: ai.manualDrag ? 0.85 : (ai.info.status === "Passive" ? 0.55 : 1.0)
        transform: Translate { x: ai.dragDx; y: ai.dragDy }
    }

    PlasmaCore.ToolTipArea {
        anchors.fill: parent
        mainText: ai.label
        subText: ai.info.tipSub || ""
        icon: ai.iconSource
    }

    // invisible stand-in that carries the drag
    Item {
        id: dragger
        width: ai.width
        height: ai.height
        Drag.active: area.drag.active
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.MoveAction
        Drag.mimeData: ({ "text/plain": "orizon-tray:" + (ai.info.id || "") })
        Drag.hotSpot: Qt.point(width / 2, height / 2)
        Drag.onActiveChanged: {
            tray.dragging = Drag.active
            tray.dragPinned = ai.pinned
        }
        Drag.onDragFinished: { dragger.x = 0; dragger.y = 0; tray.dragging = false }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        // popup icons use the system drag (they have to leave the popup window); pinned ones are handled by hand
        drag.target: ai.pinned ? null : dragger
        drag.threshold: 8

        property real pressX: 0
        property real pressY: 0

        onPressed: {
            ai.suppressClick = false
            pressX = mouse.x
            pressY = mouse.y
            if (mouse.button === Qt.LeftButton && !ai.pinned) {
                img.grabToImage(function(result) { dragger.Drag.imageSource = result.url })
            }
        }

        onPositionChanged: {
            if (!ai.pinned || !pressed || !(pressedButtons & Qt.LeftButton)) return
            var dx = mouse.x - pressX
            var dy = mouse.y - pressY
            if (!ai.manualDrag && Math.sqrt(dx * dx + dy * dy) < 8) return
            ai.manualDrag = true
            ai.dragDx = dx
            ai.dragDy = dy
            tray.dragPinned = true
            tray.dragging = true
            tray.overChevron = ai.overChevron(mouse.x, mouse.y)
        }
        onReleased: {
            if (!ai.manualDrag) return
            var onChevron = ai.overChevron(mouse.x, mouse.y)
            ai.manualDrag = false
            ai.dragDx = 0
            ai.dragDy = 0
            ai.suppressClick = true            // the release after a drag is not a click
            tray.overChevron = false
            tray.dragging = false
            if (onChevron) tray.setPinned(ai.info.id, false)
        }
        onCanceled: {
            ai.manualDrag = false
            ai.dragDx = 0
            ai.dragDy = 0
            tray.overChevron = false
            tray.dragging = false
        }
        onClicked: {
            if (ai.suppressClick) { ai.suppressClick = false; return }
            if (mouse.button === Qt.LeftButton) {
                tray.activate(ai.info, ai.globalPoint())
            } else if (mouse.button === Qt.MiddleButton) {
                tray.secondaryActivate(ai.info, ai.globalPoint())
            } else if (mouse.button === Qt.RightButton) {
                menu.openRelative()
            }
        }
        onWheel: {
            tray.scroll(ai.info, wheel.angleDelta.x, wheel.angleDelta.y)
        }
    }

    PlasmaComponents2.ContextMenu {
        id: menu
        visualParent: ai

        PlasmaComponents2.MenuItem {
            text: tray.t("Открыть", "Open")
            icon: "document-open"
            onClicked: tray.activate(ai.info, ai.globalPoint())
        }
        PlasmaComponents2.MenuItem {
            text: tray.t("Меню приложения…", "Application menu…")
            icon: "application-menu"
            onClicked: tray.appMenu(ai.info, ai.globalPoint(0, ai.height))
        }
        PlasmaComponents2.MenuItem { separator: true }
        PlasmaComponents2.MenuItem {
            text: ai.pinned ? tray.t("Убрать в трей", "Move to the tray")
                              : tray.t("Показывать на панели", "Show on the panel")
            icon: ai.pinned ? "arrow-down" : "arrow-up"
            onClicked: tray.setPinned(ai.info.id, !ai.pinned)
        }
        PlasmaComponents2.MenuItem {
            // Windows' "only show notifications": the icon hides until the application needs attention
            text: tray.isOnlyNotif(ai.info.id) ? tray.t("Показывать в трее", "Show in the tray")
                                               : tray.t("Только уведомления", "Only show notifications")
            icon: tray.isOnlyNotif(ai.info.id) ? "arrow-down" : "notifications"
            onClicked: tray.setOnlyNotif(ai.info.id, !tray.isOnlyNotif(ai.info.id))
        }
        PlasmaComponents2.MenuItem { separator: true }
        PlasmaComponents2.MenuItem {
            text: tray.t("Закрыть приложение", "Close application")
            icon: "window-close"
            onClicked: tray.terminateApp(ai.info, false)
        }
        PlasmaComponents2.MenuItem {
            text: tray.t("Завершить принудительно", "Force quit")
            icon: "process-stop"
            onClicked: tray.terminateApp(ai.info, true)
        }
    }
}
