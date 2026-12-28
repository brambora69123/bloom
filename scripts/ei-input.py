#!/usr/bin/env python3
"""Fake pointer and keyboard input for Bloom's throwaway test sessions (scripts/check.sh).

    ei-input.py click 960 30 sleep 0.5 key 56+15 move 100 200 scroll 0 120

Commands, in order:
    move X Y        pointer to X,Y (logical px)
    click X Y       move there and left-click
    rclick X Y      move there and right-click
    press / release hold or let go of the left button (drag: press, move…, release)
    scroll DX DY    scroll at the pointer (positive DY scrolls down)
    key A+B+...     press the evdev keycodes together, release in reverse (56+15 = Alt+Tab)
    down K / up K   hold or release one key (e.g. keep Alt held across commands)
    sleep S         wait S seconds
    shell CMD       run a shell command and wait for it, keys and buttons still held
                    (e.g. a screenshot while Alt+Tab is showing)

It talks libei to KWin's org.kde.KWin.EIS.RemoteDesktop, so it only ever reaches the KWin
it runs under. Run it inside the test session, never on your desktop.
"""
import ctypes
import os
import select
import sys
import time

import dbus

BTN_LEFT, BTN_RIGHT = 0x110, 0x111
CAP_POINTER, CAP_ABS, CAP_KEYBOARD, CAP_SCROLL, CAP_BUTTON = 1, 2, 4, 16, 32
EV_SEAT_ADDED, EV_DEVICE_ADDED, EV_DEVICE_REMOVED, EV_DEVICE_RESUMED, EV_DISCONNECT = 3, 5, 6, 8, 2

ei_lib = ctypes.CDLL("libei.so.1")
P = ctypes.c_void_p
for name, res, args in [
    ("ei_new_sender", P, [P]),
    ("ei_configure_name", None, [P, ctypes.c_char_p]),
    ("ei_setup_backend_fd", ctypes.c_int, [P, ctypes.c_int]),
    ("ei_get_fd", ctypes.c_int, [P]),
    ("ei_dispatch", None, [P]),
    ("ei_get_event", P, [P]),
    ("ei_event_get_type", ctypes.c_int, [P]),
    ("ei_event_get_seat", P, [P]),
    ("ei_event_get_device", P, [P]),
    ("ei_event_unref", P, [P]),
    ("ei_device_ref", P, [P]),
    ("ei_device_has_capability", ctypes.c_bool, [P, ctypes.c_int]),
    ("ei_device_start_emulating", None, [P, ctypes.c_uint32]),
    ("ei_device_frame", None, [P, ctypes.c_uint64]),
    ("ei_device_pointer_motion_absolute", None, [P, ctypes.c_double, ctypes.c_double]),
    ("ei_device_button_button", None, [P, ctypes.c_uint32, ctypes.c_bool]),
    ("ei_device_scroll_delta", None, [P, ctypes.c_double, ctypes.c_double]),
    ("ei_device_keyboard_key", None, [P, ctypes.c_uint32, ctypes.c_bool]),
    ("ei_now", ctypes.c_uint64, [P]),
]:
    f = getattr(ei_lib, name)
    f.restype, f.argtypes = res, args
bind = ei_lib.ei_seat_bind_capabilities   # variadic, ends with NULL
bind.restype = None


