# Copyright (C) 2026 Zudryx. GPL-3.0-or-later.
"""Deatholme's sprites and stage tiles, added to the main sheet by make_art.py.

Everything faces right; the game mirrors sprites for the left. Character
canvases are symmetric about their body's center line, so a mirrored sprite
lands in the same place.
"""
import math, random
from doll import Doll


class Pix:
    """A plain character canvas ('.' is see-through)."""
    def __init__(self, w, h, bg="."):
        self.w, self.h = w, h
        self.g = [[bg] * w for _ in range(h)]
    def put(self, x, y, c, wrap=False):
        x, y = int(x), int(y)
        if wrap: x %= self.w
        if 0 <= x < self.w and 0 <= y < self.h: self.g[y][x] = c
    def get(self, x, y):
        return self.g[y][x] if 0 <= x < self.w and 0 <= y < self.h else "."
    def disc(self, cx, cy, r, c, ry=None, wrap=False):
        ry = ry or r
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - r) - 1, int(cx + r) + 2):
                if ((x - cx) / r) ** 2 + ((y - cy) / ry) ** 2 <= 1: self.put(x, y, c, wrap)
    def rows(self, y0=0, y1=None):
        return ["".join(r) for r in self.g[y0:y1]]


def outline(rows, c="k"):
    """A dark edge around a sprite, so it reads against a busy background.
    Grows the canvas by nothing: edge pixels inside the canvas only."""
    h, w = len(rows), len(rows[0])
    g = [list(r) for r in rows]
    for y in range(h):
        for x in range(w):
            if rows[y][x] == ".":
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < w and 0 <= yy < h and rows[yy][xx] not in ".k":
                        g[y][x] = c
                        break
    return ["".join(r) for r in g]


# ---------------------------------------------------------------- the hunter
# A blood elf in a crimson tabard with gold pauldrons and a cape, long swept
# ears, golden hair, a fel-green eye. 32x34, body centered on x = 16, feet on
# the bottom row.
OX = 8

def hunter(legs="stand", arm="rest", hurt=False):
    d = Doll(32, 34)
    ox = OX
    drop = {"stand": 0, "walk0": 0, "walk1": 0, "crouch": 9, "jump": 5}[legs]
    skin, cloth, dark, trim = "n", "r", "R", "Y"
    if hurt: skin, cloth, dark, trim = "w", "s", "r", "y"
    # legs
    if legs == "stand":
        d.limb((ox + 6.5, 19), (ox + 5, 31), 1.9, dark, 1.6); d.limb((ox + 9.5, 19), (ox + 11, 31), 1.9, dark, 1.6)
        d.ellipse(ox + 4.5, 31.6, 2.4, 1.2, "k"); d.ellipse(ox + 11.5, 31.6, 2.4, 1.2, "k")
    elif legs == "walk0":
        d.limb((ox + 6.5, 19), (ox + 3.5, 31), 1.9, dark, 1.6); d.limb((ox + 9.5, 19), (ox + 13, 31), 1.9, dark, 1.6)
        d.ellipse(ox + 3, 31.6, 2.4, 1.2, "k"); d.ellipse(ox + 13.5, 31.6, 2.4, 1.2, "k")
    elif legs == "walk1":
        d.limb((ox + 7, 19), (ox + 7.5, 25), 1.9, dark, 1.7); d.limb((ox + 7.5, 25), (ox + 6, 31), 1.7, dark, 1.5)
        d.limb((ox + 9, 19), (ox + 10.5, 31), 1.9, dark, 1.6)
        d.ellipse(ox + 6, 31.6, 2.4, 1.2, "k"); d.ellipse(ox + 11, 31.6, 2.4, 1.2, "k")
    elif legs == "crouch":
        d.limb((ox + 7, 27), (ox + 13, 27), 2.0, dark, 1.8); d.limb((ox + 13, 27), (ox + 12, 32), 1.8, dark, 1.6)
        d.limb((ox + 6, 27), (ox + 3, 31), 1.9, dark, 1.6)
        d.ellipse(ox + 12.5, 32.4, 2.4, 1.1, "k"); d.ellipse(ox + 2.5, 32.4, 2.4, 1.1, "k")
    elif legs == "jump":
        d.limb((ox + 7, 23), (ox + 12, 25), 2.0, dark, 1.8); d.limb((ox + 12, 25), (ox + 9, 30), 1.8, dark, 1.6)
        d.limb((ox + 6, 23), (ox + 4, 28), 1.9, dark, 1.6)
        d.ellipse(ox + 9, 30.5, 2.3, 1.1, "k"); d.ellipse(ox + 3.5, 28.5, 2.3, 1.1, "k")
    y = drop
    # cape, body, belt, pauldrons
    d.limb((ox + 6, 9 + y), (ox + 1.5, 24 + min(y, 4)), 2.4, dark, 3.2)
    d.limb((ox + 8, 10 + y), (ox + 8, 20 + y), 3.4, cloth, 3.0)
    d.dots([(x, 15 + y) for x in range(ox + 5, ox + 12)], trim)
    d.limb((ox + 8, 10.5 + y), (ox + 8, 14 + y), 0.6, trim)
    d.ellipse(ox + 5, 10 + y, 2.4, 1.8, trim); d.ellipse(ox + 11, 10 + y, 2.4, 1.8, trim)
    # the whip arm
    if arm == "rest":
        d.limb((ox + 11, 11 + y), (ox + 12, 18 + y), 1.4, cloth, 1.2); d.ellipse(ox + 12, 19 + y, 1.2, 1.2, skin)
        d.limb((ox + 12, 20 + y), (ox + 14, 25 + y), 0.7, "f")
    elif arm == "back":                                   # wound up behind the head
        d.limb((ox + 6, 10 + y), (ox + 2, 5 + y), 1.4, cloth, 1.2); d.ellipse(ox + 1.5, 4.5 + y, 1.2, 1.2, skin)
    elif arm == "up":                                     # coming over
        d.limb((ox + 10, 10 + y), (ox + 12, 3 + y), 1.4, cloth, 1.2); d.ellipse(ox + 12.5, 2.5 + y, 1.2, 1.2, skin)
    elif arm == "fwd":                                    # cracked out
        d.limb((ox + 11, 11 + y), (ox + 16, 10 + y), 1.4, cloth, 1.2); d.ellipse(ox + 17, 10 + y, 1.2, 1.2, skin)
    elif arm == "throw":
        d.limb((ox + 11, 11 + y), (ox + 15, 7 + y), 1.4, cloth, 1.2); d.ellipse(ox + 15.5, 6.5 + y, 1.2, 1.2, skin)
    elif arm == "flail":                                  # knocked back
        d.limb((ox + 11, 11 + y), (ox + 14, 5 + y), 1.4, cloth, 1.2); d.ellipse(ox + 14.5, 4.5 + y, 1.2, 1.2, skin)
    # head
    d.ellipse(ox + 9, 5.5 + y, 2.8, 3.2, skin)
    d.limb((ox + 10.5, 5 + y), (ox + 15, 1.5 + y), 0.9, skin, 0.4)
    d.ellipse(ox + 7.5, 3.5 + y, 3.2, 2.6, "y")
    d.limb((ox + 6.5, 5 + y), (ox + 3.5, 11 + y), 1.6, "y", 1.0)
    d.dots([(ox + 10, 5 + y)], "f")
    return [r for r in ("".join(row) for row in d.px)]


