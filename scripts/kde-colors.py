#!/usr/bin/env python3
"""Turn Bloom's Material colours (~/.cache/bloom/colors.json, made by colors.py) into a KDE colour
scheme and apply it, so Dolphin, Konsole, System Settings and GTK apps match the shell.

    kde-colors.py [--light]      write and apply the "Bloom" scheme
    kde-colors.py --write-only   write it without applying

KDE only re-reads a scheme when its name changes, so this alternates between two files
(BloomDark / BloomDark2) and applies whichever one isn't active.
"""
import argparse
import json
import os
import subprocess

from materialyoucolor.blend import Blend
from materialyoucolor.hct import Hct

HOME = os.path.expanduser("~")
COLORS = os.path.join(os.environ.get("XDG_CACHE_HOME", HOME + "/.cache"), "bloom/colors.json")
SCHEMES = os.path.join(os.environ.get("XDG_DATA_HOME", HOME + "/.local/share"), "color-schemes")

EFFECTS = """[ColorEffects:Disabled]
Color=56,56,56
ColorAmount=0
ColorEffect=0
ContrastAmount=0.65
ContrastEffect=1
IntensityAmount=0.1
IntensityEffect=2

[ColorEffects:Inactive]
ChangeSelectionColor=true
Color=112,111,110
ColorAmount=0.025
ColorEffect=2
ContrastAmount=0.1
ContrastEffect=2
Enable=false
IntensityAmount=0
IntensityEffect=0
"""


def rgb(hex_color):
    h = hex_color.lstrip("#")[-6:]
    return ",".join(str(int(h[i:i + 2], 16)) for i in (0, 2, 4))


def argb(hex_color):
    return 0xFF000000 | int(hex_color.lstrip("#")[-6:], 16)


def to_hex(value):
    return "#%06x" % (value & 0xFFFFFF)


def harmonized(fixed, seed, tone):
    """A fixed hue (green for "positive", amber for "neutral") nudged towards the seed colour."""
    hct = Hct.from_int(Blend.harmonize(argb(fixed), argb(seed)))
    return to_hex(Hct.from_hct(hct.hue, max(hct.chroma, 36), tone).to_int())


def section(name, bg, bg_alt, fg, fg_inactive, c, extra=None):
    values = {
        "BackgroundNormal": bg,
        "BackgroundAlternate": bg_alt,
        "ForegroundNormal": fg,
        "ForegroundInactive": fg_inactive,
        "ForegroundActive": c["primary"],
        "ForegroundLink": c["primary"],
        "ForegroundVisited": c["tertiary"],
        "ForegroundNegative": c["error"],
        "ForegroundNeutral": c["_neutral"],
        "ForegroundPositive": c["_positive"],
        "DecorationFocus": c["primary"],
        "DecorationHover": c["primary"],
    }
    values.update(extra or {})
    return f"[{name}]\n" + "".join(f"{k}={rgb(v)}\n" for k, v in values.items())


def scheme(c, dark, name):
    window = c["surfaceContainer"]
    parts = [
        EFFECTS,
        section("Colors:Window", window, c["surfaceContainerHigh"], c["onSurface"], c["onSurfaceVariant"], c),
        section("Colors:View", c["surfaceContainerLow"], c["surfaceContainer"], c["onSurface"], c["onSurfaceVariant"], c),
        section("Colors:Button", c["surfaceContainerHighest"], c["secondaryContainer"], c["onSurface"], c["onSurfaceVariant"], c),
        section("Colors:Selection", c["primaryContainer"], c["primaryContainer"], c["onPrimaryContainer"],
                c["onPrimaryContainer"], c, {"ForegroundActive": c["onPrimaryContainer"], "ForegroundLink": c["onPrimaryContainer"]}),
        section("Colors:Tooltip", c["inverseSurface"], c["inverseSurface"], c["inverseOnSurface"], c["inverseOnSurface"], c,
                {"ForegroundActive": c["inversePrimary"], "ForegroundLink": c["inversePrimary"]}),
        section("Colors:Complementary", c["surfaceContainerLowest"], c["surfaceContainer"], c["onSurface"], c["onSurfaceVariant"], c),
        section("Colors:Header", window, c["surfaceContainerHigh"], c["onSurface"], c["onSurfaceVariant"], c),
        section("Colors:Header][Inactive", window, c["surfaceContainerHigh"], c["onSurface"], c["onSurfaceVariant"], c),
        f"""[General]
ColorScheme={name}
Name=Bloom ({"dark" if dark else "light"})
shadeSortColumn=true

[KDE]
contrast=4

[WM]
activeBackground={rgb(window)}
activeBlend={rgb(window)}
activeForeground={rgb(c["onSurface"])}
inactiveBackground={rgb(window)}
inactiveBlend={rgb(window)}
inactiveForeground={rgb(c["onSurfaceVariant"])}
""",
    ]
    return "\n".join(parts)


def current_scheme():
    r = subprocess.run(["kreadconfig6", "--file", "kdeglobals", "--group", "General", "--key", "ColorScheme"],
                       capture_output=True, text=True)
    return r.stdout.strip()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--light", action="store_true")
    ap.add_argument("--write-only", action="store_true")
    args = ap.parse_args()

    with open(COLORS) as f:
        data = json.load(f)
    dark = not args.light
    c = dict(data["dark" if dark else "light"])
    seed = data.get("seed") or c["primary"]
    c["_positive"] = harmonized("#2e9e5b", seed, 80 if dark else 40)
    c["_neutral"] = harmonized("#e3a008", seed, 80 if dark else 40)

    base = "BloomDark" if dark else "BloomLight"
    name = base + "2" if current_scheme() == base else base
    os.makedirs(SCHEMES, exist_ok=True)
    path = os.path.join(SCHEMES, name + ".colors")
    with open(path + ".tmp", "w") as f:
        f.write(scheme(c, dark, name))
    os.replace(path + ".tmp", path)
    if not args.write_only:
        subprocess.run(["plasma-apply-colorscheme", name], capture_output=True)
    print(name)


if __name__ == "__main__":
    main()
