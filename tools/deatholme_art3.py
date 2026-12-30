# Copyright (C) 2026 Zudryx. GPL-3.0-or-later.
"""Deatholme stage 3 (the Dead Scar and the Twin Ziggurats): sprites and
tiles, added to the main sheet by make_art.py."""
import math, random
from doll import Doll
from deatholme_art import Pix, outline

def skeleton(throw):
    """A risen skeleton, bone-white, hurling bones."""
    d = Doll(20, 32)
    d.limb((8, 20), (6, 31), 1.0, "w", 0.8); d.limb((11, 20), (13, 31), 1.0, "w", 0.8)
    d.ellipse(5.5, 31.4, 1.8, 0.9, "g"); d.ellipse(13.5, 31.4, 1.8, 0.9, "g")
    d.ellipse(9.5, 19.5, 3, 1.4, "g")                         # pelvis
    d.limb((9.5, 10), (9.5, 19), 0.7, "g")                     # spine
    for y in (11, 13.5, 16):
        d.limb((6.5, y), (12.5, y), 0.6, "w")                  # ribs
    d.ellipse(9.5, 5.5, 3.2, 3.4, "w")                         # skull
    d.dots([(8, 5), (11, 5)], "k"); d.dots([(8, 6), (11, 6)], "s")
    d.dots([(9, 8), (10, 8)], "k")
    if throw:
        d.limb((12, 10), (16, 3), 0.8, "w", 0.6)
        d.limb((15, 2), (19, 2), 0.8, "w"); d.dots([(14, 1), (14, 3), (19, 1), (19, 3)], "w")
    else:
        d.limb((12, 10), (14, 17), 0.8, "w", 0.6)
    d.limb((7, 10), (4, 17), 0.8, "w", 0.6)
    return outline(["".join(r) for r in d.px])


def horror(leap):
    """A plague horror: a bloated thing of sludge and bone that leaps from the pools."""
    d = Doll(22, 26)
    oy = 0 if leap else 4
    d.ellipse(11, 14 + oy, 7, 7.5, "F")
    d.ellipse(11, 15 + oy, 5, 5.5, "f")
    d.ellipse(11, 7 + oy, 4.2, 3.6, "F")
    d.dots([(9, 6 + oy), (13, 6 + oy)], "Y")
    d.dots([(x, 10 + oy) for x in range(8, 15)], "k")          # a wide maw
    d.dots([(9, 9 + oy), (11, 9 + oy), (13, 9 + oy)], "w")    # teeth
    if leap:
        d.limb((5, 14), (1, 8), 1.4, "F", 0.8); d.limb((17, 14), (21, 8), 1.4, "F", 0.8)
    else:
        d.limb((5, 18), (1, 23), 1.4, "F", 0.8); d.limb((17, 18), (21, 23), 1.4, "F", 0.8)
    for k in range(4): d.dots([(6 + k * 3, 21 + (k % 2) + oy)], "l")    # drips
    d.dots([(14, 16 + oy), (8, 13 + oy)], "w")                 # bone poking through
    return outline(["".join(r) for r in d.px])


def totem():
    """A skull totem: skulls stacked on a spike, spitting fel fire."""
    p = Pix(18, 40)
    for y in range(4, 40): p.put(8, y, "k"); p.put(9, y, "q")
    for i in range(3):
        y0 = 6 + i * 11
        p.disc(8.5, y0 + 4, 5.2, "w", 4.6)
        for x in range(4, 14): p.put(x, y0 + 8, "g")
        p.put(6, y0 + 3, "k"); p.put(7, y0 + 3, "k"); p.put(10, y0 + 3, "k"); p.put(11, y0 + 3, "k")
        p.put(6, y0 + 4, "l"); p.put(11, y0 + 4, "l")
        p.put(8, y0 + 6, "k"); p.put(9, y0 + 6, "k")
        p.put(14, y0 + 5, "k"); p.put(15, y0 + 5, "k")          # open jaw at the side
    for y in range(37, 40):
        for x in range(3, 15): p.put(x, y, "q" if y == 37 else "k")
    return outline(p.rows())


def fireball():
    return ["..fll..", ".flwwl.", "Ffwwwwl", "Ffwwwwl", ".flwwl.", "..fll.."]


def thrown_bone():
    return ["w.....w", ".ggggg.", "w.....w"]


