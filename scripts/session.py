#!/usr/bin/env python3
"""Make Bloom the desktop shell, or hand the desktop back to Plasma.

    session.py enable    Bloom starts with the session; plasmashell and Plasma's polkit agent don't
    session.py disable   undo everything above and start Plasma's shell again
    session.py status    print "bloom" or "plasma"
    session.py look      re-apply Bloom's look; `effects` and `parts` re-apply only the window
                         motion, or the lock screen and Alt+Tab, after a change in Bloom Settings

Everything `enable` changes is reversible and recorded in ~/.local/state/bloom/session.json:
  * systemd user units: bloom.service (enabled), plasma-plasmashell + plasma-polkit-agent (masked)
  * global shortcuts that plasmashell/kmix/mediacontrol own (Meta+1…9, Meta+V, volume and media
    keys) are moved to Bloom's actions; their previous keys are saved and restored on `disable`
  * kwinrc: a tap on Meta opens Bloom's launcher
  * the look: Bloom's colours for apps (kde-colors.py), Bloom's icon and cursor themes, Bloom's
    window decoration (if built; Breeze otherwise), no splash screen. `disable` applies a clean Breeze
    Dark instead, so Plasma always comes back as stock Plasma.
  * Bloom's window motion (effect/), lock screen (lockscreen/, as the dev.bloom.shell package)
    and Alt+Tab (switcher/): KDE's previous effect, switcher and shell package settings are
    saved and put back on `disable`, before plasmashell starts again.

If Bloom keeps crashing (5 times in a minute), systemd runs `session.py disable` so you are never
left without a desktop.
"""
import json
import os
import subprocess
import sys
import time

import dbus

from i18n import tr

HERE = os.path.dirname(os.path.abspath(__file__))
HOME = os.path.expanduser("~")
UNIT_DIR = os.path.join(os.environ.get("XDG_CONFIG_HOME", HOME + "/.config"), "systemd/user")
STATE = os.path.join(os.environ.get("XDG_STATE_HOME", HOME + "/.local/state"), "bloom/session.json")
MASK = ["plasma-plasmashell.service", "plasma-polkit-agent.service"]

# (component, action) whose keys move to Bloom's action (in the "kwin" component, registered by
# kwin-bridge.js), or None to just free the keys.
MOVES = [(("plasmashell", f"activate task manager entry {i}"), f"Bloom: Dock app {i}") for i in range(1, 10)] + [
    # Plasma 6 binds the Meta tap here (a modifier-only kglobalaccel shortcut), next to Alt+F1.
    (("plasmashell", "activate application launcher"), "Bloom: Launcher (Alt+F1)"),
    (("plasmashell", "show-on-mouse-pos"), "Bloom: Clipboard"),
    (("kmix", "increase_volume"), "Bloom: Volume up"),
    (("kmix", "decrease_volume"), "Bloom: Volume down"),
    (("kmix", "increase_volume_small"), "Bloom: Volume up (small)"),
    (("kmix", "decrease_volume_small"), "Bloom: Volume down (small)"),
    (("kmix", "mute"), "Bloom: Mute"),
    (("kmix", "mic_mute"), "Bloom: Mic mute"),
    (("mediacontrol", "playpausemedia"), "Bloom: Play/pause"),
    (("mediacontrol", "pausemedia"), "Bloom: Pause"),
    (("mediacontrol", "nextmedia"), "Bloom: Next track"),
    (("mediacontrol", "previousmedia"), "Bloom: Previous track"),
    (("mediacontrol", "stopmedia"), "Bloom: Stop media"),
]
# Bloom shortcuts that clashed with the keys freed above and need to be set again afterwards.
META, ALT_F1 = 0x01000022, 0x08000000 | 0x01000030
BLOOM_KEYS = {"Bloom: Launcher (Alt+F1)": [[META], [ALT_F1]]}

SETTINGS = os.path.join(os.environ.get("XDG_CONFIG_HOME", HOME + "/.config"), "bloom/settings.json")

SERVICE = f"""[Unit]
Description=Bloom desktop shell
Documentation=file://{os.path.dirname(HERE)}/README.md
After=plasma-kwin_wayland.service plasma-ksmserver.service
PartOf=graphical-session.target
StartLimitIntervalSec=60s
StartLimitBurst=5
OnFailure=bloom-fallback.service

[Service]
ExecStart={HERE}/start.sh --foreground
Restart=on-failure
RestartSec=1s
Slice=session.slice

[Install]
WantedBy=plasma-core.target
"""

FALLBACK = f"""[Unit]
Description=Bloom kept crashing: hand the desktop back to Plasma

[Service]
Type=oneshot
ExecStart=/usr/bin/python3 {HERE}/session.py disable --crashed
"""