class Input:
    def __init__(self):
        rd = dbus.SessionBus().get_object("org.kde.KWin", "/org/kde/KWin/EIS/RemoteDesktop")
        fd, self.cookie = rd.connectToEIS(dbus.Int32(0xff),
                                          dbus_interface="org.kde.KWin.EIS.RemoteDesktop")
        self.ei = ei_lib.ei_new_sender(None)
        ei_lib.ei_configure_name(self.ei, b"bloom-test")
        if ei_lib.ei_setup_backend_fd(self.ei, fd.take()) != 0:
            sys.exit("ei-input: couldn't connect to KWin")
        self.devices = {}       # capability → resumed device
        self.seq = 1
        deadline = time.time() + 5
        while time.time() < deadline and not (CAP_ABS in self.devices and CAP_KEYBOARD in self.devices):
            self.pump(0.1)
        if CAP_ABS not in self.devices:
            sys.exit("ei-input: KWin gave no absolute pointer")

    def pump(self, timeout=0.0):
        select.select([ei_lib.ei_get_fd(self.ei)], [], [], timeout)
        ei_lib.ei_dispatch(self.ei)
        while True:
            ev = ei_lib.ei_get_event(self.ei)
            if not ev:
                break
            t = ei_lib.ei_event_get_type(ev)
            if os.environ.get("EI_DEBUG"):
                dev = ei_lib.ei_event_get_device(ev)
                caps = [c for c in (1, 2, 4, 8, 16, 32) if dev and ei_lib.ei_device_has_capability(dev, c)]
                print("ei event", t, caps, file=sys.stderr)
            if t == EV_SEAT_ADDED:
                bind(P(ei_lib.ei_event_get_seat(ev)), *[ctypes.c_int(c) for c in
                     (CAP_POINTER, CAP_ABS, CAP_KEYBOARD, CAP_SCROLL, CAP_BUTTON)], P(None))
            elif t == EV_DEVICE_RESUMED:
                dev = ei_lib.ei_event_get_device(ev)
                for cap in (CAP_ABS, CAP_KEYBOARD, CAP_POINTER):
                    if ei_lib.ei_device_has_capability(dev, cap) and cap not in self.devices:
                        ei_lib.ei_device_ref(dev)
                        ei_lib.ei_device_start_emulating(dev, self.seq)
                        self.seq += 1
                        self.devices[cap] = dev
            elif t == EV_DISCONNECT:
                sys.exit("ei-input: KWin disconnected")
            ei_lib.ei_event_unref(ev)

    def frame(self, dev):
        ei_lib.ei_device_frame(dev, ei_lib.ei_now(self.ei))
        self.pump(0.03)

    def move(self, x, y):
        d = self.devices[CAP_ABS]
        ei_lib.ei_device_pointer_motion_absolute(d, x, y)
        self.frame(d)

    def button(self, b):
        d = self.devices[CAP_ABS]
        for press in (True, False):
            ei_lib.ei_device_button_button(d, b, press)
            self.frame(d)
            time.sleep(0.05)

    def scroll(self, dx, dy):
        d = self.devices[CAP_ABS]
        ei_lib.ei_device_scroll_delta(d, dx, dy)
        self.frame(d)

    def key(self, code, press):
        d = self.devices.get(CAP_KEYBOARD) or sys.exit("ei-input: KWin gave no keyboard")
        ei_lib.ei_device_keyboard_key(d, code, press)
        self.frame(d)


def main(args):
    inp = Input()
    i = 0
    while i < len(args):
        cmd = args[i]
        if cmd in ("move", "click", "rclick"):
            x, y = float(args[i + 1]), float(args[i + 2])
            inp.move(x, y)
            if cmd != "move":
                time.sleep(0.05)
                inp.button(BTN_LEFT if cmd == "click" else BTN_RIGHT)
            i += 3
        elif cmd in ("press", "release"):
            ei_lib.ei_device_button_button(inp.devices[CAP_ABS], BTN_LEFT, cmd == "press")
            inp.frame(inp.devices[CAP_ABS])
            i += 1
        elif cmd == "scroll":
            inp.scroll(float(args[i + 1]), float(args[i + 2]))
            i += 3
        elif cmd == "key":
            codes = [int(c) for c in args[i + 1].split("+")]
            for c in codes:
                inp.key(c, True)
                time.sleep(0.04)
            for c in reversed(codes):
                inp.key(c, False)
                time.sleep(0.04)
            i += 2
        elif cmd in ("down", "up"):
            inp.key(int(args[i + 1]), cmd == "down")
            i += 2
        elif cmd == "shell":
            import subprocess
            subprocess.run(args[i + 1], shell=True)
            inp.pump(0.05)
            i += 2
        elif cmd == "sleep":
            end = time.time() + float(args[i + 1])
            while time.time() < end:
                inp.pump(0.05)
            i += 2
        else:
            sys.exit(__doc__)
    inp.pump(0.1)


if __name__ == "__main__":
    main(sys.argv[1:] or sys.exit(__doc__))