def abomination(which, frame):
    """Knucklerot and Luzran: hulking stitched abominations. Knucklerot is
    the sicklier, green-grey, with a cleaver; Luzran the paler, with a hook
    and chain for knocking you away."""
    d = Doll(44, 44)
    skin, dark = ("u", "U") if which == "luzran" else ("F", "q")
    st = 0 if frame == 0 else 1.5
    # stumpy legs
    d.limb((16, 32), (14 - st, 43), 3.0, dark, 2.6); d.limb((26, 32), (28 + st, 43), 3.0, dark, 2.6)
    d.ellipse(13 - st, 43, 3.6, 1.4, "k"); d.ellipse(29 + st, 43, 3.6, 1.4, "k")
    # the great gut, stitched
    d.ellipse(21, 24, 13, 11, skin)
    d.ellipse(23, 26, 9, 7.5, "g" if which == "luzran" else "f")
    for k in range(7): d.dots([(15 + k * 2, 18 + (k % 2) * 2)], "k")       # stitches across
    d.limb((21, 14), (19, 34), 0.5, "k")
    for y in range(16, 34, 3): d.dots([(18, y), (21, y)], "k")
    d.ellipse(28, 28, 2.6, 2.2, "s"); d.dots([(28, 28)], "r")              # an open wound
    # a small head sunk into the shoulders
    d.ellipse(21, 9, 5, 4.6, skin)
    d.dots([(19, 8), (23, 8)], "Y"); d.dots([(19, 11), (20, 11), (21, 11), (22, 11), (23, 11)], "k")
    d.dots([(20, 12), (22, 12)], "w")
    # arms and weapons
    arm = -3 if frame == 0 else 2
    d.limb((10, 17), (4, 26 + arm), 3.0, skin, 2.6)
    d.limb((32, 17), (38, 22 - arm), 3.0, skin, 2.6)
    if which == "knucklerot":
        # a rusted cleaver
        for y in range(10 - arm, 24 - arm):
            for x in range(36, 43): d.dots([(x, y)], "g" if x < 41 else "G")
        d.dots([(x, 24 - arm) for x in range(36, 43)], "s")
        d.limb((38, 22 - arm), (38, 26 - arm), 0.8, "O")
    else:
        # a meat hook on a chain
        for k in range(8): d.dots([(38 + (k % 2), 22 - arm + k)], "G")
        d.limb((39, 30 - arm), (42, 33 - arm), 0.9, "g", 0.6); d.limb((42, 33 - arm), (41, 37 - arm), 0.9, "g", 0.6)
        d.dots([(39, 37 - arm)], "w")
    return outline(["".join(r) for r in d.px])


def poison_glob():
    return [".ff.", "flwf", "fllf", ".ff."]



GROUND = 176
HUD = 40

