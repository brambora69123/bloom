import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.services

// Bloom's own wallpaper layer. Dormant while plasmashell runs (Plasma draws the wallpaper
// then); takes over automatically once Plasma's shell is off. Cross-fades on change.
PanelWindow {
    id: win

    required property var modelData
    screen: modelData

    visible: Bridge.ready && !Bridge.plasmashell
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.surface

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "bloom-wallpaper"

    readonly property size pixelSize: Qt.size(modelData.width * modelData.devicePixelRatio, modelData.height * modelData.devicePixelRatio)
    property bool useB: false

    // Load the new wallpaper into the hidden layer; once decoded, fade it over the old one.
    function show(path) {
        const next = useB ? a : b;
        next.source = path ? "file://" + path : "";
    }
    function settle(img) {
        if (img.status !== Image.Ready)
            return;
        useB = img === b;
        a.opacity = useB ? 0 : 1;
        b.opacity = useB ? 1 : 0;
    }
    Component.onCompleted: show(Wallpaper.current)
    Connections {
        target: Wallpaper
        function onCurrentChanged() { win.show(Wallpaper.current); }
    }

    Image {
        id: a
        anchors.fill: parent
        sourceSize: win.pixelSize
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        opacity: 0
        Behavior on opacity { Anim { spec: Motion.effectsSlow } }
        onStatusChanged: win.settle(a)
    }
    Image {
        id: b
        anchors.fill: parent
        sourceSize: win.pixelSize
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        opacity: 0
        Behavior on opacity { Anim { spec: Motion.effectsSlow } }
        onStatusChanged: win.settle(b)
    }
}
