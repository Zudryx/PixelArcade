# Copyright (C) 2026 Zudryx. GPL-3.0-or-later.
"""Pixel Arcade's logos, on a 64x64 NES-palette grid.

  the wordmark (gold PIXEL over a red ARCADE bar on a starfield): the main logo,
      written to media/logo.png (512x512) and media/logo-64.png
  the joystick coin: the addon's icon, in the AddOns list and on the minimap
      button, written to PixelArcade/Art/Icon.tga with see-through corners
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
# the NES palette, the same as make_art.py
PAL = {
    "k": (0, 0, 0), "q": (79, 79, 79), "G": (116, 116, 116), "g": (188, 188, 188), "w": (252, 252, 252),
    "v": (0, 43, 140), "U": (21, 95, 217), "u": (92, 173, 255),
    "R": (117, 16, 0), "r": (200, 48, 0), "s": (255, 129, 108), "n": (255, 209, 197),
    "O": (160, 81, 0), "d": (88, 40, 0), "o": (255, 155, 51), "y": (248, 216, 120), "Y": (232, 176, 0),
    "f": (88, 216, 84), "F": (0, 136, 0), "l": (184, 248, 24),
    "p": (152, 120, 248), "P": (88, 40, 200), "m": (248, 120, 248), "c": (0, 232, 216),
    "b": (172, 124, 0), "B": (80, 48, 0),
}

import sys
from PIL import Image, ImageDraw

# a 5x7 pixel font for the letters we need
FONT = {
 "P": ["1111.", "1...1", "1...1", "1111.", "1....", "1....", "1...."],
 "I": ["111", ".1.", ".1.", ".1.", ".1.", ".1.", "111"],
 "X": ["1...1", "1...1", ".1.1.", "..1..", ".1.1.", "1...1", "1...1"],
 "E": ["11111", "1....", "1....", "1111.", "1....", "1....", "11111"],
 "L": ["1....", "1....", "1....", "1....", "1....", "1....", "11111"],
 "A": [".111.", "1...1", "1...1", "11111", "1...1", "1...1", "1...1"],
 "R": ["1111.", "1...1", "1...1", "1111.", "1.1..", "1..1.", "1...1"],
 "C": [".111.", "1...1", "1....", "1....", "1....", "1...1", ".111."],
 "D": ["1111.", "1...1", "1...1", "1...1", "1...1", "1...1", "1111."],
}
SMALL = {  # 3x5 for tight spots
 "P": ["11.", "1.1", "11.", "1..", "1.."], "I": ["111", ".1.", ".1.", ".1.", "111"],
 "X": ["1.1", "1.1", ".1.", "1.1", "1.1"], "E": ["111", "1..", "11.", "1..", "111"],
 "L": ["1..", "1..", "1..", "1..", "111"], "A": [".1.", "1.1", "111", "1.1", "1.1"],
 "R": ["11.", "1.1", "11.", "1.1", "1.1"], "C": [".11", "1..", "1..", "1..", ".11"],
 "D": ["11.", "1.1", "1.1", "1.1", "11."],
}

class Canvas:
    def __init__(s, n=64, bg="k"):
        s.n = n; s.g = [[bg] * n for _ in range(n)]
    def put(s, x, y, c):
        if 0 <= x < s.n and 0 <= y < s.n: s.g[y][x] = c
    def rect(s, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1): s.put(x, y, c)
    def text(s, msg, x, y, c, shadow=None, font=FONT, gap=1):
        cx = x
        for ch in msg:
            if ch == " ": cx += 3; continue
            gl = font[ch]
            for r, row in enumerate(gl):
                for k, v in enumerate(row):
                    if v == "1":
                        if shadow: s.put(cx + k + 1, y + r + 1, shadow)
            for r, row in enumerate(gl):
                for k, v in enumerate(row):
                    if v == "1": s.put(cx + k, y + r, c)
            cx += len(gl[0]) + gap
        return cx
    def width(s, msg, font=FONT, gap=1):
        return sum(3 if ch == " " else len(font[ch][0]) + gap for ch in msg) - gap
    def image(s):
        im = Image.new("RGB", (s.n, s.n))
        for y in range(s.n):
            for x in range(s.n): im.putpixel((x, y), PAL[s.g[y][x]])
        return im

def ship(c, x0, y0):
    """Fel Drift's fighter, tiny: 11x11."""
    rows = [".....w.....", ".....u.....", "....uuu....", "....uYu....", "...UuuuU...",
            "..UUuuuUU..", ".UUUuuuUUU.", "UUU.uuu.UUU", "Y...u.u...Y", "....o.o....", "....Y.Y...."]
    for r, row in enumerate(rows):
        for k, v in enumerate(row):
            if v != ".": c.put(x0 + k, y0 + r, v)