def scar_sky():
    """Sky, sickly moon, plague clouds and the Twin Ziggurats: 256 wide,
    wrapping, screen rows 40 to 152."""
    W, top = 256, HUD
    p = Pix(W, 112, "k")
    rnd = random.Random(21)
    put = lambda x, y, c: p.put(x, y - top, c, wrap=True)
    bands = [(top, "k"), (50, "v"), (72, "P"), (96, "v"), (112, "K")]
    for y in range(top, 152):
        for x in range(W):
            i = max(k for k, (y0, _) in enumerate(bands) if y >= y0)
            c = bands[i][1]
            if i + 1 < len(bands):
                ny, nc = bands[i + 1]
                if ny - y <= 3 and (x + y) % 2 == 0: c = nc
                if ny - y <= 1 and (x + y) % 2: c = nc
            if c == "K": c = "F" if (x + y) % 2 == 0 and (y > 124 or (x * 3 + y) % 4 == 0) else "k"
            put(x, y, c)
    for _ in range(40): put(rnd.randrange(W), rnd.randrange(top, 62), rnd.choice("wgG"))
    def disc(cx, cy, r, c):
        for y in range(int(cy - r) - 1, int(cy + r) + 2):
            for x in range(int(cx - r) - 1, int(cx + r) + 2):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r: put(x, y, c)
    disc(52, 66, 10, "l"); disc(50, 64, 8.5, "w")
    for y in range(56, 77):
        for x in range(40, 64):
            if (x + y) % 3 == 0 and (x - 52) ** 2 + (y - 66) ** 2 <= 110: put(x, y, "l")
    def cloud(x0, y0, length, thick):
        for k in range(length):
            h = thick * (1 - abs(k - length / 2) / (length / 2)) ** 0.6
            for t in range(int(h) + 1):
                put(x0 + k, y0 + t - int(h / 2), "k" if t < h * 0.4 else ("v" if t < h * 0.8 else "F"))
    for a in ((-10, 74, 110, 6), (120, 66, 150, 7), (60, 88, 90, 5), (180, 92, 90, 4)): cloud(*a)
    def ziggurat(cx, base, w, tiers):
        th = 7
        for i in range(tiers):
            half = w / 2 - i * (w / 2 / (tiers + 1))
            y0 = base - (i + 1) * th
            for y in range(y0, y0 + th):
                for x in range(int(cx - half), int(cx + half)):
                    c = "v" if x > cx else "k"
                    if y == y0: c = "P" if x <= cx else "v"
                    put(x, y, c)
            for x in range(int(cx - half) + 3, int(cx + half) - 2, 6): put(x, y0 + 3, "F")
        t0 = base - tiers * th
        for k in range(14):
            h = 6 + int(6 * abs(math.sin(k * 0.9)))
            for t in range(h): put(int(cx) - 7 + k, t0 - 1 - t, "l" if t < h * 0.4 else ("f" if t < h * 0.8 else "F"))
        for s in (-1, 1):
            for k in range(3):
                sx = int(cx + s * (w / 2 - 6 - k * 10))
                for t in range(10): put(sx + s * (t // 3), base - 4 - k * 7 - t, "k")
    ziggurat(150, 152, 62, 6)
    ziggurat(224, 152, 50, 5)
    for y in range(100, 152):
        w = 2 + (152 - y) // 14
        for x in range(14 - w, 14 + w): put(x, y, "k")
    for k in range(5): put(14 + k, 100 + k * 2, "k"); put(14 - k, 104 + k * 2, "k")
    put(14, 98, "f"); put(14, 99, "l")
    return p.rows()

def scar_plain():
    """The blighted plain's ridges, stumps and a Scourge banner: 128 wide,
    wrapping, rows 140 to 176."""
    W, top = 128, 140
    p = Pix(W, 36)
    put = lambda x, y, c: p.put(x, y - top, c, wrap=True)
    for x in range(W):
        ridge = 150 + int(4 * math.sin(x * 2 * math.pi / 128 * 2) + 3 * math.sin(x * 2 * math.pi / 128 * 5 + 1))
        for y in range(ridge, GROUND):
            c = "v" if (x * 3 + y * 7) % 5 else "k"
            if (x + y) % 2 == 0 and y > ridge + 6: c = "k"
            if y == ridge: c = "P"
            put(x, y, c)
    def stump(x0, h):
        for y in range(GROUND - h, GROUND):
            for dx in range(-1, 2): put(x0 + dx, y, "q" if dx < 1 else "k")
        for k in range(5): put(x0 - 1 - k // 2, GROUND - h - k, "q"); put(x0 + 1 + k // 2, GROUND - h - 2 - k, "q")
    stump(30, 30); stump(96, 22)
    return p.rows()

def scar_banner():
    p = Pix(16, 62)
    for y in range(2, 62): p.put(2, y, "k"); p.put(3, y, "q")
    p.put(2, 0, "w"); p.put(3, 1, "w")
    for y in range(4, 26):
        for x in range(4, 16):
            if y > 22 and (x + y) % 3 == 0: continue
            p.put(x, y, "v" if x < 14 else "k")
    for r, row in enumerate([".www.", "wkwkw", "wwwww", ".w.w."]):
        for k, v in enumerate(row):
            if v != ".": p.put(7 + k, 10 + r, v)
    return p.rows()

def scar_ground():
    """64 wide, 48 tall, wrapping: torn black and brown earth, fel veins, bones."""
    W, H = 64, 48
    p = Pix(W, H)
    r = random.Random(5)
    raw = [[r.random() for _ in range(32)] for _ in range(24)]
    for y in range(H):
        for x in range(W):
            a, b = (x // 2) % 32, (y // 2) % 24
            n = (raw[b][a] + raw[b][(a + 1) % 32] + raw[(b + 1) % 24][a]) / 3
            c = "k" if n < 0.45 else ("d" if n < 0.8 else "B")
            if r.random() < 0.02: c = "R"
            p.put(x, y, c)
    for sx in (10, 44):
        x, y = sx, 2
        while y < H:
            p.put(x, y, "F")
            if y % 3 == 0: p.put(x + 1, y, "f")
            y += 1; x = (x + r.choice((-1, 0, 1, 1))) % W
    for x in range(W):
        p.put(x, 0, "F" if x % 5 else "f"); p.put(x, 1, "q")
    for k in range(7): p.put(24 + k, 16, "g")
    for dx, dy in ((-1, -1), (-1, 1), (7, -1), (7, 1)): p.put(24 + dx, 16 + dy, "w")
    for rr, row in enumerate([".ggg.", "gwwwg", "gkwkg", ".gwg."]):
        for k, v in enumerate(row):
            if v != ".": p.put(50 + k, 30 + rr, v)
    return p.rows()

def scar_slab():
    """32 wide: a broken stone slab (rows 0-7) on a crumbling post, down 48."""
    p = Pix(32, 48)
    for x in range(32):
        for y in range(8):
            c = "G" if y < 2 else ("q" if y < 7 else "k")
            if x % 13 == 0: c = "k"
            if y == 0: c = "g"
            p.put(x, y, c)
    for y in range(8, 48):
        p.put(15, y, "G"); p.put(16, y, "q"); p.put(17, y, "k")
        if y % 9 == 3: p.put(14, y, "G")
    return p.rows()

def scar_step(fill):
    p = Pix(8, 8)
    for y in range(8):
        for x in range(8):
            if fill: c = "k" if y == 0 or x == 0 else "q"
            else:
                c = "g" if y == 0 else ("G" if y < 6 else "q")
                if x == 0: c = "k"
            p.put(x, y, c)
    return p.rows()

def brazier(frame):
    """A skull on a spiked pole with fel fire in its crown: this stage's lamp. 11x26."""
    p = Pix(11, 26)
    for y in range(9, 25): p.put(5, y, "k"); p.put(6, y, "q")
    for x in range(2, 9): p.put(x, 25, "k")
    p.disc(5.5, 10, 3.2, "w", 2.8)
    p.put(4, 10, "k"); p.put(7, 10, "k"); p.put(5, 12, "k"); p.put(6, 12, "k")
    rnd = random.Random(frame + 7)
    for x in range(2, 10):
        h = 3 + int(4 * abs(math.sin(x * 1.1 + frame * 2))) + rnd.randrange(2)
        for t in range(h): p.put(x, 7 - t, "l" if t < 2 else ("f" if t < h - 1 else "F"))
    return p.rows()

def sludge(frame):
    """The surface of a plague pool, 16x6, two frames of bubbling."""
    p = Pix(16, 6)
    for y in range(6):
        for x in range(16):
            c = "f" if y == 0 and (x + frame * 2) % 3 else ("F" if (x * 3 + y * 5 + frame) % 7 else "k")
            p.put(x, y, c)
    bx = 4 if frame == 0 else 11
    p.put(bx, 0, "l"); p.put(bx - 1, 1, "l"); p.put(bx + 1, 1, "l"); p.put(bx, 1, "w")
    return p.rows()


def add(SPRITES, grid):
    SPRITES["dm_skeleton0"] = grid(skeleton(False), None, "dm_skeleton")
    SPRITES["dm_skeleton1"] = grid(skeleton(True), None, "dm_skeleton")
    SPRITES["dm_horror0"] = grid(horror(False), None, "dm_horror")
    SPRITES["dm_horror1"] = grid(horror(True), None, "dm_horror")
    SPRITES["dm_totem"] = grid(totem(), None, "dm_totem")
    SPRITES["dm_fireball"] = grid(fireball(), None, "dm_fireball")
    SPRITES["dm_bone"] = grid(thrown_bone(), None, "dm_bone")
    SPRITES["dm_glob"] = grid(poison_glob(), None, "dm_glob")
    for w in ("knucklerot", "luzran"):
        for f in (0, 1):
            SPRITES["dm_%s%d" % (w, f)] = grid(abomination(w, f), None, "dm_" + w)
    for f in (0, 1):
        SPRITES["dm_brazier%d" % f] = grid(brazier(f), None, "dm_brazier")
        SPRITES["dm_sludge%d" % f] = grid(sludge(f), None, "dm_sludge")
    SPRITES["dm_scar_sky"] = grid(scar_sky(), None, "dm_scar_sky")
    SPRITES["dm_scar_plain"] = grid(scar_plain(), None, "dm_scar_plain")
    SPRITES["dm_scar_banner"] = grid(scar_banner(), None, "dm_scar_banner")
    SPRITES["dm_scar_ground"] = grid(scar_ground(), None, "dm_scar_ground")
    SPRITES["dm_scar_slab"] = grid(scar_slab(), None, "dm_scar_slab")
    SPRITES["dm_scar_step"] = grid(scar_step(False), None, "dm_scar_step")
    SPRITES["dm_scar_stepfill"] = grid(scar_step(True), None, "dm_scar_stepfill")
