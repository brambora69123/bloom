#!/usr/bin/env python3
"""Blurred copy of the wallpaper for Bloom's bar and dock.

    backdrop.py --image PATH --size 1920x1080 [--size WxH ...]

Prints one PNG path per size: the wallpaper cropped like Bloom draws it (fill the screen,
centred), at a quarter of the screen's logical size, blurred. The panels show the part
behind them, clipped to their rounded shape with smooth edges. (KWin's own blur can't do
that: its blur area is a pixel mask, so rounded corners come out stepped.)

Results are cached by wallpaper, file time and size, so switching back is instant.
"""
import argparse
import hashlib
import os
import sys

from PIL import Image, ImageFilter, ImageOps

CACHE = os.path.expanduser("~/.cache/bloom/backdrop")
SCALE = 4      # texture pixels per logical pixel: 1/4
RADIUS = 6     # Gaussian blur radius in texture pixels (≈ 24 logical px)
KEEP = 12      # cached files to keep


def make(image, mtime, w, h):
    key = hashlib.sha1(f"{image}|{mtime}|{w}x{h}|{SCALE}|{RADIUS}".encode()).hexdigest()[:16]
    out = os.path.join(CACHE, f"{key}.png")
    if not os.path.exists(out):
        tw, th = max(1, round(w / SCALE)), max(1, round(h / SCALE))
        with Image.open(image) as im:
            im.draft("RGB", (tw * 2, th * 2))  # fast JPEG decode at reduced size
            im = ImageOps.exif_transpose(im).convert("RGB")
            fit = ImageOps.fit(im, (tw, th), Image.Resampling.LANCZOS)
            # Blur on a padded canvas (the image stretched a little underneath), so the blur
            # doesn't darken towards the screen edges.
            pad = RADIUS * 3
            big = fit.resize((tw + 2 * pad, th + 2 * pad), Image.Resampling.BILINEAR)
            big.paste(fit, (pad, pad))
            big = big.filter(ImageFilter.GaussianBlur(RADIUS))
            big.crop((pad, pad, pad + tw, pad + th)).save(out + ".tmp.png", optimize=False)
        os.replace(out + ".tmp.png", out)
    os.utime(out)  # mark as recently used
    return out


def prune():
    files = sorted((os.path.join(CACHE, f) for f in os.listdir(CACHE) if f.endswith(".png")),
                   key=os.path.getmtime, reverse=True)
    for f in files[KEEP:]:
        try:
            os.remove(f)
        except OSError:
            pass


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--image", required=True)
    ap.add_argument("--size", action="append", default=[])
    a = ap.parse_args()
    image = a.image.removeprefix("file://")
    os.makedirs(CACHE, exist_ok=True)
    try:
        mtime = os.path.getmtime(image)
        for s in a.size:
            w, h = (int(float(v)) for v in s.split("x"))
            print(f"{s} {make(image, mtime, w, h)}")
    except Exception as e:  # unreadable image: the panels just go without
        print(f"backdrop.py: {image}: {e}", file=sys.stderr)
        return 1
    prune()
    return 0


if __name__ == "__main__":
    sys.exit(main())
