import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import qs.config
import qs.components
import qs.services

// Bloom's polkit agent: the "authentication required" prompt for admin actions.
// Replaces KDE's polkit-kde-agent (only one agent can be registered per session).
Scope {
    id: root

    PolkitAgent {
        id: agent
    }

    PanelWindow {
        id: win

        readonly property var flow: agent.flow
        property bool shown: agent.isActive && flow !== null

        visible: shown || hide.running
        screen: Quickshell.screens[0]
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "bloom-polkit"
        WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        onShownChanged: {
            if (shown) {
                pw.text = "";
                pw.forceActiveFocus();
            } else {
                hide.restart();
            }
        }
        Timer {
            id: hide
            interval: Motion.spatial.duration + 60
        }

        function submit() {
            if (flow && pw.text.length > 0) {
                flow.submit(pw.text);
                pw.text = "";
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: win.shown ? 0.45 : 0
            Behavior on opacity { Anim { spec: Motion.effects } }
        }

        Pill {
            id: card
            anchors.centerIn: parent
            width: 440
            height: content.implicitHeight + 56
            radius: 32
            color: Theme.surfaceContainerHigh
            opacity: win.shown ? 1 : 0
            scale: win.shown ? 1 : 0.88
            Behavior on opacity { Anim { spec: Motion.effects } }
            Behavior on scale { Anim { spec: Motion.spatial } }

            // Shake when the password is wrong.
            transform: Translate { id: shakeX }
            SequentialAnimation {
                id: shake
                Anim { target: shakeX; property: "x"; to: -14; spec: Motion.effectsFast }
                Anim { target: shakeX; property: "x"; to: 0; spec: Motion.spatialFast }
            }
            Connections {
                target: win.flow
                function onAuthenticationFailed() { shake.restart(); }
                function onIsCompletedChanged() {}
            }

            Column {
                id: content
                x: 28
                y: 28
                width: parent.width - 56
                spacing: 16

                Item {
                    width: 56
                    height: 56
                    MorphShape {
                        anchors.fill: parent
                        shape: win.flow?.failed ? "clover4" : "cookie9"
                        color: win.flow?.failed ? Theme.errContainer : Theme.primaryContainer
                    }
                    Icon {
                        anchors.centerIn: parent
                        icon: "shield_lock"
                        size: 28
                        fill: 1
                        color: win.flow?.failed ? Theme.fgErrContainer : Theme.fgPrimaryContainer
                    }
                }
                Txt {
                    width: parent.width
                    text: I18n.tr("Authentication required")
                    font.pixelSize: 24
                    font.weight: Font.DemiBold
                    wdth: 112
                }
                Txt {
                    width: parent.width
                    text: win.flow?.message ?? ""
                    wrapMode: Text.WordWrap
                    font.pixelSize: 14
                    color: Theme.fgSurfaceVariant
                }
                Rectangle {
                    width: parent.width
                    height: 54
                    radius: 18
                    color: Theme.surfaceContainerHighest
                    border.width: pw.activeFocus ? 2 : 0
                    border.color: win.flow?.failed ? Theme.err : Theme.primary
                    Icon {
                        x: 16
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "key"
                        color: Theme.fgSurfaceVariant
                    }
                    TextInput {
                        id: pw
                        x: 50
                        width: parent.width - 66
                        anchors.verticalCenter: parent.verticalCenter
                        echoMode: (win.flow?.responseVisible ?? false) ? TextInput.Normal : TextInput.Password
                        passwordCharacter: "•"
                        color: Theme.fgSurface
                        font.family: Theme.font
                        font.pixelSize: 16
                        focus: true
                        Keys.onReturnPressed: win.submit()
                        Keys.onEnterPressed: win.submit()
                        Keys.onEscapePressed: win.flow?.cancelAuthenticationRequest()
                        Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: pw.text.length === 0
                            text: (win.flow?.inputPrompt || I18n.tr("Password")).replace(/:\s*$/, "")
                            font.pixelSize: 16
                            color: Theme.fgSurfaceVariant
                        }
                    }
                }
                Txt {
                    width: parent.width
                    visible: text.length > 0
                    text: win.flow?.failed ? I18n.tr("That didn't work. Try again.") : (win.flow?.supplementaryMessage ?? "")
                    color: win.flow?.failed || win.flow?.supplementaryIsError ? Theme.err : Theme.fgSurfaceVariant
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                }
                Row {
                    anchors.right: parent.right
                    spacing: 10
                    Button {
                        label: I18n.tr("Cancel")
                        filled: false
                        onClicked: win.flow?.cancelAuthenticationRequest()
                    }
                    Button {
                        label: I18n.tr("Authenticate")
                        filled: true
                        onClicked: win.submit()
                    }
                }
            }
        }
    }
}
