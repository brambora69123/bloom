/*
    Bloom lock screen, loaded by KDE's screen locker (kscreenlocker_greet) from this package
    (plasmashellrc [Shell] ShellPackage=dev.bloom.shell, set by Bloom's session.py).

    KDE still does all the locking: when to lock (idle, suspend, Meta+L), the password check
    (PAM, fingerprint, smart card) and the wallpaper behind this item. This file only draws
    the screen and passes the password to `authenticator`. If it ever fails to load, the
    locker falls back to its built-in lock screen, so you can always unlock.

    Colours: Palette.js, a copy of Bloom's colours that scripts/kde-colors.py writes next
    to this file whenever they change (session.py installs this package as a copy).
*/
import QtQuick
import QtQuick.Effects
import org.kde.plasma.workspace.components as PW
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import "Palette.js" as P
import "Strings.js" as I18n   // Bloom's translations (scripts/i18n.py writes it)

Item {
    id: root

    // Set by kscreenlocker.
    property bool viewVisible: false
    property bool locked: true

    implicitWidth: 800
    implicitHeight: 600

    // (Named fgX, not onX: QML reads a property called onX as a signal handler.)
    readonly property color surface: P.c.surfaceContainer
    readonly property color fgSurface: P.c.onSurface
    readonly property color fgSurfaceVariant: P.c.onSurfaceVariant
    readonly property color primary: P.c.primary
    readonly property color fgPrimary: P.c.onPrimary
    readonly property color primaryContainer: P.c.primaryContainer
    readonly property color fgPrimaryContainer: P.c.onPrimaryContainer
    readonly property color error: P.c.error
    readonly property string font: "Google Sans Flex"
    readonly property string icons: "Material Symbols Rounded"

    // A Material Symbols glyph, set up the way Bloom draws them.
    component Glyph: Text {
        property real fill: 0
        font.family: root.icons
        font.variableAxes: ({ "FILL": fill, "wght": 500, "opsz": Math.max(20, Math.min(48, font.pixelSize)), "GRAD": 0 })
        renderType: Text.NativeRendering
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // ---- state
    property bool awake: false            // the unlock card is showing
    property bool busy: false             // waiting for PAM
    property bool unlocking: false        // succeeded: play the unlock animation, then quit
    property bool noPassword: false       // the account unlocks without a password
    property string pending: ""           // typed while PAM was still timing out
    property string message: ""
    property var now: new Date()

    function wake() {
        if (!awake) {
            awake = true;
            authenticator.startAuthenticating();
        }
        sleepTimer.restart();
        field.forceActiveFocus();
    }
    function submit() {
        if (busy || unlocking)
            return;
        if (noPassword) {
            unlock();
            return;
        }
        if (field.text.length === 0)
            return;
        busy = true;
        if (authenticator.pamTimeout) {
            pending = field.text;
        } else {
            authenticator.respond(field.text);
        }
    }
    function unlock() {
        unlocking = true;
        authenticator.stopAuthenticating();
        quitTimer.start();
    }
    function say(text) {
        if (text) {
            message = text;
            messageTimer.restart();
        }
    }

    onViewVisibleChanged: if (viewVisible) field.forceActiveFocus()
    Component.onCompleted: field.forceActiveFocus()

    Connections {
        target: authenticator
        function onFailed(kind) {
            if (kind != 0)  // fingerprint or smart card: those keep trying by themselves
                return;
            root.busy = false;
            field.text = "";
            root.say(I18n.tr("Wrong password"));
            shake.restart();
            authenticator.startAuthenticating();
        }
        function onSucceeded() {
            if (authenticator.hadPrompt || root.busy) {
                root.unlock();
            } else {
                // No password on this account: don't unlock on a stray mouse move.
                authenticator.stopAuthenticating();
                root.noPassword = true;
            }
        }
        function onInfoMessageChanged() { root.say(authenticator.infoMessage); }
        function onErrorMessageChanged() { root.say(authenticator.errorMessage); }
        function onPromptForSecretChanged() { field.forceActiveFocus(); }
    }
    Timer {
        // A password typed while PAM was still timing out from a failed try goes in once
        // it's ready again.
        interval: 200
        repeat: true
        running: root.pending.length > 0
        onTriggered: {
            if (!authenticator.pamTimeout) {
                authenticator.respond(root.pending);
                root.pending = "";
            }
        }
    }

    Timer {
        // Keeps the PAM conversation alive while the card shows (as Breeze's lock screen does).
        interval: 1000
        repeat: true
        running: root.awake && !root.unlocking && !authenticator.unlocked
        onTriggered: authenticator.startAuthenticating()
    }
    Timer {
        id: sleepTimer
        interval: 30000
        onTriggered: {
            if (field.text.length === 0 && !root.busy) {
                root.awake = false;
                authenticator.stopAuthenticating();
            }
        }
    }
    Timer {
        id: quitTimer
        interval: 260
        onTriggered: Qt.quit()
    }
    Timer {
        id: messageTimer
        interval: 4000
        onTriggered: root.message = ""
    }
    Timer {
        interval: 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    KeyboardIndicator.KeyState {
        id: capsLock
        key: Qt.Key_CapsLock
    }

    // ---- wallpaper: the locker puts it behind this item; soften it while the card shows
    MultiEffect {
        anchors.fill: parent
        source: typeof wallpaper !== "undefined" ? wallpaper : null
        visible: source !== null
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 64
        blur: root.awake ? 1 : 0
        brightness: root.awake ? -0.22 : -0.08
        Behavior on blur { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
        Behavior on brightness { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
    }

    // Any key or real mouse movement shows the card; typing goes straight into the field.
    MouseArea {
        id: wakeArea
        anchors.fill: parent
        hoverEnabled: true
        property point last: Qt.point(-1, -1)
        onPositionChanged: m => {
            if (last.x >= 0 && Math.hypot(m.x - last.x, m.y - last.y) > 6)
                root.wake();
            last = Qt.point(m.x, m.y);
        }
        onPressed: root.wake()
    }

    // ---- lock glyph and clock
    Glyph {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.awake ? parent.height * 0.06 : parent.height * 0.12
        text: root.unlocking ? "lock_open" : "lock"
        font.pixelSize: 28
        fill: 1
        color: root.fgSurface
        scale: root.unlocking ? 1.25 : 1
        Behavior on y { NumberAnimation { duration: 520; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
    }

    Column {
        id: clock
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.awake ? parent.height * 0.11 : parent.height * 0.2
        scale: root.awake ? 0.58 : 1
        transformOrigin: Item.Top
        spacing: 0
        Behavior on y { NumberAnimation { duration: 560; easing.type: Easing.OutBack; easing.overshoot: 0.7 } }
        Behavior on scale { NumberAnimation { duration: 560; easing.type: Easing.OutBack; easing.overshoot: 0.7 } }

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.45)
            shadowBlur: 0.8
            shadowVerticalOffset: 3
        }

        readonly property bool h24: !/[aA]/.test(Qt.locale().timeFormat(Locale.ShortFormat))
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, clock.h24 ? "HH" : "hh")
            font.family: root.font
            font.pixelSize: 210
            font.weight: Font.DemiBold
            font.variableAxes: ({ "wdth": 112, "ROND": 100 })
            lineHeightMode: Text.FixedHeight
            lineHeight: 176
            color: root.primary
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, "mm")
            font.family: root.font
            font.pixelSize: 210
            font.weight: Font.DemiBold
            font.variableAxes: ({ "wdth": 112, "ROND": 100 })
            lineHeightMode: Text.FixedHeight
            lineHeight: 176
            color: root.fgSurface
        }
        Item { width: 1; height: 26 }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.now.toLocaleDateString(I18n.locale(), I18n.tr("dddd d MMMM", "Qt date format: weekday, day, month (e.g. Monday 28 December)"))
            font.family: root.font
            font.pixelSize: 26
            font.weight: Font.Medium
            color: root.fgSurface
        }
    }

    // ---- the unlock card
    Item {
        id: card
        width: 400
        height: cardCol.implicitHeight
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.awake ? parent.height * 0.5 : parent.height * 0.58
        opacity: root.awake && !root.unlocking ? 1 : 0
        visible: opacity > 0.01
        scale: root.unlocking ? 0.94 : 1
        Behavior on y { NumberAnimation { duration: 520; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        transform: Translate { id: shakeOffset }

        SequentialAnimation {
            id: shake
            NumberAnimation { target: shakeOffset; property: "x"; to: -18; duration: 60; easing.type: Easing.OutQuad }
            NumberAnimation { target: shakeOffset; property: "x"; to: 14; duration: 90; easing.type: Easing.InOutQuad }
            NumberAnimation { target: shakeOffset; property: "x"; to: -8; duration: 80; easing.type: Easing.InOutQuad }
            NumberAnimation { target: shakeOffset; property: "x"; to: 0; duration: 140; easing.type: Easing.OutBack }
        }

        Column {
            id: cardCol
            width: parent.width
            spacing: 16

            // Avatar: your account picture in a Material cookie shape.
            Item {
                id: avatar
                width: 104
                height: 104
                anchors.horizontalCenter: parent.horizontalCenter
                readonly property string image: typeof kscreenlocker_userImage !== "undefined" && kscreenlocker_userImage
                    ? "file://" + kscreenlocker_userImage.split("/").map(encodeURIComponent).join("/") : ""
                rotation: root.awake ? 0 : -30
                Behavior on rotation { NumberAnimation { duration: 700; easing.type: Easing.OutBack } }

                Blob {
                    anchors.fill: parent
                    shape: "cookie9"
                    color: root.primaryContainer
                }
                Glyph {
                    anchors.centerIn: parent
                    visible: face.status !== Image.Ready
                    text: "person"
                    font.pixelSize: 52
                    fill: 1
                    color: root.fgPrimaryContainer
                }
                Image {
                    id: face
                    anchors.fill: parent
                    anchors.margins: 6
                    source: avatar.image
                    sourceSize: Qt.size(256, 256)
                    fillMode: Image.PreserveAspectCrop
                    visible: false
                }
                Blob {
                    id: faceMask
                    anchors.fill: face
                    shape: "cookie9"
                    color: "white"
                    visible: false
                    layer.enabled: true
                }
                MultiEffect {
                    anchors.fill: face
                    visible: face.status === Image.Ready
                    source: face
                    maskEnabled: true
                    maskSource: faceMask
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: typeof kscreenlocker_userName !== "undefined" ? kscreenlocker_userName : ""
                font.family: root.font
                font.pixelSize: 24
                font.weight: Font.DemiBold
                font.variableAxes: ({ "wdth": 106 })
                color: root.fgSurface
            }

            // Password field (or a plain Unlock button for accounts without a password).
            Rectangle {
                id: pill
                width: parent.width
                height: 60
                radius: 30
                color: root.alpha(root.surface, 0.9)
                border.width: field.activeFocus ? 2 : 0
                border.color: root.primary
                Behavior on border.width { NumberAnimation { duration: 150 } }

                TextInput {
                    id: field
                    anchors.left: parent.left
                    anchors.leftMargin: 26
                    anchors.right: go.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.noPassword
                    focus: true
                    echoMode: TextInput.Password
                    passwordCharacter: "●"
                    font.family: root.font
                    font.pixelSize: 20
                    font.letterSpacing: 2
                    color: root.fgSurface
                    selectionColor: root.primaryContainer
                    selectedTextColor: root.fgPrimaryContainer
                    enabled: !root.busy
                    clip: true
                    onTextChanged: root.wake()
                    Keys.onPressed: e => root.wake()
                    Keys.onReturnPressed: root.submit()
                    Keys.onEnterPressed: root.submit()
                    Keys.onEscapePressed: {
                        text = "";
                        root.awake = false;
                        authenticator.stopAuthenticating();
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: field.text.length === 0
                        text: root.busy ? I18n.tr("Checking…") : I18n.tr("Password")
                        font.family: root.font
                        font.pixelSize: 18
                        color: root.fgSurfaceVariant
                    }
                }
                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 26
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.noPassword
                    text: I18n.tr("Press Enter to unlock")
                    font.family: root.font
                    font.pixelSize: 18
                    color: root.fgSurfaceVariant
                }

                // The go button: a circle that turns into a squircle on hover, spins while
                // the password is being checked.
                Item {
                    id: go
                    width: 46
                    height: 46
                    anchors.right: parent.right
                    anchors.rightMargin: 7
                    anchors.verticalCenter: parent.verticalCenter
                    readonly property bool ready: field.text.length > 0 || root.noPassword
                    scale: goArea.pressed ? 0.88 : 1
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                    Blob {
                        id: goShape
                        anchors.fill: parent
                        shape: "circle"
                        morphTo: root.busy ? "cookie9" : "squircle"
                        t: root.busy || goArea.containsMouse ? 1 : 0
                        color: go.ready ? root.primary : root.alpha(root.fgSurface, 0.12)
                        Behavior on t { NumberAnimation { duration: 380; easing.type: Easing.OutBack } }
                        Behavior on color { ColorAnimation { duration: 200 } }
                        RotationAnimation on rotation {
                            running: root.busy
                            from: 0
                            to: 360
                            duration: 1400
                            loops: Animation.Infinite
                        }
                    }
                    Glyph {
                        anchors.centerIn: parent
                        text: root.noPassword ? "lock_open" : "arrow_forward"
                        font.pixelSize: 24
                        color: go.ready ? root.fgPrimary : root.fgSurfaceVariant
                    }
                    MouseArea {
                        id: goArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.submit()
                    }
                }
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                height: 22
                text: root.message || (capsLock.locked ? I18n.tr("Caps Lock is on") : "")
                font.family: root.font
                font.pixelSize: 15
                font.weight: Font.Medium
                color: root.message ? root.error : root.fgSurface
                opacity: text ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }
            }
        }
    }

    // ---- keyboard layout (only with more than one)
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.awake ? 40 : -60
        visible: kbd.hasMultipleKeyboardLayouts
        width: kbdRow.implicitWidth + 36
        height: 44
        radius: 22
        color: root.alpha(root.surface, kbdArea.containsMouse ? 0.95 : 0.8)
        Behavior on anchors.bottomMargin { NumberAnimation { duration: 520; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }

        PW.KeyboardLayoutSwitcher {
            id: kbd
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
        }
        Row {
            id: kbdRow
            anchors.centerIn: parent
            spacing: 10
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                text: "keyboard"
                font.pixelSize: 20
                color: root.fgSurfaceVariant
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: kbd.layoutNames ? (kbd.layoutNames.longName || kbd.layoutNames.shortName || "") : ""
                font.family: root.font
                font.pixelSize: 15
                font.weight: Font.Medium
                color: root.fgSurface
            }
        }
        MouseArea {
            id: kbdArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                kbd.keyboardLayout.switchToNextLayout();
                field.forceActiveFocus();
            }
        }
    }
}
