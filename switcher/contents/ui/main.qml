/*
    Bloom's Alt+Tab, a KWin window switcher layout (kwinrc [TabBox] LayoutName=bloom, set by
    Bloom's session.py). KWin still does the switching itself (Alt+Tab, Alt+Shift+Tab, Alt+`
    for the current app's windows, letting go of Alt to pick); this only draws it. The look is
    in Switcher.qml, which knows nothing about KWin, so it can be previewed on its own.
*/
import QtQuick
import QtCore
import org.kde.plasma.core as PlasmaCore
import org.kde.kwin as KWin

KWin.TabBoxSwitcher {
    id: tabBox

    Instantiator {
        active: tabBox.visible
        delegate: PlasmaCore.Dialog {
            location: PlasmaCore.Types.Floating
            backgroundHints: PlasmaCore.Types.NoBackground
            visible: true
            flags: Qt.ToolTip | Qt.X11BypassWindowManagerHint
            x: tabBox.screenGeometry.x + (tabBox.screenGeometry.width - switcher.width) / 2
            y: tabBox.screenGeometry.y + (tabBox.screenGeometry.height - switcher.height) / 2

            mainItem: Switcher {
                id: switcher
                model: tabBox.model
                screenSize: Qt.size(tabBox.screenGeometry.width, tabBox.screenGeometry.height)
                currentIndex: tabBox.currentIndex
                iconDir: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/bloom/appicons/"
                thumbnail: Component {
                    KWin.WindowThumbnail {}
                }
                // KWin's window for a switcher entry: its size and class (for Bloom's icon).
                windowFor: id => {
                    try {
                        const s = String(id);
                        return KWin.Workspace.stackingOrder.find(w => String(w.internalId) === s) ?? null;
                    } catch (e) {
                        return null;
                    }
                }
                onPicked: index => tabBox.model.activate(index)
                onClosed: index => tabBox.model.close(index)
                onMoved: index => tabBox.currentIndex = index
            }

            onSceneGraphError: () => {
                // Left blank on purpose, as in KWin's own layouts: otherwise Qt Quick may
                // abort on a graphics reset.
            }
        }
    }
}
