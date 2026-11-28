/*
 * EXPERIMENTAL: keyboard layout indicator for the ORIZON lock screen.
 *
 * Kept in its own file and loaded through a Loader (see LockScreenUi.qml):
 * if the Plasma module imported below is not available, only this
 * indicator disappears — the lock screen itself keeps working.
 *
 * Shows "EN" / "RU" / ...; click or mouse wheel switches the layout.
 */
import QtQuick 2.15
import org.kde.plasma.workspace.components 2.0 as PW

Item {
    id: ind
    property real fontSize: 13

    width: label.implicitWidth
    height: label.implicitHeight

    // xkb short name -> label; every English variant shows as EN
    function toCode(shortName) {
        var c = (shortName || "").toLowerCase()
        if (c === "us" || c === "gb" || c === "en" || c === "au" || c === "ca"
                || c === "ie" || c === "nz")
            return "EN"
        return c.toUpperCase()
    }

    // next layout (the click is taken by the corner item of the lock screen)
    function next() { if (sw.hasMultipleKeyboardLayouts) sw.keyboardLayout.switchToNextLayout() }

    // Plasma's own switcher: provides layoutNames and the wheel handling
    PW.KeyboardLayoutSwitcher {
        id: sw
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
    }

    Text {
        id: label
        objectName: "layoutLabel"
        text: ind.toCode(sw.layoutNames.shortName)
        color: "#ffffff"
        opacity: 0.9
        font.pixelSize: ind.fontSize
        font.weight: Font.DemiBold
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -6
        enabled: sw.hasMultipleKeyboardLayouts
        cursorShape: Qt.PointingHandCursor
        onClicked: sw.keyboardLayout.switchToNextLayout()
    }
}
