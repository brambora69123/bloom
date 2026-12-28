import QtQuick
import qs.config
import qs.components
import qs.services

// An app's right-click menu (dock and launcher): the app's own actions from its desktop
// file ("New Window", "New Private Window", …), its open windows, pin/unpin and close.
Column {
    id: root

    property var menu: null                      // Ui.appMenu (kept while closing)
    readonly property var entry: menu?.entry ?? null
    readonly property var windows: menu?.windows ?? []
    readonly property bool installed: Apps.installed(entry)
    readonly property bool pinned: installed && Apps.isPinned(entry.id)

    width: 268

    // Material Symbols for common desktop actions. Matches the action's id too, because the
    // names come translated (Czech "Nové okno" is the action "new-window").
    function actionIcon(a) {
        const n = (a.id + " " + a.name).toLowerCase();
        const table = [
            [/private|incognito|inprivate|anonym/, "visibility_off"],
            [/tab/, "tab"],
            [/window/, "open_in_new"],
            [/news/, "newspaper"],
            [/compose|write|message|mail/, "edit"],
            [/setting|preference|config/, "settings"],
            [/search|find/, "search"],
            [/screenshot/, "photo_library"],
            [/store|shop/, "storefront"],
            [/librar/, "grid_view"],
            [/friend|contact|people/, "group"],
            [/communit|forum|chat/, "forum"],
            [/server/, "dns"],
            [/bigpicture|big picture|tv/, "tv"],
            [/doc|help|manual/, "menu_book"],
            [/listen|music|song|liked|playlist/, "music_note"],
            [/play|pause/, "play_arrow"],
            [/next/, "skip_next"],
            [/prev/, "skip_previous"],
            [/quit|exit/, "logout"],
            [/new|create|add/, "add"]
        ];
        for (const [re, icon] of table)
            if (re.test(n))
                return icon;
        return "arrow_outward";
    }

    readonly property var rows: {
        const r = [];
        const e = entry;
        if (!e)
            return r;
        const actions = e.actions ?? [];
        for (const a of actions)
            r.push({ act: "action", arg: a.id, icon: actionIcon(a), text: a.name });
        if (windows.length > 0 && installed && !actions.some(a => /window/i.test(a.id + " " + a.name)))
            r.push({ act: "new", icon: "open_in_new", text: I18n.tr("New window") });
        if (windows.length > 1) {
            if (r.length)
                r.push({ act: "sep" });
            for (const w of windows.slice(0, 8))
                r.push({ act: "window", arg: w.id, icon: w.active ? "radio_button_checked" : "web_asset", text: w.title || e.name });
        }
        if (r.length)
            r.push({ act: "sep" });
        if (!installed && windows.length === 0)
            return r;
        if (installed)
            r.push({ act: "pin", icon: pinned ? "keep_off" : "keep", text: pinned ? I18n.tr("Unpin from dock") : I18n.tr("Pin to dock") });
        if (windows.length === 1)
            r.push({ act: "close", icon: "close", text: I18n.tr("Close window") });
        else if (windows.length > 1)
            r.push({ act: "closeAll", icon: "close", text: I18n.trn("Close %n window", "Close all %n windows", windows.length) });
        return r;
    }

    function run(row) {
        const e = root.entry;
        const ws = root.windows;
        Ui.closePopups();
        switch (row.act) {
        case "action":
            Apps.runAction(e, row.arg);
            break;
        case "new":
            Apps.launch(e);
            break;
        case "window":
            Bridge.activate(row.arg);
            break;
        case "pin":
            Apps.togglePin(e.id);
            break;
        case "close":
            Bridge.close(ws[0].id);
            break;
        case "closeAll":
            for (const w of ws)
                Bridge.close(w.id);
            break;
        }
    }

    // Header: the app.
    Item {
        width: parent.width
        height: 52
        AppIcon {
            id: headIcon
            x: 8
            width: 34
            height: 34
            anchors.verticalCenter: parent.verticalCenter
            entry: root.entry
        }
        Txt {
            anchors.left: headIcon.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: root.entry?.name ?? ""
            font.pixelSize: 15
            font.weight: Font.DemiBold
        }
    }

    Repeater {
        model: root.rows
        delegate: Item {
            id: row
            required property var modelData
            readonly property bool sep: modelData.act === "sep"
            width: root.width
            height: sep ? 13 : 42

            Rectangle {
                visible: row.sep
                anchors.centerIn: parent
                width: parent.width - 24
                height: 1
                color: Theme.outlineVariant
            }
            Icon {
                visible: !row.sep
                x: 16
                anchors.verticalCenter: parent.verticalCenter
                icon: row.modelData.icon ?? ""
                size: 20
                color: Theme.fgSurfaceVariant
            }
            Txt {
                visible: !row.sep
                x: 50
                width: parent.width - 62
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.text ?? ""
                font.pixelSize: 14
            }
            StateLayer {
                visible: !row.sep
                enabled: !row.sep
                radius: 14
                onClicked: root.run(row.modelData)
            }
        }
    }
}
