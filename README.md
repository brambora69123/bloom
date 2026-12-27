# Bloom

A Material 3 Expressive shell for KDE Plasma, built on [Quickshell](https://quickshell.org).
KWin stays the window manager (floating windows, all of KDE's settings); Bloom replaces the
panels, launcher, quick settings, dock and notifications.

## Run

Bloom replaces plasmashell completely: it starts with your session (`bloom.service`), and
Plasma's shell and polkit agent stay off. Switch either way in **Bloom Settings → About**, or:

    scripts/session.py enable      # Bloom is the desktop (reversible)
    scripts/session.py disable     # back to Plasma, exactly as it was
    scripts/start.sh               # restart Bloom
    journalctl --user -u bloom     # logs

`enable` moves Meta+1–9, Meta+V and the volume/media keys from Plasma to Bloom, makes a Meta
tap open Bloom's launcher and turns off Plasma's splash; `disable` restores the saved values
(`~/.local/state/bloom/session.json`). If Bloom crashes 5 times within a minute, systemd runs
`disable` so you're never left without a desktop.

Shortcuts (rebindable in System Settings → Shortcuts → KWin): **Meta** / **Meta+Space** /
**Alt+F1** launcher, **Meta+N** quick settings, **Meta+V** clipboard, **Meta+Esc** power,
**Meta+1…9** dock apps, **Meta+Alt+S** settings. Everything else is configured in the Bloom
Settings app; settings are stored in `~/.config/bloom/settings.json`.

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
| `scripts/kde-colors.py` | KDE colour scheme from Bloom's colours, so KDE and GTK apps match |
| `scripts/session.py` | Switches the desktop between Bloom and Plasma |

## Notes

- Spring easing curves are kept to ≤ 10 bezier segments: Qt 6.12 crashes when an animation
  with a longer `Easing.BezierSpline` curve is destroyed.
- QML reads a property named `onX` (declared after `X`) as a signal handler, so Material's
  "on" colour roles are named `fgX` here (`onSurface` → `Theme.fgSurface`).
- Text uses `NativeRendering`: the default distance-field glyph cache ignores variable-font
  axes and mixes up filled and outlined Material Symbols.
- While plasmashell runs, Plasma still draws the wallpaper and owns notifications; Bloom's
  own wallpaper layer and notification server switch on automatically when it's off.