def run(*cmd, check=False):
    return subprocess.run(cmd, check=check, capture_output=True, text=True)


def systemctl(*args):
    return run("systemctl", "--user", *args)


def load_state():
    try:
        with open(STATE) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def save_state(state):
    os.makedirs(os.path.dirname(STATE), exist_ok=True)
    with open(STATE + ".tmp", "w") as f:
        json.dump(state, f, indent=2)
    os.replace(STATE + ".tmp", STATE)


def kconfig_read(file, group, key):
    """The value set in the user's own file only (not the system or look-and-feel defaults that
    kreadconfig6 merges in), or None, so restoring it can simply delete our key."""
    path = os.path.join(os.environ.get("XDG_CONFIG_HOME", HOME + "/.config"), file)
    current = None
    try:
        with open(path) as f:
            for line in f:
                line = line.strip()
                if line.startswith("["):
                    current = line[1:-1]
                elif current == group and "=" in line and line.split("=", 1)[0].strip() == key:
                    return line.split("=", 1)[1]
    except OSError:
        pass
    return None


def kconfig_write(file, group, key, value, notify=False):
    """Write a value, or delete the key when value is None. `notify` tells programs that watch
    the file (KConfigWatcher), such as KDE's GTK bridge in kded."""
    extra = ["--notify"] if notify else []
    if value is None:
        run("kwriteconfig6", "--file", file, "--group", group, "--key", key, "--delete", *extra)
    else:
        run("kwriteconfig6", "--file", file, "--group", group, "--key", key, value, *extra)


class Accel:
    """The global shortcut registry (kglobalaccel, which lives inside KWin)."""

    def __init__(self):
        bus = dbus.SessionBus()
        self.kga = dbus.Interface(bus.get_object("org.kde.kglobalaccel", "/kglobalaccel"),
                                  "org.kde.KGlobalAccel")
        self.names = {}  # component → {action: friendly name}
        for path in self.kga.allComponents():
            comp = dbus.Interface(bus.get_object("org.kde.kglobalaccel", path), "org.kde.kglobalaccel.Component")
            props = dbus.Interface(bus.get_object("org.kde.kglobalaccel", path), "org.freedesktop.DBus.Properties")
            unique = str(props.Get("org.kde.kglobalaccel.Component", "uniqueName"))
            friendly = str(props.Get("org.kde.kglobalaccel.Component", "friendlyName"))
            actions = {}
            for info in comp.allShortcutInfos():
                # (unique, friendly, componentUnique, componentFriendly, context, contextFriendly, keys, defaults)
                actions[str(info[0])] = str(info[1])
            self.names[unique] = (friendly, actions)

    def action_id(self, component, action):
        if component not in self.names or action not in self.names[component][1]:
            return None
        return dbus.Array([component, action, self.names[component][0], self.names[component][1][action]],
                          signature="s")

    def get(self, component, action):
        aid = self.action_id(component, action)
        if aid is None:
            return None
        return [[int(k) for k in seq[0] if int(k)] for seq in self.kga.shortcutKeys(aid)]

    def set(self, component, action, keys):
        aid = self.action_id(component, action)
        if aid is None:
            return False
        value = dbus.Array([dbus.Struct([dbus.Array(seq, signature="i")]) for seq in keys], signature="(ai)")
        self.kga.setForeignShortcutKeys(aid, value)
        return True


def bloom_actions_ready(accel):
    return all(accel.action_id("kwin", a) for _, a in MOVES if a)


def move_shortcuts(state):
    accel = Accel()
    for _ in range(20):  # Bloom's KWin script registers its actions shortly after Bloom starts
        if bloom_actions_ready(accel):
            break
        time.sleep(0.5)
        accel = Accel()
    saved = state.setdefault("shortcuts", {})
    for (comp, action), bloom in MOVES:
        keys = accel.get(comp, action)
        if keys is None:
            continue
        key = f"{comp}/{action}"
        if key not in saved:
            saved[key] = keys
        if keys:
            accel.set(comp, action, [])
        if bloom and saved[key]:
            if not accel.set("kwin", bloom, saved[key]):
                print(f"warning: Bloom action {bloom!r} is not registered yet", file=sys.stderr)
    for bloom, keys in BLOOM_KEYS.items():
        accel.set("kwin", bloom, keys)


