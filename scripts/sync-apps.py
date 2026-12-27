#!/usr/bin/env python3
"""Keep kde-material-you-colors (which themes your KDE apps) in step with Bloom.

    sync-apps.py --color '#rrggbb' | --color ''   --light true|false

An empty colour means "follow the wallpaper". Only the `color` and `light` lines of the
[CUSTOM] section are touched; comments and every other setting are left exactly as they
were. kde-material-you-colors notices the change and re-themes the apps.
"""
import argparse
import os
import re
import sys

CONF = os.path.expanduser("~/.config/kde-material-you-colors/config.conf")


def set_key(text: str, key: str, value: str) -> str:
    pattern = re.compile(rf"^(\s*{key}\s*=).*$", re.M)
    if pattern.search(text):
        return pattern.sub(lambda m: f"{m.group(1)} {value}".rstrip(), text, count=1)
    if "[CUSTOM]" in text:
        return text.replace("[CUSTOM]", f"[CUSTOM]\n{key} = {value}", 1)
    return text + f"\n[CUSTOM]\n{key} = {value}\n"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--color", required=True)
    ap.add_argument("--light", required=True, choices=["true", "false"])
    a = ap.parse_args()
    if not os.path.exists(CONF):
        return 0  # kde-material-you-colors isn't set up; nothing to sync
    with open(CONF) as f:
        old = f.read()
    new = set_key(old, "color", a.color)
    new = set_key(new, "light", "True" if a.light == "true" else "False")
    if new != old:
        tmp = CONF + ".bloom-tmp"
        with open(tmp, "w") as f:
            f.write(new)
        os.replace(tmp, CONF)
    return 0


if __name__ == "__main__":
    sys.exit(main())
