# Bloom

A Material 3 Expressive shell for KDE Plasma, built on [Quickshell](https://quickshell.org).
KWin stays the window manager (floating windows, all of KDE's settings); Bloom replaces the
panels, launcher, quick settings, dock and notifications.

## Run

    ~/.config/quickshell/bloom/scripts/start.sh     # start or restart (daemonised)
    qs -c bloom kill                                 # stop

Shortcuts (rebindable in System Settings → Shortcuts → KWin): **Meta+Space** launcher,
**Meta+N** quick settings, **Meta+Alt+S** settings. Everything else is configured in the
Bloom Settings app; settings are stored in `~/.config/bloom/settings.json`.

## Layout

| Path | What |
|---|---|
| `shell.qml` | Entry point: one bar + dock (+ wallpaper, notifications) per screen |
| `config/` | `Config` (settings), `Theme` (Material colour roles), `Motion` (springs), `Shapes` |
| `components/` | Morphing shapes, tiles, sliders, switches, app icons, container transform |
| `services/` | KWin bridge, audio, network, Bluetooth, media, wallpaper, colours, apps, notifications |
| `modules/` | Bar, quick settings, launcher, dock, settings app, wallpaper, notification pop-ups |
| `scripts/bridge.py` + `kwin-bridge.js` | KWin windows/desktops, shortcuts, brightness, Do not disturb |
| `scripts/colors.py` | Material colour scheme from the wallpaper (python-materialyoucolor) |
| `scripts/sync-apps.py` | Keeps kde-material-you-colors (your KDE apps) on the same colours |

## Notes

- Spring easing curves are kept to ≤ 10 bezier segments: Qt 6.12 crashes when an animation
  with a longer `Easing.BezierSpline` curve is destroyed.
- QML reads a property named `onX` (declared after `X`) as a signal handler, so Material's
  "on" colour roles are named `fgX` here (`onSurface` → `Theme.fgSurface`).
- Text uses `NativeRendering`: the default distance-field glyph cache ignores variable-font
  axes and mixes up filled and outlined Material Symbols.
- While plasmashell runs, Plasma still draws the wallpaper and owns notifications; Bloom's
  own wallpaper layer and notification server switch on automatically when it's off.
