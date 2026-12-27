//@ pragma UseQApplication
//@ pragma IconTheme Papirus-Dark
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

// Bloom: a Material 3 Expressive shell for KDE Plasma (KWin stays the window manager).
ShellRoot {
    id: root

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
    }
    IpcHandler {
        target: "bloom"
        function launcher(): void { Ui.toggleLauncher(); }
        function quicksettings(): void { Ui.toggleQs(); }
        function settings(): void { Ui.toggle("settings"); }
        function capture(path: string): void { screens.instances[0]?.capture(path); }
    }

    // Instantiate the colour generator so it reacts to wallpaper/colour changes.
    readonly property var colors: Colors
}