def dead_hunter():
    d = Doll(32, 34)
    d.ellipse(16, 31, 11, 2.4, "R")
    d.limb((6, 31), (24, 31), 2.2, "r", 2.2)
    d.ellipse(25, 30.5, 2.6, 2.2, "n"); d.ellipse(27, 29.8, 2.4, 1.6, "y")
    d.dots([(x, 30) for x in range(13, 17)], "Y")
    d.ellipse(5, 32, 2.3, 1.1, "k")
    return ["".join(r) for r in d.px]


def whip(level, back=False, up=False):
    """The fel chain. Cracked out: bold links to a spiked tip, drawn from the
    hand outward. back/up: the short trail behind or above the arm."""
    if back:
        p = Pix(10, 12)
        for i in range(5):
            p.put(9 - i * 2, 11 - i * 2, "F"); p.put(8 - i * 2, 11 - i * 2, "l")
        return p.rows()
    if up:
        p = Pix(6, 12)
        for i in range(6):
            p.put(2 + (i % 2), 11 - i * 2, "F"); p.put(3 - (i % 2), 10 - i * 2, "l")
        return p.rows()
    length = 24 if level < 3 else 36
    p = Pix(length + 4, 7)
    links = (length - 4) // 3
    for i in range(links):
        x = i * 3
        main, hi = ("F", "l") if level >= 2 else ("O", "o")    # leather-brown first, fel chain after
        p.put(x, 2, main); p.put(x + 1, 2, main); p.put(x, 4, main); p.put(x + 1, 4, main)
        p.put(x, 3, hi); p.put(x + 1, 3, hi); p.put(x + 2, 3, "f" if level >= 2 else "d")
    tx = links * 3 + 1
    tip = "l" if level >= 2 else "o"
    p.disc(tx, 3, 2.0, tip)
    if level >= 2:
        for dx, dy in ((0, -3), (3, 0), (0, 3), (2, -2), (2, 2)): p.put(tx + dx, 3 + dy, "f")
    return p.rows()


# ---------------------------------------------------------------- the Scourge

