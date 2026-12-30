#!/usr/bin/env python3
# Copyright (C) 2026 Zudryx. Part of Pixel Arcade, licensed under the GNU GPL v3 or later.
# SPDX-License-Identifier: GPL-3.0-or-later
"""Draws Pixel Arcade's original pixel art and packs it into one sprite sheet.

The art follows the NES's own rules, so it looks like the real thing:
  - only NES palette colors
  - at most 3 colors per sprite (4 for the heroes and the boss, who on the
    NES would be two sprites layered), and 4 per background tile
  - one pixel size everywhere: nothing is drawn small and scaled up
  - no automatic shading; every sprite is drawn by hand on its grid

Sprites are text grids, one character per pixel ('.' is transparent, '|'
is ignored and only there to make columns easy to count). Writes:
  PixelArcade/Art/Sheet.tga  the 1024x1024 sprite sheet the addon draws from
  PixelArcade/Atlas.lua      where each sprite sits on the sheet
  preview.png                the sheet at 3x, to look at
"""
import math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from doll import Doll, rim
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SHEET, SHEET_H = 1024, 1024

# NES colors, matched to how the old cartridges look on screen
PAL = {
    "k": (0, 0, 0), "q": (79, 79, 79), "G": (116, 116, 116), "g": (188, 188, 188), "w": (252, 252, 252),
    "v": (0, 43, 140), "U": (21, 95, 217), "u": (92, 173, 255),
    "R": (117, 16, 0), "r": (200, 48, 0), "s": (255, 129, 108), "n": (255, 209, 197),
    "O": (160, 81, 0), "d": (88, 40, 0), "o": (255, 155, 51), "y": (248, 216, 120), "Y": (232, 176, 0),
    "f": (88, 216, 84), "F": (0, 136, 0), "l": (184, 248, 24),
    "p": (152, 120, 248), "P": (88, 40, 200), "m": (248, 120, 248), "c": (0, 232, 216),
    "b": (172, 124, 0), "B": (80, 48, 0),
}

def grid(rows, colors=None, name="?"):
    rows = [r.replace("|", "") for r in rows]
    h, w = len(rows), max(len(r) for r in rows)
    used = set()
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        if len(row) != w:
            sys.exit("%s: row %d is %d wide, not %d" % (name, y, len(row), w))
        for x, ch in enumerate(row):
            if ch not in ". ":
                im.putpixel((x, y), PAL[ch] + (255,))
                used.add(ch)
    if colors is not None and len(used) > colors:
        sys.exit("%s uses %d colors (%s); the limit is %d" % (name, len(used), "".join(sorted(used)), colors))
    return im

def mirror(half):
    """A symmetric sprite from its left half."""
    return [r.replace("|", "") + r.replace("|", "")[::-1] for r in half]

def scale(im, k):
    return im.resize((im.width * k, im.height * k), Image.NEAREST)

def flip(im):
    return im.transpose(Image.FLIP_LEFT_RIGHT)

SPRITES = {}   # name -> image

# ---------------------------------------------------------------- Fel Drift
# Two fighters seen from above, nose north. Each carries its own crest, not a
# faction emblem: the Alliance's is blue with gold trim and a gold crest, the
# Horde's red with a bone-grey crest. Each of the 16 headings is drawn fresh
# from the fighter's outline (not a turned picture), so every angle stays clean.
FIGHTERS = {
    "ally": {
        "colors": ("U", "u", "Y"),
        "wings": [(-7.5, 3.5), (-2, -1.5), (2, -1.5), (7.5, 3.5), (7, 5.5), (2, 3.5), (-2, 3.5), (-7, 5.5)],
        "hull": [(0, -7.5), (2.2, -2.5), (2.2, 4), (1, 6.5), (-1, 6.5), (-2.2, 4), (-2.2, -2.5)],
        "trim": [(-7.5, 3.5), (-7.5, 5.5), (7.5, 3.5), (7.5, 5.5), (0, -7.5)],
    },
    "horde": {
        "colors": ("R", "r", "g"),
        "wings": [(-7.5, -1.5), (-2.5, 1), (2.5, 1), (7.5, -1.5), (6, 2.5), (7, 5), (3, 3.5), (-3, 3.5), (-7, 5), (-6, 2.5)],
        "hull": [(0, -7.5), (2.5, -3), (3, 3), (1, 6.5), (-1, 6.5), (-3, 3), (-2.5, -3)],
        "trim": [(-7.5, -1.5), (7.5, -1.5), (-7, 5), (7, 5), (0, -7.5)],
    },
}

def fighter(spec, heading):
    size = 20
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = (size - 1) / 2
    a = math.radians(heading)
    ca, sa = math.cos(a), math.sin(a)
    def turn(pts):
        return [(c + x * ca - y * sa, c + x * sa + y * ca) for x, y in pts]
    dark, light, accent = (PAL[k] + (255,) for k in spec["colors"])
    d.polygon(turn(spec["wings"]), fill=dark)
    d.polygon(turn(spec["hull"]), fill=light)
    for x, y in turn(spec["trim"]):
        im.putpixel((int(round(x)), int(round(y))), accent)
    # the crest: a 2x2 mark in the middle of the hull
    for x, y in turn([(-0.5, 0.5), (0.5, 0.5), (-0.5, 1.5), (0.5, 1.5)]):
        im.putpixel((int(round(x)), int(round(y))), accent)
    return im

for name, spec in FIGHTERS.items():
    for i in range(16):
        SPRITES["drift_%s%d" % (name, i)] = fighter(spec, i * 22.5)
SPRITES["life_ally"] = grid([".YYYYY.", "YUUUUUY", "YUYYYUY", "YUUUUUY", ".YUUUY.", "..YUY..", "...Y..."], 3, "life_ally")
SPRITES["life_horde"] = grid(["RR...RR", "RgR.RgR", ".RgRgR.", "..RgR..", ".RgRgR.", "RgR.RgR", "RR...RR"], 2, "life_horde")

SPRITES["drift_flame0"] = grid([".oo.", "oyyo", ".oo.", "..o."], 2, "flame0")
SPRITES["drift_flame1"] = grid(["oyyo", "oyyo", ".yo.", ".o.."], 2, "flame1")
SPRITES["drift_bolt"] = grid([".l.", "lfl", ".l."], 2, "bolt")
SPRITES["drift_impbolt"] = grid([".r.", "rmr", ".r."], 2, "impbolt")

# a fel imp riding a spinning disc, the drift's raider
SPRITES["drift_imp0"] = grid([
    "......ff......",
    ".....fllf.....",
    ".....frrf.....",
    "...ppPffPpp...",
    ".ppvvvvvvvvpp.",
    "ppmpvvmvvpvmpp",
    ".ppvvvvvvvvpp.",
    "...pppppppp...",
])
SPRITES["drift_imp1"] = grid([
    "......ff......",
    ".....fllf.....",
    ".....frrf.....",
    "...ppPffPpp...",
    ".ppvvvvvvvvpp.",
    "pppvmvvpvmvppp",
    ".ppvvvvvvvvpp.",
    "...pppppppp...",
])