def restore_shortcuts(state):
    try:
        accel = Accel()
    except dbus.DBusException as e:
        print("warning: could not restore shortcuts:", e, file=sys.stderr)
        return
    saved = state.get("shortcuts", {})
    for (comp, action), bloom in MOVES:
        if bloom:  # free the key first so Plasma can take it back
            accel.set("kwin", bloom, [])
    for bloom in BLOOM_KEYS:
        accel.set("kwin", bloom, [])
    for key, keys in saved.items():
        comp, action = key.split("/", 1)
        accel.set(comp, action, keys)


def write_units():
    os.makedirs(UNIT_DIR, exist_ok=True)
    for name, text in (("bloom.service", SERVICE), ("bloom-fallback.service", FALLBACK)):
        with open(os.path.join(UNIT_DIR, name), "w") as f:
            f.write(text)
    systemctl("daemon-reload")


def notify(summary, body):
    run("notify-send", "-a", "Bloom", "-i", "preferences-desktop", summary, body)


def bloom_settings():
    try:
        with open(SETTINGS) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


DECO_PLUGIN = "/usr/lib/qt6/plugins/org.kde.kdecoration3/dev.bloom.decoration.so"
DECO_BUILT = os.path.join(os.path.dirname(STATE), "decoration-built-against")
GTK_BUTTONS_THEME = "__aurorae__svg__bloom-gtk-buttons"   # see kde-colors.py, write_gtk_buttons


def decoration_ok():
    """KDecoration has no stable ABI: only use Bloom's decoration with the version it was built for."""
    if not os.path.exists(DECO_PLUGIN):
        return False
    try:
        with open(DECO_BUILT) as f:
            built = f.read().strip()
    except OSError:
        return False
    current = run("pacman", "-Q", "kdecoration").stdout.split()
    return len(current) == 2 and current[1] == built


# ---- window motion (effect/, a KWin script effect)
EFFECT = "bloom_windows"
EFFECT_DIR = os.path.join(os.environ.get("XDG_DATA_HOME", HOME + "/.local/share"), "kwin/effects", EFFECT)
# KDE's effects that Bloom's replaces (open/close and minimise), plus wobbly windows, which is
# a setting of its own. Their user values are saved on enable and put back on disable.
REPLACED = ["scale", "glide", "fade", "squash", "magiclamp"]
EFFECT_KEYS = [e + "Enabled" for e in REPLACED + ["wobblywindows", EFFECT]]


def effect_call(method, name):
    run("busctl", "--user", "call", "org.kde.KWin", "/Effects", "org.kde.kwin.Effects", method, "s", name)


def bloom_effects(state=None):
    """Bloom's window motion, from Bloom's settings (Motion page and Windows page)."""
    s = bloom_settings()
    if state is not None and "effects" not in state:
        state["effects"] = {k: kconfig_read("kwinrc", "Plugins", k) for k in EFFECT_KEYS}
    if not os.path.exists(EFFECT_DIR):
        os.makedirs(os.path.dirname(EFFECT_DIR), exist_ok=True)
        os.symlink(os.path.join(os.path.dirname(HERE), "effect"), EFFECT_DIR)
    motion = s.get("windowMotion", True)
    wobbly = s.get("wobblyWindows", False)
    kconfig_write("kwinrc", f"Effect-{EFFECT}", "Feel", s.get("feel", "expressive"))
    kconfig_write("kwinrc", f"Effect-{EFFECT}", "Speed", str(s.get("animSpeed", 1.0)))
    kconfig_write("kwinrc", "Plugins", EFFECT + "Enabled", "true" if motion else "false")
    for e in REPLACED:
        # With Bloom's motion off, KDE's defaults (Scale, Squash) come back.
        kconfig_write("kwinrc", "Plugins", e + "Enabled", "false" if motion else None)
    kconfig_write("kwinrc", "Plugins", "wobblywindowsEnabled", "true" if wobbly else "false")
    # Apply now, without a full KWin reconfigure.
    for e in REPLACED:
        if motion:
            effect_call("unloadEffect", e)
    if motion:
        effect_call("loadEffect", EFFECT)
        effect_call("reconfigureEffect", EFFECT)
    else:
        effect_call("unloadEffect", EFFECT)
        effect_call("loadEffect", "scale")
        effect_call("loadEffect", "squash")
    effect_call("loadEffect" if wobbly else "unloadEffect", "wobblywindows")


def plasma_effects(state):
    """Put back the effect settings from before Bloom."""
    saved = state.get("effects") or {}
    for k in EFFECT_KEYS:
        kconfig_write("kwinrc", "Plugins", k, saved.get(k))
    effect_call("unloadEffect", EFFECT)