def ghoul(frame):
    d = Doll(18, 32)
    if frame == 0:
        d.limb((7, 20), (5, 31), 1.6, "u", 1.3); d.limb((10, 20), (12, 30), 1.6, "u", 1.3)
    else:
        d.limb((7, 20), (8, 31), 1.6, "u", 1.3); d.limb((10, 20), (10, 30), 1.6, "u", 1.3)
    d.limb((8, 9), (9, 21), 3.0, "U", 2.6)
    ay = 0 if frame == 0 else 1.5
    d.limb((8, 11), (1.5, 15 + ay), 1.3, "u", 1.0); d.limb((9, 11), (2.5, 17 + ay), 1.3, "u", 1.0)
    d.ellipse(7.5, 6, 3.0, 3.2, "u")
    d.dots([(6, 5), (8, 5)], "Y")
    d.dots([(6, 8), (7, 8), (8, 8)], "k")
    d.dots([(9, 13), (8, 15), (10, 17)], "v")
    return outline([r[::-1] for r in ("".join(row) for row in d.px)])        # face right


def bat(frame):
    d = Doll(16, 10)
    d.ellipse(8, 5, 2.4, 2.0, "P")
    if frame == 0:
        d.limb((7, 4), (1, 1), 1.4, "P", 0.5); d.limb((9, 4), (15, 1), 1.4, "P", 0.5)
        d.dots([(2, 2), (4, 3), (14, 2), (12, 3)], "k")
    else:
        d.limb((7, 5), (1, 8), 1.4, "P", 0.5); d.limb((9, 5), (15, 8), 1.4, "P", 0.5)
        d.dots([(2, 7), (4, 6), (14, 7), (12, 6)], "k")
    d.dots([(7, 5), (9, 5)], "l")
    d.dots([(7, 2), (9, 2)], "P")                                     # ears
    return outline(["".join(r) for r in d.px])


def lynx(leap):
    """A Ghostclaw lynx: spectral grey-violet, banded, glowing eyes."""
    d = Doll(26, 16)
    if not leap:
        d.ellipse(10, 10, 7, 3.6, "p")                                # body, low
        d.limb((5, 11), (3, 15), 1.3, "p", 1.1); d.limb((14, 11), (16, 15), 1.3, "p", 1.1)
        d.limb((8, 12), (8, 15), 1.2, "P", 1.0)
        d.ellipse(18.5, 8, 3.4, 3.0, "m")                             # head
        d.dots([(17, 4), (17, 5), (21, 4), (21, 5)], "m")             # tufted ears
        d.dots([(17, 3), (21, 3)], "k")
        d.limb((3, 9), (0.5, 5), 1.0, "p", 0.8)                       # tail up
    else:
        d.limb((3, 9), (19, 6), 3.2, "p", 2.8)                        # stretched mid-leap
        d.limb((17, 7), (24, 10), 1.3, "p", 1.0); d.limb((15, 8), (22, 12), 1.3, "P", 1.0)
        d.limb((5, 10), (0.5, 14), 1.3, "p", 1.0)
        d.ellipse(21, 4.5, 3.2, 2.8, "m")
        d.dots([(20, 1), (23, 1)], "m")
        d.limb((3, 8), (0.5, 3), 1.0, "p", 0.8)
    for x in range(6, 16, 3):
        for y in range(5, 13):
            if d.px[y][x] == "p": d.px[y][x] = "P"
    ex = 20 if not leap else 22
    ey = 7 if not leap else 4
    d.dots([(ex, ey)], "c")
    return outline(["".join(r) for r in d.px])


def banshee(frame):
    """The Wailing Banshee: a pale, drifting spirit with streaming hair."""
    d = Doll(40, 34)
    sway = 0 if frame == 0 else 2
    # the robe, fraying into wisps
    d.fill(lambda x, y: 12 <= y <= 31 and abs(x - 20) <= 4 + (y - 12) * 0.45, "u")
    d.fill(lambda x, y: 12 <= y <= 31 and abs(x - 20) <= 2 + (y - 12) * 0.25, "w")
    for k in range(7):
        x = 10 + k * 3 + (sway if k % 2 else -sway)
        for y in range(28, 34):
            if (y + k) % 3: d.px[y][min(39, max(0, x))] = "u" if (y + k) % 2 else "U"
    # arms flung wide
    up = -3 if frame == 0 else 0
    d.limb((17, 14), (4, 9 + up), 1.3, "u", 0.8); d.limb((23, 14), (36, 9 + up), 1.3, "u", 0.8)
    for hx in (3, 37):
        d.dots([(hx, 8 + up), (hx - 1 if hx < 20 else hx + 1, 9 + up)], "w")
    # head and hair
    d.ellipse(20, 8, 3.2, 3.6, "w")
    d.limb((17, 6), (11 - sway, 20), 1.6, "g", 0.8); d.limb((23, 6), (29 + sway, 20), 1.6, "g", 0.8)
    d.ellipse(20, 5, 3.6, 2.4, "g")
    d.dots([(19, 8), (21, 8)], "k")
    d.dots([(19, 11), (20, 11), (21, 11), (20, 12)], "k")              # the wail
    return outline(["".join(r) for r in d.px], "v")


