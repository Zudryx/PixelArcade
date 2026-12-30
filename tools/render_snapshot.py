#!/usr/bin/env python3
# Copyright (C) 2026 Zudryx. GPL-3.0-or-later.
"""Rebuilds a frame recorded by test/snapshot.lua from the real sprite sheet.
render_snapshot.py <in.txt> <out.png> [scale]"""
import sys, os
from PIL import Image
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
sheet = Image.open(os.path.join(ROOT, "PixelArcade", "Art", "Sheet.tga")).convert("RGBA")
SW, SH = sheet.size
frame = Image.new("RGBA", (256, 224), (0, 0, 0, 255))
for line in open(sys.argv[1]):
    p = line.split()
    x, y, w, h = (float(v) for v in p[1:5])
    l, r, t, b = (float(v) for v in p[5:9])
    cr, cg, cb, ca = (float(v) for v in p[9:13])
    mirrored = l > r
    if mirrored:
        l, r = r, l
    src = sheet.crop((round(l * SW), round(t * SH), round(r * SW), round(b * SH)))
    if mirrored:
        src = src.transpose(Image.FLIP_LEFT_RIGHT)
    if src.width == 0 or src.height == 0:
        continue
    src = src.resize((max(1, int(w)), max(1, int(h))), Image.NEAREST)
    px = src.load()
    for i in range(src.width):
        for j in range(src.height):
            R, G, B, Al = px[i, j]
            px[i, j] = (int(R * cr), int(G * cg), int(B * cb), int(Al * ca))
    frame.alpha_composite(src, (int(x), int(y))) if 0 <= int(x) < 256 and 0 <= int(y) < 224 else None
    if not (0 <= int(x) < 256 and 0 <= int(y) < 224):
        # partly off screen: paste with clipping
        layer = Image.new("RGBA", frame.size, (0, 0, 0, 0))
        layer.paste(src, (int(x), int(y)))
        frame = Image.alpha_composite(frame, layer)
k = int(sys.argv[3]) if len(sys.argv) > 3 else 3
out = frame.resize((256 * k, 224 * k), Image.NEAREST)
if len(sys.argv) > 4 and sys.argv[4] in ("soft", "strong"):
    # the addon's CRT overlay: scanlines (two texel rows per NES pixel row,
    # every other one dark) and the vignette, at the same strengths
    scan_a, vig_a = (0.22, 0.75) if sys.argv[4] == "soft" else (0.42, 1.0)
    art = os.path.join(ROOT, "PixelArcade", "Art")
    lines = Image.new("RGBA", out.size, (0, 0, 0, 0))
    lp = lines.load()
    rows = 224 * 2
    for y in range(out.height):
        if int(y * rows / out.height) % 2 == 1:
            for x in range(out.width):
                lp[x, y] = (0, 0, 0, int(255 * scan_a))
    out = Image.alpha_composite(out, lines)
    vig = Image.open(os.path.join(art, "Vignette.tga")).convert("RGBA").resize(out.size, Image.BILINEAR)
    va = vig.split()[3].point(lambda a: int(a * vig_a))
    vig.putalpha(va)
    out = Image.alpha_composite(out, vig)
out.save(sys.argv[2])
