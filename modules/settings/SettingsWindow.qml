import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// Bloom's settings app. Every option lives here, so nobody has to edit a config file.
FloatingWindow {
    id: win

    readonly property int page: Ui.settingsPage
    readonly property var pages: [
        { icon: "palette", label: I18n.tr("Wallpaper & style") },
        { icon: "animation", label: I18n.tr("Motion") },
        { icon: "dock_to_bottom", label: I18n.tr("Panels & dock") },
        { icon: "select_window", label: I18n.tr("Windows") },
        { icon: "info", label: I18n.tr("About") }
    ]

    title: I18n.tr("Bloom Settings")
    implicitWidth: 1000
    implicitHeight: 720
    minimumSize: Qt.size(820, 560)
    color: Theme.surfaceContainerLow

    onVisibleChanged: if (!visible)
        Ui.settingsOpen = false
    Component.onCompleted: {
        Sys.watching = true;
        Windows.refresh();
    }
    Component.onDestruction: Sys.watching = false

    // ------------------------------------------------------------- navigation
    Item {
        id: nav
        width: 248
        height: parent.height

        Row {
            x: 24
            y: 26
            spacing: 12
            Item {
                width: 40
                height: 40
                MorphShape {
                    anchors.fill: parent
                    shape: logoArea.containsMouse ? "flower" : "cookie9"
                    color: Theme.primary
                    rotation: logoArea.containsMouse ? 30 : 0
                    Behavior on rotation { Anim { spec: Motion.spatial } }
                }
                Icon {
                    anchors.centerIn: parent
                    icon: "local_florist"
                    fill: 1
                    color: Theme.fgPrimary
                }
                MouseArea {
                    id: logoArea
                    anchors.fill: parent
                    hoverEnabled: true
                }
            }
            Txt {
                text: I18n.tr("Settings")
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: 22
                font.weight: Font.DemiBold
                wdth: 112
            }
        }

        Column {
            x: 12
            y: 92
            width: parent.width - 24
            spacing: 4
            Repeater {
                model: win.pages
                delegate: Item {
                    id: navItem
                    required property var modelData
                    required property int index
                    readonly property bool on: win.page === index
                    width: parent.width
                    height: 52
                    Rectangle {
                        id: navBg
                        anchors.fill: parent
                        radius: 26
                        color: navItem.on ? Theme.secondaryContainer : "transparent"
                        Behavior on color { CAnim {} }
                    }
                    Row {
                        x: 18
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 14
                        Icon {
                            icon: navItem.modelData.icon
                            fill: navItem.on ? 1 : 0
                            size: 22
                            color: navItem.on ? Theme.fgSecondaryContainer : Theme.fgSurfaceVariant
                        }
                        Txt {
                            text: navItem.modelData.label
                            font.pixelSize: 15
                            font.weight: navItem.on ? Font.DemiBold : Font.Medium
                            color: navItem.on ? Theme.fgSecondaryContainer : Theme.fgSurfaceVariant
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    StateLayer {
                        radius: 26
                        onClicked: Ui.settingsPage = navItem.index
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------- content
    Rectangle {
        x: nav.width
        y: 12
        width: parent.width - nav.width - 12
        height: parent.height - 24
        radius: 28
        color: Theme.surfaceContainer

        Flickable {
            id: flick
            anchors.fill: parent
            anchors.margins: 4
            clip: true
            contentHeight: pageLoader.implicitHeight + 64
            boundsBehavior: Flickable.StopAtBounds
            interactive: false
            WheelScroll { flickable: flick }

            Loader {
                id: pageLoader
                x: 32
                y: 28
                width: flick.width - 64
                sourceComponent: [stylePage, motionPage, panelsPage, windowsPage, aboutPage][win.page]
                onLoaded: flick.contentY = 0
                // Each page slides in as you switch.
                opacity: 0
                onSourceComponentChanged: {
                    opacity = 0;
                    slide.y = 24;
                    enter.restart();
                }
                Component.onCompleted: enter.restart()
                transform: Translate { id: slide; y: 24 }
                ParallelAnimation {
                    id: enter
                    Anim { target: pageLoader; property: "opacity"; to: 1; spec: Motion.effects }
                    Anim { target: slide; property: "y"; to: 0; spec: Motion.spatial }
                }
            }
        }
    }

    // ------------------------------------------------------------- building blocks
    component H1: Txt {
        font.pixelSize: 32
        font.weight: Font.DemiBold
        wdth: 115
        rond: 100
        bottomPadding: 8
    }
    component H2: Txt {
        font.pixelSize: 15
        font.weight: Font.DemiBold
        color: Theme.primary
        topPadding: 18
        bottomPadding: 6
    }
    component Card: Rectangle {
        default property alias rows: col.data
        width: parent?.width ?? 0
        height: col.implicitHeight
        radius: 24
        color: Theme.surfaceContainerHigh
        Column {
            id: col
            width: parent.width
        }
    }
    component SettingRow: Item {
        id: sr
        property string label
        property string sub
        property string icon
        property real textX: icon ? 58 : 20
        default property alias control: slot.data
        width: parent?.width ?? 0
        height: Math.max(64, slot.childrenRect.height + 20, textCol.implicitHeight + 24)
        Icon {
            id: rowIcon
            visible: sr.icon.length > 0
            x: 20
            anchors.verticalCenter: parent.verticalCenter
            icon: sr.icon
            size: 22
            color: Theme.fgSurfaceVariant
        }
        Column {
            id: textCol
            x: sr.textX
            width: slot.x - x - 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Txt {
                width: parent.width
                text: sr.label
                font.pixelSize: 15
                font.weight: Font.Medium
            }
            Txt {
                width: parent.width
                visible: text.length > 0
                text: sr.sub
                font.pixelSize: 13
                color: Theme.fgSurfaceVariant
                wrapMode: Text.WordWrap
            }
        }
        Item {
            id: slot
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            width: childrenRect.width
            height: childrenRect.height
        }
    }
    component Divider: Rectangle {
        width: (parent?.width ?? 40) - 40
        x: 20
        height: 1
        color: Theme.alpha(Theme.outlineVariant, 0.6)
    }

    // ------------------------------------------------------------- Wallpaper & style
    Component {
        id: stylePage
        Column {
            spacing: 6

            H1 { text: I18n.tr("Wallpaper & style") }

            // Preview: the current wallpaper with Bloom's panels drawn in the live colours.
            Row {
                width: parent.width
                spacing: 24

                ClippingRectangle {
                    id: preview
                    width: Math.min(440, parent.width * 0.55)
                    height: Math.round(width * 9 / 16)
                    radius: 28
                    color: Theme.surfaceContainerHighest
                    Image {
                        anchors.fill: parent
                        source: Wallpaper.current ? "file://" + Wallpaper.current : ""
                        sourceSize: Qt.size(preview.width * 2, preview.height * 2)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    Repeater {
                        model: [{ x: 0.03, w: 0.08 }, { x: 0.42, w: 0.16 }, { x: 0.82, w: 0.15 }]
                        delegate: Rectangle {
                            required property var modelData
                            x: preview.width * modelData.x
                            y: preview.height * 0.04
                            width: preview.width * modelData.w
                            height: preview.height * 0.075
                            radius: height / 2
                            color: Theme.panel
                        }
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: preview.height * 0.85
                        width: preview.width * 0.36
                        height: preview.height * 0.11
                        radius: height / 2
                        color: Theme.panel
                        Row {
                            anchors.centerIn: parent
                            spacing: parent.height * 0.25
                            Repeater {
                                model: [Theme.primaryContainer, Theme.tertiaryContainer, Theme.secondaryContainer, Theme.primaryContainer, Theme.tertiaryContainer]
                                delegate: Rectangle {
                                    required property color modelData
                                    width: preview.height * 0.065
                                    height: width
                                    radius: width / 2
                                    color: modelData
                                }
                            }
                        }
                    }
                    Rectangle {
                        anchors.right: parent.right
                        anchors.rightMargin: preview.width * 0.03
                        y: preview.height * 0.15
                        width: preview.width * 0.3
                        height: preview.height * 0.62
                        radius: 14
                        color: Theme.panelStrong
                        Column {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6
                            Repeater {
                                model: 3
                                delegate: Row {
                                    spacing: 6
                                    required property int index
                                    Rectangle { width: (preview.width * 0.3 - 26) / 2; height: 22; radius: 11; color: index === 1 ? Theme.surfaceContainerHighest : Theme.primary }
                                    Rectangle { width: (preview.width * 0.3 - 26) / 2; height: 22; radius: index === 0 ? 11 : 8; color: index === 0 ? Theme.primary : Theme.surfaceContainerHighest }
                                }
                            }
                            Rectangle { width: parent.width; height: 14; radius: 7; color: Theme.secondaryContainer
                                Rectangle { width: parent.width * 0.6; height: parent.height; radius: 7; color: Theme.primary }
                            }
                        }
                    }
                }

                Column {
                    width: parent.width - preview.width - 24
                    spacing: 12
                    Txt {
                        text: I18n.tr("Colours")
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: Theme.primary
                    }
                    Segmented {
                        options: [{ value: "wallpaper", label: I18n.tr("From wallpaper") }, { value: "custom", label: I18n.tr("Custom") }]
                        current: Config.s.colorSource
                        onSelected: v => Config.s.colorSource = v
                    }
                    Flow {
                        width: parent.width
                        spacing: 10
                        Repeater {
                            model: ["#7171ac", "#4285f4", "#0097a7", "#2e7d32", "#9e9d24", "#ef6c00", "#d32f2f", "#c2185b", "#7b1fa2", "#5d4037"]
                            delegate: Item {
                                id: sw
                                required property string modelData
                                readonly property bool sel: Config.s.colorSource === "custom" && Config.s.customColor.toLowerCase() === modelData
                                width: 44
                                height: 44
                                MorphShape {
                                    anchors.fill: parent
                                    shape: sw.sel ? "cookie9" : swArea.containsMouse ? "squircle" : "circle"
                                    color: sw.modelData
                                    rotation: sw.sel ? 20 : 0
                                    Behavior on rotation { Anim { spec: Motion.spatial } }
                                }
                                Icon {
                                    anchors.centerIn: parent
                                    icon: "check"
                                    weight: 700
                                    color: "white"
                                    opacity: sw.sel ? 1 : 0
                                    Behavior on opacity { Anim { spec: Motion.effects } }
                                }
                                MouseArea {
                                    id: swArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Config.s.customColor = sw.modelData;
                                        Config.s.colorSource = "custom";
                                    }
                                }
                            }
                        }
                    }
                    Txt {
                        text: I18n.tr("Style")
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: Theme.primary
                        topPadding: 6
                    }
                    Segmented {
                        options: [{ value: "tonal_spot", label: I18n.tr("Tonal") }, { value: "vibrant", label: I18n.tr("Vibrant") }, { value: "expressive", label: I18n.tr("Expressive") }, { value: "neutral", label: I18n.tr("Neutral") }]
                        current: Config.s.scheme
                        onSelected: v => Config.s.scheme = v
                    }
                }
            }

            H2 { text: I18n.tr("Wallpaper") }
            Flow {
                id: grid
                width: parent.width
                spacing: 12
                readonly property real tw: (width - 3 * spacing) / 4
                Repeater {
                    model: Wallpaper.list
                    delegate: Item {
                        id: wp
                        required property string modelData
                        readonly property bool sel: modelData === Wallpaper.current
                        width: grid.tw
                        height: Math.round(grid.tw * 0.62)
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -5
                            radius: wpClip.radius + 5
                            color: "transparent"
                            border.width: 3
                            border.color: Theme.primary
                            opacity: wp.sel ? 1 : 0
                            Behavior on opacity { Anim { spec: Motion.effects } }
                        }
                        ClippingRectangle {
                            id: wpClip
                            anchors.fill: parent
                            radius: wp.sel ? 30 : wpArea.containsMouse ? 22 : 14
                            color: Theme.surfaceContainerHighest
                            scale: wpArea.pressed ? 0.96 : 1
                            Behavior on radius { Anim { spec: Motion.spatial } }
                            Behavior on scale { Anim { spec: Motion.spatialFast } }
                            Image {
                                anchors.fill: parent
                                source: "file://" + wp.modelData
                                sourceSize: Qt.size(grid.tw * 2, grid.tw * 1.24)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                        }
                        Rectangle {
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 8
                            width: 28
                            height: 28
                            radius: 14
                            color: Theme.primary
                            scale: wp.sel ? 1 : 0
                            Behavior on scale { Anim { spec: Motion.spatial } }
                            Icon { anchors.centerIn: parent; icon: "check"; size: 18; weight: 700; color: Theme.fgPrimary }
                        }
                        MouseArea {
                            id: wpArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Wallpaper.set(wp.modelData);
                                Config.s.colorSource = "wallpaper";
                            }
                        }
                    }
                }
            }

            H2 { text: I18n.tr("Appearance") }
            Card {
                SettingRow {
                    icon: "dark_mode"
                    label: I18n.tr("Dark theme")
                    sub: I18n.tr("Easier on the eyes at night")
                    M3Switch { checked: Config.s.dark; onToggled: Config.s.dark = !Config.s.dark }
                }
                Divider {}
                SettingRow {
                    icon: "apps"
                    label: I18n.tr("Themed app icons")
                    sub: I18n.tr("Tint app icons with your colours")
                    M3Switch { checked: Config.s.themedIcons; onToggled: Config.s.themedIcons = !Config.s.themedIcons }
                }
                Divider {}
                SettingRow {
                    icon: "format_paint"
                    label: I18n.tr("Match KDE apps")
                    sub: I18n.tr("Give Dolphin, Konsole, System Settings and GTK apps Bloom's colours")
                    M3Switch { checked: Config.s.matchApps; onToggled: Config.s.matchApps = !Config.s.matchApps }
                }
                Divider {}
                SettingRow {
                    icon: "blur_on"
                    label: I18n.tr("Frosted panels")
                    sub: I18n.tr("Blur the wallpaper behind panels")
                    M3Switch { checked: Config.s.blur; onToggled: Config.s.blur = !Config.s.blur }
                }
            }
        }
    }

    // ------------------------------------------------------------- Motion
    Component {
        id: motionPage
        Column {
            spacing: 6
            H1 { text: I18n.tr("Motion") }
            Txt {
                width: parent.width
                text: I18n.tr("Bloom animates with physical springs. Pick how lively they feel.")
                color: Theme.fgSurfaceVariant
                font.pixelSize: 14
                wrapMode: Text.WordWrap
            }

            // Live demo: a shape that springs and morphs across the track.
            Rectangle {
                id: demo
                width: parent.width
                height: 150
                radius: 28
                color: Theme.surfaceContainerHigh
                property bool atEnd: false
                Timer {
                    running: true
                    repeat: true
                    interval: Math.max(900, Motion.spatialSlow.duration + 500)
                    onTriggered: demo.atEnd = !demo.atEnd
                }
                MorphShape {
                    width: 72
                    height: 72
                    anchors.verticalCenter: parent.verticalCenter
                    x: demo.atEnd ? demo.width - width - 40 : 40
                    shape: demo.atEnd ? "cookie9" : "squircle"
                    rotation: demo.atEnd ? 90 : 0
                    color: Theme.primary
                    Behavior on x { Anim { spec: Motion.spatialSlow } }
                    Behavior on rotation { Anim { spec: Motion.spatialSlow } }
                }
            }

            H2 { text: I18n.tr("Feel") }
            Card {
                SettingRow {
                    icon: "waves"
                    label: I18n.tr("Animation feel")
                    sub: Config.s.feel === "calm" ? I18n.tr("Smooth, no bounce") : Config.s.feel === "balanced" ? I18n.tr("A hint of spring") : I18n.tr("Playful overshoot, the Material Expressive default")
                    Segmented {
                        options: [{ value: "calm", label: I18n.tr("Calm") }, { value: "balanced", label: I18n.tr("Balanced") }, { value: "expressive", label: I18n.tr("Expressive") }]
                        current: Config.s.feel
                        onSelected: v => Config.s.feel = v
                    }
                }
                Divider {}
                SettingRow {
                    icon: "speed"
                    label: I18n.tr("Animation speed")
                    sub: I18n.locale.toString(Config.s.animSpeed, "f", 1) + "×"
                    M3Slider {
                        width: 260
                        small: true
                        value: Math.log(Config.s.animSpeed / 0.5) / Math.log(4)
                        onMoved: v => Config.s.animSpeed = Math.round(0.5 * Math.pow(4, v) * 10) / 10
                    }
                }
            }

            H2 { text: I18n.tr("Scrolling") }
            Card {
                SettingRow {
                    icon: "mouse"
                    label: I18n.tr("Scroll speed")
                    sub: I18n.tr("How far one notch of the mouse wheel scrolls Bloom's lists · %1×").arg(I18n.locale.toString(Config.s.scrollSpeed, "f", 1))
                    M3Slider {
                        width: 260
                        small: true
                        // 0.5× … 3×, 1× a little left of the middle
                        value: Math.log(Config.s.scrollSpeed / 0.5) / Math.log(6)
                        onMoved: v => Config.s.scrollSpeed = Math.round(0.5 * Math.pow(6, v) * 10) / 10
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------- Panels & dock
    Component {
        id: panelsPage
        Column {
            spacing: 6
            H1 { text: I18n.tr("Panels & dock") }

            H2 { text: I18n.tr("Bar") }
            Card {
                SettingRow {
                    icon: "schedule"
                    label: I18n.tr("24-hour clock")
                    sub: I18n.date(new Date(2026, 0, 1, 13, 30), Config.s.clock24h ? "HH:mm" : "h:mm AP")
                    M3Switch { checked: Config.s.clock24h; onToggled: Config.s.clock24h = !Config.s.clock24h }
                }
            }

            H2 { text: I18n.tr("Dock") }
            Card {
                SettingRow {
                    icon: "dock_to_bottom"
                    label: I18n.tr("Show the dock")
                    sub: Config.s.dockMode === "always" ? I18n.tr("Always there; windows stop above it.")
                       : Config.s.dockMode === "dodge" ? I18n.tr("Slides away when a window needs the room. Point at the bottom edge to bring it back.")
                       : I18n.tr("Hidden until you point at the bottom edge of the screen.")
                    Segmented {
                        options: [{ value: "always", label: I18n.tr("Always") }, { value: "dodge", label: I18n.tr("Dodge windows") }, { value: "hide", label: I18n.tr("Auto-hide") }]
                        current: Config.s.dockMode
                        onSelected: v => Config.s.dockMode = v
                    }
                }
            }

            H2 { text: I18n.tr("Pinned apps") }
            Card {
                Repeater {
                    model: Config.s.pinned
                    delegate: SettingRow {
                        id: pin
                        required property string modelData
                        readonly property var entry: Apps.entry(modelData)
                        label: entry?.name ?? modelData
                        sub: modelData
                        textX: 66
                        IconButton {
                            icon: "keep_off"
                            onClicked: Apps.togglePin(pin.modelData)
                        }
                        AppIcon {
                            parent: pin
                            x: 18
                            width: 34
                            height: 34
                            anchors.verticalCenter: parent.verticalCenter
                            entry: pin.entry
                        }
                    }
                }
                Txt {
                    width: parent.width
                    padding: 20
                    text: I18n.tr("Pin more apps from their right-click menu in the launcher or the dock, and drag icons in the dock to reorder them.")
                    color: Theme.fgSurfaceVariant
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                }
            }

            H2 { text: I18n.tr("Shortcuts") }
            Card {
                Repeater {
                    model: [["apps", I18n.tr("Open the launcher"), "Meta  ·  Meta + Space"], ["tune", I18n.tr("Open quick settings"), "Meta + N"], ["settings", I18n.tr("Open Bloom settings"), "Meta + Alt + S"]]
                    delegate: SettingRow {
                        required property var modelData
                        icon: modelData[0]
                        label: modelData[1]
                        Rectangle {
                            width: keyText.implicitWidth + 24
                            height: 32
                            radius: 10
                            color: Theme.surfaceContainerHighest
                            Txt { id: keyText; anchors.centerIn: parent; text: modelData[2]; font.pixelSize: 13; font.weight: Font.Medium }
                        }
                    }
                }
                SettingRow {
                    icon: "keyboard"
                    label: I18n.tr("Change shortcuts")
                    sub: I18n.tr("They live in System Settings → Keyboard → Shortcuts → KWin")
                    IconButton {
                        icon: "open_in_new"
                        onClicked: Quickshell.execDetached(["systemsettings", "kcm_keys"])
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------- Windows
    Component {
        id: windowsPage
        Column {
            spacing: 6
            H1 { text: I18n.tr("Windows") }

            // Live preview of a Bloom title bar.
            Rectangle {
                width: parent.width
                height: 220
                radius: 24
                color: Theme.surfaceContainerHigh
                clip: true
                Rectangle {
                    id: pw
                    anchors.centerIn: parent
                    width: 340
                    height: 172
                    radius: Windows.active ? Config.s.windowRadius : 10
                    color: Theme.surfaceContainer
                    border.width: 1
                    border.color: Theme.alpha(Theme.outlineVariant, 0.9)
                    Behavior on radius { Anim { spec: Motion.spatial } }
                    AppIcon {
                        x: 12
                        y: 11
                        width: 24
                        height: 24
                        entry: Apps.entry("org.kde.dolphin")
                    }
                    Txt { x: 46; y: 12; text: I18n.tr("Files"); font.pixelSize: 14; font.weight: Font.DemiBold }
                    Row {
                        x: pw.width - width - 8
                        y: 8
                        spacing: 8
                        Repeater {
                            model: ["remove", "crop_square", "close"]
                            Rectangle {
                                id: pb
                                required property string modelData
                                width: 30
                                height: 30
                                radius: pbArea.containsMouse ? 10 : 15
                                color: pbArea.containsMouse && modelData === "close" ? Theme.err : Theme.surfaceContainerHighest
                                Behavior on radius { Anim { spec: Motion.spatialFast } }
                                Behavior on color { CAnim {} }
                                Icon {
                                    anchors.centerIn: parent
                                    icon: pb.modelData
                                    size: 16
                                    color: pbArea.containsMouse && pb.modelData === "close" ? Theme.fgErr : Theme.fgSurfaceVariant
                                }
                                MouseArea { id: pbArea; anchors.fill: parent; hoverEnabled: true }
                            }
                        }
                    }
                    Rectangle {
                        x: 10
                        y: 46
                        width: pw.width - 20
                        height: pw.height - y - 10
                        radius: Math.max(4, pw.radius - 8)
                        color: Theme.surfaceContainerLow
                        Column {
                            x: 14
                            y: 14
                            spacing: 8
                            Repeater {
                                model: [0.7, 0.5, 0.6]
                                Rectangle { required property real modelData; width: 200 * modelData; height: 10; radius: 5; color: Theme.alpha(Theme.fgSurfaceVariant, 0.25) }
                            }
                        }
                    }
                }
            }

            H2 { text: I18n.tr("Motion") }
            Card {
                SettingRow {
                    icon: "animation"
                    label: I18n.tr("Window animations")
                    sub: Config.s.windowMotion ? I18n.tr("Windows spring open, shrink away when closed and minimise into the dock. They follow Motion → Animation feel and speed.") : I18n.tr("Off: KDE's standard animations")
                    M3Switch { checked: Config.s.windowMotion; onToggled: Config.s.windowMotion = !Config.s.windowMotion }
                }
                Divider {}
                SettingRow {
                    icon: "waves"
                    label: I18n.tr("Wobbly windows")
                    sub: I18n.tr("Windows wobble like jelly while you move them")
                    M3Switch { checked: Config.s.wobblyWindows; onToggled: Config.s.wobblyWindows = !Config.s.wobblyWindows }
                }
            }

            H2 { text: I18n.tr("Switching & locking") }
            Card {
                SettingRow {
                    icon: "tab_group"
                    label: I18n.tr("Bloom Alt+Tab")
                    sub: Config.s.bloomSwitcher ? I18n.tr("Rounded live previews of your windows. Alt+Tab, Alt+Shift+Tab to go back, Alt+` for the current app's windows.") : I18n.tr("Off: KDE's window switcher")
                    M3Switch { checked: Config.s.bloomSwitcher; onToggled: Config.s.bloomSwitcher = !Config.s.bloomSwitcher }
                }
                Divider {}
                SettingRow {
                    icon: "lock"
                    label: I18n.tr("Bloom lock screen")
                    sub: Config.s.bloomLockScreen ? I18n.tr("A big clock over your blurred wallpaper; type to unlock. KDE still checks the password.") : I18n.tr("Off: KDE's lock screen")
                    M3Switch { checked: Config.s.bloomLockScreen; onToggled: Config.s.bloomLockScreen = !Config.s.bloomLockScreen }
                }
                Divider { visible: Config.s.bloomLockScreen }
                SettingRow {
                    visible: Config.s.bloomLockScreen
                    icon: "visibility"
                    label: I18n.tr("Try the lock screen")
                    sub: I18n.tr("Shows it without locking anything. Unlock with your password as usual; it also closes by itself after two minutes.")
                    Button { label: I18n.tr("Preview"); icon: "play_arrow"; filled: false; onClicked: Windows.previewLockScreen() }
                }
            }

            H2 { text: I18n.tr("Title bars") }
            Card {
                SettingRow {
                    icon: "web_asset"
                    label: I18n.tr("Bloom title bars")
                    sub: Windows.active ? (Windows.needsRebuild ? I18n.tr("On, but built for an older Plasma; rebuild soon") : I18n.tr("On"))
                         : Windows.needsRebuild ? (Windows.rebuildError || I18n.tr("Plasma was updated, so they're paused (KWin uses Breeze until then). Rebuilding takes about a minute and asks for your password."))
                         : I18n.tr("Off; another window decoration is selected")
                    Button {
                        visible: Windows.needsRebuild || !Windows.active
                        label: Windows.rebuilding ? I18n.tr("Rebuilding…") : Windows.needsRebuild ? I18n.tr("Rebuild") : I18n.tr("Turn on")
                        icon: Windows.needsRebuild ? "build" : "check"
                        enabled: !Windows.rebuilding
                        onClicked: Windows.needsRebuild ? Windows.rebuild() : Windows.useBloomDecoration()
                    }
                }
                Divider { visible: Windows.active }
                SettingRow {
                    visible: Windows.active
                    icon: "height"
                    label: I18n.tr("Title bar height")
                    sub: Config.s.titleBar === "compact" ? I18n.tr("%1 px, for more room").arg(36) : I18n.tr("%1 px").arg(46)
                    Segmented {
                        options: [{ value: "comfortable", label: I18n.tr("Comfortable") }, { value: "compact", label: I18n.tr("Compact") }]
                        current: Config.s.titleBar
                        onSelected: v => Config.s.titleBar = v   // the decoration picks this up by itself
                    }
                }
                Divider { visible: Windows.active }
                SettingRow {
                    visible: Windows.active
                    icon: "rounded_corner"
                    label: I18n.tr("Corner radius")
                    sub: I18n.tr("%1 px").arg(Config.s.windowRadius)
                    M3Slider {
                        width: 260
                        small: true
                        value: Config.s.windowRadius / 32
                        onMoved: v => Windows.setRadius(v * 32)
                    }
                }
                Divider {}
                SettingRow {
                    icon: "crop_free"
                    label: I18n.tr("Rounded window content")
                    sub: I18n.tr("Clip what's inside a window to its rounded corners. Turns off the thin window border; edges still resize.")
                    M3Switch { checked: Windows.roundedContent; onToggled: Windows.setRoundedContent(!Windows.roundedContent) }
                }
                Divider {}
                SettingRow {
                    icon: "tune"
                    label: I18n.tr("Other decorations")
                    sub: I18n.tr("Pick a different window decoration, or set per-app exceptions")
                    Button { label: I18n.tr("Open"); icon: "open_in_new"; filled: false; onClicked: Windows.openDecorationSettings() }
                }
            }
            Txt {
                width: parent.width
                topPadding: 10
                wrapMode: Text.WordWrap
                color: Theme.fgSurfaceVariant
                font.pixelSize: 13
                text: I18n.tr("Apps that draw their own title bar keep it. GTK apps get Bloom's window buttons, and so do Chromium-based browsers using the GTK theme (their Settings → Appearance); “Use system title bar and borders” there gives them Bloom's whole title bar.")
            }
        }
    }

    // ------------------------------------------------------------- About
    Component {
        id: aboutPage
        Column {
            spacing: 6
            Row {
                spacing: 20
                Item {
                    width: 88
                    height: 88
                    MorphShape {
                        id: aboutLogo
                        anchors.fill: parent
                        shape: "cookie12"
                        color: Theme.primary
                        RotationAnimation on rotation {
                            from: 0
                            to: 360
                            duration: 24000
                            loops: Animation.Infinite
                        }
                    }
                    Icon {
                        anchors.centerIn: parent
                        icon: "local_florist"
                        size: 40
                        fill: 1
                        color: Theme.fgPrimary
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Txt { text: "Bloom"; font.pixelSize: 36; font.weight: Font.Bold; wdth: 120; rond: 100 }
                    Txt { text: I18n.tr("A Material 3 Expressive shell for KDE Plasma"); color: Theme.fgSurfaceVariant; font.pixelSize: 15 }
                }
            }

            H2 { text: I18n.tr("Language") }
            Card {
                SettingRow {
                    icon: "translate"
                    label: I18n.tr("Language")
                    sub: I18n.tr("Bloom's own language. Apps use the one in System Settings → Language & Time.")
                }
                Flow {
                    x: 20
                    width: parent.width - 40
                    spacing: 8
                    bottomPadding: 20
                    Repeater {
                        // "" follows the system's language.
                        model: [""].concat(I18n.languages.map(l => l.code))
                        delegate: Rectangle {
                            id: chip
                            required property string modelData
                            readonly property bool sel: Config.s.language === modelData
                            width: chipText.implicitWidth + 32
                            height: 36
                            radius: sel ? 18 : 10
                            color: sel ? Theme.primary : Theme.surfaceContainerHighest
                            Behavior on radius { Anim { spec: Motion.spatialFast } }
                            Behavior on color { CAnim {} }
                            Txt {
                                id: chipText
                                anchors.centerIn: parent
                                text: chip.modelData ? I18n.nameOf(chip.modelData) : I18n.tr("System (%1)", "the language setting that follows the system; %1 is that language's name").arg(I18n.nameOf(I18n.system))
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                color: chip.sel ? Theme.fgPrimary : Theme.fgSurfaceVariant
                            }
                            StateLayer {
                                radius: chip.radius
                                onClicked: Config.s.language = chip.modelData
                            }
                        }
                    }
                }
            }

            H2 { text: I18n.tr("Memory") }
            Card {
                SettingRow {
                    icon: "memory"
                    label: I18n.tr("Shell")
                    sub: I18n.tr("Quickshell, drawing everything you see")
                    Txt { text: Sys.shellMb.toFixed(0) + " MB"; font.pixelSize: 16; font.weight: Font.DemiBold; font.features: ({ "tnum": 1 }) }
                }
                Divider {}
                SettingRow {
                    icon: "cable"
                    label: I18n.tr("KWin bridge")
                    sub: I18n.tr("Small helper for windows, brightness and Do not disturb")
                    Txt { text: Sys.bridgeMb.toFixed(0) + " MB"; font.pixelSize: 16; font.weight: Font.DemiBold; font.features: ({ "tnum": 1 }) }
                }
                Divider {}
                SettingRow {
                    icon: "functions"
                    label: I18n.tr("Total")
                    Txt { text: (Sys.shellMb + Sys.bridgeMb).toFixed(0) + " MB"; font.pixelSize: 16; font.weight: Font.Bold; color: Theme.primary; font.features: ({ "tnum": 1 }) }
                }
            }

            H2 { text: I18n.tr("Status") }
            Card {
                SettingRow {
                    icon: "desktop_windows"
                    label: I18n.tr("Desktop session")
                    sub: Session.bloomIsDesktop
                         ? I18n.tr("Bloom is your desktop. Plasma's shell, panels and notifications are off; KWin still manages windows.")
                         : Bridge.plasmashell
                           ? I18n.tr("Plasma's shell is running alongside Bloom. Make Bloom your desktop to replace it completely.")
                           : I18n.tr("Bloom is running, but it won't start by itself when you log in.")
                    Button {
                        label: Session.switching ? I18n.tr("Switching…") : Session.bloomIsDesktop ? I18n.tr("Return to Plasma") : I18n.tr("Make Bloom my desktop")
                        icon: Session.bloomIsDesktop ? "undo" : "local_florist"
                        filled: !Session.bloomIsDesktop
                        enabled: !Session.switching
                        onClicked: Session.bloomIsDesktop ? Session.usePlasma() : Session.useBloom()
                    }
                }
                Divider {}
                SettingRow {
                    icon: "link"
                    label: I18n.tr("KWin bridge")
                    sub: Bridge.ready ? I18n.tr("Connected") : I18n.tr("Connecting…")
                    Txt { text: I18n.trn("%n window", "%n windows", Bridge.windows.length); font.pixelSize: 14; color: Theme.fgSurfaceVariant }
                }
                Divider {}
                SettingRow {
                    icon: "refresh"
                    label: I18n.tr("Restart Bloom")
                    sub: I18n.tr("Reloads the shell; your settings are kept")
                    IconButton { icon: "restart_alt"; onClicked: Quickshell.reload(true) }
                }
            }
        }
    }
}