def coin(c, cx, cy, R):
    """A plain gold circle, a dark outline, and a big joystick."""
    for y in range(c.n):
        for x in range(c.n):
            d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            if d <= R: c.put(x, y, "B" if d > R - 1.5 else "Y")
    k = R / 24.0
    def r(x0, y0, x1, y1, col): c.rect(round(cx + x0 * k), round(cy + y0 * k), round(cx + x1 * k), round(cy + y1 * k), col)
    # base: a dark rounded block with a lighter top edge
    r(-11, 8, 11, 14, "k"); r(-10, 9, 10, 13, "q"); r(-10, 9, 10, 9, "G")
    # stick
    r(-2, -6, 1, 8, "k"); r(-1, -6, 0, 8, "g")
    # ball
    br = 7.5 * k; bx, by = cx - 0.5 * k, cy - 11 * k
    for y in range(c.n):
        for x in range(c.n):
            d = ((x - bx) ** 2 + (y - by) ** 2) ** 0.5
            if d <= br:
                col = "k" if d > br - 1.2 else ("s" if (x - (bx - br * 0.35)) ** 2 + (y - (by - br * 0.35)) ** 2 < (br * 0.3) ** 2 else "r")
                c.put(x, y, col)

# ---- C: big stacked pixel lettering on a starfield, a fel streak through it
def logo_c():
    c = Canvas(64, "k")
    import random
    rnd = random.Random(3)
    for _ in range(40): c.put(rnd.randrange(64), rnd.randrange(64), rnd.choice("Gqgv"))
    # a green fel streak crossing behind the letters
    for x in range(64):
        y = 46 - x // 3
        for d in range(-1, 2): c.put(x, y + d, "F" if d else "f")
    # PIXEL: gold, big (5x7 at 2x)
    def big(msg, y, col, hi, sh):
        w = (c.width(msg)) * 2
        x0 = 32 - w // 2
        x = x0
        for ch in msg:
            gl = FONT[ch]
            for r, row in enumerate(gl):
                for k, v in enumerate(row):
                    if v == "1":
                        for dy in range(2):
                            for dx in range(2):
                                c.put(x + k * 2 + dx + 1, y + r * 2 + dy + 1, sh)
            for r, row in enumerate(gl):
                for k, v in enumerate(row):
                    if v == "1":
                        for dy in range(2):
                            for dx in range(2):
                                c.put(x + k * 2 + dx, y + r * 2 + dy, hi if dy == 0 and r < 3 else col)
            x += (len(gl[0]) + 1) * 2
    big("PIXEL", 10, "Y", "y", "R")
    # ARCADE: in smaller red-on-gold below
    c.rect(4, 32, 59, 44, "R")
    c.rect(4, 32, 59, 32, "r")
    w = c.width("ARCADE")
    c.text("ARCADE", 32 - w // 2, 35, "w", "k")
    ship(c, 48, 47)
    return c


ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
os.makedirs(os.path.join(ROOT, "media"), exist_ok=True)
mark = logo_c().image()
mark.resize((512, 512), Image.NEAREST).save(os.path.join(ROOT, "media", "logo.png"))
mark.save(os.path.join(ROOT, "media", "logo-64.png"))

c = Canvas(64, "k")
coin(c, 31.5, 31.5, 30)
icon = c.image().convert("RGBA")
px = icon.load()
for y in range(64):                     # outside the coin is see-through
    for x in range(64):
        if (x - 31.5) ** 2 + (y - 31.5) ** 2 > 30.5 ** 2: px[x, y] = (0, 0, 0, 0)
icon.save(os.path.join(ROOT, "PixelArcade", "Art", "Icon.tga"))
icon.save(os.path.join(ROOT, "media", "icon.png"))
print("logos written")
