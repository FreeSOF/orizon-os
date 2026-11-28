/*
 * ORIZON lock screen — same look as the ORIZON SDDM login screen.
 *
 * Visual layer is ported from kde/sddm/orizon/Main.qml (wallpaper, "glass"
 * clock, round avatar, user name, frosted password field). The data layer is
 * different: SDDM's `sddm.login()` / `userModel` do not exist on the lock
 * screen, so this file talks to kscreenlocker instead:
 *   authenticator.tryUnlock()               -> start the PAM conversation
 *   authenticator.respond(password)         -> send the password
 *   authenticator.onFailed / onSucceeded    -> result
 *   kscreenlocker_userName / _userImage     -> who is locked
 *
 * Relative paths below are relative to THIS file (contents/lockscreen/):
 *   images/…  and  wallpapers/…  live next to it, fonts/ is one level up.
 *
 * Preview without locking the session:
 *   kscreenlocker_greet --testing --theme com.orizon.orizon-dark
 */
import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15
import QtGraphicalEffects 1.0

Rectangle {
    id: root
    color: "#0d1117"

    // ── Texts (same wording as on the ORIZON SDDM login screen) ──
    readonly property string textPassword:       "Пароль"
    readonly property string textPromptPassword: "Введите пароль"
    readonly property string textLoginFailed:    "Неверный пароль"
    readonly property string textPressEnter:     "Нажмите Enter"
    readonly property string textSleep:          "Ждущий режим"

    // Provided by LockScreen.qml (kscreenlocker tells it whether sleep is possible)
    property bool suspendToRamSupported: false
    signal suspendRequested()

    // ── Who is locked (guarded: absent when run outside kscreenlocker) ──
    readonly property string userName: (typeof kscreenlocker_userName !== "undefined")
                                       ? kscreenlocker_userName : ""
    readonly property string userImage: {
        var p = (typeof kscreenlocker_userImage !== "undefined") ? String(kscreenlocker_userImage) : ""
        if (p === "") return ""
        return p.indexOf("://") === -1 ? "file://" + p : p
    }

    // Qt Quick software renderer (no GL): shader effects (mask/shadow) are not
    // drawn there, so the avatar/name fall back to plain items instead of vanishing.
    readonly property bool softwareRendering: GraphicsInfo.api === GraphicsInfo.Software

    // ── Responsive scale ────────────────────────────────────────────────
    // The design is drawn for 1920x1080 (= scale 1.0, identical to SDDM).
    // Smaller screens shrink everything proportionally (never below 0.55,
    // so text stays readable); bigger screens keep scale 1.0.
    readonly property real s: Math.max(0.55, Math.min(1.0, Math.min(root.width / 1920,
                                                                    root.height / 1080)))
    readonly property int iconSize: Math.round(Math.max(18, 22 * s))
    readonly property int pwWidth: Math.round(Math.max(200, 250 * s))
    readonly property int pwHeight: Math.round(Math.max(26, 32 * s))

    property int sizeAvatar: Math.round(66 * root.s)
    property string notification: ""
    property bool capsOn: false

    FontLoader { id: fontBold;  source: "../fonts/SFUIText-Semibold.otf" }
    FontLoader { id: fontClock; source: "../fonts/Schulevetica-Regular.otf" }

    // ── kscreenlocker events ────────────────────────────────────────────
    // Plasma 5.27 talks to PAM as a conversation (same as Breeze):
    //   authenticator.tryUnlock()        -> start the conversation
    //   onPromptForSecret(msg)           -> PAM is waiting for the password
    //   authenticator.respond(password)  -> send it
    //   onSucceeded / onFailed           -> result
    property bool hadPrompt: false
    property bool noPasswordUnlock: false

    // PAM's own "Пароль:" / "Password:" prompt is shown as our "Введите пароль"
    function promptText(msg) {
        return /парол|password/i.test(msg) ? root.textPromptPassword : msg
    }

    function showNotification(msg) {
        root.notification = msg
        notificationRemoveTimer.restart()
    }

    function submit() {
        if (root.noPasswordUnlock) {
            unlockAnim.start()
        } else {
            authenticator.respond(password.text)
        }
    }

    Connections {
        target: authenticator
        function onFailed() {
            root.hadPrompt = false
            password.text = ""
            password.showPass = false
            password.placeholderText = root.textLoginFailed
            password.placeholderTextColor = "white"
            shakeAnim.restart()
            retryTimer.restart()
        }
        function onSucceeded() {
            if (root.hadPrompt) {
                unlockAnim.start()
            } else {
                // Account without a password: unlock only on a deliberate Enter
                root.noPasswordUnlock = true
                password.placeholderText = root.textPressEnter
                password.placeholderTextColor = "white"
                password.forceActiveFocus()
            }
        }
        function onInfoMessage(msg) {
            root.hadPrompt = true
            root.showNotification(msg)
        }
        function onErrorMessage(msg) {
            root.showNotification(msg)
        }
        function onPrompt(msg) {
            root.hadPrompt = true
            root.showNotification(root.promptText(msg))
            password.secret = false
            password.forceActiveFocus()
        }
        function onPromptForSecret(msg) {
            // msg is only PAM's own "Пароль:" - the field already says that
            root.hadPrompt = true
            password.secret = true
            password.forceActiveFocus()
        }
    }

    // After a wrong password KDE blocks input for a moment, then PAM is restarted
    Timer {
        id: retryTimer
        interval: 3000
        onTriggered: {
            password.text = ""
            password.placeholderText = root.textPassword
            password.placeholderTextColor = "#66FFFFFF"
            authenticator.tryUnlock()
            password.forceActiveFocus()
        }
    }
    Timer {
        id: notificationRemoveTimer
        interval: 3000
        onTriggered: root.notification = ""
    }

    // Short fade-out on success, then hand control back to kscreenlocker.
    SequentialAnimation {
        id: unlockAnim
        NumberAnimation { target: root; property: "opacity"; to: 0; duration: 180 }
        ScriptAction { script: Qt.quit() }
    }

    // ── Wallpaper (same picture as the SDDM login screen) ───────────────
    Image {
        id: wallpaper
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        source: "images/background.webp"
        // webp plugin missing or file gone -> fall back to the lake wallpaper
        onStatusChanged: {
            if (status === Image.Error && source.toString().indexOf("lake.png") === -1)
                source = "wallpapers/lake.png"
        }
    }

    // Click anywhere -> keep keyboard focus in the password field
    MouseArea {
        anchors.fill: parent
        onClicked: password.forceActiveFocus()
    }

    // ── "Glass" clock: wallpaper with raised contrast, cut out by the digits ──
    BrightnessContrast {
        anchors.fill: parent
        source: wallpaper
        brightness: 0
        contrast: 0.3
        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: identclock
        }
    }

    // ── Frosted pill behind the password field ──────────────────────────
    FastBlur {
        anchors.fill: parent
        source: wallpaper
        radius: 32
        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: maskOfBlur
        }
    }
    Rectangle {
        id: maskOfBlur
        anchors.fill: parent
        color: "transparent"
        visible: false
        Rectangle {
            implicitWidth: root.pwWidth
            implicitHeight: root.pwHeight
            color: "#000"
            radius: Math.round(15 * root.s)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: baseOfUserDialog.anchors.bottomMargin + password.anchors.bottomMargin
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }

    // ── Clock (top centre) ──────────────────────────────────────────────
    Item {
        id: identclock
        width: parent.width
        height: parent.height
        opacity: 0.8
        Rectangle {
            height: Math.round(300 * root.s)
            width: Math.round(400 * root.s)
            anchors.horizontalCenter: parent.horizontalCenter
            color: "transparent"

            ColumnLayout {
                id: clock
                spacing: 2
                anchors.topMargin: Math.round(100 * root.s)
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom

                readonly property bool softwareRendering: GraphicsInfo.api === GraphicsInfo.Software
                property date currentTime: new Date()

                Label {
                    text: Qt.formatDateTime(clock.currentTime, "h:mm")
                    color: "white"
                    style: clock.softwareRendering ? Text.Outline : Text.Normal
                    styleColor: clock.softwareRendering ? "black" : "transparent"
                    font.pointSize: Math.max(24, 100 * root.s)
                    font.bold: true
                    font.family: fontClock.name
                    Layout.alignment: Qt.AlignHCenter
                }
                Label {
                    objectName: "dateLabel"
                    text: Qt.formatDateTime(clock.currentTime, "dddd, d MMMM")
                    color: "white"
                    style: clock.softwareRendering ? Text.Outline : Text.Normal
                    styleColor: clock.softwareRendering ? "black" : "transparent"
                    font.pointSize: Math.max(11, 20 * root.s)
                    font.weight: Font.DemiBold
                    font.capitalization: Font.Capitalize
                    font.family: fontClock.name
                    Layout.alignment: Qt.AlignHCenter
                }
                Timer {
                    interval: 1000
                    running: true
                    repeat: true
                    onTriggered: clock.currentTime = new Date()
                }
            }
        }
    }

    // ── Login block (bottom centre): avatar, name, password, hint ───────
    Rectangle {
        id: baseOfUserDialog
        objectName: "loginBlock"
        width: password.width
        height: sizeAvatar + password.height + greetingLabel.height
                + password.height + password.anchors.bottomMargin + Math.round(10 * root.s)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        // lift the login form above the on-screen keyboard when it is open
        anchors.bottomMargin: Math.round(40 * root.s) + (inputPanel.shown ? inputPanel.height : 0)
        Behavior on anchors.bottomMargin {
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }
        color: "transparent"

        Rectangle {
            id: mask
            width: sizeAvatar
            height: sizeAvatar
            radius: sizeAvatar / 2
            visible: false
        }

        DropShadow {
            anchors.fill: ava
            horizontalOffset: 0
            verticalOffset: 0
            radius: 15.0
            samples: 15
            color: "#50000000"
            source: mask
        }

        // Avatar: the user's picture, or the default one
        Item {
            id: ava
            objectName: "avatarItem"
            width: sizeAvatar
            height: sizeAvatar
            anchors.horizontalCenter: parent.horizontalCenter
            layer.enabled: !root.softwareRendering
            layer.effect: OpacityMask {
                maskSource: mask
            }

            // Default picture (same as SDDM's faces/.face.icon) when the user has no photo
            Image {
                anchors.fill: parent
                visible: avatarImage.status !== Image.Ready
                source: "images/avatar-default.png"
                fillMode: Image.PreserveAspectCrop
                smooth: true
            }
            Image {
                id: avatarImage
                anchors.fill: parent
                source: root.userImage
                fillMode: Image.PreserveAspectCrop
                smooth: true
            }
        }

        Text {
            id: usernametext
            text: root.userName
            anchors.top: parent.top
            anchors.topMargin: sizeAvatar + Math.round(20 * root.s)
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: Math.round(Math.max(14, 20 * root.s))
            font.family: fontBold.name
            font.capitalization: Font.Capitalize
            font.weight: Font.DemiBold
            color: "white"
            layer.enabled: !root.softwareRendering
            layer.effect: DropShadow {
                horizontalOffset: 0
                verticalOffset: 1
                radius: 3
                samples: 8
                color: "#33000000"
            }
        }

        TextField {
            id: password
            anchors.bottom: parent.bottom
            anchors.bottomMargin: greetingLabel.height * 2
            anchors.horizontalCenter: parent.horizontalCenter
            height: root.pwHeight
            width: root.pwWidth
            color: "#fff"
            placeholderTextColor: "#66FFFFFF"
            placeholderText: root.textPassword
            // the eye button: show the typed password
            property bool showPass: false
            // PAM asks for a secret (hidden) or an ordinary answer; NEVER assign echoMode by hand: that breaks the eye
            property bool secret: true
            echoMode: (secret && !showPass) ? TextInput.Password : TextInput.Normal
            focus: true
            font.weight: Font.DemiBold
            leftPadding: 14
            // room at the right end for the arrow and the eye
            rightPadding: 4 + goBtn.width + 8 + eyeBtn.width + 12
            horizontalAlignment: TextInput.AlignLeft
            transform: Translate { id: shake; x: 0 }

            objectName: "passwordField"
            enabled: !retryTimer.running
            onAccepted: root.submit()

            // Caps Lock hint: Qt has no portable Caps Lock state in QML, so infer
            // it from the typed letter (upper-case without Shift, or the opposite).
            Keys.onPressed: {
                if (event.key === Qt.Key_CapsLock) {
                    root.capsOn = !root.capsOn
                } else if (event.text.length === 1 && /[A-Za-z]/.test(event.text)) {
                    var upper = event.text === event.text.toUpperCase()
                    var shift = (event.modifiers & Qt.ShiftModifier) !== 0
                    root.capsOn = (upper !== shift)
                }
            }

            background: Rectangle {
                implicitWidth: parent.width
                implicitHeight: parent.height
                color: "#fff"
                opacity: 0.18
                radius: 8
                border.color: "#66FFFFFF"
                border.width: 1
            }

            // "Continue": an arrow at the right end of the field (inside it, so the field stays centred and a click works)
            Item {
                id: goBtn
                objectName: "continueButton"
                width: password.height - 8
                height: width
                anchors.right: password.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    anchors.fill: parent
                    radius: 6
                    color: "#fff"
                    opacity: goArea.pressed ? 0.36 : (goArea.containsMouse ? 0.28 : 0.16)
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                }
                Image {
                    anchors.centerIn: parent
                    width: Math.round(parent.height * 0.58)
                    height: width
                    source: "images/arrow-right.svg"
                    sourceSize.width: 48
                    sourceSize.height: 48
                    fillMode: Image.PreserveAspectFit
                    opacity: goArea.containsMouse ? 1.0 : 0.85
                }
                MouseArea {
                    id: goArea
                    anchors.fill: parent
                    anchors.margins: -2
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.submit(); password.forceActiveFocus() }
                }
            }

            // Show / hide the password: the eye sits at the right end, the Caps Lock mark to its left
            Item {
                id: eyeBtn
                width: Math.round(Math.max(16, 22 * root.s))
                height: width
                anchors.right: goBtn.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter

                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectFit
                    source: password.showPass ? "images/eye-off.svg" : "images/eye.svg"
                    sourceSize.width: 48
                    sourceSize.height: 48
                    opacity: eyeArea.containsMouse ? 1.0 : 0.7
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                }
                MouseArea {
                    id: eyeArea
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        password.showPass = !password.showPass
                        password.forceActiveFocus()
                    }
                }
            }

            SequentialAnimation {
                id: shakeAnim
                NumberAnimation { target: shake; property: "x"; to: -10; duration: 50 }
                NumberAnimation { target: shake; property: "x"; to: 10;  duration: 80 }
                NumberAnimation { target: shake; property: "x"; to: -6;  duration: 70 }
                NumberAnimation { target: shake; property: "x"; to: 6;   duration: 60 }
                NumberAnimation { target: shake; property: "x"; to: 0;   duration: 50 }
            }
        }

        Label {
            id: greetingLabel
            objectName: "greetingLabel"
            text: root.notification !== "" ? root.notification
                  : (root.capsOn ? (Qt.locale().name.indexOf("ru") === 0 ? "Caps Lock включен" : "Caps Lock is on") : root.textPromptPassword)
            color: "#fff"
            font.pointSize: Math.max(7, 8 * root.s)
            font.bold: true
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
        }
    }

    // ── On-screen keyboard (slides up from the bottom, like in SDDM) ────
    // Our own keyboard (OrizonKeyboard.qml): it types straight into the password field, so it works on X11 and
    // Wayland alike (Qt Virtual Keyboard was not available in the lock screen on Wayland at all).
    Loader {
        id: inputPanel
        property bool keyboardActive: false
        readonly property bool shown: keyboardActive && item !== null && item.active
        source: "OrizonKeyboard.qml"
        z: 100
        width: Math.min(parent.width, Math.max(640, 1000 * root.s))
        x: (parent.width - width) / 2
        y: shown ? parent.height - height : parent.height
        Behavior on y {
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }
        onKeyboardActiveChanged: {
            if (item) item.activated = keyboardActive
        }
        onLoaded: {
            item.s = root.s
            item.target = password
            item.activated = keyboardActive
        }
    }
    Connections {
        target: inputPanel.item
        onEnterPressed: password.accepted()
    }

    // ── Keyboard layout ("EN" / "RU"): top-left corner ──────────────────
    // The same distance from the screen edge as the buttons on the right (18px at scale 1.0) and the same 15px from
    // the top; a click on it switches to the next layout. Loaded from its own file: without the Plasma module it
    // needs, only this indicator is missing.
    Item {
        id: layoutCorner
        objectName: "layoutCorner"
        visible: layoutLoader.status === Loader.Ready
        z: 50
        anchors.top: parent.top
        anchors.topMargin: Math.round(15 * root.s)
        anchors.left: parent.left
        anchors.leftMargin: Math.round(18 * root.s)
        height: root.iconSize
        width: Math.max(root.iconSize, layoutLoader.width + Math.round(16 * root.s))

        Rectangle {
            anchors.fill: parent
            radius: 6
            color: "#ffffff"
            opacity: layoutMouse.pressed ? 0.30 : (layoutMouse.containsMouse ? 0.20 : 0.0)
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        Loader {
            id: layoutLoader
            source: "KeyboardLayoutIndicator.qml"
            anchors.centerIn: parent
        }
        Binding {
            target: layoutLoader.item
            property: "fontSize"
            value: Math.round(Math.max(12, 14 * root.s))
            when: layoutLoader.item !== null
        }
        MouseArea {
            id: layoutMouse
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (layoutLoader.item) layoutLoader.item.next()
                password.forceActiveFocus()
            }
        }
    }

    // ── Top-right buttons: same 22px slots as the SDDM theme ────────────
    // 15px from the top. Keyboard sits in SDDM's reboot slot and sleep in its
    // shutdown slot (the lock screen has no power/reboot buttons).
    // NB: in SDDM the icons start at "rightMargin" and extend to the right
    // (zero-size wrapper Item), so the icon's own right gap is 18px for the
    // shutdown slot (40-22) and 48px for the reboot slot (70-22).
    Item {
        id: keyboardButton
        objectName: "keyboardButton"
        visible: inputPanel.status === Loader.Ready
        width: root.iconSize
        height: root.iconSize
        z: 50
        anchors.top: parent.top
        anchors.topMargin: Math.round(15 * root.s)
        anchors.right: parent.right
        anchors.rightMargin: Math.round(18 * root.s) + root.iconSize + Math.round(8 * root.s)

        Image {
            anchors.fill: parent
            fillMode: Image.PreserveAspectFit
            source: inputPanel.keyboardActive ? "images/keyboard-pressed.svg"
                                              : (kbdMouse.containsMouse
                                                 ? "images/keyboard-hover.svg"
                                                 : "images/keyboard.svg")
        }
        MouseArea {
            id: kbdMouse
            objectName: "keyboardMouse"
            anchors.fill: parent
            hoverEnabled: true
            onClicked: {
                inputPanel.keyboardActive = !inputPanel.keyboardActive
                // keep focus in the password field, otherwise key presses get eaten
                password.forceActiveFocus()
            }
        }
    }

    Item {
        id: sleepButton
        objectName: "sleepButton"
        visible: root.suspendToRamSupported
        width: root.iconSize
        height: root.iconSize
        z: 50
        anchors.top: parent.top
        anchors.topMargin: Math.round(15 * root.s)
        anchors.right: parent.right
        anchors.rightMargin: Math.round(18 * root.s)

        Image {
            anchors.fill: parent
            fillMode: Image.PreserveAspectFit
            source: sleepMouse.pressed ? "images/system-suspend-pressed.svg"
                                       : (sleepMouse.containsMouse
                                          ? "images/system-suspend-hover.svg"
                                          : "images/system-suspend.svg")
        }
        MouseArea {
            id: sleepMouse
            objectName: "sleepMouse"
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.suspendRequested()
        }

        // Tooltip, styled like SDDM's shutdown/reboot tooltips
        Item {
            x: -Math.round(100 * root.s)
            y: Math.round(40 * root.s)
            width: Math.round(Math.max(110, 130 * root.s))
            height: Math.round(32 * root.s)
            opacity: sleepMouse.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Text {
                id: sleepTipText
                anchors.fill: parent
                text: root.textSleep
                color: "#ffffff"
                font.pixelSize: Math.round(Math.max(11, 14 * root.s))
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
            }
            DropShadow {
                anchors.fill: parent
                horizontalOffset: 1
                verticalOffset: 1
                radius: 2.0
                samples: 4
                color: "#60000000"
                source: sleepTipText
            }
        }
    }

    Component.onCompleted: {
        password.forceActiveFocus()
        Qt.callLater(function() { authenticator.tryUnlock() })
    }
}
