pragma Singleton
import QtQuick
import Quickshell

// Which popups are open. Only one popup at a time.
Singleton {
    id: root

    property bool launcherOpen: false
    property bool qsOpen: false
    property bool settingsOpen: false
    property bool caffeine: false
    readonly property bool popupOpen: launcherOpen || qsOpen

    function toggleLauncher() {
        qsOpen = false;
        launcherOpen = !launcherOpen;
    }
    function toggleQs() {
        launcherOpen = false;
        qsOpen = !qsOpen;
    }
    function closePopups() {
        launcherOpen = false;
        qsOpen = false;
    }
    function openSettings() {
        closePopups();
        settingsOpen = true;
    }
    function toggle(name) {
        if (name === "launcher")
            toggleLauncher();
        else if (name === "quicksettings")
            toggleQs();
        else if (name === "settings")
            settingsOpen ? (settingsOpen = false) : openSettings();
    }
}
