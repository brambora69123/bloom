#!/usr/bin/env python3
"""Build assets/BloomSymbols.ttf, the font app icons draw their Material Symbols with.

    scripts/icon-font.py          run again after adding a symbol to services/Glyphs.qml
    scripts/icon-font.py --check  exit 1 if Glyphs.qml uses a symbol the font lacks (check.sh)

Material Symbols is a variable font whose filled icons are built from overlapping outlines
(the filled shape drawn over the outlined one). A rasteriser that knows about overlaps hides
that, but Qt's vector text (Text.CurveRendering, which app icons need so they stay sharp
when they grow on hover) assumes outlines never overlap and leaves faint seams: a ring
inside "play_circle", a dash in "folder". So this takes the filled, weight-500 instance of
the installed font, keeps only the symbols Bloom uses, and merges each glyph's outlines into
one clean shape (Qt's QPainterPath.simplified), with holes wound the TrueType way.
"""
import os
import re
import sys

from fontTools import subset
from fontTools.pens.qtPen import QtPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from PySide6.QtGui import QPainterPath
from PySide6.QtCore import Qt

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
SOURCE = "/usr/share/fonts/TTF/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf"
OUT = os.path.join(REPO, "assets", "BloomSymbols.ttf")
FAMILY = "Bloom Symbols"
AXES = {"FILL": 1, "wght": 500, "GRAD": 0, "opsz": 24}   # as AppIcon drew them


def used_symbols():
    """Every Material Symbol name that services/Glyphs.qml can hand to AppIcon."""
    with open(os.path.join(REPO, "services", "Glyphs.qml")) as f:
        qml = f.read()
    names = set()
    block = re.search(r"readonly property var symbols: \(\{(.*?)\}\)", qml, re.S).group(1)
    names.update(re.findall(r'"[^"]+"\s*:\s*"([a-z0-9_]+)"', block))
    block = re.search(r"readonly property var categorySymbols: \[(.*?)\n    \]", qml, re.S).group(1)
    names.update(re.findall(r'\[\s*"[^"]+"\s*,\s*"([a-z0-9_]+)"\s*\]', block))
    return sorted(names)


def ligature_glyphs(font, names):
    """Glyph names of the ligatures that turn each symbol name into its icon."""
    cmap = font.getBestCmap()
    wanted = {tuple(cmap[ord(ch)] for ch in n): n for n in names}
    found = {}
    for lookup in font["GSUB"].table.LookupList.Lookup:
        for st in lookup.SubTable:
            st = getattr(st, "ExtSubTable", st)
            for first, ligs in getattr(st, "ligatures", {}).items():
                for lig in ligs:
                    key = (first, *lig.Component)
                    if key in wanted:
                        found[wanted[key]] = lig.LigGlyph
    missing = sorted(set(names) - set(found))
    if missing:
        sys.exit(f"{os.path.basename(font.reader.file.name) if font.reader else 'font'} lacks: "
                 + ", ".join(missing) + (" (run scripts/icon-font.py)" if "--check" in sys.argv else ""))
    return found


def contours(path):
    """Closed polygons of a flattened QPainterPath."""
    polys, cur = [], []
    for i in range(path.elementCount()):
        e = path.elementAt(i)
        if e.type == QPainterPath.ElementType.MoveToElement and cur:
            polys.append(cur)
            cur = []
        cur.append((e.x, e.y))
    if cur:
        polys.append(cur)
    out = []
    for p in polys:
        if len(p) > 1 and p[0] == p[-1]:
            p = p[:-1]
        if len(p) >= 3:
            out.append(p)
    return out


def area(p):
    return sum(p[i][0] * p[(i + 1) % len(p)][1] - p[(i + 1) % len(p)][0] * p[i][1] for i in range(len(p))) / 2


def inside(pt, poly):
    x, y = pt
    hit = False
    for i in range(len(poly)):
        (x1, y1), (x2, y2) = poly[i], poly[(i + 1) % len(poly)]
        if (y1 > y) != (y2 > y) and x < x1 + (y - y1) * (x2 - x1) / (y2 - y1):
            hit = not hit
    return hit


def merged(glyph_set, name):
    """The glyph's outline with overlaps merged, as a TrueType glyph (or None if empty)."""
    path = QPainterPath()
    path.setFillRule(Qt.FillRule.WindingFill)
    glyph_set[name].draw(QtPen(glyph_set, path=path))
    polys = contours(path.simplified())
    if not polys:
        return None
    pen = TTGlyphPen(None)
    for i, p in enumerate(polys):
        # Nesting depth decides outline (clockwise in TrueType's y-up space) or hole.
        probe = ((p[0][0] + p[1][0]) / 2, (p[0][1] + p[1][1]) / 2)
        depth = sum(1 for j, q in enumerate(polys) if j != i and inside(probe, q))
        clockwise = area(p) < 0
        if clockwise != (depth % 2 == 0):
            p = p[::-1]
        pen.moveTo(p[0])
        for pt in p[1:]:
            pen.lineTo(pt)
        pen.closePath()
    return pen.glyph()


def main():
    names = used_symbols()
    if "--check" in sys.argv:
        ligs = ligature_glyphs(TTFont(OUT), names)   # exits, naming what's missing
        return
    font = instancer.instantiateVariableFont(TTFont(SOURCE), AXES)
    ligs = ligature_glyphs(font, names)

    # Keep the letters the names are typed with and the icons they become, nothing else
    # (no layout closure: every icon's ligature is built from the same letters).
    opts = subset.Options()
    opts.layout_closure = False
    opts.layout_features = ["liga", "rlig", "ccmp", "calt"]
    opts.name_IDs = ["*"]
    opts.notdef_outline = True
    sub = subset.Subsetter(opts)
    sub.populate(text="abcdefghijklmnopqrstuvwxyz0123456789_", glyphs=sorted(ligs.values()))
    sub.subset(font)

    glyph_set = font.getGlyphSet()
    glyf = font["glyf"]
    for name in sorted(set(ligs.values())):
        g = merged(glyph_set, name)
        if g is not None:
            glyf[name] = g

    for rec in font["name"].names:
        if rec.nameID in (1, 16):
            rec.string = FAMILY
        elif rec.nameID == 4:
            rec.string = FAMILY + " Regular"
        elif rec.nameID == 6:
            rec.string = FAMILY.replace(" ", "") + "-Regular"
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    font.save(OUT)
    print(f"{OUT}: {len(ligs)} symbols, {os.path.getsize(OUT) // 1024} KB")


if __name__ == "__main__":
    main()
