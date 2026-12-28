//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.modules.bar
import qs.modules.dock
import qs.modules.settings
import qs.modules.wallpaper
import qs.modules.notifications
import qs.modules.osd
import qs.modules.power
import qs.modules.polkit

// Bloom: a Material 3 Expressive shell for KDE Plasma (KWin stays the window manager).
ShellRoot {
    id: root

    // No live reload while editing: this is the desktop, so a half-finished edit must not
    // reload it, and a reload briefly runs two of everything (two docks, two bridges).
    // Restart with scripts/start.sh instead.
    Component.onCompleted: Quickshell.watchFiles = false

    Variants {
        id: screens
        model: Quickshell.screens
        delegate: Component {
            Shell {}
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: Component {
            Dock {}
        }
    }

    // Only active once plasmashell is off (Plasma draws these while it runs).
    Variants {
        model: Quickshell.screens
        delegate: Component {
            Background {}
        }
    }
    Variants {
        model: Quickshell.screens
        delegate: Component {
            Popups {}
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: Component {
            Osd {}
        }
    }
    Variants {
        model: Quickshell.screens
        delegate: Component {
            PowerMenu {}
        }
    }
    // KDE's polkit agent must be off for Bloom's to register.
    LazyLoader {
        active: Bridge.ready && !Bridge.plasmashell
        PolkitDialog {}
    }

    LazyLoader {
        active: Ui.settingsOpen
        SettingsWindow {}
    }

    // Shortcuts (registered by the KWin bridge script) and `qs -c bloom ipc call …`.
    Connections {
        target: Bridge
        function onToggleRequested(name) {
            Ui.toggle(name);
        }
        function onKeyPressed(name) {
            const step = name.endsWith("Small") ? 0.01 : 0.05;
            const p = Media.player;
            switch (name) {
            case "volup":
            case "volupSmall":
                // Like Plasma, keys stop at 100% (the slider can still go higher).
                Audio.setVolume(Math.max(Audio.volume, Math.min(1, Audio.volume + step)));
                break;
            case "voldown":
            case "voldownSmall":
                Audio.setVolume(Audio.volume - step);
                break;
            case "mute":
                Audio.toggleMute();
                break;
            case "micmute":
                Audio.toggleMic();
                break;
            case "playpause":
                if (p?.canTogglePlaying)
                    p.togglePlaying();
                break;
            case "pause":
                if (p?.canPause)
                    p.pause();
                break;
            case "next":
                if (p?.canGoNext)
                    p.next();
                break;
            case "previous":
                if (p?.canGoPrevious)
                    p.previous();
                break;
            case "stop":
                p?.stop();
                break;
            }
        }
        function onPowerRequested(focus) {
            focus === "toggle" ? Ui.togglePower() : Ui.openPower(focus);
        }
    }
    IpcHandler {
        target: "bloom"
        function launcher(): void { Ui.toggleLauncher(); }
        function quicksettings(): void { Ui.toggleQs(); }
        function settings(): void { Ui.toggle("settings"); }
        // style | motion | panels | windows | about
        function settingsPage(name: string): void {
            Ui.openSettings(Math.max(0, ["style", "motion", "panels", "windows", "about"].indexOf(name)));
        }
        function capture(path: string): void { screens.instances[0]?.capture(path); }
        function clipboard(): void { Ui.toggleClip(); }
        function notifications(): void { Ui.toggleCenter(); }
        function power(): void { Ui.togglePower(); }
        function dockMenu(index: int): void { Ui.dockMenuRequested(index); }
    }

    // Instantiate the colour generator so it reacts to wallpaper/colour changes.
    readonly property var colors: Colors
    readonly property var clipboardHistory: Clipboard
}
