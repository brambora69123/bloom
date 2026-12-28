pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Material 3 colour roles generated from the wallpaper (or a custom colour) by
// scripts/colors.py, plus type and shape tokens. Colour changes cross-fade.
Singleton {
    id: root

    readonly property bool dark: Config.s.dark
    property var scheme: null
    readonly property string seed: scheme ? scheme.seed : "#7171ac"
    readonly property var swatches: scheme ? scheme.swatches : []

    // ---- colour roles (defaults: a calm violet dark scheme until colors.json loads)
    property color primary: "#c4c2ee"
    property color fgPrimary: "#2d2c55"
    property color primaryContainer: "#4f4f74"
    property color fgPrimaryContainer: "#e3e0ff"
    property color secondary: "#c7c5dd"
    property color fgSecondary: "#2f2f42"
    property color secondaryContainer: "#45455a"
    property color fgSecondaryContainer: "#e3e1f9"
    property color tertiary: "#ebb8cf"
    property color fgTertiary: "#482536"
    property color tertiaryContainer: "#613b4d"
    property color fgTertiaryContainer: "#ffd8e7"
    property color err: "#ffb4ab"
    property color fgErr: "#690005"
    property color errContainer: "#93000a"
    property color fgErrContainer: "#ffdad6"
    property color surface: "#131318"
    property color surfaceDim: "#131318"
    property color surfaceBright: "#39383f"
    property color surfaceContainerLowest: "#0e0e13"
    property color surfaceContainerLow: "#1b1b21"
    property color surfaceContainer: "#1f1f25"
    property color surfaceContainerHigh: "#2a292f"
    property color surfaceContainerHighest: "#35343a"
    property color fgSurface: "#e4e1e9"
    property color fgSurfaceVariant: "#c8c5d0"
    property color outline: "#918f9a"
    property color outlineVariant: "#47464f"
    property color inverseSurface: "#e4e1e9"
    property color inverseFgSurface: "#303036"
    property color inversePrimary: "#5c5b83"
    property color shadow: "#000000"
    property color scrim: "#000000"

    readonly property var roles: ["primary", "fgPrimary", "primaryContainer", "fgPrimaryContainer", "secondary", "fgSecondary", "secondaryContainer", "fgSecondaryContainer", "tertiary", "fgTertiary", "tertiaryContainer", "fgTertiaryContainer", "err", "fgErr", "errContainer", "fgErrContainer", "surface", "surfaceDim", "surfaceBright", "surfaceContainerLowest", "surfaceContainerLow", "surfaceContainer", "surfaceContainerHigh", "surfaceContainerHighest", "fgSurface", "fgSurfaceVariant", "outline", "outlineVariant", "inverseSurface", "inverseFgSurface", "inversePrimary", "shadow", "scrim"]

    // Material role names → property names. "onX" roles become "fgX" because QML reads a
    // property called onX (declared after X) as a signal handler.
    function propName(key) {
        return key.replace(/^error/, "err").replace(/^onError/, "fgErr").replace(/^on([A-Z])/, "fg$1").replace(/^inverseOn/, "inverseFg");
    }

    function apply() {
        const p = scheme && scheme[dark ? "dark" : "light"];
        if (!p)
            return;
        for (const key in p) {
            const prop = propName(key);
            if (roles.indexOf(prop) >= 0)
                root[prop] = p[key];
        }
    }
    onDarkChanged: apply()

    // Translucent surfaces for panels that sit over the wallpaper (blurred behind).
    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }
    readonly property color panel: alpha(surfaceContainer, Config.s.blur ? 0.80 : 0.97)
    readonly property color panelStrong: alpha(surfaceContainer, Config.s.blur ? 0.92 : 0.98)

    function reloadColors() {
        colorsFile.reload();
    }

    FileView {
        id: colorsFile
        path: Config.home + "/.cache/bloom/colors.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.scheme = JSON.parse(text());
                root.apply();
            } catch (e) {
                console.warn("Theme: bad colors.json", e);
            }
        }
    }

    // ---- type
    readonly property string font: "Google Sans Flex"
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property string iconFont: "Material Symbols Rounded"
    // App icons' symbols: Material Symbols with each icon's overlapping outlines merged, so
    // they draw cleanly as vectors (scripts/icon-font.py builds it from the installed font).
    readonly property string appIconFont: appIcons.status === FontLoader.Ready ? appIcons.name : iconFont
    FontLoader {
        id: appIcons
        source: Quickshell.shellDir + "/assets/BloomSymbols.ttf"
    }

    // ---- shape & size tokens (logical px)
    readonly property int pillHeight: 44
    readonly property int gap: 10
    readonly property int edge: 12

    // ---- colour cross-fade (an effects motion: no bounce)
    readonly property int colorMs: 650

    Behavior on primary { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on fgPrimary { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on primaryContainer { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on fgPrimaryContainer { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on secondary { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on fgSecondary { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on secondaryContainer { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on fgSecondaryContainer { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on tertiary { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on fgTertiary { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on tertiaryContainer { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on fgTertiaryContainer { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on surface { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on surfaceContainerLowest { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on surfaceContainerLow { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on surfaceContainer { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on surfaceContainerHigh { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on surfaceContainerHighest { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on fgSurface { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on fgSurfaceVariant { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on outline { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on outlineVariant { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on inverseSurface { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
    Behavior on inverseFgSurface { ColorAnimation { duration: root.colorMs; easing.type: Easing.OutCubic } }
}
