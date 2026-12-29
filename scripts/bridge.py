#!/usr/bin/env python3
"""Bloom bridge: the shell's link to KWin and a few Plasma services.

Quickshell has no generic D-Bus API and KWin doesn't offer the Wayland window-list
protocols Quickshell speaks, so this small helper sits in between:

  * owns ``dev.bloom.Bridge`` on the session bus and loads ``kwin-bridge.js`` into KWin;
    the script reports windows/desktops through ``Event`` and long-polls ``WaitCommand``
  * holds a Do-not-disturb inhibition on Plasma's notification server
  * reads and sets monitor brightness through ``org.kde.ScreenBrightness``
  * watches whether plasmashell is running
  * keyboard layouts (KWin's org.kde.keyboard)
  * takes over ``org.kde.LogoutPrompt``, so Ctrl+Alt+Del and logout requests open Bloom's
    power menu instead of KDE's logout screen
  * while plasmashell isn't running, answers its wallpaper calls on ``org.kde.plasmashell``,
    so "Set as Wallpaper" in Dolphin/Gwenview and ``plasma-apply-wallpaperimage`` set Bloom's

Protocol with the shell: JSON lines. Events go to stdout, commands come in on stdin.
"""
import json
import os
import re
import signal
import sys
from urllib.parse import unquote, urlparse

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

NAME = IFACE = "dev.bloom.Bridge"
PATH = "/Bridge"
SCRIPT = "bloom-bridge"
SCRIPT_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "kwin-bridge.js")
KWIN_CMDS = {"snapshot", "activate", "minimize", "toggle", "close", "desktop", "dockArea"}


def emit(obj):
    sys.stdout.write(json.dumps(obj, separators=(",", ":")) + "\n")
    sys.stdout.flush()


class Bridge(dbus.service.Object):
    def __init__(self, bus):
        super().__init__(bus, PATH)
        self.queue = []
        self.waiter = None
        self.keepalive = 0
        self.last_poll = GLib.get_monotonic_time()  # when the KWin script last asked for work

    # --- called by the KWin script -------------------------------------------------
    @dbus.service.method(IFACE, in_signature="s", out_signature="")
    def Event(self, payload):
        sys.stdout.write(str(payload).replace("\n", " ") + "\n")
        sys.stdout.flush()

    @dbus.service.method(IFACE, in_signature="", out_signature="s", async_callbacks=("ok", "err"))
    def WaitCommand(self, ok, err):
        self.last_poll = GLib.get_monotonic_time()
        if self.queue:
            ok(self.queue.pop(0))
            return
        self._release('{"cmd":"noop"}')
        self.waiter = ok
        # Answer before D-Bus' 25 s timeout so the script's poll loop never breaks.
        self.keepalive = GLib.timeout_add_seconds(20, self._release, '{"cmd":"noop"}')

    def _release(self, cmd):
        if self.keepalive:
            GLib.source_remove(self.keepalive)
            self.keepalive = 0
        if self.waiter:
            w, self.waiter = self.waiter, None
            w(cmd)
        return False

    def push(self, cmd):
        if self.waiter:
            self._release(cmd)
        else:
            self.queue = (self.queue + [cmd])[-32:]

    # --- for shortcuts and other programs --------------------------------------------
    @dbus.service.method(IFACE, in_signature="s", out_signature="")
    def Toggle(self, name):
        emit({"type": "toggle", "name": str(name)})

    @dbus.service.method(IFACE, in_signature="", out_signature="")
    def ToggleLauncher(self):  # bound to a tap of the Meta key (kwinrc ModifierOnlyShortcuts)
        emit({"type": "toggle", "name": "launcher"})


class LogoutPrompt(dbus.service.Object):
    """Stands in for ksmserver-logout-greeter: KDE asks it to show the logout screen."""
    IF = "org.kde.LogoutPrompt"

    def __init__(self, bus):
        super().__init__(bus, "/LogoutPrompt")

    @dbus.service.method(IF, in_signature="", out_signature="")
    def promptLogout(self):
        emit({"type": "power", "focus": "logout"})

    @dbus.service.method(IF, in_signature="", out_signature="")
    def promptShutDown(self):
        emit({"type": "power", "focus": "shutdown"})

    @dbus.service.method(IF, in_signature="", out_signature="")
    def promptReboot(self):
        emit({"type": "power", "focus": "reboot"})

    @dbus.service.method(IF, in_signature="", out_signature="")
    def promptAll(self):
        emit({"type": "power", "focus": ""})


def to_path(value):
    value = str(value).strip()
    if value.startswith("file:"):
        return unquote(urlparse(value).path)
    return os.path.expanduser(value)