def puff(k):
    p = Pix(16, 16)
    r = 2 + k * 2.2
    cols = ("w", "c", "u", "U")
    for a in range(0, 360, 30 if k < 2 else 20):
        t = math.radians(a + k * 15)
        p.disc(8 + math.cos(t) * r, 8 + math.sin(t) * r, 1.6 - k * 0.3, cols[min(3, k)])
    if k == 0: p.disc(8, 8, 2.5, "w")
    return p.rows()


# ---------------------------------------------------------------- items

def shard(big):
    if big:
        rows = ["....w.....", "...wmw....", "..wmmmw...", ".wmmPmmw..", "wmmPPPmmw.", ".mmPmPmm..",
                "..mPmPm...", "...mPm....", "....m.....", "....P....."]
    else:
        rows = ["..w..", ".wmw.", "wmPmw", ".mPm.", "..m..", "..P.."]
    return rows

def crystal():
    return ["....l.....", "...lfl....", "..lfFfl...", ".lfFwFfl..", "lfFwwwFfl.", ".fFFwFFf..",
            "..fFFFf...", "...fFf....", "....F.....", "...kkk...."]

def roast():
    return ["......wg...", ".....wg....", "..oooOO....", ".ooOOOOO...", "ooOOdOOOO..", "oOOdOOOOO..",
            ".OOOOOOd...", "..dddd....."]

def moneybag(col):
    hi, mid, lo = {"r": ("s", "r", "R"), "U": ("u", "U", "v"), "w": ("w", "g", "G")}[col]
    rows = ["...bb....", "..b..b...", "...bb....", "..MMMM...", ".HMMMMM..", "HMMYMMMM.",
            "MMYYYMMM.", ".MMYMMLL.", "..LLLL..."]
    return [r.replace("H", hi).replace("M", mid).replace("L", lo) for r in rows]

def dagger():
    return ["..........g.", "kkkYwwwwwwww", "kYYYgggggggw", "..........g."]

def axe(frame):
    base = Pix(12, 12)
    # haft
    for t in range(9): base.put(2 + t, 10 - t, "O")
    for t in range(9): base.put(3 + t, 10 - t, "d")
    # blade
    base.disc(9, 3, 3.2, "g"); base.disc(8.5, 3.5, 2.0, "w")
    base.put(11, 0, "G"); base.put(11, 6, "G")
    rows = base.rows()
    for _ in range(frame):
        rows = ["".join(rows[len(rows) - 1 - x][y] for x in range(len(rows))) for y in range(len(rows[0]))]
    return rows

def lamp(frame):
    p = Pix(9, 25)
    for y in range(7, 23): p.put(4, y, "Y"); p.put(5, y, "b")
    for x in range(1, 8): p.put(x, 23, "b"); p.put(x, 24, "k")
    r = 3.4 if frame == 0 else 3.0
    p.disc(4.5, 4, r, "c"); p.disc(4.5, 4, 2 if frame == 0 else 1.6, "w")
    if frame == 0: p.put(4, 0, "c"); p.put(0, 4, "c"); p.put(8, 4, "c")
    else: p.put(5, 0, "u"); p.put(1, 5, "u"); p.put(8, 3, "u")
    return p.rows()