def felrock(size, seed):
    """A tumbling fel rock: lumpy dark stone with glowing green veins."""
    rnd = random.Random(seed)
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    c = (size - 1) / 2
    bumps = [rnd.uniform(0.70, 1.0) for _ in range(9)]
    for y in range(size):
        for x in range(size):
            dx, dy = x - c, y - c
            a = (math.atan2(dy, dx) + math.pi) / (2 * math.pi) * 9
            i0 = int(a) % 9
            t = a - int(a)
            r = (bumps[i0] * (1 - t) + bumps[(i0 + 1) % 9] * t) * size / 2
            d = math.hypot(dx, dy)
            if d <= r:
                edge = d > r - max(1, size / 10)
                # lit from the top left, speckled like rough stone
                lit = (dx + dy) < -size * 0.1
                speck = rnd.random()
                if edge:
                    shade = PAL["q"]
                elif lit:
                    shade = PAL["g"] if speck < 0.8 else PAL["G"]
                else:
                    shade = PAL["G"] if speck < 0.85 else PAL["q"]
                im.putpixel((x, y), shade + (255,))
    # fel veins
    for _ in range(max(1, size // 6)):
        x, y = rnd.randrange(size), rnd.randrange(size)
        for _ in range(size // 2):
            if 0 <= x < size and 0 <= y < size and im.getpixel((x, y))[3]:
                col = PAL["l"] if rnd.random() < 0.3 else PAL["f"]
                im.putpixel((x, y), col + (255,))
            x += rnd.choice((-1, 0, 1)); y += rnd.choice((-1, 0, 1))
    return im


for v in range(3):
    SPRITES["drift_rockL%d" % v] = felrock(32, 10 + v)
    SPRITES["drift_rockM%d" % v] = felrock(16, 20 + v)
    SPRITES["drift_rockS%d" % v] = felrock(8, 30 + v)

def burst(size, step, palette, seed):
    rnd = random.Random(seed)
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    c = size / 2
    for _ in range(26):
        ang = rnd.uniform(0, 2 * math.pi)
        dist = (step + rnd.uniform(0.2, 1.0)) * size / 9
        x, y = int(c + math.cos(ang) * dist), int(c + math.sin(ang) * dist)
        if 0 <= x < size and 0 <= y < size:
            im.putpixel((x, y), PAL[palette[min(step, len(palette) - 1)]] + (255,))
    return im


for s in range(4):
    SPRITES["boom%d" % s] = burst(16, s, "wylf", 40 + s)      # fel burst
    SPRITES["blast%d" % s] = burst(16, s, "wyor", 50 + s)     # powder blast

# ---------------------------------------------------------------- Tanaris Outlaws
# Characters are built with doll.py: rounded parts at joints, black used only
# for creases, belts, faces and the shadow on the sand, the way the old arcade
# shooters drew their gunslingers. Every one keeps to 3 colors (the chief, 4).

# ---------------------------------------------------------------- the hero
# A dwarf gunslinger seen from behind and above, walking up the screen.
# Cream hat and vest (y), sky-blue shirt and trousers (u), a red neckerchief (r),
# black (k) only for creases, the belt and his shadow.
def hero(aim, step):
    d = Doll(16, 24)
    lean = {"up": 0, "left": -1, "right": 1}[aim]
    # shadow on the sand
    d.ellipse(8, 22.4, 5.6, 1.5, "k")
    # legs and boots
    hipL, hipR = (6.0, 16.0), (10.0, 16.0)
    if step == 0:
        fL, fR = (5.4, 19.6), (10.8, 21.4)
    else:
        fL, fR = (5.2, 21.4), (10.6, 19.6)
    legL = d.limb(hipL, fL, 2.1, "u", 1.7)
    legR = d.limb(hipR, fR, 2.1, "u", 1.7)
    d.ellipse(fL[0], fL[1] + 0.7, 1.7, 1.0, "y")
    d.ellipse(fR[0], fR[1] + 0.7, 1.7, 1.0, "y")
    # seat of the trousers
    seat = d.ellipse(8, 15.6, 4.0, 1.9, "u")
    cx = 8 + 0.6 * lean
    shL, shR = (cx - 3.7, 9.8), (cx + 3.7, 9.8)
    if aim == "up":
        hL, hR = (3.0, 13.4), (13.0, 13.4)
        gL, gR = [(2, 15), (1, 16)], [(13, 15), (14, 16)]
    elif aim == "left":
        # both arms out to the left at shoulder height, guns angled up-left;
        # the far arm reaches across in front of him, so only its hand shows
        hL, hR = (2.2, 8.4), (3.2, 10.6)
        gL = [(1, 7), (0, 6)]
        gR = [(2, 9), (1, 8)]
    else:
        hL, hR = (12.8, 10.6), (13.8, 8.4)
        gL = [(13, 9), (14, 8)]
        gR = [(14, 7), (15, 6)]
    elL = ((shL[0] + hL[0]) / 2 - 0.6, (shL[1] + hL[1]) / 2 + 0.6)
    elR = ((shR[0] + hR[0]) / 2 + 0.6, (shR[1] + hR[1]) / 2 + 0.6)
    if aim != "up":                      # arms held level, elbows only slightly bent
        elL = ((shL[0] + hL[0]) / 2, (shL[1] + hL[1]) / 2 + 0.3)
        elR = ((shR[0] + hR[0]) / 2, (shR[1] + hR[1]) / 2 + 0.3)
    for sh, el, h in ((shL, elL, hL), (shR, elR, hR)):
        d.limb(sh, el, 2.2, "u", 1.9)
        d.limb(el, h, 1.9, "u", 1.5)

    # vest (the back of him), over the tops of the sleeves
    torso = d.ellipse(cx, 11.8, 3.5, 3.7, "y", ang=0.12 * lean)
    d.ellipse(hL[0], hL[1], 1.2, 1.2, "y")
    d.ellipse(hR[0], hR[1], 1.2, 1.2, "y")
    d.dots(gL + gR, "k")
    # hat: a wide brim with the crown in the middle
    hx = 8 + lean
    d.ellipse(cx, 7.9, 3.0, 1.4, "u")          # collar between hat and vest
    brim = d.ellipse(hx, 4.6, 4.9, 2.5, "y")
    d.ellipse(hx, 3.0, 2.5, 1.9, "y")                     # crown
    crown = d.ellipse(hx, 3.2, 2.3, 2.0, None)
    # details: crown crease, the crown's back edge, the brim's back curl
    d.dots([(round(hx) - 1, 1), (round(hx), 2)], "k")
    back = rim(crown, "below")
    d.dots(back, "k")
    curl = {p for p in rim(brim, "below") if abs(p[0] + 0.5 - hx) <= 2.5}
    d.dots(curl, "k")
    # belt, and a seam down the back of the vest
    d.dots(rim(torso, "below") - set(), "k")
    return d.rows()


# ---------------------------------------------------------------- the bandit
# Seen from the front, walking down toward the player: black hat, black mask,
# bare arms (n), green vest and trousers (F).
def bandit(pose, step, kind="vest"):
    d = Doll(16, 24)
    shirt, legs = ("F", "F") if kind == "vest" else ("n", "r")
    d.ellipse(8, 22.4, 5.4, 1.4, "k")
    hipL, hipR = (6.2, 15.6), (9.8, 15.6)
    if step == 0:
        fL, fR = (5.6, 21.2), (10.2, 19.4)
    else:
        fL, fR = (5.8, 19.4), (10.4, 21.2)
    d.limb(hipL, fL, 2.0, legs, 1.6)
    d.limb(hipR, fR, 2.0, legs, 1.6)
    d.ellipse(fL[0], fL[1] + 0.6, 1.7, 1.0, "k")
    d.ellipse(fR[0], fR[1] + 0.6, 1.7, 1.0, "k")
    # bare, beefy arms
    shL, shR = (3.6, 9.6), (12.4, 9.6)
    if pose == "aim" and kind == "vest":
        hL, hR = (11.6, 13.0), (13.0, 13.8)   # both hands out to one side, gun angled at the player
    elif pose == "aim":
        hL, hR = (6.0, 13.6), (10.6, 12.0)    # rifle levelled from the hip
    else:
        sw = 1.0 if step == 0 else -1.0
        hL, hR = (2.6, 13.6 + sw), (13.4, 13.6 - sw)
    for sh, h in ((shL, hL), (shR, hR)):
        el = ((sh[0] + h[0]) / 2 + (-0.7 if sh is shL else 0.7), (sh[1] + h[1]) / 2)
        d.limb(sh, el, 1.9, "n", 1.6)
        d.limb(el, h, 1.6, "n", 1.3)
    torso = d.ellipse(8, 11.8, 3.9, 4.0, shirt)
    d.ellipse(8, 15.2, 3.5, 1.6, legs)
    if kind == "vest":                     # vest opening shows the chest
        d.limb((8, 8.6), (8, 12.6), 1.0, "n", 0.5)
    else:                                  # bare chest: pecs and belly in black linework
        d.dots([(6, 11), (7, 11), (9, 11), (10, 11), (8, 13), (8, 14)], "k")
    if pose == "aim":
        for sh, h in ((shL, hL), (shR, hR)):
            el = ((sh[0] + h[0]) / 2, (sh[1] + h[1]) / 2 + 1.0)
            d.limb(sh, el, 1.9, "n", 1.6)
            d.limb(el, h, 1.6, "n", 1.3)
        if kind == "vest":     # revolver past his hands, barrel angled down at the player
            d.limb((13.4, 14.4), (15.0, 16.6), 0.9, "k")
            d.dots([(12, 14)], "k")
        else:                  # rifle from the hip, out over the sand
            d.limb((11.6, 11.2), (1.4, 19.0), 0.8, "k")
            d.limb((11.6, 11.2), (13.4, 9.8), 1.1, "k")
        d.ellipse(hL[0], hL[1], 1.2, 1.2, "n")
        d.ellipse(hR[0], hR[1], 1.2, 1.2, "n")
    else:
        lx, ly = round(hL[0] - 0.5), round(hL[1] - 0.5)
        rx, ry = round(hR[0] - 0.5), round(hR[1] - 0.5)
        if kind == "vest":     # a revolver in each hand, barrels down the street
            for gx, side in ((lx, -1), (rx, 1)):
                gy = ly if side < 0 else ry
                d.dots([(gx, gy + 1), (gx + side, gy + 1), (gx, gy + 2), (gx + side, gy + 2), (gx + side, gy + 3), (gx + side, gy + 4)], "k")
        else:                  # a rifle carried across the body, stock low, barrel up
            d.limb((2.6, 18.4), (14.0, 4.6), 0.8, "k")
    d.dots(rim(torso, "below"), "k")
    if kind == "brute" and pose != "aim":
        d.limb((2.6, 18.4), (14.0, 4.6), 0.8, "k")
        d.ellipse(hR[0], hR[1], 1.2, 1.2, "n")
    if pose == "aim" and kind == "brute":
        d.limb((11.6, 11.2), (1.4, 19.0), 0.8, "k")
        d.ellipse(hL[0], hL[1], 1.2, 1.2, "n")
        d.ellipse(hR[0], hR[1], 1.2, 1.2, "n")
    # head
    head = d.ellipse(8, 6.0, 2.7, 2.8, "n")
    d.dots({p for p in head if p[1] >= 7}, "k")                     # bandana over the face
    d.dots([(6, 5), (9, 5)], "k")                                   # eyes
    if kind == "vest":                     # hat
        d.ellipse(8, 3.8, 5.4, 1.5, "k")
        d.ellipse(8, 2.4, 2.8, 2.0, "k")
    else:                                  # shaggy black hair, no hat
        d.ellipse(8, 3.9, 3.3, 2.4, "k")
        d.dots([(5, 6), (11, 6), (5, 5), (11, 5)], "k")
    return d.rows()


# ---------------------------------------------------------------- goblin bomber
# Green skin (f), leather vest (b), black detail; a lit bomb held overhead.
def goblin(step):
    d = Doll(16, 22)
    d.ellipse(8, 20.6, 4.8, 1.3, "k")
    if step == 0:
        fL, fR = (6.0, 19.6), (10.2, 18.2)
    else:
        fL, fR = (5.8, 18.2), (10.0, 19.6)
    d.limb((6.6, 15.0), fL, 1.6, "f", 1.3)
    d.limb((9.4, 15.0), fR, 1.6, "f", 1.3)
    d.ellipse(fL[0], fL[1] + 0.4, 1.4, 0.9, "k")
    d.ellipse(fR[0], fR[1] + 0.4, 1.4, 0.9, "k")
    # skinny arms: left hangs, right holds the bomb up
    d.limb((5.0, 11.4), (3.4, 15.0 + (0.6 if step else -0.4)), 1.2, "f", 1.0)
    d.limb((11.0, 11.0), (12.6, 7.4), 1.2, "f", 1.0)
    d.limb((12.6, 7.4), (12.2, 4.4), 1.0, "f", 0.9)
    torso = d.ellipse(8, 12.8, 3.2, 3.3, "b")
    d.dots(rim(torso, "below"), "k")
    d.dots([(8, 11), (8, 12)], "k")
    # big head, long ears, wide grin
    head = d.ellipse(8, 7.4, 3.1, 2.7, "f")
    d.limb((5.4, 6.8), (1.6, 5.0), 1.0, "f", 0.4)
    d.limb((10.6, 6.8), (14.4, 5.0), 1.0, "f", 0.4)
    d.dots([(6, 7), (9, 7), (6, 9), (7, 9), (8, 9), (9, 9)], "k")
    # the bomb, fuse lit
    d.ellipse(12.2, 2.6, 1.9, 1.9, "k")
    d.dots([(13, 0)], "b")
    return d.rows()


# ---------------------------------------------------------------- window rifleman
# Leaning out over the sill, rifle angled down at the street.
def sniper():
    d = Doll(16, 14)
    d.limb((2.5, 9.5), (6.0, 6.6), 1.5, "n", 1.3)          # left arm on the stock
    d.limb((13.5, 9.5), (10.6, 7.6), 1.5, "n", 1.3)        # right arm under the barrel
    d.ellipse(8, 9.0, 4.4, 2.2, "F")                        # shoulders
    head = d.ellipse(8, 5.0, 2.5, 2.5, "n")
    d.dots({p for p in head if p[1] >= 6}, "k")
    d.dots([(6, 4), (9, 4)], "k")
    d.ellipse(8, 2.8, 4.6, 1.3, "k")
    d.ellipse(8, 1.6, 2.4, 1.5, "k")
    d.limb((3.0, 7.0), (11.6, 12.4), 0.8, "k")              # rifle, stock at the shoulder
    d.dots([(12, 12), (12, 13), (11, 13)], "k")             # muzzle
    return d.rows()


# ---------------------------------------------------------------- ogre chief
# A huge ogre, purple hide (p), brown leathers (d), white tusks (w), black detail.
def chief():
    d = Doll(32, 34)
    d.ellipse(16, 32.2, 11, 1.8, "k")
    d.limb((12.0, 24.0), (10.4, 30.6), 3.4, "d", 3.0)
    d.limb((20.0, 24.0), (21.6, 30.6), 3.4, "d", 3.0)
    d.ellipse(10.2, 31.0, 3.2, 1.6, "k")
    d.ellipse(21.8, 31.0, 3.2, 1.6, "k")
    # massive arms, fists low, a club in the right hand
    d.limb((7.4, 13.4), (4.6, 19.6), 2.6, "p", 2.3)
    d.limb((4.6, 19.6), (5.0, 24.6), 2.3, "p", 2.4)
    d.limb((24.6, 13.4), (27.4, 19.6), 2.6, "p", 2.3)
    d.limb((27.4, 19.6), (27.0, 24.6), 2.3, "p", 2.4)
    d.limb((25.4, 21.0), (27.2, 24.6), 1.4, "d", 1.2)       # blunderbuss stock behind his fist
    d.limb((27.2, 24.6), (29.6, 30.0), 1.0, "k")            # barrel
    d.ellipse(30.0, 31.0, 1.9, 1.4, "k")                    # flared muzzle
    d.ellipse(27.0, 24.6, 2.0, 1.8, "p")                    # fist
    d.dots([(4, 26), (5, 26), (6, 25)], "k")                # knuckles
    belly = d.ellipse(16, 18.6, 8.0, 7.6, "p")
    d.ellipse(16, 24.0, 7.8, 2.6, "d")                      # loincloth / belt
    d.dots(rim(belly, "below") & {(x, y) for x in range(32) for y in range(20, 30)}, "k")
    d.dots([(13, 18), (19, 18), (16, 20), (16, 21)], "k")   # belly folds and navel
    d.limb((9.0, 12.4), (12.0, 12.0), 1.0, "d")             # shoulder strap
    d.limb((12.0, 12.0), (24.0, 22.0), 1.0, "d")
    # small head sunk into the shoulders, heavy brow, tusks
    d.ellipse(8.4, 12.6, 3.0, 2.6, "p")
    d.ellipse(23.6, 12.6, 3.0, 2.6, "p")
    head = d.ellipse(16, 8.0, 5.0, 4.6, "p")
    d.dots([(13, 7), (14, 7), (18, 7), (19, 7)], "k")      # brow
    d.dots([(13, 8), (19, 8)], "w")                         # eyes
    d.dots([(13, 11), (14, 11), (15, 11), (16, 11), (17, 11), (18, 11), (19, 11)], "k")
    d.dots([(13, 10), (19, 10), (13, 9), (19, 9)], "w")     # tusks
    d.ellipse(16, 3.6, 3.6, 1.6, "d")                       # topknot band
    d.ellipse(16, 1.8, 1.6, 1.6, "k")
    return d.rows()




# ---------------------------------------------------------------- the horse
# The rifleman on horseback, seen from behind like on foot. From back here
# the horse is its round white rump (w, shaded g), a black tail hanging down
# the middle and its hind legs kicking below; its head is hidden in front of
# him. He sits up top with his legs over its sides. 5 colors: the rider and
# the horse, two sprites on the NES.
def rider(aim, step):
    d = Doll(20, 32)
    lean = {"up": 0, "left": -1, "right": 1}[aim]
    d.ellipse(10, 30.6, 5.6, 1.3, "k")
    # hind legs: one reaches while the other pushes off
    lift = (0, 2.0) if step == 0 else (2.0, 0)
    for x0, x1, up in ((6.8, 6.2, lift[0]), (13.2, 13.8, lift[1])):
        leg = d.limb((x0, 22.6), (x1, 29.0 - up), 1.7, "w", 1.2)
        d.dots(rim(leg, "right") if x0 > 10 else rim(leg, "left"), "g")
        d.ellipse(x1, 29.4 - up, 1.3, 0.9, "k")                         # hoof
    rump = d.ellipse(10, 19.4, 7.2, 5.4, "w")
    d.dots(rim(rump, "below") | rim(rump, "left") | rim(rump, "right"), "g")
    # the tail swishes from side to side
    sw = 0.9 if step == 0 else -0.9
    d.limb((10, 15.4), (10 + sw * 0.5, 18.4), 1.1, "k", 2.4)                # the dock of the tail
    d.ellipse(10 + sw * 0.6, 21.0, 3.0, 3.2, "k")                           # full, bushy
    d.limb((10 + sw * 0.6, 22.0), (10 - sw * 0.4, 27.6), 2.4, "k", 1.2)    # hanging down between the legs
    # the rider: legs over the horse's sides, boots in the stirrups
    d.limb((6.8, 12.6), (4.2, 15.4), 1.7, "u", 1.4)
    d.limb((13.2, 12.6), (15.8, 15.4), 1.7, "u", 1.4)
    cx = 10 + 0.5 * lean
    shL, shR = (cx - 3.3, 7.8), (cx + 3.3, 7.8)
    if aim == "up":
        hL, hR = (3.4, 10.6), (16.6, 10.6)        # guns out at his sides
        gL, gR = [(2, 12), (2, 13)], [(17, 12), (17, 13)]
    elif aim == "left":
        hL, hR = (2.2, 6.4), (3.2, 8.6)           # both guns out to the left, angled up
        gL, gR = [(1, 5), (0, 4)], [(2, 7), (1, 6)]
    else:
        hL, hR = (16.8, 8.6), (17.8, 6.4)
        gL, gR = [(17, 7), (18, 6)], [(18, 5), (19, 4)]
    for sh, h in ((shL, hL), (shR, hR)):
        el = ((sh[0] + h[0]) / 2, (sh[1] + h[1]) / 2 + 0.4)
        d.limb(sh, el, 1.9, "u", 1.6)
        d.limb(el, h, 1.6, "u", 1.3)
    vest = d.ellipse(cx, 9.6, 3.4, 3.0, "y")
    d.dots(rim(vest, "below"), "k")
    d.ellipse(cx, 13.0, 3.6, 1.2, "u")                                   # seat, on the saddle
    d.ellipse(hL[0], hL[1], 1.1, 1.1, "y")
    d.ellipse(hR[0], hR[1], 1.1, 1.1, "y")
    d.dots(gL + gR, "k")
    hx = 10 + lean
    d.ellipse(cx, 6.0, 2.6, 1.2, "u")                                    # collar
    brim = d.ellipse(hx, 3.4, 4.6, 2.4, "y")
    d.ellipse(hx, 2.2, 2.4, 1.8, "y")
    crown = d.ellipse(hx, 2.7, 2.2, 1.6, None)
    d.dots(rim(crown, "below"), "k")
    d.dots([(round(hx) - 1, 1)], "k")
    return d.rows()


# the horse pick-up: a white horse's head with a grey mane
def horse_icon():
    d = Doll(16, 16)
    d.limb((6.5, 13.5), (8.0, 6.5), 3.0, "w", 2.6)        # neck
    head = d.limb((8.0, 5.6), (13.2, 9.6), 2.4, "w", 1.7)  # head, nose down to the right
    d.limb((5.6, 3.6), (4.2, 13.4), 1.2, "g", 1.4)         # mane
    d.dots([(7, 1), (8, 2), (9, 2)], "g")                  # ears
    d.dots([(9, 5), (13, 10), (12, 10)], "k")              # eye, nostril
    d.dots(rim(head, "below") & {(x, y) for x in range(10, 16) for y in range(8, 13)}, "k")
    return d.rows()

# the hidden wanted poster, as it lies on the street
WANTED_ICON = [
    "OOOOOOOOOOOO",
    "OyyyyyyyyyyO",
    "OykykykykyyO",
    "OyyyyyyyyyyO",
    "OyyyOOOOyyyO",
    "OyyOkOOkOyyO",
    "OyyOOOOOOyyO",
    "OyyyOkkOyyyO",
    "OyyyyOOyyyyO",
    "OyyyyyyyyyyO",
    "OykkykkkykyO",
    "OyyyyyyyyyyO",
    "OykykkykkyyO",
    "OOOOOOOOOOOO",
]

for aim, tag in (("up", "U"), ("left", "L"), ("right", "R")):
    for step in (0, 1):
        SPRITES["out_hero%s%d" % (tag, step)] = grid(hero(aim, step), 3, "hero" + tag)
for kind, tag in (("vest", "bandit"), ("brute", "brute")):
    SPRITES["out_%s0" % tag] = grid(bandit("walk", 0, kind), 3, tag)
    SPRITES["out_%s1" % tag] = grid(bandit("walk", 1, kind), 3, tag)
    SPRITES["out_%saim" % tag] = grid(bandit("aim", 0, kind), 3, tag + "aim")
for aim, tag in (("up", "U"), ("left", "L"), ("right", "R")):
    for step in (0, 1):
        SPRITES["out_ride%s%d" % (tag, step)] = grid(rider(aim, step), 5, "ride" + tag)
SPRITES["out_horse"] = grid(horse_icon(), 3, "horse")
SPRITES["out_wanted"] = grid(WANTED_ICON, 3, "wanted")
SPRITES["out_goblin0"] = grid(goblin(0), 3, "goblin0")
SPRITES["out_goblin1"] = grid(goblin(1), 3, "goblin1")
SPRITES["out_bomb"] = grid(["..yo..", ".kkkk.", "kkykkk", "kkkkkk", "kkkkkk", ".kkkk."], 3, "bomb")
SPRITES["out_sniper"] = grid(sniper(), 3, "sniper")

# Each place's outlaws are the same figures in its own colors, so they belong
# there and stand out on its ground. Sprite names get the place's number:
# out_bandit0_2 is a bandit in Thousand Needles. (n skin, F vest and trousers,
# r the brute's trousers; the swap is one colour for another, so every sprite
# keeps to its 3 colours.)
OUTLAW_COLORS = {
    2: {"F": "R", "r": "B"},                       # canyon raiders: dark red, brown
    3: {"F": "U", "r": "v"},                       # the docks' pirate crew: sailor blue, navy
    4: {"n": "l", "F": "P", "r": "G"},             # by night, the dead walk: pale green, purple, grey
    5: {"n": "f", "F": "r", "r": "R"},             # the fort's goblin soldiers: green, red uniforms
}
def recolor(rows, swap):
    return ["".join(swap.get(ch, ch) for ch in r) for r in rows]
for place, swap in OUTLAW_COLORS.items():
    for kind, tag in (("vest", "bandit"), ("brute", "brute")):
        for name, pose, step in (("0", "walk", 0), ("1", "walk", 1), ("aim", "aim", 0)):
            SPRITES["out_%s%s_%d" % (tag, name, place)] = grid(recolor(bandit(pose, step, kind), swap), 3, tag + name)
    SPRITES["out_sniper_%d" % place] = grid(recolor(sniper(), swap), 3, "sniper")
CHIEF = chief()
SPRITES["out_chief"] = grid(CHIEF, 4, "chief")
SPRITES["out_chiefhit"] = grid(["".join("w" if ch != "." else "." for ch in r) for r in CHIEF], 1, "chiefhit")

SPRITES["out_shot"] = grid([".n.", "nwn", ".n."], 2, "shot")
# enemy bullets: a hot orange slug with a black rim, big enough to see on the sand
SPRITES["out_eshot"] = grid([".kkk.", "kooyk", "kooyk", "kooOk", ".kkk."], 4, "eshot")
# a boss's thrown axe, spinning (two frames), and a cannonball
SPRITES["out_axe0"] = grid([".kk....", "kggk...", "kgggkk.", ".kkbbbk", "...kbk.", "....k..", "......."], 4, "axe0")
SPRITES["out_axe1"] = grid(["....k..", "...kbk.", ".kkbbbk", "kgggkk.", "kggk...", ".kk....", "......."], 4, "axe1")
SPRITES["out_cannonball"] = grid(["..kkkk..", ".kqqqqk.", "kqgqqqqk", "kqqqqqqk", "kqqqqqqk", "kqqqqqqk", ".kqqqqk.", "..kkkk.."], 3, "cannonball")
SPRITES["out_barrel"] = grid([
    "...kkkkkkkk...",
    "..kbbbbbbbbk..",
    ".kkkkkkkkkkkk.",
    ".kbbdbbbbdbbk.",
    ".kbbdbbbbdbbk.",
    ".kbbdbbbbdbbk.",
    ".kkkkkkkkkkkk.",
    ".kbbdbbbbdbbk.",
    ".kbbdbbbbdbbk.",
    ".kbbdbbbbdbbk.",
    ".kkkkkkkkkkkk.",
    "..kbbbbbbbbk..",
    "...kkkkkkkk...",
], 3, "barrel")
SPRITES["out_boots"] = grid([
    "...kkk......", "...kbk......", "...kbk......", "...kbk.kkk..",
    "...kbk.kbk..", "..kbbk.kbk..", "kkbbbk.kbk..", "kdddkk.kbk..",
    ".kkkk..kbbkk", "......kbbbbk", "......kddddk", ".......kkkk.",
], 3, "boots")
# bullets: shots fly faster
SPRITES["out_bullets"] = grid([
    ".k...k...k..",
    "kyk.kyk.kyk.",
    "kyk.kyk.kyk.",
    "kbk.kbk.kbk.",
    "kbk.kbk.kbk.",
    "kbk.kbk.kbk.",
    "kkk.kkk.kkk.",
], 3, "bullets")
SPRITES["out_mug"] = grid([
    "..kkkkkkk...", ".kwwwwwwwk..", ".kyyyyyyk...", ".kyyyyyykkk.",
    ".kyyyyyyk.k.", ".kyyyyyyk.k.", ".kyyyyyykkk.", ".kyyyyyyk...",
    "..kkkkkk....",
], 3, "mug")
# the rifle: shots carry further
SPRITES["out_rifle"] = grid([
    "kkkkkkkkkkk.....",
    "kggggggggggkbbk.",
    ".kkkkkkkkkkbbbbk",
    "..........kbbbbk",
    "...........kkkk.",
], 3, "rifle")
SPRITES["life_out"] = grid(["..kkk..", ".kgggk.", "kkkkkkk", "koooook", "koooook", ".kkkkk."], 3, "life_out")

# the dirt street: one brown with dark pebbles, like the old cartridges

# Gritty ground, like the old shooters' dirt: about a sixth of it pebbles and
# pits. A pebble is a light pixel with its shadow below and to the right, so
# the ground reads as bumpy rather than flat paint.
def grit(seed, base, dark, light):
    rnd = random.Random(seed)
    im = Image.new("RGBA", (16, 16), PAL[base] + (255,))
    px = im.load()
    D, L = PAL[dark] + (255,), PAL[light] + (255,)
    for _ in range(9):                                     # pebbles: light top, dark shadow
        x, y = rnd.randrange(16), rnd.randrange(16)
        px[x, y] = L
        px[(x + 1) % 16, y] = D if rnd.random() < 0.5 else L
        px[x, (y + 1) % 16] = D
        px[(x + 1) % 16, (y + 1) % 16] = D
    for _ in range(4):                                     # pits and grit
        px[rnd.randrange(16), rnd.randrange(16)] = D
    for _ in range(2):                                     # a short crack or rut
        x, y = rnd.randrange(16), rnd.randrange(16)
        for dx in range(rnd.choice((2, 3))):
            px[(x + dx) % 16, y] = D
    return im

def dirt(seed):
    rnd = random.Random(seed)
    im = Image.new("RGBA", (16, 16), PAL["O"] + (255,))
    px = im.load()
    for _ in range(3):
        x, y = rnd.randrange(16), rnd.randrange(16)
        for dx in range(rnd.choice((2, 2, 3))):
            px[(x + dx) % 16, y] = PAL["k"] + (255,)
    for _ in range(4):
        px[rnd.randrange(16), rnd.randrange(16)] = PAL["d"] + (255,)
    return im
SPRITES["out_dirt0"] = grit(7, "O", "d", "o")
SPRITES["out_dirt1"] = grit(8, "O", "d", "o")

# Town buildings, seen from above at an angle like the old arcade shooters.
# From the far side to the street: a roof with a ridge (the west slope in light,
# the east in shade) or a flat roof with a parapet; the eave; the wall facing
# the street, with siding, framed windows and a door under an awning; a
# boardwalk porch with a railing, posts and things left on it; stairs down to
# the street; and a black shadow on the dirt. Drawn facing right (street on
# the right); the addon mirrors them for the far side of the street.
TOWN = {
    # kind: roof style, roof colors (outline, dark, mid, light), wall colors (shade, wall, siding, trim)
    "store": ("ridge", "kvUu", "gwgU"),
    "saloon": ("ridge", "kRrs", "snsR"),
    "adobe": ("flat", "kdOo", "oyoO"),
    "bank": ("flat", "kqGg", "gwgq"),
    # the docks: weathered sheds and warehouses
    "shack": ("ridge", "kqGg", "Bbdb"),
    "warehouse": ("flat", "kvUG", "GgGq"),
    # the town by night: the same buildings in the dark, lamps lit inside
    "nstore": ("ridge", "kvvU", "qGqv"),
    "nsaloon": ("ridge", "kRRr", "BdBR"),
    "nadobe": ("flat", "kBdO", "dOdB"),
    "nbank": ("flat", "kkqG", "qGqk"),
}

def building(kind, h, v):
    style, roof, wall = TOWN[kind]
    rnd = random.Random(hash((kind, h, v)) & 0xffff)
    P = lambda c: PAL[c] + (255,)
    rk, rd, rm, rl = (P(c) for c in roof)
    lit = kind.startswith("n")                         # night: lamplight in the windows
    ws, wm, wl, wt = (P(c) for c in wall)
    k, b, d, B, y = P("k"), P("b"), P("d"), P("B"), P("y")
    W = 72
    im = Image.new("RGBA", (W, h), (0, 0, 0, 0))
    px = im.load()
    def rect(x0, y0, x1, y1, c):
        for yy in range(max(0, y0), min(h, y1 + 1)):
            for xx in range(max(0, x0), min(W, x1 + 1)):
                px[xx, yy] = c

    # the roof, x 0..35
    for yy in range(h):
        for xx in range(36):
            if style == "ridge":
                west = xx < 18
                c = rm if west else rd
                row = yy % 5
                if row == 0:
                    c = rd if west else rk
                elif row == 2 and (xx + (yy // 5) * 3) % 6 == 1:
                    c = rl if west else rm
                if xx == 18:
                    c = rl                             # the ridge cap
            else:
                edge = xx < 3 or xx > 32 or yy < 3 or yy > h - 4
                c = rl if edge else rm
                if not edge and rnd.random() < 0.05:
                    c = rd                             # tar spots
                if (xx == 3 or yy == 3) and not edge:
                    c = rd                             # the parapet's inner shadow
            px[xx, yy] = c
    for yy in range(h):
        px[0, yy] = rk
        px[35, yy] = rk
    # something on the roof: a chimney, a water barrel or a skylight
    top = rnd.randrange(10, max(11, h - 30))
    if style == "ridge" and v == 0:
        rect(22, top, 28, top + 7, k); rect(23, top + 1, 27, top + 5, P("R")); rect(23, top + 1, 27, top + 1, P("s"))
        rect(29, top + 2, 30, top + 8, k)              # its shadow
    elif style == "ridge":
        rect(5, top, 12, top + 5, k); rect(6, top + 1, 11, top + 4, P("u"))   # a skylight
        px[7, top + 2] = P("w")
    else:
        cx, cy = 18, top + 7                            # a water barrel on its stand
        for yy in range(cy - 7, cy + 8):
            for xx in range(cx - 7, cx + 8):
                dd = (xx - cx) ** 2 + (yy - cy) ** 2
                if dd <= 49:
                    px[xx, yy] = k if dd > 36 else (b if (xx + yy) % 4 else d)
        rect(cx + 7, cy - 4, cx + 8, cy + 8, k)

    # the eave, x 36..37
    for yy in range(h):
        px[36, yy] = k
        px[37, yy] = rd

    # the wall facing the street, x 38..49: siding with framed windows and a door
    for yy in range(h):
        for xx in range(38, 50):
            c = wm
            if style == "ridge" and yy % 3 == 0:
                c = wl                                 # board siding
            if xx == 38:
                c = ws
            if xx == 49:
                c = k
            px[xx, yy] = c
    door = h // 2
    spots = []
    windows = [yy for yy in range(10, h - 14, 26) if abs(yy + 6 - door) > 14]
    for wy in windows:
        rect(40, wy, 47, wy + 11, wt)                 # frame
        rect(41, wy + 1, 46, wy + 10, P("y") if lit else k)   # glass (lit at night)
        px[42, wy + 2] = P("o") if lit else P("w")    # a glint
        rect(41, wy + 5, 46, wy + 5, wt)              # the sash
        spots.append(wy + 6)
    # the door, under a striped awning
    rect(39, door - 7, 48, door + 7, k)
    if kind.endswith("saloon"):
        rect(40, door - 4, 47, door + 4, b)            # swinging doors
        rect(40, door, 47, door, k)
    else:
        rect(40, door - 6, 47, door + 6, B)
        px[46, door] = y                               # the knob
    for yy in range(door - 9, door + 10):
        for xx in range(44, 50):
            if xx > 48 - (abs(yy - door) > 8):
                continue
        px[49, yy] = k
    for yy in range(door - 10, door + 11):            # awning over the door, out onto the porch
        for xx in range(48, 53):
            px[xx, yy] = (wt if (yy // 2) % 2 else P("w")) if 0 < xx - 47 < 5 else k

    # the boardwalk porch, x 50..61, with a railing and posts
    for yy in range(h):
        for xx in range(50, 62):
            c = d if yy % 3 == 0 else b
            if xx in (50, 51) and not (door - 10 <= yy <= door + 10):
                c = B                                  # shadow under the eave
            px[xx, yy] = c
        rail = not (door - 6 <= yy <= door + 6)
        px[60, yy] = (k if yy % 2 else b) if rail else px[60, yy]   # balusters
        px[61, yy] = k if rail else px[61, yy]
    for yy in range(4, h - 3, 16):
        if not (door - 8 <= yy <= door + 8):
            rect(60, yy, 62, yy + 2, k); px[61, yy + 1] = y          # posts with caps
    # things left on the porch: a barrel or two, a crate
    for i in range(2 + v):
        py = rnd.randrange(4, h - 12)
        if abs(py - door) < 16:
            continue
        if rnd.random() < 0.5:                         # a small barrel
            rect(52, py, 58, py + 7, k); rect(53, py + 1, 57, py + 6, b)
            rect(53, py + 2, 57, py + 2, k); rect(53, py + 5, 57, py + 5, k)
        else:                                          # a crate
            rect(52, py, 58, py + 6, k); rect(53, py + 1, 57, py + 5, P("o"))
            for t in range(5):
                px[53 + t, py + 1 + t] = d

    # stairs down to the street, x 62..69, with side rails
    for yy in range(door - 6, door + 7):
        for xx in range(62, 70):
            c = b if (xx - 62) % 2 == 0 else d
            if yy in (door - 6, door + 6):
                c = k                                  # the stringers
            px[xx, yy] = c
    for xx in range(62, 71):
        if door + 7 < h:
            px[xx, door + 7] = k                        # their shadow

    # the black shadow on the dirt, x 64..67
    for yy in range(h):
        if door - 6 <= yy <= door + 7:
            continue
        for xx in range(62, 68):
            if xx == 62 or xx == 63:
                px[xx, yy] = k                          # the porch edge
            elif xx == 64 or (xx == 65 and yy % 2 == 0) or (xx == 66 and yy % 4 == 0):
                px[xx, yy] = k
    # outline the ends so neighbours read as separate buildings
    for xx in range(64):
        px[xx, 0] = k
        px[xx, h - 1] = k
    return im, spots, door


# ---------------------------------------------------------------- buildings at an angle
# The old Western shooters look down on their towns at an angle from the
# street, not straight down: a building shows its roof, the tall wall facing
# the street (two storeys, with windows and a door), and the front wall at
# its south end, and anything with height leans the same way (porch posts,
# awnings). Each building here is a box projected that way: a point at height
# z is drawn A*z to the left (toward the screen's edge) and B*z up.
ANGLE_A, ANGLE_B = 0.75, 0.8
STOREYS = 40                   # wall height in pixels of height
FACE_X = 58                    # where the street-side wall meets the ground

def building3q(kind, D, v):
    style, roof, wall = TOWN[kind]
    rnd = random.Random(hash((kind, D, v)) & 0xffff)
    P = lambda c: PAL[c] + (255,)
    rk, rd, rm, rl = (P(c) for c in roof)
    ws, wm, wl, wt = (P(c) for c in wall)
    k, b, d, B, y = P("k"), P("b"), P("d"), P("B"), P("y")
    lit = kind.startswith("n")
    A, Bv, Hh, Fx = ANGLE_A, ANGLE_B, STOREYS, FACE_X
    aH, bH = int(A * Hh), int(Bv * Hh)
    W = 80
    top = bH                                   # rows the roof rises above the footprint
    im = Image.new("RGBA", (W, D + top), (0, 0, 0, 0))
    px = im.load()
    Hs = D + top
    def put(x, r, c):
        if 0 <= x < W and 0 <= r < Hs: px[x, r] = c
    yN, yS = top, top + D                      # the footprint's north and south rows

    # the porch at street level, x Fx..Fx+11: boards, then barrels and crates on it
    door = top + D // 2
    for r in range(yN, yS):
        for x in range(Fx, Fx + 12):
            put(x, r, d if (r - yN) % 3 == 0 else b)
        put(Fx + 11, r, k)
    for i in range(1 + v):
        py = rnd.randrange(yN + 6, yS - 14)
        if abs(py - door) < 16: continue
        for r in range(py, py + 9):            # a barrel, standing: hoops and a lit side
            for x in range(Fx + 3, Fx + 9):
                c = b if x < Fx + 7 else d
                if r in (py, py + 8) or x in (Fx + 3, Fx + 8): c = k
                if r in (py + 2, py + 6): c = k
                put(x, r, c)
        for x in range(Fx + 4, Fx + 8): put(x, py + 1, y)
    # stairs down from the door to the street
    for r in range(door - 6, door + 7):
        for x in range(Fx + 12, Fx + 20):
            put(x, r, k if r in (door - 6, door + 6) else (b if (x - Fx) % 2 == 0 else d))

    # the south wall: a band below the roof's south edge, its right end slanting
    for r in range(yS - bH, yS):
        z = (yS - r) / Bv
        xmax = Fx - A * z
        for x in range(0, int(xmax) + 1):
            c = ws
            if (yS - r) % 4 == 0: c = wl if style == "ridge" else ws
            put(x, r, c)
        put(int(xmax), r, k)
    for x in range(0, Fx + 1): put(x, yS - 1, k)          # where it meets the ground
    # windows on the south wall
    for wx in range(6, Fx - aH - 4, 14):
        for r in range(yS - bH + 6, yS - bH + 12):
            for x in range(wx, wx + 6):
                put(x, r, (y if lit else k) if x not in (wx, wx + 5) and r not in (yS - bH + 6, yS - bH + 11) else wt)

    # the street-side wall: a slanted panel, two storeys
    spots = []
    for x in range(Fx - aH, Fx + 1):
        z = (Fx - x) / A
        r0, r1 = int(yN - Bv * z), int(yS - Bv * z)
        for r in range(r0, r1):
            c = wm
            if style == "ridge" and x % 3 == 0: c = wl         # board siding
            put(x, r, c)
        put(x, r0, k)
        put(x, r1 - 1, k if x == Fx else ws)
    for r in range(yN, yS): put(Fx, r, k)                   # the wall's foot
    # windows: a row on each storey, and the door on the ground floor
    def panel(y0, y1, z0, z1, fill, frame):
        for x in range(int(Fx - A * z1), int(Fx - A * z0) + 1):
            z = (Fx - x) / A
            for r in range(int(y0 - Bv * z), int(y1 - Bv * z)):
                edge = x in (int(Fx - A * z1), int(Fx - A * z0)) or r in (int(y0 - Bv * z), int(y1 - Bv * z) - 1)
                put(x, r, frame if edge else fill)
    glass = y if lit else k
    for wy in range(yN + 8, yS - 12, 22):
        if abs(wy + 5 - door) > 12:
            panel(wy, wy + 11, 4, 14, glass, wt)                # ground floor
        panel(wy, wy + 11, 24, 34, glass, wt)                   # upper floor
        spots.append(wy + 5 - int(Bv * 29) - top)               # where a rifleman leans out
    panel(door - 7, door + 7, 0, 15, B if not kind.endswith("saloon") else b, k)
    # the roof, raised by the wall's height and drawn over everything behind
    rx1 = Fx - aH
    for r in range(0, D):
        for x in range(0, rx1):
            if style == "ridge":
                west = x < rx1 // 2
                c = rm if west else rd
                if r % 5 == 0: c = rd if west else rk
                elif r % 5 == 2 and (x + (r // 5) * 3) % 6 == 1: c = rl if west else rm
                if x == rx1 // 2: c = rl
            else:
                edge = x < 3 or x > rx1 - 4 or r < 3 or r > D - 4
                c = rl if edge else rm
                if not edge and rnd.random() < 0.05: c = rd
            put(x, r, c)
        put(rx1, r, k)
    for x in range(0, rx1 + 1):
        put(x, 0, k); put(x, D - 1, k)
    # the awning over the porch: at a height of 14, so it leans up and left
    za = 14
    for r in range(yN, yS):
        for x in range(Fx + 1, Fx + 12):
            rr = int(r - Bv * za); xx = int(x - A * za)
            c = wt if ((r // 2) % 2) else P("w")
            if x == Fx + 11: c = k                            # its front edge
            put(xx, rr, c)
    for r in range(yN, yS, 16):                              # posts, leaning with the height
        for z in range(0, za + 1):
            put(int(Fx + 10 - A * z), int(r - Bv * z), k)
    # the shadow it throws onto the street
    for r in range(yN, yS):
        for x in range(Fx + 20, Fx + 22):
            if (x + r) % 2 == 0 and not (door - 6 <= r <= door + 6): put(x, r, k)
    return im, spots, top

BUILDINGS = {}
for kind, heights in (("store", (112, 96)), ("saloon", (104, 112)), ("adobe", (80, 88)), ("bank", (96, 80)),
                      ("shack", (88, 96)), ("warehouse", (112, 104)),
                      ("nstore", (112, 96)), ("nsaloon", (104, 112)), ("nadobe", (80, 88)), ("nbank", (96, 80))):
    for v, h in enumerate(heights):
        im, spots, top = building3q(kind, h, v)
        name = "%s%d" % (kind, v)
        SPRITES["out_bld_" + name] = im
        BUILDINGS[name] = (h, spots, top, int(FACE_X - ANGLE_A * 29))

# street props along the edges of the street (scenery: shots and walkers pass them)
SPRITES["out_hitch"] = grid([
    "kk............kk",
    "kbkkkkkkkkkkkkbk",
    "kbbbbbbbbbbbbbbk",
    "kbkkkkkkkkkkkkbk",
    "kbk..........kbk",
    "kbk..........kbk",
    "kbk..........kbk",
    "kkk..........kkk",
], 2, "hitch")
SPRITES["out_trough"] = grid([
    ".kkkkkkkkkkkkkk.",
    "kbbbbbbbbbbbbbbk",
    "kbkkkkkkkkkkkkbk",
    "kbkuuuuuuuuuukbk",
    "kbkuwuuuuuuuukbk",
    "kbkuuuuuuuuuukbk",
    "kbkkkkkkkkkkkkbk",
    "kbbbbbbbbbbbbbbk",
    ".kkkkkkkkkkkkkk.",
], 4, "trough")
SPRITES["out_crates"] = grid([
    "kkkkkkkkk.......",
    "kooooooodk......",
    "kodoooodok......",
    "koodoodook......",
    "kooodoooo kkkkkk".replace(" ", "k"),
    "koodoodookoooodk",
    "kodoooodokodoodk",
    "kdooooooodkoddok",
    "kkkkkkkkkkkddook",
    ".........kodoodk",
    ".........kkkkkkk",
], 3, "crates")
SPRITES["out_barrels"] = grid([
    "..kkkkkk........",
    ".kbbbbbbk.......",
    ".kkkkkkkk.......",
    ".kbdbbdbk.kkkkk.",
    ".kbdbbdbkkbbbbbk",
    ".kkkkkkkkkkkkkkk",
    ".kbdbbdbkkbdbdbk",
    ".kbbbbbbkkbdbdbk",
    "..kkkkkk.kkkkkkk",
    ".........kbbbbbk",
    "..........kkkkk.",
], 3, "barrels")
SPRITES["out_wheel"] = grid([
    "...kkkkk...",
    "..kbbkbbk..",
    ".kbk.k.kbk.",
    "kbk..k..kbk",
    "kb.k.k.k.bk",
    "kkkkkbkkkkk",
    "kb.k.k.k.bk",
    "kbk..k..kbk",
    ".kbk.k.kbk.",
    "..kbbkbbk..",
    "...kkkkk...",
], 2, "wheel")
SPRITES["out_signpost"] = grid([
    "kkkkkkkkk.",
    "kyyyyyyyk.",
    "kykkykkyk.",
    "kyyyyyyyk.",
    "kkkkbkkkk.",
    "....bk....",
    "....bk....",
    "....bk....",
    "....bk....",
    "...kkkk...",
], 3, "signpost")
SPRITES["out_tumble0"] = grid([
    "..kbbbk...",
    ".bk.b.kb..",
    "kb.bkb.bk.",
    "b.kb.bk.b.",
    "bkb.k.bkb.",
    "b.kb.bk.b.",
    "kb.bkb.bk.",
    ".bk.b.kb..",
    "..kbbbk...",
], 2, "tumble0")
SPRITES["out_tumble1"] = grid([
    "..bkbkb...",
    ".kb.k.bk..",
    "bk.kbk.kb.",
    "k.bk.kb.k.",
    "kbk.b.kbk.",
    "k.bk.kb.k.",
    "bk.kbk.kb.",
    ".kb.k.bk..",
    "..bkbkb...",
], 2, "tumble1")


# ---------------------------------------------------------------- levels 2 to 5
# Each place has the town's layout, so the street, the alleys and the window
# riflemen work the same everywhere: 72 px wide, drawn facing right (the street
# on the right), with the places a rifleman can lean out recorded like windows.

def canvas(h):
    im = Image.new("RGBA", (72, h), (0, 0, 0, 0))
    return im, im.load()

def fill(px, h, x0, y0, x1, y1, c):
    for yy in range(max(0, y0), min(h, y1 + 1)):
        for xx in range(max(0, x0), min(72, x1 + 1)):
            px[xx, yy] = c

def street_shadow(px, h, x0=62):
    for yy in range(h):
        px[x0, yy] = PAL["k"] + (255,)
        if yy % 2 == 0:
            px[x0 + 1, yy] = PAL["k"] + (255,)

# Thousand Needles: red rock. A plateau with scrub on top, the cliff face
# down to the street in vertical bands, cave mouths where riflemen hide,
# and a slope of rubble at its foot.
def cliff(h, v):
    rnd = random.Random(1000 + h * 7 + v)
    im, px = canvas(h)
    P = lambda c: PAL[c] + (255,)
    for yy in range(h):
        for xx in range(38):                                  # the plateau
            c = P("r")
            n = rnd.random()
            if n < 0.08: c = P("R")
            elif n < 0.12: c = P("s")
            px[xx, yy] = c
    for _ in range(4 + v * 2):                                # scrub bushes
        cx, cy = rnd.randrange(4, 32), rnd.randrange(4, h - 4)
        for yy in range(cy - 2, cy + 3):
            for xx in range(cx - 2, cx + 3):
                if 0 <= yy < h and (xx - cx) ** 2 + (yy - cy) ** 2 <= 5:
                    px[xx, yy] = P("F") if (xx + yy) % 3 else P("k")
    for _ in range(3):                                        # cracks
        x, y = rnd.randrange(6, 30), rnd.randrange(0, h - 8)
        for t in range(rnd.randrange(4, 9)):
            if y + t < h: px[x + (t // 3) * (1 if v else -1), y + t] = P("R")
    for yy in range(h):                                       # the rim, then the cliff face
        px[38, yy] = P("s")
        px[39, yy] = P("k")
        for xx in range(40, 54):
            band = (xx + (yy // 9) % 2) % 4
            px[xx, yy] = P("R") if band == 0 else (P("r") if band != 3 else P("d"))
    spots = []
    for wy in range(12, h - 16, 30):                          # cave mouths
        fill(px, h, 42, wy, 51, wy + 11, P("d"))
        fill(px, h, 43, wy + 1, 50, wy + 10, P("k"))
        spots.append(wy + 6)
    for yy in range(h):                                       # rubble down to the street
        for xx in range(54, 62):
            c = P("O") if rnd.random() < 0.7 else P("r")
            if rnd.random() < 0.15: c = P("k")
            if xx > 58 and rnd.random() < 0.5: c = (0, 0, 0, 0)
            px[xx, yy] = c
    street_shadow(px, h)
    for xx in range(62):
        px[xx, 0] = P("R")
    return im, spots

# Steamwheedle docks: deep water with pilings and a moored boat, between the
# sheds and warehouses (no windows over the water).
def water(h, v):
    rnd = random.Random(2000 + h + v)
    im, px = canvas(h)
    P = lambda c: PAL[c] + (255,)
    for yy in range(h):
        for xx in range(62):
            c = P("v")
            if (xx * 3 + yy * 5 + (yy // 6) * 7) % 23 == 0: c = P("U")
            if (xx + yy * 2) % 37 == 0: c = P("u")
            px[xx, yy] = c
    for yy in range(4, h - 4, 18):                            # pilings along the pier's edge
        fill(px, h, 57, yy, 61, yy + 4, P("k"))
        fill(px, h, 58, yy + 1, 60, yy + 3, P("b"))
    by = rnd.randrange(10, max(11, h - 50))                   # a rowboat tied up
    for yy in range(by, by + 40):
        w = int(8 * (1 - ((yy - by - 20) / 21.0) ** 2) ** 0.5) + 1
        for xx in range(30 - w, 31 + w):
            edge = abs(xx - 30) >= w - 1 or yy in (by, by + 39)
            px[xx, yy] = P("k") if edge else (P("b") if yy % 6 else P("d"))
    for t in range(14):                                       # the rope to a piling
        px[38 + t, by + 20 - t // 3] = P("y")
    street_shadow(px, h)
    return im, []

# The goblin fort, seen at an angle like the town: the yard of mud and kegs
# behind it, the log palisade standing up along the street (sharpened log
# tops, lit and shaded), guard towers rising above it where riflemen stand,
# and stakes along the ditch.
def fort(h, v):
    rnd = random.Random(3000 + h + v)
    A, Bv, Hh, Fx = ANGLE_A, ANGLE_B, 30, 54
    aH, bH = int(A * Hh), int(Bv * Hh)
    top = bH
    W = 72
    im = Image.new("RGBA", (W, h + top), (0, 0, 0, 0))
    px = im.load()
    P = lambda c: PAL[c] + (255,)
    Hs = h + top
    def put(x, r, c):
        if 0 <= x < W and 0 <= r < Hs: px[x, r] = c
    yN, yS = top, top + h
    # the yard behind the wall (seen over its top)
    for r in range(0, h):
        for x in range(0, Fx - aH):
            put(x, r, P("B") if rnd.random() < 0.85 else P("d"))
    for _ in range(2 + v):
        cx, cy = rnd.randrange(2, Fx - aH - 10), rnd.randrange(4, h - 12)
        for r in range(cy, cy + 8):
            for x in range(cx, cx + 7):
                c = P("k") if r in (cy, cy + 7) or x in (cx, cx + 6) else (P("r") if r != cy + 3 else P("k"))
                put(x, r, c)
        put(cx + 3, cy - 1, P("y"))
    # the palisade: a slanted panel of upright logs
    for x in range(Fx - aH, Fx + 1):
        z = (Fx - x) / A
        r0, r1 = int(yN - Bv * z), int(yS - Bv * z)
        log = (x - (Fx - aH)) % 4
        for r in range(r0, r1):
            put(x, r, P("b") if log in (1, 2) else P("d"))
        put(x, r0, P("k"))
    for r in range(yN, yS):                                   # the wall's foot, and its log tops
        put(Fx, r, P("k"))
        if (r - yN) % 4 == 0:
            for t in range(3):
                put(Fx - aH - t, int(r - bH) + t, P("y") if t == 0 else P("b"))
    # its south end
    for r in range(yS - bH, yS):
        zz = (yS - r) / Bv
        for x in range(0, int(Fx - A * zz) + 1):
            put(x, r, P("d") if (x % 4) in (0, 3) else P("b"))
        put(int(Fx - A * zz), r, P("k"))
    for x in range(0, Fx + 1): put(x, yS - 1, P("k"))
    # guard towers rising above the wall, with an opening facing the street
    spots = []
    for wy in range(yN + 14, yS - 18, 34):
        tz = Hh + 16
        for x in range(int(Fx - A * tz) - 2, int(Fx - A * (Hh - 4)) + 3):
            for r in range(int(wy - Bv * tz), int(wy + 16 - Bv * (Hh - 4))):
                put(x, r, P("k"))
        for x in range(int(Fx - A * tz) - 1, int(Fx - A * (Hh - 4)) + 2):
            for r in range(int(wy - Bv * tz) + 1, int(wy + 15 - Bv * (Hh - 4))):
                put(x, r, P("d") if (x % 3) else P("B"))
        rx, ry = int(Fx - A * tz) - 2, int(wy - Bv * tz) - 3      # its red roof
        for x in range(rx, rx + 16):
            for r in range(ry, ry + 4):
                put(x, r, P("R") if r > ry else P("k"))
        ox, oy = int(Fx - A * (Hh + 8)), int(wy + 3 - Bv * (Hh + 8))
        for x in range(ox - 3, ox + 4):
            for r in range(oy, oy + 7):
                put(x, r, P("k"))
        spots.append(oy + 3 - top)
    # stakes along the ditch, leaning toward the street
    for r in range(yN, yS):
        for x in range(Fx + 1, Fx + 6):
            put(x, r, P("d"))
        if (r - yN) % 6 == 0:
            for t in range(7):
                put(Fx + 3 + t, r - t // 2, P("g") if t == 6 else P("b"))
                put(Fx + 3 + t, r - t // 2 + 1, P("k"))
    for r in range(yN, yS):
        if r % 2 == 0: put(Fx + 9, r, P("k"))
    return im, spots, top

for name, (fn, h, v) in {
        "cliff0": (cliff, 112, 0), "cliff1": (cliff, 96, 1), "cliff2": (cliff, 128, 0), "cliff3": (cliff, 104, 1),
        "water0": (water, 96, 0), "water1": (water, 80, 1),
        "fort0": (fort, 112, 0), "fort1": (fort, 96, 1), "fort2": (fort, 128, 1), "fort3": (fort, 104, 0)}.items():
    out = fn(h, v)
    im, spots = out[0], out[1]
    top = out[2] if len(out) > 2 else 0
    SPRITES["out_bld_" + name] = im
    lean = int(54 - ANGLE_A * 38) if name.startswith("fort") else 46
    BUILDINGS[name] = (h, spots, top, lean)

# the street in each place
def tile(seed, base, specks, marks):
    rnd = random.Random(seed)
    im = Image.new("RGBA", (16, 16), PAL[base] + (255,))
    px = im.load()
    for _ in range(3):
        x, y = rnd.randrange(16), rnd.randrange(16)
        for dx in range(rnd.choice((2, 2, 3))):
            px[(x + dx) % 16, y] = PAL[marks] + (255,)
    for _ in range(5):
        px[rnd.randrange(16), rnd.randrange(16)] = PAL[specks] + (255,)
    return im
SPRITES["out_sand0"] = grit(11, "o", "O", "y")              # canyon: orange sand under red cliffs
SPRITES["out_sand1"] = grit(12, "o", "O", "y")
SPRITES["out_mud0"] = grit(21, "d", "B", "b")               # the fort: trampled mud
SPRITES["out_mud1"] = grit(22, "d", "B", "b")
SPRITES["out_night0"] = grit(31, "d", "B", "O")             # the town by night
SPRITES["out_night1"] = grit(32, "d", "B", "O")
def planks(off):                                            # the docks: a plank pier
    rnd = random.Random(40 + off)
    im = Image.new("RGBA", (16, 16), PAL["b"] + (255,))
    px = im.load()
    for row in range(4):                                    # four boards, 4 px each
        worn = rnd.random() < 0.35
        seam = (off * 5 + row * 7 + rnd.randrange(4)) % 16
        for xx in range(16):
            y0 = row * 4
            px[xx, y0] = PAL["y"] + (255,) if not worn and xx % 4 else PAL["b"] + (255,)   # lit edge
            px[xx, y0 + 1] = PAL["d"] + (255,) if worn and xx % 5 == 0 else PAL["b"] + (255,)
            px[xx, y0 + 2] = PAL["b"] + (255,)
            px[xx, y0 + 3] = PAL["d"] + (255,)                                  # the gap
        for yy in range(row * 4, row * 4 + 3):              # the board's end
            px[seam, yy] = PAL["d"] + (255,)
        px[(seam + 2) % 16, row * 4 + 1] = PAL["B"] + (255,)                    # nail heads
        px[(seam - 2) % 16, row * 4 + 1] = PAL["B"] + (255,)
    return im
SPRITES["out_plank0"] = planks(0)
SPRITES["out_plank1"] = planks(1)

# props for the new places
SPRITES["out_boulder"] = grid([
    "...kkkkk...",
    "..kssrrrk..",
    ".ksrrrrrRk.",
    "ksrrrrrrRRk",
    "krrrrrrrRRk",
    "krrrrrRRRRk",
    ".kRRRRRRRk.",
    "..kkkkkkk..",
], 4, "boulder")
SPRITES["out_cactus"] = grid([
    "....kk....",
    "...kfFk...",
    "k..kfFk...",
    "fk.kfFk.k.",
    "fFkkfFkkfk",
    ".kfffFFFk.",
    "...kfFk...",
    "...kfFk...",
    "...kfFk...",
    "..kkkkkk..",
], 3, "cactus")
SPRITES["out_skull"] = grid([
    "k..kkkk..k",
    "wk.kwwk.kw",
    ".wkwwwwkw.",
    "..wwwwww..",
    "..wkwwkw..",
    "..wwwwww..",
    "...wkkw...",
    "....ww....",
], 2, "skull")
SPRITES["out_bollard"] = grid([
    ".kkkk.",
    "kqGGqk",
    "kGqqGk",
    "kqGGqk",
    ".kkkk.",
], 3, "bollard")
SPRITES["out_rope"] = grid([
    "..kkkk..",
    ".kyyyyk.",
    "kyykkyyk",
    "kykyykyk",
    "kykyykyk",
    "kyykkyyk",
    ".kyyyyk.",
    "..kkkk..",
], 2, "rope")
SPRITES["out_lamp"] = grid([
    "..yyy..",
    ".yoooy.",
    "yoowooy",
    ".yoooy.",
    "..kkk..",
    "...k...",
    "...k...",
    "...k...",
    "..kkk..",
], 4, "lamp")
SPRITES["out_keg"] = grid([
    "..kkkk..",
    ".krrrrk.",
    "kkkkkkkk",
    "krrrrrrk",
    "krryrrrk",
    "kkkkkkkk",
    ".krrrrk.",
    "..kkkk..",
], 3, "keg")
SPRITES["out_spikes"] = grid([
    "g...g...g.",
    "b..gb..gb.",
    "bk.bbk.bbk",
    "bbkbbbkbbk",
    "kkkkkkkkkk",
], 3, "spikes")

# ---------------------------------------------------------------- obstacles in the street
# Things that stand out in the open street and block the way (shots fly over
# them), like the fences and rocks of the old Western shooters.
def fence(posts):
    """A picket fence seen from the street at an angle: round-topped posts,
    a rail across them, lit on the left, and a shadow on the dirt."""
    rows = [""] * 11
    for i in range(posts):
        cols = ["..kk..", ".kbbk.", "kbbbdk", "kbbbdk", "kkkkkk", "kbbbdk", "kbbbdk", "kbbbdk", "kbbddk", "kkkkkk", ".k.k.k"]
        for r in range(11):
            rows[r] += cols[r][:5] if i < posts - 1 else cols[r]
    return rows
SPRITES["out_fence"] = grid(fence(8), 3, "fence")
SPRITES["out_fenceshort"] = grid(fence(4), 3, "fenceshort")

def spire(h, seed):
    """A rock pillar standing in the canyon floor: lit on its west side,
    shaded on its east, banded, outlined, and casting a shadow."""
    rnd = random.Random(seed)
    d = Doll(26, h)
    for yy in range(h - 9, h):                              # its shadow, falling right
        for xx in range(8, 25):
            if (xx + yy) % 2 == 0 and ((xx - 15) / 9.0) ** 2 + ((yy - (h - 4.5)) / 4.0) ** 2 <= 1:
                d.dots([(xx, yy)], "k")
    top = 5.0
    body = d.limb((10.0, h - 6.0), (10.0 + rnd.uniform(-1, 1), top), 6.4, "r", 4.4)
    d.dots({(x, y) for (x, y) in body if x >= 11}, "R")     # the shaded half
    d.dots({(x, y) for (x, y) in body if x <= 6}, "s")      # the lit edge
    for yy in range(8, h - 7, 6):                           # strata
        d.dots([(x, yy) for x in range(5, 16) if (x, yy) in body and (x + yy) % 3], "R")
    d.ellipse(10.0, top + 1.0, 4.2, 2.6, "s")               # the sunlit top
    d.dots(rim(body, "left") | rim(body, "right") | rim(body, "below"), "k")
    return d.rows()
SPRITES["out_spire0"] = grid(spire(48, 1), 4, "spire0")
SPRITES["out_spire1"] = grid(spire(38, 2), 4, "spire1")

def mesa(w, h, seed):
    """A big flat-topped rock pushing out into the street from its side. The
    top is lumpy, lit from the north-west; a red cliff face shows down its
    street side and its south end; black outline; a shadow on the sand."""
    rnd = random.Random(seed)
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    P = lambda c: PAL[c] + (255,)
    face, shade = 9, 4
    edge = []
    for yy in range(h):
        t = yy / (h - 1)
        bulge = max(0.0, 1 - (2 * t - 1) ** 2) ** 0.5
        edge.append(int((w - shade) * (0.4 + 0.58 * bulge)) + rnd.randint(-3, 3))
    lumps = [(rnd.randrange(4, w // 2), rnd.randrange(6, h - 16), rnd.randrange(5, 11)) for _ in range(int(w * h / 260))]
    for yy in range(h):
        e = edge[yy]
        for xx in range(min(w, e)):
            c = P("s")
            for lx, ly, lr in lumps:                       # each lump: lit north-west, dark south-east
                dx, dy = xx - lx, yy - ly
                if dx * dx + dy * dy <= lr * lr:
                    c = P("n") if dx + dy < -lr * 0.6 else (P("r") if dx + dy > lr * 0.7 else P("s"))
            if rnd.random() < 0.05: c = P("n")
            px[xx, yy] = c
        for xx in range(max(0, e - face), min(w, e)):      # the cliff face, banded
            px[xx, yy] = P("R") if (xx + yy // 4) % 3 == 0 else P("r")
        if 0 <= e - 1 < w: px[e - 1, yy] = P("k")
        for xx in range(e, min(w, e + shade)):             # its shadow on the sand
            if (xx + yy) % 2 == 0: px[xx, yy] = P("k")
    for yy in range(max(0, h - face), h):                  # its south end, also a cliff
        for xx in range(min(w, edge[yy])):
            px[xx, yy] = P("R") if (xx // 3 + yy) % 3 == 0 else P("r")
    for xx in range(w):
        if xx < edge[h - 1]: px[xx, h - 1] = P("k")
        if xx < edge[0]: px[xx, 0] = P("k")
    return im
SPRITES["out_mesa0"] = mesa(104, 120, 5)
SPRITES["out_mesa1"] = mesa(88, 96, 6)

# small things scattered over open ground, so it never reads as flat paint
SPRITES["out_tuft"] = grid([
    "..f..f..",
    "f.f.fF.f",
    ".fFfFFf.",
    "kFFFFFFk",
    ".kkkkkk.",
], 3, "tuft")
SPRITES["out_scrub"] = grid([
    "..b.b.b...",
    ".bdbbdbb..",
    "bdbdbbdbb.",
    ".bdbdbdbbk",
    "..kbdbdbk.",
    "...kkkkk..",
], 3, "scrub")
SPRITES["out_pebbles"] = grid([
    ".gg.....",
    "gGGk..g.",
    ".kk..gGk",
    "...g..k.",
    "..gGk...",
    "...k....",
], 3, "pebbles")
SPRITES["out_saguaro"] = grid([
    "......kk......",
    ".....kfFk.....",
    ".....kfFk.....",
    ".k...kfFk.....",
    "kfk..kfFk..k..",
    "kfFk.kfFk.kfk.",
    "kfFk.kfFk.kfFk",
    "kfFkkkfFkkkfFk",
    ".kfffffFFFFFk.",
    "..kkkkfFkkkk..",
    ".....kfFk.....",
    ".....kfFk.....",
    ".....kfFk.....",
    ".....kfFk.k.k.",
    "....kkkkkk.k..",
], 3, "saguaro")
SPRITES["out_minicactus"] = grid([
    "..kk..",
    "k.kfk.",
    "fkkfkk",
    ".kffFk",
    "..kfk.",
    ".kkkkk",
], 3, "minicactus")

# the docks' channels: water, the plank bridge across, and the pier's edge
def water_tile(phase):
    im = Image.new("RGBA", (16, 16), PAL["v"] + (255,))
    px = im.load()
    for yy in range(16):
        for xx in range(16):
            if (xx + phase * 4 + (yy // 4) * 5) % 16 < 3 and yy % 4 == 1: px[xx, yy] = PAL["U"] + (255,)
            if (xx * 3 + yy * 7 + phase * 5) % 41 == 0: px[xx, yy] = PAL["u"] + (255,)
    return im
SPRITES["out_water0"] = water_tile(0)
SPRITES["out_water1"] = water_tile(1)
SPRITES["out_pieredge"] = grid([
    "kkkkkkkkkkkkkkkk",
    "dbbdbbbdbbdbbbdb",
    "kkkkkkkkkkkkkkkk",
    "k..k.....k......",
], 3, "pieredge")
# the far side's pier, seen at an angle: its plank face standing down into the
# water, with pilings
SPRITES["out_pierface"] = grid([
    "kkkkkkkkkkkkkkkk",
    "ybbbybbbbybbbbyb",
    "bddbbddbbbddbbdb",
    "kkkkkkkkkkkkkkkk",
    "dbbdbbdbbdbbdbbd",
    "bddbddbddbddbddb",
    "kbkkkkkkkbkkkkkk",
    "kdk.....kdk.....",
    "kdk.....kdk.....",
    ".k.......k......",
], 4, "pierface")
SPRITES["out_bridgerail"] = grid([
    "kbk",
    "kbk",
    "kdk",
    "kdk",
], 3, "bridgerail")
SPRITES["out_bridge"] = grid([
    "kbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbk",
    "kbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbk",
    "kddddddddddddddddddddddddddddddddddddddk",
    "kbbbbbkbbbbbbbbbbbbbbbbbbbbbbbbbbkbbbbbk",
], 3, "bridge")

# the fort: goblin tents and stacks of powder kegs in the yard
def tent():
    """A goblin tent seen from above at an angle: the sunlit west slope, the
    shaded east slope, the ridge pole, and the open flap at its south end."""
    return [
        "..........kk..........",
        ".........kyGk.........",
        "........kyyGGk........",
        ".......kyyyGGGk.......",
        "......kyyyyGGGGk......",
        ".....kyyyyyGGGGGk.....",
        "....kyyyyyyGGGGGGk....",
        "...kyyyyyyyGGGGGGGk...",
        "..kyyyyyyyyGGGGGGGGk..",
        ".kyyyyyyyyykGGGGGGGGk.",
        "kyyyyyyyyykkkGGGGGGGGk",
        "kyyyyyyyykkkkkGGGGGGGk",
        "kyyyyyyykkkkkkkGGGGGGk",
        "kkkkkkkkkkkkkkkkkkkkkk",
        ".kkkkkkkkkkkkkkkkkkkkk",
    ]
SPRITES["out_tent"] = grid(tent(), 4, "tent")
SPRITES["out_kegpile"] = grid([
    "...kkkk.......",
    "..krrrrk......",
    "..kkkkkkkkkk..",
    ".kkrrrrkrrrrk.",
    "kkkkkkkkkkkkkk",
    "krrrrkrrrrkrrk",
    "krryrkrryrkrrk",
    "kkkkkkkkkkkkkk",
    ".kkkkkkkkkkkk.",
], 3, "kegpile")
SPRITES["out_cratestack"] = grid([
    "kkkkkkkkkkkkkkkk",
    "kooooooookoooook",
    "kodooodookodoook",
    "kooddoooookoodok",
    "kkkkkkkkkkkkkkkk",
    "koooookoooooooOk",
    "kodoookodoooodok",
    "koodookooddoooOk",
    "kkkkkkkkkkkkkkkk",
    ".kkkkkkkkkkkkkk.",
], 4, "cratestack")

# ---------------------------------------------------------------- the bosses
# Tusks McGraw, a quilboar: dark red hide (R), pink snout (s), white tusks and
# quills (w), an axe in each fist.
def quilboar():
    d = Doll(32, 34)
    d.ellipse(16, 32.2, 10, 1.8, "k")
    d.limb((12.0, 24.0), (10.6, 30.4), 3.2, "R", 2.8)
    d.limb((20.0, 24.0), (21.4, 30.4), 3.2, "R", 2.8)
    d.ellipse(10.4, 31.0, 3.0, 1.4, "k"); d.ellipse(21.6, 31.0, 3.0, 1.4, "k")
    for side in (-1, 1):                                    # arms out, axes raised
        d.limb((16 + side * 7, 13), (16 + side * 11.5, 17.5), 2.8, "R", 2.4)
        d.limb((16 + side * 11.5, 17.5), (16 + side * 12.6, 11.0), 2.4, "R", 2.0)
        d.limb((16 + side * 12.6, 12.0), (16 + side * 12.6, 3.0), 0.8, "k")      # handle
        d.ellipse(16 + side * 14.2, 4.0, 2.2, 3.0, "w")                          # blade
        d.dots([(round(16 + side * 14.2 - 0.5), 1), (round(16 + side * 14.2 - 0.5), 7)], "k")
    body = d.ellipse(16, 18.0, 8.6, 8.2, "R")
    d.dots(rim(body, "below") & {(x, y) for x in range(32) for y in range(20, 30)}, "k")
    for t in range(7):                                      # quills down the shoulders
        x = 9 + t * 2.3
        d.limb((x, 12.5), (x + (t - 3) * 0.4, 8.6 - (t % 2) * 1.4), 0.6, "w")
    head = d.ellipse(16, 9.4, 5.2, 4.6, "R")
    d.ellipse(16, 11.6, 2.8, 2.0, "s")                      # snout
    d.dots([(15, 11), (17, 11)], "k")                       # nostrils
    d.dots([(13, 8), (19, 8)], "k")                         # eyes
    d.limb((13.2, 12.8), (11.8, 10.6), 0.6, "w"); d.limb((18.8, 12.8), (20.2, 10.6), 0.6, "w")   # tusks
    d.dots([(11, 5), (12, 5), (20, 5), (21, 5)], "k")      # ears
    d.ellipse(16, 23.8, 7.0, 2.2, "k")                      # belt
    d.dots([(16, 23)], "w")
    return d.rows()

# Big Karz, a goblin pirate: green skin (f), red coat (r), gold trim (y),
# black tricorn and boots, a cannon braced at his hip.
def pirate():
    d = Doll(32, 34)
    d.ellipse(16, 32.2, 10, 1.8, "k")
    d.limb((12.6, 24.0), (11.2, 30.4), 2.8, "r", 2.4)
    d.limb((19.4, 24.0), (20.8, 30.4), 2.8, "r", 2.4)
    d.ellipse(11.0, 31.0, 3.0, 1.5, "k"); d.ellipse(21.0, 31.0, 3.0, 1.5, "k")
    d.limb((9.0, 14.0), (5.0, 21.0), 2.2, "r", 2.0)        # left arm on the cannon
    d.limb((23.0, 14.0), (25.6, 21.6), 2.2, "r", 2.0)
    coat = d.ellipse(16, 18.6, 7.4, 7.6, "r")
    d.limb((16, 12.0), (16, 26.0), 0.6, "y")               # coat's gold edge
    d.dots([(14, 15), (14, 18), (14, 21), (18, 15), (18, 18), (18, 21)], "y")   # buttons
    d.dots(rim(coat, "below") & {(x, y) for x in range(32) for y in range(22, 30)}, "k")
    # the cannon, slung low and pointing at the street
    d.limb((25.0, 20.0), (8.0, 27.4), 2.6, "k", 2.2)
    d.ellipse(7.2, 28.0, 2.8, 2.4, "k")
    d.dots([(7, 28), (8, 28)], "y")                         # the bore's brass ring
    d.ellipse(5.0, 21.4, 1.8, 1.6, "f"); d.ellipse(25.8, 21.8, 1.8, 1.6, "f")   # hands
    head = d.ellipse(16, 9.6, 4.6, 4.0, "f")
    d.limb((11.4, 9.0), (5.6, 6.4), 1.4, "f", 0.4); d.limb((20.6, 9.0), (26.4, 6.4), 1.4, "f", 0.4)   # ears
    d.dots([(14, 9), (18, 9), (14, 12), (15, 12), (16, 12), (17, 12), (18, 12)], "k")
    d.dots([(17, 8), (18, 8), (19, 8), (19, 9)], "k")      # eye patch
    d.ellipse(16, 5.0, 7.6, 2.4, "k")                       # tricorn
    d.ellipse(16, 3.6, 3.8, 2.2, "k")
    d.dots([(16, 4), (15, 3), (17, 3)], "y")               # its gold badge
    return d.rows()

# Old Maggot, an undead gunslinger: grey bone (g), purple duster (P), sickly
# green skin (l), black hat, a pistol in each hand.
def undead():
    d = Doll(32, 34)
    d.ellipse(16, 32.2, 9, 1.6, "k")
    d.limb((13.4, 23.0), (12.4, 30.6), 1.8, "g", 1.4)      # bony legs
    d.limb((18.6, 23.0), (19.6, 30.6), 1.8, "g", 1.4)
    d.ellipse(12.2, 31.0, 2.4, 1.2, "k"); d.ellipse(19.8, 31.0, 2.4, 1.2, "k")
    duster = d.limb((16, 13.0), (16, 22.0), 6.4, "P", 7.8)  # long coat, flaring
    d.dots([(x, 27) for x in range(9, 24) if x % 3 == 0], "k")   # its ragged hem
    d.limb((16, 13.0), (16, 25.0), 0.6, "k")
    for side in (-1, 1):                                    # arms out, pistols aimed down
        d.limb((16 + side * 6.4, 13.6), (16 + side * 10.4, 19.6), 1.6, "P", 1.3)
        d.limb((16 + side * 10.4, 19.6), (16 + side * 11.6, 23.0), 1.2, "g", 1.0)
        d.limb((16 + side * 11.6, 23.6), (16 + side * 12.4, 27.4), 0.8, "k")
        d.dots([(round(16 + side * 11.2 - 0.5), 23)], "k")
    head = d.ellipse(16, 9.0, 3.8, 4.0, "l")
    d.dots([(14, 8), (18, 8)], "k")                         # hollow eyes
    d.dots([(14, 11), (15, 11), (16, 11), (17, 11), (18, 11), (15, 12), (17, 12)], "g")   # bare teeth
    d.dots([(14, 12), (16, 12), (18, 12)], "k")
    d.ellipse(16, 5.0, 7.6, 1.8, "k")                       # wide-brimmed hat
    d.ellipse(16, 3.4, 3.4, 2.4, "k")
    d.dots([(16, 4), (17, 4), (18, 4)], "P")               # a band
    return d.rows()

# Grimjaw, a goblin in a shredder: grey steel (G, light g), green goblin (f)
# in the cab, black linework, red warning paint (r), a gatling gun on the arm.
def shredder():
    d = Doll(32, 34)
    d.ellipse(16, 32.4, 11, 1.6, "k")
    for side in (-1, 1):                                    # two stomping legs
        d.limb((16 + side * 5, 22.0), (16 + side * 7, 29.0), 2.4, "G", 2.0)
        d.ellipse(16 + side * 7.4, 30.0, 3.4, 1.6, "k")
    body = d.ellipse(16, 15.0, 9.4, 8.0, "G")
    d.dots(rim(body, "below") | rim(body, "right"), "k")
    d.limb((8.0, 9.0), (24.0, 9.0), 0.6, "r")             # warning stripe
    d.dots([(x, 20) for x in range(9, 24) if x % 2 == 0], "r")
    d.ellipse(16, 11.6, 4.4, 3.4, "k")                      # the cab
    d.ellipse(16, 11.8, 3.6, 2.6, "g")
    d.ellipse(16, 11.2, 2.2, 2.0, "f")                      # the goblin driving
    d.limb((13.4, 10.6), (11.0, 9.2), 0.8, "f", 0.4); d.limb((18.6, 10.6), (21.0, 9.2), 0.8, "f", 0.4)
    d.dots([(15, 11), (17, 11)], "k")
    # saw blade on the left arm, gatling gun on the right
    d.limb((7.4, 13.0), (3.6, 20.4), 2.0, "G")
    d.ellipse(3.6, 23.6, 3.4, 3.4, "g")
    d.dots([(3, 20), (0, 23), (6, 23), (3, 27), (1, 21), (6, 21), (1, 26), (6, 26)], "k")
    d.limb((24.6, 13.0), (27.6, 19.0), 2.0, "G")
    d.limb((27.6, 19.0), (27.6, 28.6), 2.0, "k", 1.6)
    d.dots([(27, 23), (27, 25), (28, 27)], "G")             # barrels
    d.ellipse(16, 4.6, 2.2, 1.6, "k")                       # exhaust stack
    d.dots([(16, 2), (15, 1)], "g")                         # smoke
    return d.rows()

for name, fn, colors in (("out_boarboss", quilboar, 4), ("out_pirateboss", pirate, 4),
                         ("out_undeadboss", undead, 4), ("out_shredderboss", shredder, 5)):
    rows = fn()
    SPRITES[name] = grid(rows, colors, name)
    SPRITES[name + "hit"] = grid(["".join("w" if ch != "." else "." for ch in r) for r in rows], 1, name + "hit")


# ---------------------------------------------------------------- Flats Rally
# Goblin motocross at the Shimmering Flats, seen from the side with the track
# at an angle: four lanes, each further lane drawn a little to the right.
RALLY_TOP, RALLY_BOT, RALLY_LANE, RALLY_SLANT = 70, 182, 27, 0.45
# ramp profiles: rise, flat top, drop (pixels along the track) and height
RAMPS = {
    "small": (12, 0, 12, 9),
    "medium": (22, 10, 14, 18),
    "big": (34, 16, 22, 28),
    "table": (20, 56, 20, 16),
    "kicker": (26, 0, 6, 20),
    "bumps": (6, 0, 6, 5),
}

def ramp_h(u, up, flat, down, h):
    if u < 0: return 0
    if u < up: return h * u / up
    if u < up + flat: return h
    if u < up + flat + down: return h * (1 - (u - up - flat) / down)
    return 0

def ramp_slice(up, flat, down, h):
    """One lane's slice of a ramp: rows of the lane, each further row slid
    right by the slant, the ramp rising out of it with a lit top and a face."""
    length = up + flat + down
    sl = RALLY_SLANT
    W = length + int(RALLY_LANE * sl) + 2
    Hh = RALLY_LANE + h + 1
    im = Image.new("RGBA", (W, Hh), (0, 0, 0, 0))
    px = im.load()
    P = lambda c: PAL[c] + (255,)
    for r in range(RALLY_LANE):                       # back rows first
        off = (RALLY_LANE - 1 - r) * sl
        for u in range(length):
            hh = int(round(ramp_h(u + 0.5, up, flat, down, h)))
            if hh <= 0: continue
            x = int(u + off)
            base = h + r
            for z in range(hh):
                c = P("d") if (u + z) % 3 else P("B")          # the dirt face
                px[x, base - z] = c
            px[x, base - hh] = P("b")                       # the lit top
            if u < up and (u % 4 == 0): px[x, base - hh] = P("y")
        if r == RALLY_LANE - 1:                           # the near edge, in shadow
            for u in range(length):
                hh = int(round(ramp_h(u + 0.5, up, flat, down, h)))
                for z in range(hh):
                    if z % 3 == 0: px[int(u + off), h + r - z] = P("k")
    return im

def mud_slice(length):
    rnd = random.Random(length)
    sl = RALLY_SLANT
    im = Image.new("RGBA", (length + int(RALLY_LANE * sl) + 2, RALLY_LANE), (0, 0, 0, 0))
    px = im.load()
    for r in range(RALLY_LANE):
        off = (RALLY_LANE - 1 - r) * sl
        for u in range(length):
            if rnd.random() < 0.9:
                px[int(u + off), r] = PAL["B"] + (255,) if rnd.random() < 0.7 else PAL["d"] + (255,)
    return im

for name, prof in RAMPS.items():
    SPRITES["rally_ramp_" + name] = ramp_slice(*prof)
SPRITES["rally_mud"] = mud_slice(32)
SPRITES["rally_cool"] = grid([
    "cc...cc...cc..",
    ".cc...cc...cc.",
    "..cc...cc...cc",
    ".cc...cc...cc.",
    "cc...cc...cc..",
], 1, "cool")
SPRITES["rally_clay"] = grit(51, "O", "d", "o")
def tile_rows(w, rows):
    im = Image.new("RGBA", (w, len(rows)), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x in range(w):
            ch = row[x % len(row)]
            if ch != ".": im.putpixel((x, y), PAL[ch] + (255,))
    return im
def stands():
    """64 px of the grandstand: an awning, rows of goblin and gnome fans."""
    rnd = random.Random(61)
    im = Image.new("RGBA", (64, 46), PAL["G"] + (255,))
    px = im.load()
    for y in range(0, 6):
        for x in range(64): px[x, y] = PAL["r" if (x // 8) % 2 == 0 else "y"] + (255,)
    for x in range(64): px[x, 6] = PAL["k"] + (255,)
    for y in range(7, 30):
        for x in range(64):
            if (y - 7) % 6 == 5: px[x, y] = PAL["q"] + (255,)
    for row in range(4):
        for x in range(1, 64, 5):
            y = 9 + row * 6
            c = PAL[rnd.choice("ffffnmsy")] + (255,)
            for dx in (0, 1):
                px[x + dx, y] = c; px[x + dx, y + 1] = c
                px[x + dx, y + 2] = PAL[rnd.choice("rUyPb")] + (255,)
    for y in range(30, 38):                           # the barrier, with banners
        for x in range(64):
            c = PAL["w"] if y < 36 else PAL["g"]
            if y in (30, 37): c = PAL["k"]
            elif 31 <= y <= 35 and 6 <= x % 32 <= 25: c = PAL["R" if x < 32 else "U"]
            px[x, y] = c + (255,)
    for y in range(38, 46):                           # salt flat up to the track
        for x in range(64):
            px[x, y] = PAL["g" if rnd.random() < 0.08 else "w"] + (255,)
    return im
SPRITES["rally_stands"] = stands()
def skyline():
    im = Image.new("RGBA", (64, 24), PAL["u"] + (255,))
    px = im.load()
    for x in range(64):
        px[x, 10] = PAL["c"] + (255,); px[x, 11] = PAL["c"] + (255,)
        top = 12 + int(6 * math.sin(x * 2 * math.pi / 64) + 3 * math.sin(x * 6 * math.pi / 64 + 1))
        for y in range(top, 24): px[x, y] = PAL["r" if (x + y) % 5 else "R"] + (255,)
        if x in (40, 41, 42):
            for y in range(top - 7, top): px[x, y] = PAL["R"] + (255,)
    return im
SPRITES["rally_sky"] = skyline()
SPRITES["rally_bale"] = grid([
    "kkkkkkkkkkkk",
    "kyybyyybyyyk",
    "kybyyybyyybk",
    "kyyybyyybyyk",
    "kybyyybyyybk",
    "kkkkkkkkkkkk",
], 3, "bale")

def rally_bike(frame_c, suit_c, skin_c, helmet_c, tilt=0.0, hair=None, step=0, rider=True):
    """A rider on a motocross bike, side view, facing right; tilt > 0 is nose up."""
    d = Doll(36, 34)
    ca, sa = math.cos(-tilt), math.sin(-tilt)
    def T(x, y):
        x, y = x - 15, y - 15
        return (18 + x * ca - y * sa, 19 + x * sa + y * ca)
    for wx in (6.5, 23.5):
        cx, cy = T(wx, 20.0)
        d.ellipse(cx, cy, 5.4, 5.4, "k")
        d.ellipse(cx, cy, 3.0, 3.0, "g")
        d.ellipse(cx, cy, 1.2, 1.2, "k")
        d.dots([(round(cx + 4 * math.cos(a + step * 0.8)), round(cy + 4 * math.sin(a + step * 0.8))) for a in (0, 1.6, 3.2, 4.8)], "G")
    d.limb(T(6.5, 20), T(14, 14), 1.3, frame_c)
    d.limb(T(14, 14), T(21, 10), 1.3, frame_c)
    d.limb(T(21, 10), T(23.5, 20), 1.0, "g")
    d.limb(T(9, 11.5), T(20, 10), 2.0, frame_c, 1.6)
    d.limb(T(5, 12), T(10, 11.5), 1.0, frame_c)
    d.limb(T(22, 13), T(26, 12.5), 0.9, frame_c)
    d.limb(T(20, 7.0), T(23.5, 6.2), 0.8, "k")
    if rider:
        d.limb(T(13, 9.5), T(18, 13.5), 2.0, suit_c, 1.6)
        d.limb(T(18, 13.5), T(17, 17.5), 1.6, suit_c, 1.3)
        d.ellipse(*T(17.6, 18.2), 1.6, 1.0, "k")
        d.limb(T(12, 9), T(15.5, 2.5), 3.0, suit_c, 2.6)
        d.limb(T(15.5, 3.5), T(21.5, 6.5), 1.5, suit_c, 1.2)
        hx, hy = T(17.0, 0.5)
        d.ellipse(hx, hy, 4.0, 3.8, helmet_c)
        d.ellipse(*T(20.0, 1.2), 1.8, 1.4, "k")
        d.dots([tuple(round(v) for v in T(16, -2.6)), tuple(round(v) for v in T(18, -2.4))], "w")
        if hair:
            bx, by = T(13.2, 1.2)
            d.dots([(round(bx), round(by)), (round(bx) - 1, round(by) + 1), (round(bx) - 1, round(by) - 1), (round(bx) - 2, round(by))], hair)
        if skin_c:
            ex, ey = T(14.0, -1.0)
            d.limb((ex, ey), (ex - 3.5, ey - 2.0), 0.9, skin_c, 0.4)
            d.dots([tuple(round(v) for v in T(20.5, 3.2)), tuple(round(v) for v in T(19.5, 3.4))], skin_c)
    return d.rows()

def tumbler(suit_c, skin_c, helmet_c, ang, hair=None):
    """A thrown rider rolling along the dirt."""
    d = Doll(22, 22)
    ca, sa = math.cos(ang), math.sin(ang)
    def T(x, y):
        x, y = x - 11, y - 11
        return (11 + x * ca - y * sa, 11 + x * sa + y * ca)
    d.limb(T(11, 13), T(6, 18), 1.8, suit_c, 1.3)
    d.limb(T(11, 13), T(15, 18), 1.8, suit_c, 1.3)
    d.limb(T(11, 13), T(11, 6), 2.8, suit_c, 2.4)
    d.limb(T(11, 8), T(5, 6), 1.3, suit_c, 1.0)
    d.limb(T(11, 8), T(17, 5), 1.3, suit_c, 1.0)
    hx, hy = T(11, 3)
    d.ellipse(hx, hy, 3.6, 3.4, helmet_c)
    if skin_c:
        d.dots([tuple(round(v) for v in T(8, 1)), tuple(round(v) for v in T(7, 0))], skin_c)
    if hair:
        d.dots([tuple(round(v) for v in T(14, 2)), tuple(round(v) for v in T(15, 3))], hair)
    return d.rows()

# the arcade menu's little picture of the game
SPRITES["rally_icon"] = grid([
    "........rr........",
    ".......rrrk.......",
    "......fyyrk.......",
    ".......yyy..kk....",
    "......yyyyykk.....",
    "....rrrryyrr......",
    "..kkk.rrrr..kkk...",
    ".kgggkk..rkkgggk..",
    "kgkkkgk...kgkkkgk.",
    "kgkkkgk...kgkkkgk.",
    ".kgggk.....kgggk..",
    "..kkk.......kkk...",
], 5, "rallyicon")
RALLY_TILTS = (-0.6, -0.3, 0.0, 0.3, 0.6, 0.9)        # nose down ... nose up
RALLY_RIDERS = {"you": ("r", "y", "f", "r", None), "gnome": ("U", "g", None, "U", "m"), "chaser": ("P", "g", None, "P", "m")}
for who, (fc, sc, skin, hc, hair) in RALLY_RIDERS.items():
    for i, t in enumerate(RALLY_TILTS):
        for step in (0, 1):
            SPRITES["rally_%s%d%d" % (who, i, step)] = grid(rally_bike(fc, sc, skin, hc, tilt=t, hair=hair, step=step), 7, who)
    SPRITES["rally_%sbike" % who] = grid(rally_bike(fc, sc, skin, hc, tilt=-1.45, rider=False), 6, who + "bike")
    for k in range(4):
        SPRITES["rally_%sroll%d" % (who, k)] = grid(tumbler(sc, skin, hc, k * math.pi / 2, hair), 6, who + "roll")

# ---------------------------------------------------------------- shared
SPRITES["star0"] = grid(["w"])
SPRITES["star1"] = grid(["g"])
SPRITES["star2"] = grid([".p.", "pwp", ".p."])
SPRITES["pixel"] = grid(["w"])

# a 5x7 pixel font, drawn white so the addon can tint it
FONT = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "C": ["01111", "10000", "10000", "10000", "10000", "10000", "01111"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "G": ["01111", "10000", "10000", "10011", "10001", "10001", "01111"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "J": ["00111", "00010", "00010", "00010", "00010", "10010", "01100"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
    "X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    "Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
    "0": ["01110", "10011", "10101", "10101", "10101", "11001", "01110"],
    "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    "2": ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
    "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
    "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
    "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
    "6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
    "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
    "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
    "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    "+": ["00000", "00100", "00100", "11111", "00100", "00100", "00000"],
    "$": ["00100", "01111", "10100", "01110", "00101", "11110", "00100"],
    ".": ["00000", "00000", "00000", "00000", "00000", "00000", "00100"],
    ":": ["00000", "00100", "00000", "00000", "00000", "00100", "00000"],
    "!": ["00100", "00100", "00100", "00100", "00100", "00000", "00100"],
    "?": ["01110", "10001", "00001", "00110", "00100", "00000", "00100"],
    "x": ["00000", "00000", "10001", "01010", "00100", "01010", "10001"],
    "/": ["00001", "00010", "00010", "00100", "01000", "01000", "10000"],
    "'": ["00100", "00100", "01000", "00000", "00000", "00000", "00000"],
    "<": ["00010", "00100", "01000", "10000", "01000", "00100", "00010"],
    ">": ["01000", "00100", "00010", "00001", "00010", "00100", "01000"],
}

for ch, rows in FONT.items():
    SPRITES["font_" + ("%02x" % ord(ch))] = grid(["".join("w" if b == "1" else "." for b in r) for r in rows])

# ---------------------------------------------------------------- Deatholme
import deatholme_art, deatholme_art2, deatholme_art3
deatholme_art.add(SPRITES, grid)
deatholme_art2.add(SPRITES, grid)
deatholme_art3.add(SPRITES, grid)

# ---------------------------------------------------------------- pack
def pack(sprites):
    """Shelf-pack the sprites, tallest first, with 1 px of space around each."""
    order = sorted(sprites, key=lambda n: (-sprites[n].height, n))
    sheet = Image.new("RGBA", (SHEET, SHEET_H), (0, 0, 0, 0))
    where, x, y, shelf = {}, 1, 1, 0
    for n in order:
        im = sprites[n]
        if x + im.width + 1 > SHEET:
            x, y, shelf = 1, y + shelf + 1, 0
        if y + im.height + 1 > SHEET_H:
            sys.exit("sprite sheet full at " + n)
        sheet.alpha_composite(im, (x, y))
        where[n] = (x, y, im.width, im.height)
        x += im.width + 1
        shelf = max(shelf, im.height)
    return sheet, where

sheet, where = pack(SPRITES)
sheet.save(os.path.join(ROOT, "PixelArcade", "Art", "Sheet.tga"))
bg = Image.new("RGBA", sheet.size, (20, 18, 28, 255)); bg.alpha_composite(sheet)
scale(bg, 3).save(os.path.join(ROOT, "preview.png"))
with open(os.path.join(ROOT, "PixelArcade", "Atlas.lua"), "w") as f:
    f.write("-- Pixel Arcade sprite sheet layout. Written by tools/make_art.py; do not edit by hand.\n")
    f.write("-- Copyright (C) 2026 Zudryx. GPL-3.0-or-later.\n")
    f.write("local _, ns = ...\nns.ATLAS_W, ns.ATLAS_H = %d, %d\nns.ATLAS = {\n" % (SHEET, SHEET_H))
    for n in sorted(where):
        f.write('  ["%s"] = { %d, %d, %d, %d },\n' % ((n,) + where[n]))
    f.write("}\n")
    f.write("-- where riflemen can lean out of each building's windows (y from its top)\n")
    f.write("-- Flats Rally: the track's geometry and each ramp's profile (rise, top, drop, height)\n")
    f.write("ns.RALLY = { top = %d, bottom = %d, lane = %d, slant = %s, ramps = {\n" % (RALLY_TOP, RALLY_BOT, RALLY_LANE, RALLY_SLANT))
    for n, (u, fl, dn, hh) in sorted(RAMPS.items()):
        f.write('  ["%s"] = { %d, %d, %d, %d },\n' % (n, u, fl, dn, hh))
    f.write("} }\n")
    f.write("ns.BUILDINGS = {\n")
    for n, (h, spots, top, lean) in sorted(BUILDINGS.items()):
        f.write('  ["%s"] = { h = %d, top = %d, lean = %d, windows = { %s } },\n' % (n, h, top, lean, ", ".join(str(v) for v in spots)))
    f.write("}\n")
# The CRT look, laid over the game screen by the addon (WoW has no shaders):
# Scanlines.tga: every other texel row dark; tiled so each NES pixel row gets
#   one bright and one dark half, like a TV's scanlines.
# Vignette.tga: clear in the middle, darker toward the edges, and the corners
#   masked off round like a picture tube.
scan = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
for y in range(1, 8, 2):
    for x in range(8):
        scan.putpixel((x, y), (0, 0, 0, 255))
scan.save(os.path.join(ROOT, "PixelArcade", "Art", "Scanlines.tga"))
V = 256
vig = Image.new("RGBA", (V, V), (0, 0, 0, 0))
vp = vig.load()
for y in range(V):
    for x in range(V):
        # distance to the edge of a rounded rectangle, in 0..1 screen units
        u, v = abs(x + 0.5 - V / 2) / (V / 2), abs(y + 0.5 - V / 2) / (V / 2)
        r = 0.10                                  # corner rounding
        qx, qy = max(u - (1 - r), 0), max(v - (1 - r), 0)
        outside = math.hypot(qx, qy) > r
        if outside:
            vp[x, y] = (0, 0, 0, 255)
        else:
            d = (u * u + v * v) / 2               # 0 in the middle, 1 at the corners
            a = max(0.0, d - 0.25) / 0.75
            vp[x, y] = (0, 0, 0, int(255 * min(1.0, a ** 1.6) * 0.75))
vig.save(os.path.join(ROOT, "PixelArcade", "Art", "Vignette.tga"))

# the addon icon and the logo come from make_logo.py
print(len(where), "sprites packed")