class PlasmaShell(dbus.service.Object):
    """Stands in for plasmashell's D-Bus API, the wallpaper part only. KDE apps set the
    wallpaper by sending plasmashell a desktop script such as
    ``d.writeConfig("Image", "file:///…")`` (evaluateScript), or through setWallpaper."""
    IF = "org.kde.PlasmaShell"
    IMAGE = re.compile(r"""writeConfig\(\s*["']Image["']\s*,\s*["']([^"']+)["']""")

    def __init__(self, bus):
        super().__init__(bus, "/PlasmaShell")

    def _set(self, value):
        path = to_path(value)
        if os.path.isfile(path):
            emit({"type": "wallpaper", "path": path})

    @dbus.service.method(IF, in_signature="s", out_signature="s")
    def evaluateScript(self, script):
        m = self.IMAGE.search(str(script))
        if m:
            self._set(m.group(1))
        return ""

    @dbus.service.method(IF, in_signature="sa{sv}u", out_signature="")
    def setWallpaper(self, plugin, parameters, screen):
        if "Image" in parameters:
            self._set(parameters["Image"])

    @dbus.service.method(IF, in_signature="u", out_signature="a{sv}")
    def wallpaper(self, screen):
        try:
            with open(os.path.expanduser("~/.config/bloom/settings.json")) as f:
                image = json.load(f).get("wallpaper", "")
        except (OSError, ValueError):
            image = ""
        return dbus.Dictionary({"wallpaperPlugin": "org.kde.image", "Image": "file://" + image if image else ""},
                               signature="sv")

    @dbus.service.method(IF, in_signature="", out_signature="")
    def activateLauncherMenu(self):
        emit({"type": "toggle", "name": "launcher"})


