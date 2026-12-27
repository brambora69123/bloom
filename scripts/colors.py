#!/usr/bin/env python3
"""Generate Material 3 colour schemes for Bloom.

    colors.py --image PATH | --color '#rrggbb'  [--scheme tonal_spot] [--out FILE]

Writes JSON with both the dark and light scheme, so switching theme never needs a
regeneration:

    {"seed": "#..", "source": "image|color", "swatches": ["#..", ...],
     "dark": {"primary": "#..", ...}, "light": {...}}

Uses python-materialyoucolor (Google's Material Color Utilities, ported to Python), so the
shell and your KDE apps get identical colours from the same seed.
"""
import argparse
import importlib
import json
import os
import sys
import tempfile

from materialyoucolor.dynamiccolor.color_spec import COLOR_NAMES
from materialyoucolor.dynamiccolor.material_dynamic_colors import MaterialDynamicColors
from materialyoucolor.hct import Hct
from materialyoucolor.quantize import QuantizeCelebi
from materialyoucolor.score.score import Score, ScoreOptions

SCHEMES = {
    "tonal_spot": ("scheme_tonal_spot", "SchemeTonalSpot"),
    "expressive": ("scheme_expressive", "SchemeExpressive"),
    "vibrant": ("scheme_vibrant", "SchemeVibrant"),
    "neutral": ("scheme_neutral", "SchemeNeutral"),
    "fidelity": ("scheme_fidelity", "SchemeFidelity"),
    "content": ("scheme_content", "SchemeContent"),
    "rainbow": ("scheme_rainbow", "SchemeRainbow"),
    "fruit_salad": ("scheme_fruit_salad", "SchemeFruitSalad"),
    "monochrome": ("scheme_monochrome", "SchemeMonochrome"),
}


def hexify(argb: int) -> str:
    return "#%06x" % (argb & 0xFFFFFF)


def image_seeds(path: str) -> list[int]:
    from PIL import Image

    with Image.open(path) as im:
        im = im.convert("RGBA")
        im.thumbnail((128, 128))
        flat = getattr(im, "get_flattened_data", None)
        pixels = list(flat() if flat else im.getdata())
    ranked = Score.score(
        QuantizeCelebi(pixels, 128),
        ScoreOptions(desired=4, fallback_color_argb=0xFF7171AC, filter=True),
    )
    return ranked[:4]


def scheme_colors(seed: int, scheme: str, dark: bool) -> dict:
    module, cls = SCHEMES.get(scheme, SCHEMES["tonal_spot"])
    Scheme = getattr(importlib.import_module(f"materialyoucolor.scheme.{module}"), cls)
    s = Scheme(Hct.from_int(seed), dark, 0.0, spec_version="2025")
    mdc = MaterialDynamicColors(spec="2025")
    out = {}
    for name in COLOR_NAMES:
        color = getattr(mdc, name, None)
        if color is None:
            continue
        try:
            out[name] = hexify(color.get_hct(s).to_int())
        except Exception:  # a few roles are undefined for some variants
            pass
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    src = ap.add_mutually_exclusive_group(required=True)
    src.add_argument("--image")
    src.add_argument("--color")
    ap.add_argument("--scheme", default="tonal_spot")
    ap.add_argument("--out", default=os.path.expanduser("~/.cache/bloom/colors.json"))
    a = ap.parse_args()

    swatches: list[int] = []
    if a.image:
        path = a.image.removeprefix("file://")
        try:
            swatches = image_seeds(path)
        except Exception as e:  # unreadable image: fall back to a calm violet
            print(f"colors.py: cannot read {path}: {e}", file=sys.stderr)
            swatches = [0xFF7171AC]
        seed = swatches[0]
    else:
        seed = int(a.color.lstrip("#"), 16) | 0xFF000000

    data = {
        "seed": hexify(seed),
        "source": "image" if a.image else "color",
        "scheme": a.scheme,
        "swatches": [hexify(c) for c in swatches],
        "dark": scheme_colors(seed, a.scheme, True),
        "light": scheme_colors(seed, a.scheme, False),
    }

    os.makedirs(os.path.dirname(a.out), exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(a.out), suffix=".tmp")
    with os.fdopen(fd, "w") as f:
        json.dump(data, f, indent=1)
    os.replace(tmp, a.out)  # atomic: the shell never sees a half-written file
    print(data["seed"])
    return 0


if __name__ == "__main__":
    sys.exit(main())