def icon():
    """The cabinet icon on the arcade menu: the hunter's head and the whip."""
    p = Pix(18, 12)
    p.disc(5, 6, 3.4, "n"); p.disc(4, 3.5, 3.6, "y", 2.4)
    for t in range(5): p.put(7 + t, 5 - t // 2, "n")
    p.put(6, 6, "f")
    for i in range(3):
        x = 10 + i * 3
        p.put(x, 8, "F"); p.put(x + 1, 8, "F"); p.put(x, 10, "F"); p.put(x + 1, 10, "F"); p.put(x, 9, "l"); p.put(x + 1, 9, "l")
    p.put(17, 9, "l"); p.put(17, 8, "f"); p.put(17, 10, "f")
    return p.rows()


# ---------------------------------------------------------------- the stage, as tiles

def sky_layer():
    """Sky, moon, clouds and the far city: 256 wide, rows 40-140 of the screen,
    wrapping left to right so it can scroll for ever."""
    W, top = 256, 40
    p = Pix(W, 100, "k")
    rnd = random.Random(11)
    put = lambda x, y, c: p.put(x, y - top, c, wrap=True)
    bands = [(top, "k"), (48, "v"), (66, "P"), (86, "p"), (104, "m"), (114, "p")]
    for y in range(top, 140):
        for x in range(W):
            i = max(k for k, (y0, _) in enumerate(bands) if y >= y0)
            c = bands[i][1]
            if i + 1 < len(bands):
                ny, nc = bands[i + 1]
                if ny - y <= 3 and (x + y) % 2 == 0: c = nc
                if ny - y <= 1: c = nc if (x + y) % 2 else c
            put(x, y, c)
    for _ in range(70):
        put(rnd.randrange(W), rnd.randrange(top, 74), rnd.choice("wwgGp"))
    for x, y in ((30, 50), (120, 46), (170, 58), (232, 48)):
        put(x, y, "w"); put(x - 1, y, "g"); put(x + 1, y, "g"); put(x, y - 1, "g"); put(x, y + 1, "g")
    def disc(cx, cy, r, c):
        for y in range(int(cy - r) - 1, int(cy + r) + 2):
            for x in range(int(cx - r) - 1, int(cx + r) + 2):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r: put(x, y, c)
    disc(206, 64, 13, "g"); disc(204, 62, 11.5, "w")
    for cx, cy, r in ((200, 58, 2.5), (210, 66, 3), (203, 69, 1.6), (212, 57, 1.5), (198, 66, 1.4)): disc(cx, cy, r, "g")
    for y in range(50, 79):
        for x in range(206, 220):
            if (x - 206) ** 2 + (y - 64) ** 2 <= 169 and (x - 199) ** 2 + (y - 63) ** 2 > 196: put(x, y, "G")
    def cloud(x0, y0, length, thick):
        for k in range(length):
            h = thick * (1 - abs(k - length / 2) / (length / 2)) ** 0.7
            for t in range(int(h) + 1):
                c = "p" if t < h * 0.5 else "P"
                if t == int(h): c = "v"
                put(x0 + k, y0 + t - int(h / 2), c)
                if t == 0 and k % 3 == 0: put(x0 + k, y0 - int(h / 2) - 1, "p")
    for args in ((-10, 62, 90, 4), (150, 72, 120, 5), (60, 54, 60, 3), (180, 52, 50, 3), (100, 82, 80, 4)): cloud(*args)
    for x in range(W):
        if x % 7 < 4: put(x, 80 + (x // 37) % 3, "p")
    def spire(x0, base, w, h, body, roof, lit):
        t0 = base - h
        for y in range(t0, base):
            for x in range(x0, x0 + w): put(x, y, body)
            put(x0 + w - 1, y, roof)
        rh = w * 2
        for k in range(rh):
            half = (w / 2 + 1) * (1 - k / rh) ** 1.6
            cx = x0 + w / 2 - 0.5
            for x in range(int(cx - half), int(cx + half) + 1): put(x, t0 - k, roof)
        for k in range(rh, rh + w): put(int(x0 + w / 2), t0 - k, roof)
        put(x0 - 1, t0, roof); put(x0 + w, t0, roof); put(x0 - 2, t0 + 1, roof); put(x0 + w + 1, t0 + 1, roof)
        for y in range(t0 + 3, base - 2, 5):
            if rnd.random() < 0.6:
                put(x0 + w // 2, y, lit); put(x0 + w // 2, y + 1, lit if rnd.random() < 0.5 else body)
    for x0, w, h in ((4, 9, 34), (22, 6, 22), (40, 11, 44), (66, 7, 26), (90, 8, 30), (116, 13, 50), (146, 7, 24),
                     (170, 9, 36), (196, 6, 20), (222, 10, 40), (246, 7, 28)):
        spire(x0, 126, w, h, "U", "v", "y")
    for x in range(W):
        for y in range(112 + (2 if x % 8 < 4 else 0), 128): put(x, y, "U")
    for x0, w, h in ((-4, 12, 30), (48, 10, 24), (100, 14, 38), (150, 9, 20), (204, 12, 32)):
        spire(x0, 136, w, h, "v", "k", "o")
    for y in range(108, 136):
        for x in range(78, 90): put(x, y, "v")
    for x in range(78, 90):
        for y in range(104, 108 + (x * 7) % 5): put(x, y, "v")
    for x in range(W):
        for y in range(128, 140): put(x, y, "v" if (x // 3 + y) % 6 else "P")
    return p.rows()


def forest_layer():
    """A dead tree line in silhouette: 128 wide, wrapping, 22 tall."""
    p = Pix(128, 22)
    for x0 in range(0, 128, 13):
        h = 14 + (x0 * 7) % 8
        xx = x0 + (x0 * 3) % 5
        for y in range(21 - h, 22): p.put(xx, y, "k", True); p.put(xx + 1, y, "k", True)
        for k in range(3):
            by = 21 - h + 4 + k * 5
            for t in range(6 - k):
                p.put(xx + 2 + t, by - t // 2, "k", True); p.put(xx - 1 - t, by + 1 - t // 2, "k", True)
    return p.rows()


WALL_TOP = 6          # rows of broken edge above the wall line
def wall_tile():
    """80 wide, wrapping: a carved pillar, a gold-trimmed arch with a hanging
    lantern in its dark hall, shaded stone, moss and ivy. 44 tall: the wall
    runs from screen row 132 to the ground at 176."""
    W, H = 80, 44
    p = Pix(W, H)
    rnd = random.Random(5)
    base = WALL_TOP                       # the wall line inside the tile
    for y in range(base, H):
        row = (y - base) // 7
        for x in range(W):
            off = 7 if row % 2 else 0
            bx, by = (x + off) % 14, (y - base) % 7
            seed = ((x + off) // 14) * 31 + row * 17
            tone = "G" if seed % 5 else "g"
            if seed % 7 == 3: tone = "q"
            c = tone
            if by == 0 or bx == 0: c = "k"
            elif by == 1 or bx == 1: c = "g" if tone != "g" else "w"
            elif by == 6 or bx == 13: c = "q"
            p.put(x, y, c)
    for x in range(W):                                    # broken top edge, moss
        dip = (x * 13) % 4 if 52 <= x < 72 else 0
        for y in range(base - 1, base + dip): p.put(x, y, ".")
        p.put(x, base + dip, "F" if (x * 5) % 9 < 4 else "g")
        if (x * 7) % 11 < 3: p.put(x, base + dip + 1, "f")
    x, y = 60, base + 4                                   # a crack
    while y < H - 2:
        p.put(x, y, "k"); y += 1; x += rnd.choice((-1, 0, 0, 1))
    # the arch
    ax, aw = 14, 34
    cx, r = ax + aw / 2, aw / 2
    top = base + 6
    for y in range(top, H):
        for x in range(ax, ax + aw):
            if y >= top + r or (x - cx + 0.5) ** 2 + (y - (top + r)) ** 2 <= r * r:
                d = y - top
                p.put(x, y, "k" if d < 8 else ("v" if (x + y) % 3 else "k"))
    for a in range(0, 181, 12):
        t = math.radians(a)
        for rr in (r + 1, r + 2):
            p.put(round(cx - 0.5 + math.cos(t) * rr), round(top + r - math.sin(t) * rr), "w" if (a // 12) % 2 else "g")
    for a in range(0, 181, 3):
        t = math.radians(a)
        p.put(round(cx - 0.5 + math.cos(t) * (r + 3)), round(top + r - math.sin(t) * (r + 3)), "Y")
    p.disc(cx - 0.5, top - 2, 2.2, "Y"); p.put(round(cx - 0.5), top - 2, "y")
    lx = int(cx)
    for y in range(top + 4, top + 12): p.put(lx, y, "G")
    for y in range(top + 12, top + 18):
        for x in range(lx - 2, lx + 3): p.put(x, y, "c" if abs(x - lx) < 2 and top + 13 <= y <= top + 16 else "b")
    p.put(lx, top + 14, "w")
    for x in range(lx - 6, lx + 7):
        if x % 2: p.put(x, H - 2, "U")
    # the pillar at the tile's left edge (half on each side of the seam)
    for y in range(base - 4, H):
        for k in range(6):
            x = (k - 3) % W
            c = "k" if k == 0 else ("g" if k == 1 else ("w" if k == 2 else ("G" if k < 5 else "q")))
            p.put(x, y, c)
    for k in range(-5, 5):
        p.put(k % W, base - 5, "Y"); p.put(k % W, base - 4, "b"); p.put(k % W, H - 3, "g"); p.put(k % W, H - 2, "q")
    for y in range(base + 2, H - 4, 4): p.put(0, y, "G")
    # ivy
    for x0, ln in ((8, 18), (54, 24), (70, 12)):
        x = x0
        for y in range(base, base + ln):
            p.put(x, y, "F")
            if y % 2 == 0: p.put(x + rnd.choice((-1, 1)), y, "f")
            if y % 3 == 0: p.put(x + 1, y, "F"); p.put(x - 1, y + 1, "f")
            x += rnd.choice((-1, 0, 0, 1))
    return p.rows()


def banner():
    p = Pix(13, 30)
    for x in range(0, 13): p.put(x, 0, "b")
    for y in range(1, 30):
        for x in range(1, 12):
            if y > 24 and (x - 1) % 4 == (y % 4) or (y > 26 and (x - 1) % 3 == 0): continue
            c = "r" if x > 2 else "R"
            if x == 11 or (y % 9 == 0 and x > 1): c = "R"
            p.put(x, y, c)
        if y < 24: p.put(1, y, "Y"); p.put(11, y, "Y")
    for r, row in enumerate(["..Y.Y.Y..", "...YYY...", ".Y.YYY.Y.", "..YY.YY..", "...Y.Y...", "....Y...."]):
        for k, v in enumerate(row):
            if v == "Y": p.put(2 + k, 7 + r, "Y")
    return p.rows()


def tree():
    """A gnarled dead tree, bone-grey: 30 wide, 86 tall, roots on the bottom row."""
    W, H = 30, 86
    p = Pix(W, H)
    x0 = 15
    for y in range(0, H):
        sway = int(2 * math.sin(y * 0.15))
        for dx in range(-2, 3):
            c = "g" if dx < 0 else ("G" if dx < 2 else "q")
            if abs(dx) == 2: c = "k"
            p.put(x0 + dx + sway, y, c)
        if y % 6 == 0: p.put(x0 + sway, y, "q")
    for ky in (14, 30): p.disc(x0 + 1, ky, 1.2, "q")
    def branch(x, y, d, n, depth):
        for t in range(n):
            x += d; y -= 1 if t % 2 else 0
            p.put(x, y, "g"); p.put(x, y + 1, "G")
            if depth and t == n // 2:
                branch(x, y, d, n // 2 + 1, depth - 1); branch(x, y, -d, n // 3 + 1, depth - 1)
    for k in range(5):
        branch(x0 + (2 if k % 2 else -2), 4 + k * 7, 1 if k % 2 else -1, 11 - k, 2)
    for dx in range(-6, 7):
        p.put(x0 + dx, H - 1, "k"); p.put(x0 + dx, H - 2, "q" if abs(dx) > 2 else "G")
    return p.rows()


def ground_tile():
    """64 wide, 48 tall, wrapping: worn red-gold paving, gold edge on top."""
    W, H = 64, 48
    p = Pix(W, H)
    for y in range(H):
        row = y // 8
        for x in range(W):
            off = 8 if row % 2 else 0
            bx, by = (x + off) % 16, y % 8
            seed = ((x + off) // 16) * 13 + row * 7
            tone = ("R", "r", "O", "r")[seed % 4]
            c = tone
            if by == 0 or bx == 0: c = "k"
            elif by == 1: c = {"R": "r", "r": "s", "O": "o"}[tone]
            elif by == 7 or bx == 15: c = {"R": "k", "r": "R", "O": "d"}[tone]
            elif (x * 3 + y * 5) % 23 == 0: c = {"R": "k", "r": "R", "O": "d"}[tone]
            p.put(x, y, c)
    for x in range(W): p.put(x, 0, "Y" if x % 4 else "y")
    rnd = random.Random(2)
    x, y = 40, 2
    while y < H:
        p.put(x, y, "k"); y += 1; x += rnd.choice((-1, 0, 1))
    for (x, y) in ((10, 20), (52, 34)):
        p.disc(x, y, 3, "G", 2); p.disc(x - 1, y - 1, 1.5, "g", 1)
    return p.rows()


def weeds():
    p = Pix(5, 3)
    for k in range(3): p.put(k, 2 - (k % 2), "F")
    p.put(1, 0, "f"); p.put(3, 1, "f"); p.put(4, 2, "F")
    return p.rows()

def bones():
    return [".ggg.......", "gwwwg......", "gkwkg......", ".gwg.wgggw.", ".g.g......."]

def ledge_tile():
    """32 wide, 16 tall: carved crimson stone, gold trim, a corbel under it."""
    p = Pix(32, 16)
    for y in range(9):
        for x in range(32):
            c = "r" if ((x // 16) + (y // 9)) % 2 else "R"
            if y == 1: c = "s"
            if y == 8 or x % 16 == 0: c = "k"
            p.put(x, y, c)
    for x in range(32):
        p.put(x, 0, "Y")
        if x % 4 == 0: p.put(x, 4, "Y")
    for k in range(7):
        for x in range(8 - 3 + k // 2, 8 + 4 - k // 2): p.put(x, 9 + k, "R" if k < 6 else "k")
    p.put(8, 10, "Y")
    return p.rows()

def stair_block(fill):
    p = Pix(8, 8)
    for y in range(8):
        for x in range(8):
            if fill: c = "k" if y == 0 or x == 0 else "R"
            else:
                c = "s" if y == 0 else ("r" if y < 6 else "R")
                if x == 0: c = "k"
            p.put(x, y, c)
    return p.rows()

def pit_edge():
    """The broken lip of a pit: 6 wide, 48 tall."""
    p = Pix(6, 48)
    for y in range(48):
        w = 6 - (y // 6) % 3 if y > 3 else 6
        for x in range(w): p.put(x, y, "R" if x < w - 1 else "k")
    for x in range(6): p.put(x, 0, "Y")
    return p.rows()

def gate():
    """The iron gate that closes behind you in the boss's courtyard: 16x48."""
    p = Pix(16, 48)
    for y in range(48):
        for x in range(16):
            if x % 5 == 1 or x % 5 == 2: p.put(x, y, "G" if x % 5 == 1 else "q")
            if y % 12 == 4: p.put(x, y, "q")
    for x in range(16): p.put(x, 0, "k"); p.put(x, 1, "Y")
    for x in range(1, 16, 5): p.put(x, 2, "g"); p.put(x + 1, 2, "g")
    return p.rows()


def add(SPRITES, grid):
    poses = {
        "stand": ("stand", "rest"), "walk0": ("walk0", "rest"), "walk1": ("walk1", "rest"),
        "crouch": ("crouch", "rest"), "jump": ("jump", "rest"),
        "a0": ("stand", "back"), "a1": ("stand", "up"), "a2": ("stand", "fwd"),
        "c0": ("crouch", "back"), "c1": ("crouch", "up"), "c2": ("crouch", "fwd"),
        "j0": ("jump", "back"), "j1": ("jump", "up"), "j2": ("jump", "fwd"),
        "throw": ("stand", "throw"), "cthrow": ("crouch", "throw"),
        "s0": ("walk0", "rest"), "s1": ("walk1", "rest"),
    }
    for name, (legs, arm) in poses.items():
        SPRITES["dm_hero_" + name] = grid(outline(hunter(legs, arm)), None, "dm_hero_" + name)
    SPRITES["dm_hero_hurt"] = grid(outline(hunter("jump", "flail", hurt=True)), None, "dm_hero_hurt")
    SPRITES["dm_hero_dead"] = grid(dead_hunter(), None, "dm_hero_dead")
    for lv in (1, 2, 3):
        SPRITES["dm_whip%d" % lv] = grid(whip(lv), None, "dm_whip")
    SPRITES["dm_whip_back"] = grid(whip(1, back=True), None, "dm_whip_back")
    SPRITES["dm_whip_up"] = grid(whip(1, up=True), None, "dm_whip_up")
    for f in (0, 1):
        SPRITES["dm_ghoul%d" % f] = grid(ghoul(f), None, "dm_ghoul")
        SPRITES["dm_bat%d" % f] = grid(bat(f), None, "dm_bat")
        SPRITES["dm_banshee%d" % f] = grid(banshee(f), None, "dm_banshee")
        SPRITES["dm_lamp%d" % f] = grid(lamp(f), None, "dm_lamp")
    SPRITES["dm_lynx_sit"] = grid(lynx(False), None, "dm_lynx")
    SPRITES["dm_lynx_leap"] = grid(lynx(True), None, "dm_lynx")
    for k in range(4):
        SPRITES["dm_puff%d" % k] = grid(puff(k), None, "dm_puff")
        SPRITES["dm_axe%d" % k] = grid(axe(k), None, "dm_axe")
    SPRITES["dm_shard"] = grid(shard(False), None, "dm_shard")
    SPRITES["dm_shard_big"] = grid(shard(True), None, "dm_shard_big")
    SPRITES["dm_crystal"] = grid(crystal(), None, "dm_crystal")
    SPRITES["dm_roast"] = grid(roast(), None, "dm_roast")
    for c in ("r", "U", "w"):
        SPRITES["dm_bag_" + c] = grid(moneybag(c), None, "dm_bag")
    SPRITES["dm_dagger"] = grid(dagger(), None, "dm_dagger")
    SPRITES["dm_icon"] = grid(icon(), None, "dm_icon")
    SPRITES["dm_sky"] = grid(sky_layer(), None, "dm_sky")
    SPRITES["dm_forest"] = grid(forest_layer(), None, "dm_forest")
    SPRITES["dm_wall"] = grid(wall_tile(), None, "dm_wall")
    SPRITES["dm_banner"] = grid(banner(), None, "dm_banner")
    SPRITES["dm_tree"] = grid(tree(), None, "dm_tree")
    SPRITES["dm_ground"] = grid(ground_tile(), None, "dm_ground")
    SPRITES["dm_weeds"] = grid(weeds(), None, "dm_weeds")
    SPRITES["dm_bones"] = grid(bones(), None, "dm_bones")
    SPRITES["dm_ledge"] = grid(ledge_tile(), None, "dm_ledge")
    SPRITES["dm_step"] = grid(stair_block(False), None, "dm_step")
    SPRITES["dm_stepfill"] = grid(stair_block(True), None, "dm_stepfill")
    SPRITES["dm_pitedge"] = grid(pit_edge(), None, "dm_pitedge")
    SPRITES["dm_gate"] = grid(gate(), None, "dm_gate")
