<div align="center">

# Bloom

**A Material 3 Expressive desktop shell for KDE Plasma**, in the spirit of "what if Google made a desktop OS".

Floating islands for a bar, a springy dock, shapes that morph under your cursor, colours drawn from your wallpaper, and every setting in a real settings app. KWin stays your window manager, so your windows, shortcuts and KDE apps work as they always have.

![Bloom desktop](docs/screenshots/desktop.webp)

[Features](#features) · [Install](#install) · [Using Bloom](#using-bloom) · [AI agents](#ai-agent-friendly) · [How it works](#how-it-works) · [Development](#development)

</div>

---

## Features

- **Islands bar.** Launcher, clock and status pills float over the desktop and grow into panels: quick settings, a notification centre with a calendar, clipboard history, tray menus.
- **Dock.** Pinned and running apps, drag to reorder or pin, right-click for the app's own actions ("New private window", its windows, close), and running indicators that stretch for the focused app. It slides out of the way when a window needs the room (or always, like a Mac's), so maximised windows get the full height.
- **Expressive app icons.** Every app gets a glyph on its own Material shape (cookie, clover, squircle…), tinted from your wallpaper, morphing and spinning on hover.
- **Wallpaper colours.** A full Material 3 colour scheme from your wallpaper (tonal, vibrant, expressive or neutral styles), applied to Bloom *and* to KDE and GTK apps.
- **Motion.** Spring physics throughout, plus a KWin effect: windows spring open, shrink away when closed, and minimise into the dock.
- **Lock screen and Alt+Tab** in Bloom's style, while KDE still checks your password and switches windows.
- **Window decoration.** Title bars with app icons, round buttons that morph on hover, and rounded window content, in a comfortable or compact height. GTK apps and Chromium browsers in their GTK mode, which draw their own title bars, get Bloom's window buttons too.
- **No config files.** Wallpaper, colours, motion, dock, windows and session are all set in the **Bloom Settings** app.
- **20 languages.** Bloom follows your system's language, or pick another in Settings → About: English, Čeština, Deutsch, Español, Français, Bahasa Indonesia, Italiano, Nederlands, Polski, Português (Brasil), Svenska, Türkçe, Tiếng Việt, Русский, Українська, हिन्दी, 日本語, 한국어, 简体中文 and 繁體中文. Dates and plurals follow the language too.
- **Just a shell.** KWin keeps managing your windows, so there's no tiling window manager to learn: Bloom is one Quickshell process and a small Python helper.
- **Fully reversible.** One click (or one command) gives you stock Plasma back, with your shortcuts and KWin settings restored.

| | |
|---|---|
| ![Settings](docs/screenshots/settings.webp) Bloom Settings | ![Launcher](docs/screenshots/launcher.webp) App launcher |
| ![Quick settings](docs/screenshots/quick-settings.webp) Quick settings | ![Notifications](docs/screenshots/notifications.webp) Notifications and calendar |
| ![Alt+Tab](docs/screenshots/alt-tab.webp) Alt+Tab | ![Lock screen](docs/screenshots/lock-screen.webp) Lock screen |

## Requirements

