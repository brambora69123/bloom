import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.components
import qs.services

// A tray app's menu, drawn in Bloom's style (no KDE/Qt menus). Submenus slide in, with a
// back row at the top.
Column {
    id: root

    property var item: null
    property var stack: []                       // submenu entries we've entered
    readonly property var handle: stack.length ? stack[stack.length - 1] : item?.menu ?? null

    width: 280
    onItemChanged: stack = []

    QsMenuOpener {
        id: opener
        menu: root.handle
    }

    // Header: back button inside submenus, else the app name.
    Item {
        width: parent.width
        height: 40
        visible: root.stack.length > 0 || (root.item?.title ?? "").length > 0
        Row {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Icon {
                visible: root.stack.length > 0
                icon: "arrow_back"
                size: 18
                color: Theme.fgSurfaceVariant
            }
            Txt {
                text: root.stack.length ? root.stack[root.stack.length - 1].text.replace("&", "") : root.item?.title ?? ""
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: Theme.fgSurfaceVariant
            }
        }
        StateLayer {
            enabled: root.stack.length > 0
            visible: enabled
            radius: 14
            onClicked: root.stack = root.stack.slice(0, -1)
        }
    }

    Repeater {
        model: opener.children
        delegate: Item {
            id: row
            required property var modelData
            readonly property var e: modelData
            width: root.width
            height: e.isSeparator ? 13 : 40

            Rectangle {
                visible: row.e.isSeparator
                anchors.centerIn: parent
                width: parent.width - 24
                height: 1
                color: Theme.outlineVariant
            }

            Item {
                visible: !row.e.isSeparator
                anchors.fill: parent
                opacity: row.e.enabled ? 1 : 0.4

                Row {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12
                    Item {
                        width: 20
                        height: 20
                        anchors.verticalCenter: parent.verticalCenter
                        visible: row.e.buttonType !== QsMenuButtonType.None || row.e.icon !== ""
                        Icon {
                            anchors.centerIn: parent
                            visible: row.e.buttonType !== QsMenuButtonType.None
                            icon: row.e.buttonType === QsMenuButtonType.RadioButton ? (row.e.checkState === Qt.Checked ? "radio_button_checked" : "radio_button_unchecked") : (row.e.checkState === Qt.Checked ? "check_box" : "check_box_outline_blank")
                            fill: row.e.checkState === Qt.Checked ? 1 : 0
                            size: 20
                            color: row.e.checkState === Qt.Checked ? Theme.primary : Theme.fgSurfaceVariant
                        }
                        IconImage {
                            anchors.centerIn: parent
                            visible: row.e.buttonType === QsMenuButtonType.None && row.e.icon !== ""
                            implicitSize: 18
                            source: row.e.icon
                        }
                    }
                    Txt {
                        width: root.width - 90
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.e.text.replace(/&(?!&)/g, "")
                        font.pixelSize: 14
                    }
                }
                Icon {
                    visible: row.e.hasChildren
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "chevron_right"
                    color: Theme.fgSurfaceVariant
                }
                StateLayer {
                    enabled: row.e.enabled
                    radius: 14
                    onClicked: {
                        if (row.e.hasChildren) {
                            root.stack = root.stack.concat([row.e]);
                        } else {
                            row.e.triggered();
                            Ui.closePopups();
                        }
                    }
                }
            }
        }
    }
}
