import QtQuick
import QtQuick.Shapes
import qs.config

// An image filled into a (morphable) Material Expressive shape. Uses ShapePath.fillItem,
// so edges are anti-aliased by the curve renderer: no mask halos.
//
// fillItem uses the source item's raw texture (an Image's texture is the whole decoded
// picture, ignoring fillMode), so the cropped image is first rendered into a
// 2×-resolution layer; that layer maps 1:1 onto the shape and stays crisp on HiDPI.
Item {
    id: root

    property alias source: img.source
    property string shape: "circle"
    property real spin: 0

    Item {
        id: tex
        width: root.width
        height: root.height
        visible: false
        layer.enabled: img.status === Image.Ready
        layer.smooth: true
        layer.textureSize: Qt.size(Math.ceil(root.width * 2), Math.ceil(root.height * 2))

        Image {
            id: img
            anchors.fill: parent
            sourceSize: Qt.size(root.width * 2, root.height * 2)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
        }
    }

    MorphShape {
        anchors.fill: parent
        shape: root.shape
        rotation: root.spin
        color: Theme.surfaceContainerHighest
        fillItem: img.status === Image.Ready ? tex : null
    }
}
