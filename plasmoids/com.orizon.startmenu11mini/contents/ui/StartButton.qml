import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.kirigami 2.15 as Kirigami

// The start button on the taskbar (the ORIZON logo); its size can be set in the settings
Item {
    id: btn
    property var cfg
    property bool vertical: false

    readonly property real thick: vertical ? width : height
    readonly property int autoPx: thick < 36 ? Math.max(16, Math.round(thick * 0.55)) : Math.min(28, Math.round(thick) - 2)
    readonly property int iconPx: cfg.iconSize > 0 ? Math.max(12, Math.min(cfg.iconSize, Math.round(thick) - 2)) : autoPx
    readonly property bool darkText: (PlasmaCore.Theme.textColor.r + PlasmaCore.Theme.textColor.g + PlasmaCore.Theme.textColor.b) / 3 < 0.5
    readonly property string logo: cfg.icon.length > 0 ? cfg.icon
                                   : "/usr/share/pixmaps/orizon/" + (darkText ? "orizon-logo-black.png" : "orizon-logo-white.png")

    Layout.fillHeight: !vertical
    Layout.fillWidth: vertical
    Layout.minimumWidth: vertical ? 0 : Math.max(thick, iconPx + 18)
    Layout.preferredWidth: vertical ? -1 : Math.max(thick, iconPx + 18)
    Layout.maximumWidth: vertical ? Number.POSITIVE_INFINITY : Math.max(thick, iconPx + 18)
    Layout.minimumHeight: vertical ? Math.max(36, iconPx + 14) : 0
    Layout.preferredHeight: vertical ? Math.max(36, iconPx + 14) : -1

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

    Rectangle {
        anchors.fill: parent
        anchors.topMargin: btn.vertical ? 1 : 3
        anchors.bottomMargin: btn.vertical ? 1 : 3
        anchors.leftMargin: btn.vertical ? 4 : 0
        anchors.rightMargin: btn.vertical ? 4 : 0
        radius: 6
        color: PlasmaCore.Theme.textColor
        opacity: area.pressed ? 0.20 : (area.containsMouse ? 0.10 : 0.0)
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }
    Kirigami.Icon {
        anchors.centerIn: parent
        width: btn.iconPx
        height: btn.iconPx
        source: btn.logo
        fallback: "start-here-kde"
        smooth: true
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        onClicked: plasmoid.expanded = !plasmoid.expanded
    }
}
