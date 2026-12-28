# AGENTS.md

Instructions for AI coding agents (Claude Code, Codex, Cursor, Gemini CLI, …) working with Bloom, whether installing it for someone or changing the code. People are welcome to read it too.

Bloom is a desktop shell for KDE Plasma 6 on Wayland, written in QML for [Quickshell](https://quickshell.org), with a few Python helpers and KWin plugins. It **replaces plasmashell** (panels, notifications, wallpaper, polkit agent, lock screen and Alt+Tab looks) while **KWin stays the window manager**. When Bloom is the desktop, it runs as the systemd user unit `bloom.service`.

## Ground rules

1. **It's the user's live desktop.** Ask before you install packages, build the decoration, or switch the session (`./install.sh --enable`, `scripts/session.py enable|disable`). Switching makes Plasma's panels disappear and Bloom appear (or the reverse) within a couple of seconds. Apps keep running.
2. **Passwords stay with the user.** `pacman` needs sudo and `--decoration` asks through a pkexec dialog. Never ask the user to type a password into the chat. Either have them run the sudo step in their own terminal, or use a secure secret prompt if your harness has one. Never run `makepkg` or the AUR helpers as root.
3. **Never start a second Bloom on a live desktop.** No `qs -p .`, `qs -c bloom` or `quickshell` while `bloom.service` runs. A second instance takes over the D-Bus bridge and unloads Bloom's KWin script, which kills the real dock. To test, use `scripts/check.sh`, which runs Bloom in a hidden, throwaway KWin.
4. **Nested KWin sessions need a temporary HOME.** A `kwin_wayland --virtual` started with the real HOME writes a fake "Virtual-0" screen into `~/.config/kwinoutputconfig.json`. `scripts/check.sh` already uses a temporary home, so prefer it.
5. **No config files for users.** Every user-facing option belongs in the Bloom Settings app: a property in `config/Config.qml` plus a control in `modules/settings/SettingsWindow.qml`. Don't tell users to edit `~/.config/bloom/settings.json`.
6. **Keep the session switch reversible.** `scripts/session.py enable` must record everything it changes in `~/.local/state/bloom/session.json`, and `disable` must put it back. Going back to Plasma must always give stock Plasma (Breeze Dark).
7. **Commit messages carry no AI attribution** (no `Co-Authored-By:` trailers for agents, no "Generated with" lines). This is the owner's preference for this repository.

## Installing Bloom for a user

Bloom supports Arch-based distributions (Arch, CachyOS, EndeavourOS, Manjaro…) running KDE Plasma 6 on Wayland. `install.sh` is non-interactive and safe to re-run.

1. **Check the session.** Run `echo $XDG_SESSION_TYPE $XDG_CURRENT_DESKTOP`; it should print `wayland KDE`. Also check `kwin_wayland --version` (6.x) and `command -v pacman`. On a non-Arch distribution, `--deps` won't work: map the packages in `install.sh` (the `CHECKS` list) to that distribution's names and install them by hand, then continue from step 4.
2. **Get the code.** Run `git clone https://github.com/brambora69123/bloom ~/.config/quickshell/bloom`. Any folder works, because step 4 links it to `~/.config/quickshell/bloom`.
3. **See what's missing.** Run `./install.sh --check`. Each line is `ok <thing>`, `miss <thing>: <how to get it>` (required) or `opt <thing>: <how to get it>` (optional). It exits 1 if anything required is missing.
4. **Install dependencies.** Tell the user what will be installed, then run `./install.sh --deps` (add `--yes` to skip pacman's confirmation).
   - Repo packages go through `sudo pacman -S --needed`; AUR ones through `paru` or `yay`.
   - Google Sans Flex is downloaded to `~/.local/share/fonts`, and the folder is linked into place.
   - If your shell can't answer a sudo prompt, give the user the exact `sudo pacman -S …` line from `--check`, wait for them, then re-run `--deps` for the rest.
   - With no AUR helper, `--deps` stops and names the AUR packages (usually `python-materialyoucolor`, plus the cursor and icon themes on plain Arch). Offer to install `paru`, or have the user build them with `makepkg -si`.
5. **Optionally, the window decoration.** Run `./install.sh --decoration`.
   - It builds a small C++ KDecoration plugin with makepkg (about a minute) and installs the `bloom-decoration` package through pkexec, which shows a password dialog the user must answer.
   - Without it, Bloom uses Breeze title bars.
6. **Switch to Bloom.** Ask first, then run `./install.sh --enable`. It runs `scripts/check.sh`; if Bloom loads (`Bloom loads.`), it runs `scripts/session.py enable`, which prints `bloom`.
7. **Verify.**
   - `systemctl --user is-active bloom.service` should print `active`.
   - `scripts/session.py status` should print `bloom`.
   - `journalctl --user -u bloom -n 50` should show no `ERROR` lines.
   - Quickshell's warning that it was built against a different Qt minor version is harmless.
8. **Tell the user what to expect.**
   - A tap on Meta opens the launcher, Meta+Alt+S opens Bloom Settings, and Meta+N opens quick settings.
   - Icon and cursor themes, wallpaper, colours and motion are all in Bloom Settings.
   - To go back: Settings → About → *Return to Plasma*, or `scripts/session.py disable`.

To uninstall: `./install.sh --uninstall` switches back to Plasma and removes Bloom's links and caches; `sudo pacman -R bloom-decoration` removes the decoration.

## Recovery

- **Bloom keeps crashing.** After 5 crashes in 60 s, systemd runs `bloom-fallback.service`, which runs `session.py disable --crashed` and brings Plasma back. Fix the cause, run `scripts/check.sh`, then `scripts/session.py enable`.
- **Desktop unusable.** Switch to a TTY (Ctrl+Alt+F3), log in as the user and run:
  ```sh
  export XDG_RUNTIME_DIR=/run/user/$(id -u) DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus
  ~/.config/quickshell/bloom/scripts/session.py disable
  ```
- **Lock screen stuck.** From a TTY, run `loginctl unlock-sessions`. KDE's greeter still handles the password; Bloom only draws it.
- **Title bars turned into Breeze after a Plasma update.** That's intended: KDecoration has no stable ABI, so a pacman hook disables the plugin when `kdecoration` changes. Rebuild with Settings → Windows, or with `decoration/rebuild.sh`.

## Working on the code

### Layout

| Path | What |
|---|---|
| `shell.qml` | Entry point: one bar, dock, wallpaper and overlay per screen, plus IPC (`qs -c bloom ipc call bloom <launcher\|quicksettings\|settings\|settingsPage NAME\|capture PATH\|clipboard\|notifications\|power\|dockMenu N>`) |
| `config/` | `Config.qml` (settings, saved to `~/.config/bloom/settings.json`), `Theme.qml` (Material colour roles, fonts), `Motion.qml` (springs), `Shapes.qml` |
| `components/` | Shared widgets: `Pill`, `MorphContainer`, `AppIcon`, `StateLayer`, `Button`, `Txt`, `Icon`, … |
| `modules/` | bar, dock, launcher, quicksettings, notifications, clipboard, osd, power, polkit, settings, wallpaper, overlay |
| `services/` | Singletons: Apps, Audio, Net, Bt (Bluetooth), Media, Notifs, Clipboard, Wallpaper, Colors, Windows, Session, Bridge, Sys, Ui (which panel is open), Glyphs (app icon symbols) |
| `scripts/bridge.py`, `kwin-bridge.js` | D-Bus service `dev.bloom.Bridge` plus a KWin script (`bloom-bridge`): windows for the dock, global shortcuts, and `org.kde.plasmashell` stand-ins |
| `scripts/colors.py`, `kde-colors.py`, `backdrop.py` | Material colours from the wallpaper (`~/.cache/bloom/colors.json`), the KDE colour scheme for apps and the lock screen's `Palette.js`, and the pre-blurred wallpaper behind the bar and dock |
| `scripts/session.py` | `enable`, `disable`, `status`, `look`, `effects`, `parts`: switches between Bloom and Plasma |
| `scripts/check.sh`, `ei-input.py` | Hidden test sessions; fake pointer and keyboard input |
| `scripts/icon-font.py` | Builds `assets/BloomSymbols.ttf` from the symbols used in `services/Glyphs.qml` |
| `effect/` | KWin scripted effect `bloom_windows` (symlinked into `~/.local/share/kwin/effects`) |
| `switcher/` | KWin window switcher layout `bloom` (copied into `~/.local/share/kwin/tabbox` by `session.py parts`) |
| `i18n/`, `services/I18n.qml`, `scripts/i18n.py` | Translations (see below and [`i18n/README.md`](i18n/README.md)) |
| `lockscreen/` | Plasma shell package `dev.bloom.shell` with only a lock screen (copied, not linked, into `~/.local/share/plasma/shells`) |
| `decoration/` | KDecoration3 plugin (C++), `PKGBUILD`, pacman hook, `rebuild.sh` |
| `install.sh` | Installer and checker |

### The edit loop

```sh
scripts/check.sh                         # 1. does it load? exit 0 and "Bloom loads." or it prints the QML errors
scripts/start.sh                         # 2. restart the real Bloom (through systemd)
journalctl --user -u bloom -n 50         # 3. look for ERROR / WARN lines from your change
```

- Live reload is off (`Quickshell.watchFiles = false`), so restart Bloom after every change.
- Never restart with a config that `check.sh` rejects: `bloom.service` would crash-loop, and after 5 crashes the fallback switches the whole desktop back to Plasma.
- `scripts/start.sh` restarts the bridge too, which reloads `kwin-bridge.js`.

### Seeing your change

- **Settings pages:** `scripts/check.sh --page windows /tmp/shot.png` (pages: style, motion, panels, windows, about). Prefix `CHECK_SCALE=2` for a 4K screen at 200%; users notice pixel-level detail at that scale.
- **Scripted sessions:** `scripts/check.sh --run test.sh`. The test script runs inside the hidden session with `$BLOOM` (the repo) and `$SHOT` (a spectacle command) set:
  ```sh
  qs ipc -p "$BLOOM" call bloom launcher; sleep 1; $SHOT /tmp/launcher.png
  python3 "$BLOOM/scripts/ei-input.py" click 960 20 sleep 0.8 shell "$SHOT /tmp/clock.png"   # the clock pill
  python3 "$BLOOM/scripts/ei-input.py" move 960 1033 sleep 0.6 shell "$SHOT /tmp/hover.png"     # hover the dock
  ```
  `ei-input.py` sends real pointer and keyboard events through KWin's libei (coordinates in logical px; keys are evdev codes, 56 = Alt, 15 = Tab, 104 = PgUp, 125 = Meta, so `key 125+104` maximises the active window). Use it to test clicks, hovers and drags instead of asking the user to try them. Keep a hover sequence (enter, then leave) inside **one** `ei-input.py` call and take screenshots with its `shell` command: each call is a new virtual device, and KWin doesn't reliably send the pointer leave for the first move of a new device.
- **Other knobs:** `CHECK_SETTINGS=file.json` uses other settings, `CHECK_PREPARE=prep.sh` configures the test KWin before it starts, `CHECK_TIME=60` gives a `--run` script longer, `CHECK_LOG=file.log` keeps the whole session log (your `console.warn` debugging lines; `check.sh` itself prints only errors). Nested KWin logs (`print`, `console.warn` in KWin scripts) only reach stderr with `QT_FORCE_STDERR_LOGGING=1`.
- **The live desktop:** for popups use `qs -c bloom ipc call bloom capture /tmp/x.png`, because Spectacle takes focus and closes them. Use `spectacle -b -n -f -o /tmp/x.png` for the whole screen.

### Per-part notes

- **Window motion (`effect/`):** after editing, reload it in the running KWin:
  ```sh
  busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects unloadEffect s bloom_windows
  busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects loadEffect s bloom_windows
  ```
  Scripted effects only take named `QEasingCurve` types, so springs are approximated with OutBack, OutQuint and OutCubic.
- **Lock screen (`lockscreen/`):** it's a copy, so run `scripts/session.py parts` after editing, then preview it with `timeout 120 /usr/lib/kscreenlocker_greet --testing --shell dev.bloom.shell`. It runs inside KDE's greeter and can't read Bloom's files; its colours come from the generated `Palette.js` (gitignored).
- **Alt+Tab (`switcher/`):** it's a copy, like the lock screen, so run `scripts/session.py parts` after editing. KWin loads it when the switcher opens, and it can't be opened programmatically. In `check.sh --run`, open a few windows, point the test KWin at the layout (a `CHECK_PREPARE` script that copies `switcher/` to `$XDG_DATA_HOME/kwin/tabbox/bloom` and sets kwinrc `[TabBox] LayoutName=bloom` and `HighlightWindows=false` with `kwriteconfig6`; otherwise KWin dims every window but the selected one), then hold Alt and tap Tab: `ei-input.py down 56 key 15 sleep 1 shell "$SHOT /tmp/alt-tab.png" up 56`.
- **Decoration (`decoration/`):** C++ against KDecoration3. Rebuild and install with `decoration/rebuild.sh`. Try changes in a nested KWin before installing, since a crashing decoration takes KWin down with it:
  ```sh
  (cd decoration && BUILDDIR=/tmp/deco PKGDEST=/tmp/deco makepkg -f)      # build only, no root
  mkdir /tmp/deco/root && bsdtar -xf /tmp/deco/bloom-decoration-*.pkg.tar.zst -C /tmp/deco/root
  # prep.sh: kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library dev.bloom.decoration
  QT_PLUGIN_PATH=/tmp/deco/root/usr/lib/qt6/plugins CHECK_PREPARE=prep.sh scripts/check.sh --run test.sh
  ```
  KWin loads a decoration plugin once and never unloads it, so an installed rebuild only shows up after the user signs out and in again; tell them. The decoration reads its options (corner radius, title bar height, colours) from Bloom's files and applies changes live.
- **Window buttons in GTK apps:** KDE's GTK bridge (kded's gtkconfig) draws GTK's title bar buttons (`~/.config/gtk-3.0/assets`, loaded by `window-decorations-gtk-module`) from the KWin decoration, but only knows Breeze, Oxygen and Aurorae. So `kde-colors.py` writes an Aurorae-style button set in Bloom's colours to `~/.local/share/aurorae/themes/bloom-gtk-buttons/` before each colour change, and `session.py` sets kwinrc `[org.kde.kdecoration2] theme=__aurorae__svg__bloom-gtk-buttons` (with `--notify`, or kded never notices). Chromium browsers in GTK mode use the same images.
- **App icon symbols:** when you add a Material Symbol to `services/Glyphs.qml`, rebuild the font:
  ```sh
  QT_QPA_PLATFORM=offscreen python3 scripts/icon-font.py
  ```
  This needs `python-fonttools` and `pyside6`. `check.sh` fails when a symbol is missing from the font.
- **Text people read is translated.** Wrap every user-visible string in `I18n.tr("English text")` (with an optional second argument, a note for translators), counts in `I18n.trn("%n window", "%n windows", n)`, and put values in with `%1`: `I18n.tr("%1 px").arg(r)`, never by gluing strings together (word order differs between languages). Dates go through `I18n.date(d, I18n.tr("ddd d MMM", "note"))`, never `Qt.formatDateTime` (that is always English). Strings must be literals so `scripts/i18n.py extract` finds them; run it after adding or changing strings, then `scripts/i18n.py check -v` to see what each language is missing. New strings show in English until translated: the lock screen and Alt+Tab import a generated `Strings.js` as `I18n` (same calls), and Python scripts use `from i18n import tr`. To translate, follow [`i18n/README.md`](i18n/README.md); a cheap model per language works well, then check its output.
- **Layouts must survive longer text.** German and Russian run about a third longer than English, and CJK falls back to Noto fonts. Give labels a width and `elide`, or `fontSizeMode: Text.HorizontalFit` with a `minimumPixelSize` where a little shrinking is better than cutting (quick-settings tiles); check with `CHECK_SETTINGS` set to a settings copy with `"language": "de"` (or `ja`).
- **New settings:** add a property to `config/Config.qml`, a control to `modules/settings/SettingsWindow.qml`, and react to it where it's used. If it changes KDE or KWin config, apply it through `session.py` so `disable` can undo it.

### Gotchas (each of these has bitten before)

**QML**
- `left`, `right`, `top`, `bottom` and other Item properties are FINAL. Declaring a property with one of those names fails the whole config ("Cannot override FINAL property").
- Colour roles are named `fgX` (e.g. `Theme.fgSurface`), not `onX`; QML reads `onX` as a signal handler.
- Pointer handlers (`WheelHandler`, `HoverHandler`, …) have no default property, so put child animations in a named property.
- Qt 6.12: keep `BezierSpline` easing curves to 10 segments or fewer.

**Text and icons**
- Text that scales or animates (hover grow, springs) needs `renderType: Text.CurveRendering`. `NativeRendering` is a hinted bitmap and smears when scaled.
- Material Symbols is a variable font with overlapping outlines, and CurveRendering shows seams where they overlap. App icons therefore use `assets/BloomSymbols.ttf`, whose outlines are merged (see `scripts/icon-font.py`). UI icons (`components/Icon.qml`) don't scale, so they use the system font.

**Blur and colour**
- KWin's blur region is an unantialiased pixel mask, so rounded panels get stepped edges. The bar and dock draw a pre-blurred wallpaper (`scripts/backdrop.py`) inside a clipping rectangle instead. Pop-ups over windows use KWin blur (`BlurShape`, inset 2) plus an opaque rim. Don't simplify either back.
- Colours follow Google's 2025 Material spec (material-color-utilities). In dark mode `tertiaryContainer` is a bright pastel, so avoid it for icon tones.

**Apps and windows**
- Apps launch through `systemd-run --user --scope --slice=app.slice` (`Apps.spawn`), never `DesktopEntry.execute()`, which would put them inside `bloom.service` so that restarting Bloom kills them.
- KWin's own internal windows (tooltips, the edge-maximise outline) report `normalWindow = true` with an empty class and pid -1. `isTask()` in `kwin-bridge.js` filters them out by `popupWindow`, `outline` and class.
- Layer-shell surfaces (Bloom's own bar, dock and wallpaper) also report `normalWindow = true`, with class `quickshell`. Tell apps' windows apart by `w.layer`: 1 below, 2 normal, 4 keep-above, 6 fullscreen (Bloom's surfaces are 0 and 3).
- An exception anywhere at the top level of `kwin-bridge.js` (e.g. `.connect` on a signal this KWin doesn't have, like `workspace.showingDesktopChanged` in 6.8) stops the whole script, and with it the dock and every shortcut. Probe an API with a throwaway script that `print()`s what you need: `id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript /tmp/probe.js probe)`, `qdbus6 org.kde.KWin /Scripting/Script$id org.kde.kwin.Script.run`, read it in `journalctl --user`, then `qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript probe`.

**Plasma integration**
- Plasma 6 binds the Meta tap in kglobalaccel (plasmashell's "activate application launcher"), not in kwinrc. `session.py` moves it to Bloom's launcher action.
- While Bloom is the desktop, the bridge owns `org.kde.plasmashell` and answers its wallpaper calls, so KDE's "Set as Wallpaper" works. Plasma detection must ignore the bridge's own ownership.

## Conventions

- Comments explain *why*, in plain English. Keep the existing style: 4-space indents, semicolons in JS, small focused components, colours and timings from `Theme` and `Motion` rather than literals.
- Commit messages: a short imperative summary line, then a body if needed, with no AI attribution (see ground rules).
- Run `scripts/check.sh` before every commit.
- License: GPL-3.0-or-later. `assets/BloomSymbols.ttf` is Apache-2.0 (Material Symbols); brand logos in `assets/` are CC0 (Simple Icons).