class Services:
    def __init__(self, bus, bridge):
        self.bus = bus
        self.bridge = bridge
        self.dnd_cookie = None
        self.bright_target = None
        self.bright_timer = 0
        self.bright_retry = 0
        self.display = None
        self.plasma = True
        self.kb = None

    # --- KWin script ------------------------------------------------------------------
    def scripting(self):
        return dbus.Interface(self.bus.get_object("org.kde.KWin", "/Scripting"), "org.kde.kwin.Scripting")

    def load_script(self):
        try:
            s = self.scripting()
            if s.isScriptLoaded(SCRIPT):
                s.unloadScript(SCRIPT)
            s.loadScript(SCRIPT_FILE, SCRIPT, signature="ss")
            s.start()
        except dbus.DBusException as e:
            emit({"type": "error", "where": "kwin", "message": str(e)})

    def unload_script(self):
        try:
            self.scripting().unloadScript(SCRIPT)
        except dbus.DBusException:
            pass

    # --- Plasma presence ----------------------------------------------------------------
    def watch_plasma(self):
        me = self.bus.get_unique_name()
        stand_in = PlasmaShell(self.bus)

        def changed(owner):
            self.plasma = bool(owner) and owner != me
            emit({"type": "env", "plasmashell": self.plasma})
            if not owner:
                # Plasma's shell is gone: answer its wallpaper calls. Never take the name from
                # a running plasmashell, and let one that starts later replace us.
                self.bus.request_name("org.kde.plasmashell", dbus.bus.NAME_FLAG_DO_NOT_QUEUE |
                                      dbus.bus.NAME_FLAG_ALLOW_REPLACEMENT)
        self.stand_in = stand_in
        self.bus.watch_name_owner("org.kde.plasmashell", changed)

    # --- Do not disturb -------------------------------------------------------------------
    def set_dnd(self, on):
        if not self.plasma:  # Bloom owns notifications then and handles DND itself
            emit({"type": "dnd", "on": bool(on)})
            return
        try:
            n = dbus.Interface(self.bus.get_object("org.freedesktop.Notifications", "/org/freedesktop/Notifications"),
                               "org.freedesktop.Notifications")
            if on and self.dnd_cookie is None:
                self.dnd_cookie = n.Inhibit("bloom", "Do not disturb", dbus.Dictionary({}, signature="sv"))
            elif not on and self.dnd_cookie is not None:
                n.UnInhibit(dbus.UInt32(self.dnd_cookie))
                self.dnd_cookie = None
        except dbus.DBusException as e:
            emit({"type": "error", "where": "dnd", "message": str(e)})
        emit({"type": "dnd", "on": self.dnd_cookie is not None})

    # --- Brightness -----------------------------------------------------------------------
    def setup_brightness(self):
        # powerdevil owns org.kde.ScreenBrightness and starts alongside Bloom; it only lists a
        # DDC monitor after probing it. So the service or its display list can be missing on
        # our first look, and displays come and go later when monitors sleep or powerdevil
        # restarts, so keep watching instead of reading it once at startup.
        self.bus.add_signal_receiver(self.on_brightness, signal_name="BrightnessChanged",
                                     dbus_interface="org.kde.ScreenBrightness")
        self.bus.add_signal_receiver(self.on_display_added, signal_name="DisplayAdded",
                                     dbus_interface="org.kde.ScreenBrightness")
        self.bus.add_signal_receiver(self.on_display_removed, signal_name="DisplayRemoved",
                                     dbus_interface="org.kde.ScreenBrightness")
        self.bus.watch_name_owner("org.kde.ScreenBrightness", self.on_brightness_service)
        self.query_brightness()

    def on_brightness_service(self, owner):
        if owner:
            self.query_brightness()
        else:
            self.display = None
            emit({"type": "brightness", "available": False})

    def on_display_added(self, *args):
        self.query_brightness()

    def on_display_removed(self, *args):
        self.query_brightness()

    def query_brightness(self):
        try:
            sb = self.bus.get_object("org.kde.ScreenBrightness", "/org/kde/ScreenBrightness")
            names = [str(n) for n in sb.Get("org.kde.ScreenBrightness", "DisplaysDBusNames",
                                            dbus_interface="org.freedesktop.DBus.Properties")]
        except dbus.DBusException:
            names = []
        if not names:
            self.display = None
            emit({"type": "brightness", "available": False})
            # The service may be up before libddcutil has found the monitor; a retry covers
            # a missed DisplayAdded and costs nothing while there is no display.
            if not self.bright_retry:
                self.bright_retry = GLib.timeout_add_seconds(2, self._retry_brightness)
            return
        self.display = names[0]
        try:
            self.report_brightness()
        except dbus.DBusException:
            if not self.bright_retry:
                self.bright_retry = GLib.timeout_add_seconds(2, self._retry_brightness)

    def _retry_brightness(self):
        self.bright_retry = 0
        self.query_brightness()
        return False

    def display_obj(self):
        return self.bus.get_object("org.kde.ScreenBrightness", f"/org/kde/ScreenBrightness/{self.display}")

    def report_brightness(self):
        props = self.display_obj().GetAll("org.kde.ScreenBrightness.Display",
                                          dbus_interface="org.freedesktop.DBus.Properties")
        mx = int(props.get("MaxBrightness", 0)) or 1
        emit({"type": "brightness", "available": True, "value": int(props.get("Brightness", 0)) / mx,
              "label": str(props.get("Label", ""))})

    def on_brightness(self, *args):
        if self.bright_target is None:  # ignore echoes of our own drag
            try:
                self.report_brightness()
            except dbus.DBusException:
                self.query_brightness()

    def set_brightness(self, value):
        # DDC/CI monitors are slow: coalesce a slider drag into ~12 writes per second.
        self.bright_target = max(0.0, min(1.0, float(value)))
        if not self.bright_timer:
            self.bright_timer = GLib.timeout_add(80, self._apply_brightness)

    def _apply_brightness(self):
        self.bright_timer = 0
        target, self.bright_target = self.bright_target, None
        if target is None or not self.display:
            return False
        try:
            d = self.display_obj()
            mx = int(d.Get("org.kde.ScreenBrightness.Display", "MaxBrightness",
                           dbus_interface="org.freedesktop.DBus.Properties"))
            d.SetBrightness(int(round(target * mx)), dbus.UInt32(1),  # 1 = no Plasma OSD
                            dbus_interface="org.kde.ScreenBrightness.Display")
        except dbus.DBusException as e:
            emit({"type": "error", "where": "brightness", "message": str(e)})
        return False

    # --- Keyboard layouts -----------------------------------------------------------------
    def setup_keyboard(self):
        try:
            self.kb = dbus.Interface(self.bus.get_object("org.kde.keyboard", "/Layouts"), "org.kde.KeyboardLayouts")
            for sig in ("layoutChanged", "layoutListChanged"):
                self.bus.add_signal_receiver(lambda *_: self.report_keyboard(), signal_name=sig,
                                             dbus_interface="org.kde.KeyboardLayouts")
            self.report_keyboard()
        except dbus.DBusException:
            emit({"type": "keyboard", "layouts": [], "current": 0})

    def report_keyboard(self):
        try:
            layouts = [{"short": str(s), "variant": str(v), "name": str(n)} for (s, v, n) in self.kb.getLayoutsList()]
            emit({"type": "keyboard", "layouts": layouts, "current": int(self.kb.getLayout())})
        except dbus.DBusException as e:
            emit({"type": "error", "where": "keyboard", "message": str(e)})

    # --- commands from the shell ----------------------------------------------------------
    def command(self, line):
        try:
            c = json.loads(line)
        except ValueError:
            return
        cmd = c.get("cmd")
        if cmd in KWIN_CMDS:
            self.bridge.push(json.dumps(c))
        elif cmd == "dnd":
            self.set_dnd(bool(c.get("on")))
        elif cmd == "brightness":
            self.set_brightness(c.get("value", 0.5))
        elif cmd == "layout" and self.kb is not None:
            self.kb.setLayout(dbus.UInt32(int(c.get("index", 0))))
        elif cmd == "layoutNext" and self.kb is not None:
            self.kb.switchToNextLayout()
        elif cmd == "reload":
            self.load_script()


