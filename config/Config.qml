pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// User settings, persisted to ~/.config/bloom/settings.json.
// Everything here is edited from the Settings app; nobody has to touch the file.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property alias s: adapter
    property bool loaded: false

    FileView {
        path: root.home + "/.config/bloom/settings.json"
        watchChanges: true
        atomicWrites: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoaded: root.loaded = true
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound)
                writeAdapter();
            root.loaded = true;
        }

        JsonAdapter {
            id: adapter

            property string language: ""               // UI language (i18n/languages.json); "" = the system's

            // Appearance
            property bool dark: true
            property string colorSource: "wallpaper"   // "wallpaper" | "custom"
            property string customColor: "#7171ac"
            property string scheme: "tonal_spot"       // Material scheme variant
            property bool themedIcons: true
            property bool matchApps: true              // give KDE/GTK apps Bloom's colours (kde-colors.py)
            property string iconTheme: ""              // system icon theme while Bloom is the desktop
            property string cursorTheme: "Bibata-Modern-Classic"
            property bool roundedWindows: true         // no window borders, so content gets rounded corners
            property int windowRadius: 20              // corner radius of Bloom's window decoration
            property string titleBar: "comfortable"    // its height: "comfortable" (46 px) | "compact" (36 px)
            property bool windowMotion: true           // Bloom's window open/close/minimise effect (effect/)
            property bool wobblyWindows: false
            property bool bloomSwitcher: true          // Bloom's Alt+Tab (switcher/)
            property bool bloomLockScreen: true        // Bloom's lock screen (lockscreen/)
            property bool blur: true

            // Wallpaper
            property string wallpaper: ""
            property var wallpaperDirs: [root.home + "/Pictures/Wallpapers", "/usr/share/wallpapers/cachyos-wallpapers"]

            // Motion
            property string feel: "expressive"         // "calm" | "balanced" | "expressive"
            property real animSpeed: 1.0
            property real scrollSpeed: 1.0              // mouse-wheel distance per notch (WheelScroll)

            // Panels
            property bool clock24h: true
            property var pinned: ["org.kde.dolphin", "org.kde.konsole", "systemsettings"]
            property string dockMode: "dodge"          // "always" | "dodge" (out of windows' way) | "hide"

            // Notifications
            property bool dnd: false
        }
    }
}