- **KDE Plasma 6** (tested on 6.8) in a **Wayland** session, with KWin
- **An Arch-based distribution** (Arch, CachyOS, EndeavourOS, Manjaro…). The installer and the window-decoration package use pacman; on other distributions, install the equivalents of the packages below by hand.
- **[Quickshell](https://quickshell.org)** 0.3 (in Arch's extra repository)
- Python 3 with `python-dbus`, `python-gobject`, `python-pillow` and [`python-materialyoucolor`](https://aur.archlinux.org/packages/python-materialyoucolor) (AUR)
- Fonts: Material Symbols Rounded (`ttf-material-symbols-variable`), [Google Sans Flex](https://fonts.google.com/specimen/Google+Sans+Flex), JetBrainsMono Nerd Font
- `cliphist`, `wl-clipboard`, NetworkManager
- Recommended: Bibata cursors and the [Colloid](https://github.com/vinceliuice/Colloid-icon-theme) icon theme (pick them in Bloom Settings)

Tested on CachyOS with an NVIDIA GPU, on a 4K screen at 200% scale.

## Install

```sh
git clone https://github.com/brambora69123/bloom ~/.config/quickshell/bloom
cd ~/.config/quickshell/bloom
./install.sh --check        # what's installed and what's missing (changes nothing)
./install.sh --deps         # install what's missing (asks for your password via sudo)
./install.sh --enable       # check that Bloom loads, then make it your desktop shell
```

Optionally, build Bloom's window decoration (the rounded title bars). It's a small C++ plugin, built and installed as the `bloom-decoration` pacman package:

```sh
./install.sh --decoration
```

You can clone anywhere: `--deps` links the folder to `~/.config/quickshell/bloom`, where Quickshell looks for it.

### What `--enable` changes

Everything it changes is recorded in `~/.local/state/bloom/session.json`, so switching back to Plasma can undo it (see below).

- `bloom.service` (a systemd user unit) starts Bloom with your session; Plasma's shell and polkit agent are masked
- Plasma's global shortcuts (Meta, Meta+1…9, Meta+V, volume and media keys) move to Bloom
- Bloom's look: its colour scheme for KDE/GTK apps, your chosen icon and cursor themes, Bloom's window decoration (if built), no splash screen
- Bloom's window animations, lock screen and Alt+Tab take over from KDE's (each can be switched off in Settings → Windows)

If Bloom ever crashes 5 times within a minute, systemd switches you back to Plasma automatically, so you're never left without a desktop.

### Going back to Plasma

Open **Bloom Settings → About → Return to Plasma**, or run:

```sh
~/.config/quickshell/bloom/scripts/session.py disable   # back to stock Plasma
./install.sh --uninstall                                 # also remove Bloom's links and caches
```

Your shortcuts, window effects, Alt+Tab and lock screen settings go back to what they were. The look becomes a clean stock Breeze Dark rather than whatever theme you had before, so Plasma never comes back half-themed. Bloom's settings stay in `~/.config/bloom` in case you return.

## Using Bloom

| Shortcut | Does |
|---|---|
| **Meta** (tap), **Meta+Space**, **Alt+F1** | App launcher |
| **Meta+N** | Quick settings |
| **Meta+V** | Clipboard history |
| **Meta+1 … 9** | Open or focus the Nth dock app |
| **Meta+Esc** | Power menu |
| **Meta+Alt+S** | Bloom Settings |
| **Alt+Tab** / **Alt+Shift+Tab** / **Alt+\`** | Switch windows / back / between the current app's windows |

All of these can be rebound in System Settings → Shortcuts → KWin.

- **Dock:** click to open or focus, middle-click for a new window, right-click for the app's menu. Drag icons to reorder, drag a running app among the pinned ones to pin it, or pull a pinned one up off the dock to unpin it. When a window covers the dock, it slides away; point at the bottom edge of the screen to bring it back (Settings → Panels & dock: *Always*, *Dodge windows* or *Auto-hide*).
- **Clock pill:** opens the notification centre and calendar. Click a notification to open it.
- **Settings:** everything lives in **Bloom Settings** (Meta+Alt+S, or the launcher). Settings are saved to `~/.config/bloom/settings.json`, but you never need to edit it.
- **Lock screen:** try it safely from Settings → Windows → *Try the lock screen*, which shows it without locking anything.

## AI-agent friendly

Bloom is built to be installed, fixed and extended by AI coding agents (Claude Code, Codex, Cursor, Gemini CLI, …) as well as by people.

- **[`AGENTS.md`](AGENTS.md)** is the playbook for agents: how to install Bloom for a user step by step, how to verify it, how to recover, the safety rules (e.g. never start a second Bloom on a live desktop), the architecture, and the hard-won gotchas. [`CLAUDE.md`](CLAUDE.md) points Claude Code at it.
- **`install.sh`** is non-interactive, re-runnable and prints one `ok` / `miss` / `opt` line per check, so an agent can read exactly what's missing.
- **`scripts/check.sh`** loads Bloom in a hidden, throwaway KWin session. Agents can verify changes, take screenshots (even at 200% scale) and click through the UI with `scripts/ei-input.py`, all without touching the user's desktop.

To have an agent install Bloom for you, open it in a terminal and ask:

> Install Bloom from https://github.com/brambora69123/bloom for me. Follow its AGENTS.md.

The agent will check your system, tell you what it needs to install, and ask you before switching your desktop over. Steps that need your password (`sudo`) are yours to run; a well-behaved agent will never ask you to paste the password into the chat.

## How it works

Bloom is a [Quickshell](https://quickshell.org) configuration (QML) plus a few helpers. KWin keeps managing windows; Bloom draws everything around them.

| Part | What it is |
|---|---|
| `shell.qml`, `modules/`, `components/` | The shell: bar, dock, launcher, quick settings, notifications, OSD, power menu, polkit dialogs, settings app, wallpaper |
| `config/`, `services/` | Settings, Material colour roles, motion springs and shapes; services for apps, audio, network, Bluetooth, media, notifications, wallpaper |
| `scripts/bridge.py` + `kwin-bridge.js` | A small D-Bus service and KWin script: windows and desktops for the dock, global shortcuts, and stand-ins for the plasmashell calls KDE apps make (e.g. Dolphin's "Set as Wallpaper") |
| `scripts/colors.py`, `kde-colors.py` | The Material colour scheme from your wallpaper, and the matching KDE colour scheme for apps |
| `scripts/session.py` | Switches the desktop between Bloom and Plasma, saving and restoring everything it changes |
| `effect/` | Window motion: a KWin scripted effect (`bloom_windows`) |
| `lockscreen/` | The lock screen: a Plasma shell package (`dev.bloom.shell`) drawn by KDE's own locker, which still handles PAM |
| `switcher/` | Alt+Tab: a KWin window-switcher layout (`bloom`) with live previews |
| `decoration/` | Window decoration: a KDecoration3 plugin in C++, packaged as `bloom-decoration`. KDecoration has no stable ABI, so a pacman hook disables the plugin when Plasma updates and Settings → Windows offers a one-click rebuild |
| `assets/` | Brand logos for app icons ([Simple Icons](https://simpleicons.org), CC0) and `BloomSymbols.ttf`, a merged-outline subset of Material Symbols |
| `i18n/`, `services/I18n.qml` | Translations: one JSON catalogue per language, made from `i18n/template.json`; see [`i18n/README.md`](i18n/README.md) to fix or add a language |

Apps launched from the dock or launcher run in their own systemd scopes (`app.slice`), as Plasma does it, so restarting Bloom never closes them.

## Development

```sh
scripts/check.sh                               # does the config load? (hidden test session)
CHECK_SCALE=2 scripts/check.sh --page style a.png   # screenshot a Settings page at 200%
scripts/check.sh --run test.sh                 # script a session: clicks, keys, screenshots
scripts/start.sh                               # restart Bloom
journalctl --user -u bloom -f                  # logs
qs -c bloom ipc call bloom launcher            # drive the running shell (see shell.qml for all calls)
```

Live reload is off, so restart Bloom after editing. Run `scripts/check.sh` first: a config that fails to load makes `bloom.service` crash-loop, and after 5 crashes the desktop falls back to Plasma. Never test with a second `qs -p` while Bloom runs: its bridge takes over the running Bloom's KWin script. See [`AGENTS.md`](AGENTS.md) for the full workflow and the gotchas.

## Credits

- [Quickshell](https://quickshell.org), KDE Plasma and KWin, on which all of this stands
- [Material Symbols](https://fonts.google.com/icons) (Apache-2.0; the bundled `assets/BloomSymbols.ttf` is a modified subset, see `assets/BloomSymbols-LICENSE.txt`)
- [Google Sans Flex](https://fonts.google.com/specimen/Google+Sans+Flex) (OFL)
- [Simple Icons](https://simpleicons.org) brand logos (CC0); the brands themselves are their owners' trademarks
- [material-color-utilities](https://github.com/material-foundation/material-color-utilities) via [materialyoucolor](https://github.com/T-Dynamos/materialyoucolor-python)
- Screenshots use KDE's *Next* wallpaper by Krystian Zajdel

Bloom is an independent project, not affiliated with Google or KDE.

## License

[GPL-3.0-or-later](LICENSE).
