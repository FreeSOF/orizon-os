import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore

// ORIZON "Show desktop": a thin strip at the far edge of the taskbar
// (like Windows). Click toggles the desktop through KWin's own
// "Show Desktop" action, so it behaves exactly like the stock button.
Item {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    Plasmoid.preferredRepresentation: Plasmoid.compactRepresentation
    Plasmoid.toolTipMainText: Qt.locale().name.indexOf("ru") === 0 ? "Показать рабочий стол" : "Show desktop"
    Plasmoid.icon: "user-desktop"

    PlasmaCore.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: disconnectSource(sourceName)
        function run(cmd) {
            connectSource(cmd)
        }
    }

    function toggleDesktop() {
        exec.run("qdbus org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut 'Show Desktop'")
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
        id: strip

        // horizontal panel: a thin vertical strip at the end; vertical panel: a thin horizontal strip
        Layout.fillHeight: !root.vertical
        Layout.fillWidth: root.vertical
        Layout.minimumWidth: root.vertical ? 0 : 12
        Layout.preferredWidth: root.vertical ? -1 : 12
        Layout.maximumWidth: root.vertical ? Number.POSITIVE_INFINITY : 12
        Layout.minimumHeight: root.vertical ? 12 : 0
        Layout.preferredHeight: root.vertical ? 12 : -1
        Layout.maximumHeight: root.vertical ? 12 : Number.POSITIVE_INFINITY

        // hover / pressed highlight
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: root.vertical ? 0 : 4
            anchors.bottomMargin: root.vertical ? 0 : 4
            anchors.leftMargin: root.vertical ? 4 : 0
            anchors.rightMargin: root.vertical ? 4 : 0
            radius: 4
            color: PlasmaCore.Theme.textColor
            opacity: area.pressed ? 0.22 : (area.containsMouse ? 0.12 : 0.0)
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }

        // the thin divider line
        Rectangle {
            width: root.vertical ? Math.round(parent.width * 0.5) : 1
            height: root.vertical ? 1 : Math.round(parent.height * 0.5)
            x: root.vertical ? Math.round((parent.width - width) / 2) : 3
            y: root.vertical ? 3 : Math.round((parent.height - height) / 2)
            color: PlasmaCore.Theme.textColor
            opacity: area.containsMouse ? 0.65 : 0.35
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            onClicked: root.toggleDesktop()
        }
    }
}