# ---- lock screen (lockscreen/, a Plasma shell package that only has a lock screen) and
# Alt+Tab (switcher/, a KWin window switcher layout). Both are drawn by KDE's own programs
# (kscreenlocker_greet, KWin), which keep doing the real work: PAM, and window switching.
DATA = os.environ.get("XDG_DATA_HOME", HOME + "/.local/share")
REPO = os.path.dirname(HERE)
SWITCHER = "bloom"
SWITCHER_DIR = os.path.join(DATA, "kwin/tabbox", SWITCHER)
LOCK_SHELL = "dev.bloom.shell"
LOCK_DIR = os.path.join(DATA, "plasma/shells", LOCK_SHELL)
# kscreenlocker_greet loads the lock screen of the shell package named here. Only Bloom's
# lock screen reads it while Bloom is the desktop (plasmashell is masked); it is put back
# before plasmashell starts again.
PART_KEYS = [("kwinrc", "TabBox", "LayoutName"), ("kwinrc", "TabBoxAlternative", "LayoutName"),
             ("kwinrc", "TabBox", "HighlightWindows"), ("kwinrc", "TabBoxAlternative", "HighlightWindows"),
             ("plasmashellrc", "Shell", "ShellPackage")]


def install_package(part, target):
    """Copies rather than links: Bloom writes Strings.js (translations) and Palette.js
    (colours) into them, and KDE should never load a half-edited file from the repo."""
    import shutil
    import i18n
    if os.path.islink(target):
        os.remove(target)
    shutil.copytree(os.path.join(REPO, part), target, dirs_exist_ok=True)
    strings = os.path.join(target, "contents/lockscreen/Strings.js" if part == "lockscreen" else "contents/ui/Strings.js")
    i18n.strings_js(i18n.language(), part, strings)


def install_lockscreen(dark):
    install_package("lockscreen", LOCK_DIR)
    run("python3", os.path.join(HERE, "kde-colors.py"), "--palette-only", *([] if dark else ["--light"]))


def bloom_parts(state):
    """Bloom's lock screen and Alt+Tab, each switchable in Bloom Settings."""
    s = bloom_settings()
    if "parts" not in state:
        state["parts"] = {"/".join(k): kconfig_read(*k) for k in PART_KEYS}
    saved = state["parts"]
    os.makedirs(os.path.dirname(SWITCHER_DIR), exist_ok=True)
    install_package("switcher", SWITCHER_DIR)
    use_switcher = s.get("bloomSwitcher", True)
    for group in ("TabBox", "TabBoxAlternative"):
        kconfig_write("kwinrc", group, "LayoutName",
                      SWITCHER if use_switcher else saved.get(f"kwinrc/{group}/LayoutName"))
        # KWin's "highlight selected window" fades every other surface out, Bloom's wallpaper,
        # bar and dock included, leaving a black screen; Bloom's previews show the window anyway.
        kconfig_write("kwinrc", group, "HighlightWindows",
                      "false" if use_switcher else saved.get(f"kwinrc/{group}/HighlightWindows"))
    use_lock = s.get("bloomLockScreen", True)
    if use_lock:
        install_lockscreen(s.get("dark", True))
    kconfig_write("plasmashellrc", "Shell", "ShellPackage",
                  LOCK_SHELL if use_lock else saved.get("plasmashellrc/Shell/ShellPackage"))


def plasma_parts(state):
    """KDE's own lock screen and Alt+Tab, as they were before Bloom."""
    saved = state.get("parts") or {}
    for k in PART_KEYS:
        kconfig_write(*k, saved.get("/".join(k)))


def icon_theme(name, dark):
    """"Colloid" → "Colloid-Dark" / "Colloid-Light" when the theme comes in both."""
    if not name:
        return None
    variant = f"{name}-{'Dark' if dark else 'Light'}"
    for d in (HOME + "/.local/share/icons", "/usr/share/icons"):
        if os.path.isdir(os.path.join(d, variant)):
            return variant
    return name


def gtk_theme(name):
    run("qdbus6", "org.kde.kded6", "/modules/gtkconfig", "org.kde.GtkConfig.setGtkTheme", name)


