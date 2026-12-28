import QtQuick
import QtQuick.Shapes
import qs.config
import qs.services

// An app as Bloom draws it: a glyph on its own Material Expressive shape (like Android's
// themed icons). The glyph is a Material Symbol, the app's monochrome brand logo, or a
// monogram (see Glyphs). Themed: tinted with the wallpaper colours. Otherwise each app gets
// its own hue (its brand colour where it has one).
Item {
    id: root

    property var entry: null
    property string fallbackIcon: ""
    property string key: entry?.id ?? fallbackIcon
    property bool hovered: false
    property string baseShape: Shapes.forKey(key)
    property string hoverShape: baseShape === "squircle" ? "cookie9" : "squircle"

    readonly property var glyph: Glyphs.resolve(entry, fallbackIcon)
    readonly property int hash: {
        const k = String(key || "");
        let h = 7;
        for (let i = 0; i < k.length; i++)
            h = (h * 17 + k.charCodeAt(i)) % 1000003;  // stays a positive int
        return h;
    }
    readonly property int tone: hash % 3
    readonly property real hue: glyph.hue >= 0 ? glyph.hue : (hash % 360) / 360
    readonly property bool themed: Config.s.themedIcons
    // Three tones that sit together as one family. (Not the tertiary container: in the 2025
    // colour spec it is a bright pastel in dark mode and looks like a stray tint.)
    readonly property color container: themed ? (tone === 0 ? Theme.primaryContainer : tone === 1 ? Theme.secondaryContainer : Qt.tint(Theme.surfaceContainerHighest, Theme.alpha(Theme.primary, 0.14)))
                                              : Qt.hsla(hue, 0.62, Config.s.dark ? 0.68 : 0.62, 1)
    readonly property color ink: themed ? (tone === 0 ? Theme.fgPrimaryContainer : tone === 1 ? Theme.fgSecondaryContainer : Theme.primary)
                                        : Qt.hsla(hue, 0.7, 0.14, 1)

    MorphShape {
        anchors.fill: parent
        shape: root.hovered ? root.hoverShape : root.baseShape
        color: root.container
        Behavior on color { CAnim {} }
        // Spins while it morphs, by one step of the new shape's symmetry, so it lands upright
        // (a quarter turn for the squircle, a ninth for the cookie).
        rotation: root.hovered ? (root.hoverShape === "squircle" ? 90 : 40) : 0
        Behavior on rotation { Anim { spec: Motion.spatial } }
    }

    // Glyphs are drawn as vectors so they stay sharp when the icon grows on hover. Symbols
    // come from Bloom Symbols (Theme.appIconFont), whose outlines don't overlap: Qt's vector
    // text leaves seams where a variable font's outlines do.
    Text {
        visible: root.glyph.kind === "symbol"
        anchors.centerIn: parent
        text: root.glyph.kind === "symbol" ? root.glyph.value : ""
        font.family: Theme.appIconFont
        font.pixelSize: Math.round(root.width * 0.5)
        renderType: Text.CurveRendering
        color: root.ink
    }

    // Brand logos are 24×24 SVG paths, drawn as vectors so they stay crisp at any size.
    Shape {
        visible: root.glyph.kind === "brand"
        width: 24
        height: 24
        anchors.centerIn: parent
        scale: root.width * 0.46 / 24
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: root.ink
            fillRule: ShapePath.WindingFill
            strokeWidth: -1
            PathSvg { path: root.glyph.kind === "brand" ? root.glyph.value : "" }
        }
    }

    Txt {
        visible: root.glyph.kind === "mono"
        anchors.centerIn: parent
        text: root.glyph.kind === "mono" ? root.glyph.value : ""
        font.pixelSize: Math.round(root.width * (text.length > 1 ? 0.36 : 0.44))
        font.weight: Font.Bold
        renderType: Text.CurveRendering   // sharp when the icon grows on hover
        rond: 100
        wdth: text.length > 1 ? 90 : 100
        color: root.ink
    }
}