def main():
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    if bus.request_name(NAME, dbus.bus.NAME_FLAG_DO_NOT_QUEUE | dbus.bus.NAME_FLAG_REPLACE_EXISTING |
                        dbus.bus.NAME_FLAG_ALLOW_REPLACEMENT) not in (
            dbus.bus.REQUEST_NAME_REPLY_PRIMARY_OWNER, dbus.bus.REQUEST_NAME_REPLY_ALREADY_OWNER):
        emit({"type": "error", "where": "bus", "message": "dev.bloom.Bridge is taken"})
        return 1

    bridge = Bridge(bus)
    svc = Services(bus, bridge)

    # Route KDE's logout prompts (Ctrl+Alt+Del, "Log out…") to Bloom's power menu.
    logout = None
    if bus.request_name("org.kde.LogoutPrompt", dbus.bus.NAME_FLAG_DO_NOT_QUEUE | dbus.bus.NAME_FLAG_REPLACE_EXISTING |
                        dbus.bus.NAME_FLAG_ALLOW_REPLACEMENT) in (
            dbus.bus.REQUEST_NAME_REPLY_PRIMARY_OWNER, dbus.bus.REQUEST_NAME_REPLY_ALREADY_OWNER):
        logout = LogoutPrompt(bus)
    loop = GLib.MainLoop()

    def quit_(*_):
        # Leave the KWin script alone if another bridge has taken over (Quickshell reloading
        # its config starts the new bridge before the old one exits): unloading it by name
        # here would cut the new one off, and the dock would stop seeing windows.
        try:
            still_ours = bus.get_name_owner(NAME) == bus.get_unique_name()
        except dbus.DBusException:
            still_ours = False
        if still_ours:
            svc.unload_script()
        if svc.dnd_cookie is not None:
            svc.set_dnd(False)
        loop.quit()
        return False

    def on_stdin(fd, cond):
        if cond & (GLib.IO_HUP | GLib.IO_ERR):
            return quit_()
        line = sys.stdin.readline()
        if not line:
            return quit_()
        svc.command(line)
        return True

    GLib.io_add_watch(sys.stdin.fileno(), GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR, on_stdin)
    try:
        from gi.repository import GLibUnix
        add_signal = GLibUnix.signal_add
    except ImportError:
        add_signal = GLib.unix_signal_add
    add_signal(GLib.PRIORITY_DEFAULT, signal.SIGTERM, quit_)
    add_signal(GLib.PRIORITY_DEFAULT, signal.SIGINT, quit_)

    emit({"type": "ready"})
    svc.watch_plasma()
    svc.setup_brightness()
    svc.setup_keyboard()
    svc.load_script()

    # Self-repair. If another bridge took dev.bloom.Bridge and then went away, take it back
    # and reload the script. If the script has gone quiet (it polls WaitCommand at least every
    # 20 s; unloaded by something else, KWin restarted), load it again.
    def owner_changed(owner):
        if not owner:
            bus.request_name(NAME, dbus.bus.NAME_FLAG_DO_NOT_QUEUE | dbus.bus.NAME_FLAG_ALLOW_REPLACEMENT)
            if bus.get_name_owner(NAME) == bus.get_unique_name():
                emit({"type": "error", "where": "bus", "message": "took dev.bloom.Bridge back; reloading the KWin script"})
                bridge.last_poll = GLib.get_monotonic_time()
                svc.load_script()
    bus.watch_name_owner(NAME, owner_changed)

    def check_script():
        try:
            ours = bus.get_name_owner(NAME) == bus.get_unique_name()
        except dbus.DBusException:
            ours = False
        if ours and GLib.get_monotonic_time() - bridge.last_poll > 45_000_000:
            emit({"type": "error", "where": "kwin", "message": "KWin script went quiet; reloading it"})
            bridge.last_poll = GLib.get_monotonic_time()
            svc.load_script()
        return True
    GLib.timeout_add_seconds(15, check_script)
    loop.run()
    return 0


if __name__ == "__main__":
    sys.exit(main())
