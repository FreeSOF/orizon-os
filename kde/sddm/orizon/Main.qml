import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15
import QtGraphicalEffects 1.0
//import QtQuick.Shapes 1.17
import "components"


Rectangle {
    id: greeterRoot
    width: 640
    height: 480
    LayoutMirroring.enabled: Qt.locale().textDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true
    // ── Responsive scale ────────────────────────────────────────────────
    // The design is drawn for 1920x1080 (= scale 1.0). Smaller screens shrink
    // everything proportionally (never below 0.55 so text stays readable);
    // bigger screens keep 1.0.
    readonly property real s: Math.max(0.55, Math.min(1.0, Math.min(greeterRoot.width / 1920,
                                                                    greeterRoot.height / 1080)))
    readonly property int iconSize: Math.round(Math.max(18, 22 * s))
    readonly property int pwWidth: Math.round(Math.max(200, 250 * s))
    readonly property int pwHeight: Math.round(Math.max(26, 32 * s))
    // right-edge slots of the top-right buttons: shutdown, reboot, keyboard
    // and session icons all sit with the SAME gap (8 px at scale 1.0).
    // mShutdown/mReboot are the FAR edges of their icons (those two Rows have
    // zero width), mKeyboard is the NEAR edge of the keyboard icon (its Row is
    // iconSize wide), mSession already compensates the ComboBox indicator margin.
    readonly property int iconGap: Math.max(4, Math.round(8 * s))
    readonly property int indicatorMargin: Math.round(9 * s)
    readonly property int mShutdown: Math.round(40 * s)
    readonly property int mReboot: mShutdown + iconSize + iconGap
    readonly property int mKeyboard: mReboot + iconGap
    readonly property int mSession: mKeyboard + iconSize + iconGap - indicatorMargin

    property int sizeAvatar: Math.round(66 * greeterRoot.s)

    // EXPERIMENTAL: keyboard layout indicator ("EN", "RU", ...).
    // xkb short name -> label; every English variant shows as EN.
    function layoutCode(shortName) {
        var c = (shortName || "").toLowerCase()
        if (c === "us" || c === "gb" || c === "en" || c === "au" || c === "ca"
                || c === "ie" || c === "nz")
            return "EN"
        return c.toUpperCase()
    }
    property int longitudMasLarga: 0

    property int implicitCustomWidth: 0
    property ListModel jUser: users.usersList
    property bool firtInteraction: true
    property bool startAnimationNames: false
    property int imageFadeIn: 250
    property int imageFadeOut: 250
    TextConstants {
        id: textConstants
    }
    // hack for disable autostart QtQuick.VirtualKeyboard

    UserModel {
        id: users
    }
    // Name used for login: selected user from the list, or the manually
    // typed one when SDDM reports no users (like the Maya theme does).
    function loginName() {
        return users.finalLoginUserName !== "" ? users.finalLoginUserName
                                               : manualUser.text
    }

    FontLoader {
        id: fontbold
        source: "fonts/SFUIText-Semibold.otf"
    }

    // The field that the on-screen keyboard types into: the user name (only when SDDM has no users), else the password
    readonly property Item typeTarget: (manualUser.visible && (manualUser.activeFocus
                                        || (!password.activeFocus && manualUser.text === ""))) ? manualUser : password

    // On-screen keyboard (toggled by the button next to the session picker): our own, it types straight into the
    // field (no Qt Virtual Keyboard, no input-method plugin), so it works on X11 and Wayland alike
    Loader {
        id: inputPanel
        property bool keyboardActive: false
        readonly property bool shown: keyboardActive && item !== null && item.active
        source: "components/OrizonKeyboard.qml"
        z: 100
        width: Math.min(parent.width, Math.max(640, 1000 * greeterRoot.s))
        x: (parent.width - width) / 2
        y: shown ? parent.height - height : parent.height
        Behavior on y {
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }
        onKeyboardActiveChanged: {
            if (item) item.activated = keyboardActive
        }
        onLoaded: {
            item.s = greeterRoot.s
            item.target = Qt.binding(function() { return greeterRoot.typeTarget })
            item.activated = keyboardActive
        }
    }
    Connections {
        target: inputPanel.item
        onEnterPressed: greeterRoot.typeTarget.accepted()
    }
    Connections {
        target: sddm
        onLoginSucceeded: {

        }
        onLoginFailed: {
            // same as on the lock screen: "Неверный пароль" in the field itself, and the field shakes
            password.wrong = true
            password.showPass = false
            password.text = ""
            shakeAnim.restart()
            password.forceActiveFocus()
        }
    }

    Image {
        id: wallpaper
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        visible: true
        Binding on source {
            when: config.background !== undefined
            value: config.background
        }

    }



    // Keyboard layout ("EN", "RU", ...): in the top-left corner; a click switches to the next layout.
    // xkb short name -> label is greeterRoot.layoutCode().
    Item {
        id: layoutLabel
        objectName: "layoutLabel"
        readonly property var layoutList: keyboard.layouts
        readonly property int layoutIndex: keyboard.currentLayout
        readonly property string code: (layoutList && layoutList.length > 0 && layoutIndex >= 0
                                        && layoutIndex < layoutList.length)
                                       ? greeterRoot.layoutCode(layoutList[layoutIndex].shortName) : ""
        visible: code !== ""
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: Math.round(15 * greeterRoot.s)
        anchors.leftMargin: greeterRoot.mShutdown - greeterRoot.iconSize      // = the gap of the shutdown icon from the right edge
        height: greeterRoot.iconSize
        width: Math.max(greeterRoot.iconSize, layoutText.implicitWidth + Math.round(16 * greeterRoot.s))

        Rectangle {
            anchors.fill: parent
            radius: 6
            color: "#ffffff"
            opacity: layoutArea.pressed ? 0.30 : (layoutArea.containsMouse ? 0.20 : 0.0)
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        Text {
            id: layoutText
            anchors.centerIn: parent
            text: layoutLabel.code
            color: "#ffffff"
            opacity: layoutArea.containsMouse ? 1.0 : 0.9
            font.pixelSize: Math.round(Math.max(12, 14 * greeterRoot.s))
            font.weight: Font.DemiBold
        }
        MouseArea {
            id: layoutArea
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (layoutLabel.layoutList.length > 1)
                    keyboard.currentLayout = (layoutLabel.layoutIndex + 1) % layoutLabel.layoutList.length
                password.forceActiveFocus()
            }
        }
    }

    Row {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.rightMargin: greeterRoot.mShutdown
        anchors.topMargin: Math.round(15 * greeterRoot.s)

        Item {

            Image {
                id: shutdown
                objectName: "shutdownIcon"
                height: greeterRoot.iconSize
                width: greeterRoot.iconSize
                source: "images/system-shutdown.svg"
                fillMode: Image.PreserveAspectFit

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: {
                        shutdown.source = "images/system-shutdown-hover.svg"
                    }
                    onExited: {
                        shutdown.source = "images/system-shutdown.svg"
                    }
                    onClicked: {
                        shutdown.source = "images/system-shutdown-pressed.svg"
                        sddm.powerOff()
                    }
                }
            }
        }
    }

    Row {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.rightMargin: greeterRoot.mReboot
        anchors.topMargin: Math.round(15 * greeterRoot.s)

        Item {

            Image {
                id: reboot
                objectName: "rebootIcon"
                height: greeterRoot.iconSize
                width: greeterRoot.iconSize
                source: "images/system-reboot.svg"
                fillMode: Image.PreserveAspectFit

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: {
                        reboot.source = "images/system-reboot-hover.svg"
                    }
                    onExited: {
                        reboot.source = "images/system-reboot.svg"
                    }
                    onClicked: {
                        reboot.source = "images/system-reboot-pressed.svg"
                        sddm.reboot()
                    }
                }
            }
        }
    }
    Row {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.rightMargin: greeterRoot.mKeyboard
        anchors.topMargin: Math.round(15 * greeterRoot.s)

        Item {
            width: greeterRoot.iconSize
            height: greeterRoot.iconSize

            Image {
                id: keyboardButton
                objectName: "keyboardIcon"
                height: greeterRoot.iconSize
                width: greeterRoot.iconSize
                source: inputPanel.keyboardActive ? "images/keyboard-pressed.svg"
                                                  : (kbdMouse.containsMouse
                                                     ? "images/keyboard-hover.svg"
                                                     : "images/keyboard.svg")
                fillMode: Image.PreserveAspectFit

                MouseArea {
                    id: kbdMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        inputPanel.keyboardActive = !inputPanel.keyboardActive
                        if (inputPanel.keyboardActive) {
                            // the keyboard follows the focused text field
                            if (manualUser.visible && manualUser.text === "")
                                manualUser.forceActiveFocus()
                            else if (password.visible)
                                password.forceActiveFocus()
                        }
                    }
                }
            }
        }
    }
    Row {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.rightMargin: greeterRoot.mSession
        anchors.topMargin: Math.round(15 * greeterRoot.s)

        ComboBox {
            id: session
            objectName: "sessionBox"
            height: greeterRoot.iconSize
            width: Math.round(Math.max(100, 150 * greeterRoot.s))
            model: sessionModel
            textRole: "name"
            displayText: ""
            currentIndex: sessionModel.lastIndex
            background: Rectangle {
                implicitWidth: parent.width
                implicitHeight: parent.height
                color: "transparent"
            }


            delegate: MenuItem {
                id: menuitems
                width: slistview.width * 4
                text: session.textRole ? (Array.isArray(session.model) ? modelData[session.textRole] : model[session.textRole]) : modelData
                highlighted: session.highlightedIndex === index
                hoverEnabled: session.hoverEnabled
                onClicked: {
                    session.currentIndex = index
                    slistview.currentIndex = index
                    session.popup.close()
                }
            }
            indicator: Rectangle{
                anchors.right: parent.right
                anchors.rightMargin: greeterRoot.indicatorMargin
                height: parent.height
                width: greeterRoot.iconSize
                color: "transparent"
                Image{
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: width
                    fillMode: Image.PreserveAspectFit
                    source: "images/conf.svg"
                }
            }
            popup: Popup {
                width: parent.width
                height: parent.height * menuitems.count
                implicitHeight: slistview.contentHeight
                margins: 0
                contentItem: ListView {
                    id: slistview
                    clip: true
                    anchors.fill: parent
                    model: session.model
                    spacing: 0
                    highlightFollowsCurrentItem: true
                    currentIndex: session.highlightedIndex
                    delegate: session.delegate
                }
            }

        }
    }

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
    FastBlur {
        anchors.fill: parent
        source: wallpaper
        radius: 32
        visible: listuser.visible ? false : true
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
            implicitWidth: greeterRoot.pwWidth
            implicitHeight: greeterRoot.pwHeight
            color: "#000"
            radius: Math.round(15 * greeterRoot.s)
            anchors.bottom:  parent.bottom
            anchors.bottomMargin: baseOfUserDialog.anchors.bottomMargin + password.anchors.bottomMargin
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }
    Item {
        id: identclock
        width: parent.width
        height: parent.height
        opacity: 0.8
        Rectangle {
            height: Math.round(300 * greeterRoot.s)
            width: Math.round(400 * greeterRoot.s)
            anchors.horizontalCenter: parent.horizontalCenter
            color: "transparent"
            Clock {
                id: clock
                visible: true
                s: greeterRoot.s
                anchors.topMargin: Math.round(100 * greeterRoot.s)
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
            }
        }
    }


    Rectangle {
        id: baseOfUserDialog
        objectName: "loginBlock"
        width: listuser.visible ? listuser.width > password.width ? listuser.width + (listuser.spacing*userModel.count) : password.width : password.width
        height: listuser.visible ? listuser.height + password.height + greetingLabel.height + password.height + password.anchors.bottomMargin + Math.round(10 * greeterRoot.s) : sizeAvatar + password.height + greetingLabel.height + password.height + password.anchors.bottomMargin + Math.round(10 * greeterRoot.s)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        // lift the login form above the on-screen keyboard when it is open
        anchors.bottomMargin: Math.round(40 * greeterRoot.s) + (inputPanel.shown ? inputPanel.height : 0)
        Behavior on anchors.bottomMargin {
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }
        color: "transparent"

        Column {
            id: sectionLogin
            height: parent.height
            width: parent.width

            ListView {
                id: listuser
                width: implicitCustomWidth + sizeAvatar*.9
                height: ((sizeAvatar*.9) + 10)*userModel.count
                model: jUser
                verticalLayoutDirection: ListView.BottomToTop
                anchors.left: parent.left
                anchors.leftMargin: ((parent.width/2) - (sizeAvatar*.9)/2)+5
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: usernametext.top
                anchors.bottomMargin: -10
                visible: false
                currentIndex: userModel.lastIndex

                delegate: Item {
                    height: sizeAvatar*.9
                    width: nameList.implicitWidth + height + contentFullUser.spacing
                    Row {
                        id: contentFullUser
                        height: parent.height - 10
                        width: parent.width + spacing
                        spacing: 10
                        anchors.top: parent.top
                        Rectangle {
                            id: maskByList
                            width: sizeAvatar*.9
                            height: width
                            color: "black"
                            visible: false
                            radius: height/2
                        }
                        Image {
                            id: avaList
                            source: model.icon
                            onStatusChanged: if (status === Image.Error) source = Qt.resolvedUrl("images/avatar-default.png")
                            Component.onCompleted: if (String(model.icon) === "") source = Qt.resolvedUrl("images/avatar-default.png")
                            height: parent.height
                            width: height
                            fillMode: Image.PreserveAspectFit
                            layer.enabled: true
                            layer.effect: OpacityMask {
                                maskSource: maskByList
                            }

                        }

                        Text {
                            id: nameList
                            text: model.name
                            color: "white"  // Asegúrate de que el texto sea visible sobre el fondo
                            font.bold: true
                            visible: !startAnimationNames
                            font.pixelSize: Math.round(Math.max(11, 14 * greeterRoot.s))
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    Rectangle {
                        id: resalt
                        color: "#ff991c"
                        width: parent.width/3.5
                        height: width
                        radius: width/2
                        border.color: "white"
                        border.width: width/14
                        visible: model.name === userModel.currentText
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        Image {
                            id: palomita
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width*.6
                            height: width
                            source: "images/palomita.svg"
                            sourceSize: Qt.size(width, width)
                            fillMode: Image.PreserveAspectFit
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    MouseArea {
                        anchors.fill: contentFullUser
                        onClicked: {
                            listuser.visible = !listuser.visible
                            ava.visible = !ava.visible
                            users.lastNameUser = nameList.text
                        }
                    }
                    Component.onCompleted: {
                        implicitCustomWidth = nameList.implicitWidth > implicitCustomWidth ? nameList.implicitWidth : implicitCustomWidth
                    }
                }
                Behavior on opacity {  // Comportamiento animado para la opacidad
                    NumberAnimation {
                        duration: 300
                        easing.type: Easing.InOutQuad
                    }
                }

                states: [
                    State {
                        name: "visible"
                        when: listuser.visible
                        PropertyChanges {
                            target: listuser
                            opacity: 1
                        }
                    },
                    State {
                        name: "hidden"
                        when: !listuser.visible
                        PropertyChanges {
                            target: listuser
                            opacity: 0
                        }
                    }
                ]

                transitions: [
                    Transition {
                        from: "hidden"
                        to: "visible"
                        NumberAnimation {
                            target: listuser
                            property: "y"
                            duration: 300
                            easing.type: Easing.OutBounce
                            from: listuser.y + 20
                            to: listuser.y
                        }
                    },
                    Transition {
                        from: "visible"
                        to: "hidden"
                        NumberAnimation {
                            target: listuser
                            property: "y"
                            duration: 300
                            easing.type: Easing.InQuad
                            from: listuser.y
                            to: listuser.y + 20
                        }
                    }
                ]


            }



            Rectangle {
                id: mask
                width: sizeAvatar
                height: sizeAvatar
                radius: sizeAvatar/2
                visible: false
            }

            DropShadow {
                anchors.fill: ava
                width: mask.width - 4
                height: mask.height - 4
                anchors.horizontalCenter: parent.horizontalCenter
                horizontalOffset: 0
                verticalOffset: 0
                radius: 15.0
                samples: 15
                color: "#50000000"
                source: mask
                visible: listuser.visible ? false : true
            }
            Image {
                id: ava
                objectName: "avatarItem"
                width: sizeAvatar
                height: sizeAvatar
                visible: true
                fillMode: Image.PreserveAspectCrop
                anchors.horizontalCenter: parent.horizontalCenter

                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: mask
                }
                // the picture of the user; when there is none (or it cannot be read) the ORIZON one
                source: users.lastUrlAvatar
                function useDefault() { source = Qt.resolvedUrl("images/avatar-default.png") }
                onStatusChanged: if (status === Image.Error) useDefault()
                Component.onCompleted: if (users.lastUrlAvatar.toString() === "") useDefault()
                Connections {
                    target: users
                    onLastUrlAvatarChanged: {
                        ava.source = users.lastUrlAvatar
                        if (users.lastUrlAvatar.toString() === "") ava.useDefault()
                    }
                }
                MouseArea {
                    anchors.fill: ava
                    onClicked: {
                        // never open an empty list: it hides the password field
                        if (jUser.count > 0) {
                            listuser.visible = true
                            ava.visible = false
                        }
                    }
                }

            }

            Text {
                id: usernametext
                text: users.finalLoginUserName
                anchors.top: parent.top
                anchors.topMargin: listuser.visible ? listuser.height + Math.round(20 * greeterRoot.s) : sizeAvatar + Math.round(20 * greeterRoot.s)
                anchors.horizontalCenter: parent.horizontalCenter
                font.pixelSize: Math.round(Math.max(14, 20 * greeterRoot.s))
                font.family: fontbold.name
                font.capitalization: Font.Capitalize
                font.weight: Font.DemiBold
                visible: listuser.visible ? false : true
                color: "white"
                layer.enabled: true
                layer.effect: DropShadow {
                    horizontalOffset: 0
                    verticalOffset: 1
                    radius: 3
                    samples: 8
                    color: "#33000000"
                }
            }
            Text  {
                id: demo
                //font.pixelSize:
                text: textConstants.password
                font.weight: Font.DemiBold
                visible: false
            }
            TextField {
                id: manualUser
                anchors.bottom: password.top
                anchors.bottomMargin: Math.round(8 * greeterRoot.s)
                anchors.horizontalCenter: parent.horizontalCenter
                height: greeterRoot.pwHeight
                width: greeterRoot.pwWidth
                color: "#fff"
                placeholderTextColor: "#66FFFFFF"
                placeholderText: textConstants.userName
                font.weight: Font.DemiBold
                leftPadding: 14
                rightPadding: 14
                // only shown if SDDM gave us no users at all
                visible: userModel.count === 0
                onAccepted: password.forceActiveFocus()
                background: Rectangle {
                    color: "#fff"
                    opacity: 0.18
                    radius: 8
                    border.color: "#66FFFFFF"
                    border.width: 1
                }
            }
            TextField {
                id: password

                property var vtext: TextInput.Password

                // after a failed login the placeholder turns into "Неверный пароль" (until the next key press)
                property bool wrong: false
                // the eye button: show the typed password
                property bool showPass: false
                readonly property string wrongText: Qt.locale().name.indexOf("ru") === 0 ? "Неверный пароль" : "Incorrect password"
                onTextChanged: { if (text.length > 0) wrong = false }
                transform: Translate { id: shake; x: 0 }
                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: shake; property: "x"; to: -10; duration: 50 }
                    NumberAnimation { target: shake; property: "x"; to: 10;  duration: 80 }
                    NumberAnimation { target: shake; property: "x"; to: -6;  duration: 70 }
                    NumberAnimation { target: shake; property: "x"; to: 6;   duration: 60 }
                    NumberAnimation { target: shake; property: "x"; to: 0;   duration: 50 }
                }

                anchors.bottom: parent.bottom
                anchors.bottomMargin: greetingLabel.height*2
                height: greeterRoot.pwHeight
                width: greeterRoot.pwWidth
                color: "#fff"
                placeholderTextColor: wrong ? "white" : "#66FFFFFF"
                echoMode: showPass ? TextInput.Normal : TextInput.Password
                focus: true
                font.weight: Font.DemiBold
                placeholderText: wrong ? wrongText : textConstants.password
                leftPadding: 14
                rightPadding: 4 + goBtn.width + 8 + eyeBtn.width + 12
                horizontalAlignment: TextInput.AlignLeft
                visible: listuser.visible ? false : true


                onAccepted: sddm.login(loginName(), password.text,
                                       session.currentIndex)

                background: Rectangle {

                    implicitWidth: parent.width
                    implicitHeight: parent.height
                    color: "#fff"
                    opacity: 0.18
                    radius: 8
                    border.color: "#66FFFFFF"
                    border.width: 1
                }

                // "Continue": an arrow at the right end of the field (inside it: the field stays centred)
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
                        onClicked: { sddm.login(loginName(), password.text, session.currentIndex); password.forceActiveFocus() }
                    }
                }

                // Show / hide the password: the eye sits at the right end, the Caps Lock mark to its left
                Item {
                    id: eyeBtn
                    width: Math.round(Math.max(16, 22 * greeterRoot.s))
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
            }
            Label {
                id: greetingLabel
                text: keyboard.capsLock ? (Qt.locale().name.indexOf("ru") === 0 ? "Caps Lock включен" : "Caps Lock is on") : textConstants.promptPassword
                color: "#fff"
                style: Text.Normal
                visible: listuser.visible ? false : true

                styleColor: "transparent"
                font.pointSize: Math.max(7, 8 * greeterRoot.s)
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                font.bold: true
            }
        }

    }
}