def bloom_look():
    """Bloom's look for apps and windows; Bloom Settings changes each of these live, too."""
    s = bloom_settings()
    gtk_theme("Breeze")  # first: kded rewrites the GTK settings when the colours change
    if s.get("matchApps", True):
        run("python3", os.path.join(HERE, "kde-colors.py"), *([] if s.get("dark", True) else ["--light"]))
    icons = icon_theme(s.get("iconTheme"), s.get("dark", True))
    if icons:
        run("/usr/lib/plasma-changeicons", icons)
    cursor = s.get("cursorTheme", "Bibata-Modern-Classic")
    if cursor:
        run("plasma-apply-cursortheme", cursor)
    # Bloom's own decoration (decoration/, installed as the bloom-decoration package), or
    # Breeze if it isn't installed or was built against another KDecoration version.
    bloom_deco = decoration_ok()
    kconfig_write("kwinrc", "org.kde.kdecoration2", "library", "dev.bloom.decoration" if bloom_deco else "org.kde.breeze")
    # Neither decoration has themes, so this names the button set kde-colors.py writes, which
    # KDE's GTK bridge turns into the window buttons of GTK apps and Chromium's GTK mode.
    kconfig_write("kwinrc", "org.kde.kdecoration2", "theme", GTK_BUTTONS_THEME, notify=True)
    kconfig_write("kwinrc", "org.kde.kdecoration2", "BorderSize", "None" if s.get("roundedWindows", True) else "Normal")
    kconfig_write("kwinrc", "org.kde.kdecoration2", "BorderSizeAuto", "false")
    kconfig_write("ksplashrc", "KSplash", "Engine", "none")
    kconfig_write("ksplashrc", "KSplash", "Theme", "None")
    state = load_state()
    bloom_effects(state)
    bloom_parts(state)
    save_state(state)


def plasma_look():
    """Stock Breeze Dark: colours, icons, cursor, widget style, decorations, splash."""
    run("plasma-apply-lookandfeel", "-a", "org.kde.breezedark.desktop")
    for key in ("BorderSize", "BorderSizeAuto", "library", "theme"):
        kconfig_write("kwinrc", "org.kde.kdecoration2", key, None, notify=key == "theme")
    for key in ("Engine", "Theme"):
        kconfig_write("ksplashrc", "KSplash", key, None)
    gtk_theme("Breeze")


def enable():
    state = load_state()
    state.setdefault("kwinMeta", kconfig_read("kwinrc", "ModifierOnlyShortcuts", "Meta"))
    state["enabled"] = True
    save_state(state)

    write_units()
    systemctl("enable", "bloom.service")
    systemctl("mask", *MASK)

    # Swap the running shell: Plasma's pieces go first so Bloom can claim the notification,
    # polkit and tray names.
    run("qs", "-c", "bloom", "kill")
    systemctl("stop", *MASK)
    systemctl("reset-failed", "bloom.service")
    systemctl("restart", "bloom.service")

    move_shortcuts(state)
    save_state(state)

    # The old kwinrc way of binding the Meta tap. Plasma 6 uses kglobalaccel (see MOVES);
    # leaving both would toggle the launcher twice.
    kconfig_write("kwinrc", "ModifierOnlyShortcuts", "Meta", state.get("kwinMeta"))
    bloom_look()
    run("qdbus6", "org.kde.KWin", "/KWin", "reconfigure")
    print("bloom")


def disable(crashed=False):
    state = load_state()
    restore_shortcuts(state)
    kconfig_write("kwinrc", "ModifierOnlyShortcuts", "Meta", state.get("kwinMeta"))

    systemctl("unmask", *MASK)
    systemctl("disable", "bloom.service")
    # Bloom goes first: its bridge stands in for plasmashell on D-Bus, and applying Plasma's
    # look must not reach Bloom (e.g. a look-and-feel wallpaper becoming Bloom's wallpaper).
    if not crashed:
        systemctl("stop", "bloom.service")
    run("qs", "-c", "bloom", "kill")
    plasma_effects(state)
    plasma_parts(state)
    plasma_look()
    run("qdbus6", "org.kde.KWin", "/KWin", "reconfigure")
    systemctl("start", *MASK)

    if os.path.exists(STATE):
        os.remove(STATE)
    if crashed:
        notify(tr("Bloom stopped"), tr("Bloom kept crashing, so Plasma's desktop is back. Start Bloom again from its Settings when you're ready."))
    print("plasma")


def status():
    r = systemctl("is-enabled", "bloom.service")
    print("bloom" if r.stdout.strip() == "enabled" else "plasma")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "status"
    if cmd == "enable":
        enable()
    elif cmd == "disable":
        disable(crashed="--crashed" in sys.argv)
    elif cmd == "status":
        status()
    elif cmd == "look":  # re-apply Bloom's look (used after changing it in Bloom Settings)
        bloom_look()
        run("qdbus6", "org.kde.KWin", "/KWin", "reconfigure")
    elif cmd == "effects":  # window motion settings changed in Bloom Settings
        bloom_effects()
    elif cmd == "parts":  # lock screen / Alt+Tab switched in Bloom Settings
        state = load_state()
        bloom_parts(state)
        save_state(state)
        run("qdbus6", "org.kde.KWin", "/KWin", "reconfigure")
    else:
        sys.exit(__doc__)
