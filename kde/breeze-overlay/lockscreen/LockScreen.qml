/*
 * ORIZON lock screen entry point.
 *
 * kscreenlocker_greet loads THIS file (the package's "lockscreenmainscript"),
 * not LockScreenUi.qml. Without it Plasma silently falls back to Breeze.
 * The actual design lives in LockScreenUi.qml next to this file.
 *
 * Together with `X-Plasma-APIVersion=2` in the theme's metadata.desktop
 * (greeter refuses lock screens without it: "Lockscreen QML outdated").
 */
import QtQuick 2.15

Item {
    id: root
    property bool debug: false
    property string notification
    signal clearPassword()

    // These are magical properties that kscreenlocker looks for
    property bool viewVisible: false
    property bool suspendToRamSupported: false
    property bool suspendToDiskSupported: false

    // These are magical signals that kscreenlocker looks for
    signal suspendToDisk()
    signal suspendToRam()

    implicitWidth: 800
    implicitHeight: 600

    LockScreenUi {
        anchors.fill: parent
        suspendToRamSupported: root.suspendToRamSupported
        onSuspendRequested: root.suspendToRam()
    }
}
