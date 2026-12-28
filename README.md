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
`disable` so you're never left without a desktop. Before restarting it after an edit, check the
config loads with `scripts/check.sh` (add `--page windows shot.png` for a screenshot of a Settings
page, or `--run test.sh` to script a session: `scripts/ei-input.py` clicks, hovers and types
in it through KWin's libei input, and `$SHOT file.png` takes a screenshot). It runs Bloom in a throwaway session; never run a second `qs -p` on the desktop itself,
since its bridge would take over Bloom's KWin script.

Apps started from the dock or launcher each run in their own systemd scope (`app.slice`), as
Plasma does it, so restarting Bloom never closes them.

Dock: click to open or focus, middle-click for a new window, right-click for the app's menu
(its own actions such as "New private window", its windows, pin, close). Drag icons to reorder,
drag a running app among the pinned ones to pin it, or pull a pinned one up off the dock to
unpin it.

Shortcuts (rebindable in System Settings → Shortcuts → KWin): **Meta** / **Meta+Space** /
**Alt+F1** launcher, **Meta+N** quick settings, **Meta+V** clipboard, **Meta+Esc** power,
**Meta+1…9** dock apps, **Meta+Alt+S** settings. Everything else is configured in the Bloom
Settings app; settings are stored in `~/.config/bloom/settings.json`.

## Window motion

`effect/` is a KWin script effect (`bloom_windows`, linked into `~/.local/share/kwin/effects/`):
windows spring open, shrink away when closed, and minimise into the dock. It follows Settings →
Motion (feel and speed); `scripts/session.py effects` writes those to kwinrc
`[Effect-bloom_windows]` and swaps it in for KDE's Scale and Squash. Settings → Windows can
turn it off, and turns wobbly windows on or off. Returning to Plasma restores the effects as
they were.

## Lock screen and Alt+Tab

KDE's own programs still do the work (PAM in `kscreenlocker_greet`, window switching in KWin);
Bloom only draws them. Both can be switched off in Settings → Windows, and returning to Plasma
puts KDE's back.

- `lockscreen/` is a Plasma shell package (`dev.bloom.shell`) that only has a lock screen. It is
  copied to `~/.local/share/plasma/shells/` and selected with plasmashellrc
  `[Shell] ShellPackage` (plasmashell isn't running under Bloom, so only the locker reads it).
  Colours come from `Palette.js`, which `scripts/kde-colors.py` writes into the copy. Preview it
  safely from Settings, or with `/usr/lib/kscreenlocker_greet --testing --shell dev.bloom.shell`.
  If its QML ever fails to load, KDE's locker shows its built-in screen instead; a stuck lock
  can always be undone from a TTY (Ctrl+Alt+F2) with `loginctl unlock-session`.
- `switcher/` is a KWin window switcher layout (`bloom`, linked into
  `~/.local/share/kwin/tabbox/`, kwinrc `[TabBox]`/`[TabBoxAlternative] LayoutName`). The look is
  in `Switcher.qml`, which doesn't depend on KWin, so it can be previewed with a mock model.

`scripts/session.py parts` re-applies both after a change in Settings.

## Window decoration

`decoration/` is a KDecoration3 plugin with the concept title bars: app icon (exported by Bloom
to `~/.cache/bloom/appicons/`), bold title, round buttons that morph on hover, rounded content,
colours and radius read live from Bloom. Build and install with `decoration/rebuild.sh` (makepkg,
then `pkexec pacman -U`). KDecoration has no stable ABI: the package's pacman hook removes the
plugin when KDecoration is upgraded (KWin falls back to Breeze), and Bloom Settings → Windows
offers a one-click rebuild.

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
| `scripts/session.py` | Switches the desktop between Bloom and Plasma (and the look with it) |
| `decoration/` | Bloom's KWin window decoration (C++), packaged as `bloom-decoration` |
| `assets/brands.json` | Monochrome brand logos for app icons ([Simple Icons](https://simpleicons.org), CC0) |

## Notes

- Spring easing curves are kept to ≤ 10 bezier segments: Qt 6.12 crashes when an animation
  with a longer `Easing.BezierSpline` curve is destroyed.
- QML reads a property named `onX` (declared after `X`) as a signal handler, so Material's
  "on" colour roles are named `fgX` here (`onSurface` → `Theme.fgSurface`).
- Text uses `NativeRendering`: the default distance-field glyph cache ignores variable-font
  axes and mixes up filled and outlined Material Symbols.
- While plasmashell runs, Plasma still draws the wallpaper and owns notifications; Bloom's
  own wallpaper layer and notification server switch on automatically when it's off.
