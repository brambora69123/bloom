pragma Singleton
import QtQuick
import Quickshell

// Which popups are open. Only one popup at a time.
Singleton {
    id: root

    property bool launcherOpen: false
    property bool qsOpen: false
    property bool centerOpen: false      // notifications + calendar
    property bool clipOpen: false
    property var trayMenu: null          // { item, x } while a tray menu is open
    // An app's right-click menu: { entry, windows, screen, x, y, from: "dock" | "launcher" }.
    // x/y are screen coordinates: the icon's top centre (dock) or the click (launcher).
    property var appMenu: null
    property bool settingsOpen: false
    property int settingsPage: 0         // 0 style, 1 motion, 2 panels, 3 windows, 4 about
    property bool powerOpen: false
    property string powerFocus: ""
    property bool caffeine: false
    readonly property bool popupOpen: launcherOpen || qsOpen || centerOpen || clipOpen || trayMenu !== null || appMenu !== null

    function only(name) {
        launcherOpen = name === "launcher";
        qsOpen = name === "qs";
        centerOpen = name === "center";
        clipOpen = name === "clip";
        if (name !== "tray")
            trayMenu = null;
        appMenu = null;
    }
    function openAppMenu(m) {
        // From the launcher the menu sits on top of it; from the dock it replaces any popup.
        if (m.from !== "launcher")
            only("");
        appMenu = m;
    }
    function closeAppMenu() { appMenu = null; }
    signal dockMenuRequested(int index)  // the Nth dock app's menu (IPC: dockMenu)
    function toggleLauncher() { only(launcherOpen ? "" : "launcher"); }
    function toggleQs() { only(qsOpen ? "" : "qs"); }
    function toggleCenter() { only(centerOpen ? "" : "center"); }
    function toggleClip() { only(clipOpen ? "" : "clip"); }
    function openTrayMenu(item, x) {
        only("tray");
        trayMenu = { item: item, x: x };
    }
    function openPower(focus) {
        only("");
        powerFocus = focus || "";
        powerOpen = true;
    }
    function togglePower() {
        if (powerOpen)
            powerOpen = false;
        else
            openPower("");
    }
    function closePopups() { only(""); }
    function openSettings(page) {
        closePopups();
        if (page !== undefined)
            settingsPage = page;
        settingsOpen = true;
    }
    function toggle(name) {
        if (name === "launcher")
            toggleLauncher();
        else if (name === "quicksettings")
            toggleQs();
        else if (name === "clipboard")
            toggleClip();
        else if (name === "notifications")
            toggleCenter();
        else if (name === "settings")
            settingsOpen ? (settingsOpen = false) : openSettings();
    }
}
