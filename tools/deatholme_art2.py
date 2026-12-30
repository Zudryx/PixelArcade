# Copyright (C) 2026 Zudryx. GPL-3.0-or-later.
"""Deatholme stage 2 (Windrunner Village and the Spire): sprites and tiles,
added to the main sheet by make_art.py after deatholme_art."""
import math, random
from doll import Doll
from deatholme_art import Pix, outline, puff

def ranger(draw):
    """A Fallen Ranger: an undead elf archer in a rotted green cloak, drawing a bow."""
    d = Doll(24, 32)
    d.limb((9, 20), (7, 31), 1.6, "q", 1.3); d.limb((12, 20), (14, 31), 1.6, "q", 1.3)
    d.ellipse(6.5, 31.4, 2.2, 1.0, "k"); d.ellipse(14.5, 31.4, 2.2, 1.0, "k")
    d.limb((9, 10), (5, 24), 2.4, "d", 3.0)               # the cloak, rotted leather
    d.limb((10.5, 10), (10.5, 21), 3.0, "F", 2.6)
    d.dots([(x, 16) for x in range(8, 14)], "O")
    d.ellipse(11, 5.5, 2.8, 3.2, "u")                    # pale dead face
    d.limb((9, 3), (8, 9), 2.6, "d", 1.4)               # hood
    d.ellipse(10.5, 3.2, 3.4, 2.4, "d")
    d.limb((12.5, 5), (16, 1.5), 0.9, "u", 0.4)          # long ear
    d.dots([(12, 5)], "l")                                # a green-glowing eye
    # the bow, drawn
    for t in range(-9, 10):
        bx = 19 + int(2.6 * math.cos(t / 9 * math.pi / 2))
        d.dots([(bx, 12 + t)], "O")
    if draw:
        d.dots([(x, 12) for x in range(11, 20)], "g")    # an arrow along the string
        d.dots([(20, 12), (21, 12)], "w")
    for y in range(3, 22):                               # the string: drawn back, or straight once loosed
        d.dots([(13 + round(abs(y - 12) * 0.62) if draw else 19, y)], "w")
    d.limb((12, 11), (18, 12), 1.2, "F", 1.0)            # bow arm
    d.limb((12, 11), (12, 13), 1.2, "F", 1.0)
    return outline(["".join(r) for r in d.px])


def shade():
    """A shade: a hooded shadow drifting in the air, eyes like coals."""
    d = Doll(18, 26)
    d.fill(lambda x, y: 4 <= y <= 25 and abs(x - 9) <= 3 + (y - 4) * 0.25 and not (y > 20 and (x + y) % 3 == 0), "P")
    d.fill(lambda x, y: 6 <= y <= 22 and abs(x - 9) <= 1 + (y - 6) * 0.15, "v")
    d.ellipse(9, 6, 3.6, 3.8, "P")
    d.ellipse(9, 7, 2.4, 2.4, "k")
    d.dots([(8, 7), (10, 7)], "s")
    d.limb((6, 11), (1, 15), 1.0, "P", 0.5); d.limb((12, 11), (17, 14), 1.0, "P", 0.5)
    return outline(["".join(r) for r in d.px], "v")


def gargoyle(frame, scale=1.0):
    """A stone gargoyle, wings spread, horns, green fel eyes."""
    w, h = int(28 * scale), int(22 * scale)
    d = Doll(w, h)
    k = scale
    up = (-4 if frame == 0 else 3) * k
    # wings: a bony arm to the tip, then a scalloped membrane back to the body
    def inside(px, py, poly):
        c = False
        for i in range(len(poly)):
            x1, y1 = poly[i]; x2, y2 = poly[i - 1]
            if (y1 > py) != (y2 > py) and px < (x2 - x1) * (py - y1) / (y2 - y1) + x1: c = not c
        return c
    cx = w / 2
    for side in (-1, 1):
        tip = (cx + side * 13.5 * k, 2 * k + up)
        poly = [(cx + side * 2 * k, 8 * k), tip,
                (cx + side * 12.5 * k, 13 * k + up * 0.3), (cx + side * 10 * k, 11 * k + up * 0.2),
                (cx + side * 8 * k, 14 * k + up * 0.15), (cx + side * 5.5 * k, 12 * k),
                (cx + side * 3.5 * k, 14 * k)]
        d.fill(lambda x, y, p=poly: inside(x + 0.5, y + 0.5, p), "q")
        d.limb((cx + side * 2 * k, 8 * k), tip, 1.0 * k, "G", 0.5 * k)          # the wing's arm
        for fx, fy in ((12.5, 13 + up / k * 0.3), (8, 14 + up / k * 0.15)):    # finger bones
            d.limb((cx + side * 7 * k, 5 * k + up * 0.5), (cx + side * fx * k, fy * k), 0.5 * k, "G", 0.3 * k)
    d.ellipse(w / 2, 11 * k, 4 * k, 5 * k, "g")          # body
    d.ellipse(w / 2, 5.5 * k, 3 * k, 2.8 * k, "g")       # head
    d.limb((w / 2 - 2 * k, 4 * k), (w / 2 - 4 * k, 1 * k), 0.7 * k, "w", 0.3 * k)   # horns
    d.limb((w / 2 + 2 * k, 4 * k), (w / 2 + 4 * k, 1 * k), 0.7 * k, "w", 0.3 * k)
    d.dots([(round(w / 2 - 1.2 * k), round(5.5 * k)), (round(w / 2 + 1.2 * k), round(5.5 * k))], "l")
    d.limb((w / 2 - 2 * k, 15 * k), (w / 2 - 3 * k, 20 * k), 1.1 * k, "G", 0.8 * k)   # clawed legs
    d.limb((w / 2 + 2 * k, 15 * k), (w / 2 + 3 * k, 20 * k), 1.1 * k, "G", 0.8 * k)
    d.limb((w / 2, 15 * k), (w / 2 + side * 0, 21 * k), 0.6 * k, "q", 0.3 * k)          # tail
    return outline(["".join(r) for r in d.px])


def acolyte():
    """A Deatholme Acolyte: a cultist in black and violet, a skull mask, a fel bolt in hand."""
    d = Doll(20, 32)
    d.fill(lambda x, y: 9 <= y <= 31 and abs(x - 9) <= 3 + (y - 9) * 0.22, "v")
    d.fill(lambda x, y: 10 <= y <= 31 and abs(x - 9) <= 1, "P")
    d.dots([(x, 18) for x in range(6, 13)], "p")
    d.ellipse(9, 5.5, 3.2, 3.6, "v")                     # hood
    d.ellipse(9.5, 6.5, 2.0, 2.2, "w")                    # the skull mask
    d.dots([(9, 6), (11, 6)], "k"); d.dots([(10, 8)], "k")
    d.limb((11, 11), (16, 9), 1.2, "v", 1.0)
    d.ellipse(17, 8.5, 2.2, 2.2, "l"); d.dots([(17, 8)], "w")       # the bolt
    d.limb((7, 11), (4, 18), 1.2, "v", 1.0)
    return outline(["".join(r) for r in d.px])


def stone_shard():
    return outline([".........", "...gw....", "..gGgw...", ".gGqGgw..", "qGqGqGqg.", ".q.q.q.q."])


def arrow():
    return ["w.........", ".wgggggggO", "w........."]


def bolt():
    return [".lfl.", "lwwfl", ".lfl."]


def sunwell():
    return ["..www..", "...Y...", "..yYy..", ".yYwYy.", "yYwwwYy", "yYYwYYy", ".yYYYy.", "..yyy.."]
def hourglass():
    return ["bbbbbbb", ".O...O.", ".OyyyO.", "..OyO..", "...y...", "..O.O..", ".O.y.O.", ".OyyyO.", "bbbbbbb"]
def multi(n):
    rows = ["kkkkkkkkkk", "kYYYYYYYYk", "kY......Yk", "kY......Yk", "kY......Yk", "kY......Yk", "kYYYYYYYYk", "kkkkkkkkkk"]
    g = [list(r) for r in rows]
    xs = (3, 6) if n == 2 else (2, 4, 6)
    for x in xs:
        for y in range(2, 6): g[y][x] = "r"
    return ["".join(r) for r in g]
def potion():
    return ["...w...", "..gwg..", "...u...", "..uuu..", ".uUwUu.", "uUuwuUu", "uUuuuUu", ".UUUUU."]
def naaru():
    p = Pix(11, 11)
    for a in range(0, 360, 45):
        t = math.radians(a)
        for r in range(1, 6): p.put(5 + round(math.cos(t) * r), 5 + round(math.sin(t) * r), "y" if r > 2 else "w")
    p.disc(5, 5, 1.8, "w")
    return p.rows()



def acolyte_cast():
    d = Doll(20, 32)
    d.fill(lambda x, y: 9 <= y <= 31 and abs(x - 9) <= 3 + (y - 9) * 0.22, "v")
    d.fill(lambda x, y: 10 <= y <= 31 and abs(x - 9) <= 1, "P")
    d.dots([(x, 18) for x in range(6, 13)], "p")
    d.ellipse(9, 5.5, 3.2, 3.6, "v")
    d.ellipse(9.5, 6.5, 2.0, 2.2, "w")
    d.dots([(9, 6), (11, 6)], "k"); d.dots([(10, 8)], "k")
    d.limb((11, 11), (14, 4), 1.2, "v", 1.0)                 # the arm raised to throw
    d.ellipse(14.5, 3, 2.4, 2.4, "l"); d.dots([(14, 2)], "w")
    d.limb((7, 11), (4, 18), 1.2, "v", 1.0)
    return outline(["".join(r) for r in d.px])

def shard_crawl(frame):
    rows = stone_shard()
    if frame: rows = rows[:-1] + ["q.q.q.q.."]
    return rows

def flame(frame):
    """Sunwell water burning on the floor: golden holy fire, 16x14."""
    p = Pix(16, 14)
    rnd = random.Random(frame + 3)
    for x in range(16):
        h = 5 + int(5 * abs(math.sin(x * 0.7 + frame * 1.7))) + rnd.randrange(3)
        for y in range(14 - h, 14):
            t = (y - (14 - h)) / h
            p.put(x, y, "w" if t > 0.75 else ("y" if t > 0.35 else "Y"))
    return p.rows()

def sconce(frame):
    p = Pix(9, 13)
    for x in range(1, 8): p.put(x, 9, "b")
    p.put(4, 10, "b"); p.put(4, 11, "Y"); p.put(4, 12, "b")
    r = 3.2 if frame == 0 else 2.8
    p.disc(4, 4.5, r, "c"); p.disc(4, 4.5, 1.6 if frame == 0 else 1.3, "w")
    p.put(4, 0, "c" if frame == 0 else "u")
    return p.rows()

TILE_TOP = 40          # the spire's wall runs from the status bar...
TILE_BOT = 176         # ...to the floor
def spire_wall():
    """96 wide, wrapping: pale moonlit ashlar with a tall arched window,
    shading toward the floor. 136 tall."""
    W, H = 96, TILE_BOT - TILE_TOP
    p = Pix(W, H)
    rnd = random.Random(8)
    for y in range(H):
        row = y // 10
        for x in range(W):
            off = 12 if row % 2 else 0
            bx, by = (x + off) % 24, y % 10
            seed = ((x + off) // 24) * 29 + row * 11
            tone = ("g", "g", "G", "w")[seed % 4]
            c = tone
            if by == 0 or bx == 0: c = "G" if tone != "G" else "q"
            elif by == 1 or bx == 1: c = "w" if tone != "w" else "g"
            elif by == 9 or bx == 23: c = "G" if tone == "g" else ("q" if tone == "G" else "g")
            if y > 108 and (x + y) % 2 == 0 and y > 108 + (x % 7):
                c = {"w": "g", "g": "G", "G": "q"}.get(c, c)
            p.put(x, y, c)
    # the window
    x0, y0, w, h = 34, 10, 28, 60
    cx, r = x0 + w / 2 - 0.5, w / 2
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            if y >= y0 + r or (x - cx) ** 2 + (y - (y0 + r)) ** 2 <= r * r:
                c = "v" if y < y0 + h * 0.55 else "P"
                if (x * 7 + y * 13) % 41 == 0: c = "w"
                p.put(x, y, c)
    for y in range(y0 + int(r), y0 + h): p.put(int(cx), y, "g"); p.put(int(cx) + 1, y, "G")
    for y in range(y0 + int(r) + 10, y0 + h, 14):
        for x in range(x0, x0 + w): p.put(x, y, "g")
    for a in range(0, 181, 4):
        t = math.radians(a)
        p.put(round(cx + math.cos(t) * (r + 1)), round(y0 + r - math.sin(t) * (r + 1)), "Y")
    for x in range(x0 - 2, x0 + w + 2): p.put(x, y0 + h, "w"); p.put(x, y0 + h + 1, "G")
    # a crack
    x, y = 12, 20
    for _ in range(36):
        p.put(x, y, "q"); p.put(x + 1, y, "k"); y += 1; x += rnd.choice((-1, 0, 1))
    return p.rows()

def spire_banner():
    p = Pix(15, 47)
    for x in range(15): p.put(x, 0, "b")
    for y in range(1, 47):
        for x in range(1, 14):
            if y > 37 and (x + y) % 4 == 0 or (y > 41 and (x - 1) % 3): continue
            c = "u" if x > 2 else "U"
            if x == 13: c = "U"
            p.put(x, y, c)
        if y < 37: p.put(1, y, "w"); p.put(13, y, "w")
    for k in range(8): p.put(7, 10 + k, "w")
    p.put(6, 11, "w"); p.put(8, 11, "w"); p.put(5, 12, "w"); p.put(9, 12, "w")
    for k in range(3): p.put(6 + k, 18, "w")
    return p.rows()

def cobweb():
    p = Pix(18, 18)
    for k in range(18):
        p.put(k, k // 3, "g"); p.put(k // 3, k, "g")
    for r in (6, 11, 16):
        for t in range(r): p.put(t, r - t, "w" if t % 3 else "g")
    return p.rows()

def gallery():
    """32 wide: a gold railing (rows 0-11) over a wooden floor (from row 12)
    on a stone corbel. The surface is row 12."""
    p = Pix(32, 28)
    for x in range(32):
        p.put(x, 0, "Y")
        if x % 8 == 0:
            for y in range(1, 12): p.put(x, y, "b")
    for y in range(12, 18):
        for x in range(32):
            c = "O" if y < 14 else ("d" if y < 17 else "k")
            if x % 12 == 0: c = "k"
            if y == 12: c = "o"
            p.put(x, y, c)
    for k in range(9):
        for x in range(16 - 4 + k // 2, 16 + 5 - k // 2): p.put(x, 18 + k, "g" if k < 2 else ("G" if k < 8 else "k"))
    return p.rows()

def gallery_end(right):
    """The splintered end of a broken gallery."""
    p = Pix(6, 18)
    for y in range(12, 18):
        for x in range(6):
            if x < 5 - (y - 12) % 3:
                p.put(x, y, "o" if y == 12 else ("O" if y < 14 else "d"))
    p.put(1, 0, "Y"); p.put(2, 0, "Y")
    for y in range(1, 12): p.put(0, y, "b")
    rows = p.rows()
    return [r[::-1] for r in rows] if right else rows

def pale_step(fill):
    p = Pix(8, 8)
    for y in range(8):
        for x in range(8):
            if fill: c = "q" if y == 0 or x == 0 else "G"
            else:
                c = "w" if y == 0 else ("g" if y < 6 else "G")
                if x == 0: c = "q"
            p.put(x, y, c)
    return p.rows()

def spire_floor():
    """32 wide, 48 tall, wrapping: dark blue tiles laid in diamonds, gold inlay."""
    p = Pix(32, 48)
    for y in range(48):
        for x in range(32):
            d = ((x + y * 2) // 16 + (x - y * 2) // 16) % 2
            c = "U" if d else "v"
            if (x + y * 2) % 16 == 0 or (x - y * 2) % 16 == 0: c = "Y" if y < 6 else "b"
            if y == 0: c = "w"
            if y == 1: c = "g"
            p.put(x, y, c)
    return p.rows()

def spire_pitedge():
    p = Pix(6, 48)
    for y in range(48):
        w = 6 - (y // 5) % 3 if y > 2 else 6
        for x in range(w): p.put(x, y, "v" if x < w - 1 else "k")
    for x in range(6): p.put(x, 0, "w"); p.put(x, 1, "g")
    return p.rows()

def loose_block(cracked):
    p = Pix(12, 10)
    for y in range(10):
        for x in range(12):
            c = "g" if y == 0 else ("G" if x < 10 else "q")
            if x == 0: c = "w"
            if y == 9: c = "q"
            p.put(x, y, c)
    if cracked:
        for k in range(6): p.put(3 + k, 2 + (k * 5) % 7, "k")
    return p.rows()

def chains():
    """The chain a loose block hangs from, 3x8, repeated up to the ceiling."""
    return [".G.", "G.G", ".G.", ".q.", ".G.", "G.G", ".G.", ".q."]

def stage2_icon():
    return None


def add(SPRITES, grid):
    for f, draw in ((0, True), (1, False)):
        SPRITES["dm_ranger%d" % f] = grid(ranger(draw), None, "dm_ranger")
    SPRITES["dm_shade"] = grid(shade(), None, "dm_shade")
    for f in (0, 1):
        SPRITES["dm_gargoyle%d" % f] = grid(gargoyle(f), None, "dm_gargoyle")
        SPRITES["dm_greatgargoyle%d" % f] = grid(gargoyle(f, 1.9), None, "dm_greatgargoyle")
        SPRITES["dm_crawler%d" % f] = grid(shard_crawl(f), None, "dm_crawler")
        SPRITES["dm_flame%d" % f] = grid(flame(f), None, "dm_flame")
        SPRITES["dm_sconce%d" % f] = grid(sconce(f), None, "dm_sconce")
    SPRITES["dm_acolyte0"] = grid(acolyte(), None, "dm_acolyte")
    SPRITES["dm_acolyte1"] = grid(acolyte_cast(), None, "dm_acolyte")
    SPRITES["dm_arrow"] = grid(arrow(), None, "dm_arrow")
    SPRITES["dm_bolt"] = grid(bolt(), None, "dm_bolt")
    SPRITES["dm_sunwell"] = grid(sunwell(), None, "dm_sunwell")
    SPRITES["dm_hourglass"] = grid(hourglass(), None, "dm_hourglass")
    SPRITES["dm_multi2"] = grid(multi(2), None, "dm_multi")
    SPRITES["dm_multi3"] = grid(multi(3), None, "dm_multi")
    SPRITES["dm_potion"] = grid(potion(), None, "dm_potion")
    SPRITES["dm_naaru"] = grid(naaru(), None, "dm_naaru")
    SPRITES["dm_spire_wall"] = grid(spire_wall(), None, "dm_spire_wall")
    SPRITES["dm_spire_banner"] = grid(spire_banner(), None, "dm_spire_banner")
    SPRITES["dm_cobweb"] = grid(cobweb(), None, "dm_cobweb")
    SPRITES["dm_gallery"] = grid(gallery(), None, "dm_gallery")
    SPRITES["dm_gallery_end"] = grid(gallery_end(False), None, "dm_gallery_end")
    SPRITES["dm_spire_step"] = grid(pale_step(False), None, "dm_spire_step")
    SPRITES["dm_spire_stepfill"] = grid(pale_step(True), None, "dm_spire_stepfill")
    SPRITES["dm_spire_floor"] = grid(spire_floor(), None, "dm_spire_floor")
    SPRITES["dm_spire_pitedge"] = grid(spire_pitedge(), None, "dm_spire_pitedge")
    SPRITES["dm_block"] = grid(loose_block(False), None, "dm_block")
    SPRITES["dm_block_cracked"] = grid(loose_block(True), None, "dm_block")
    SPRITES["dm_chain"] = grid(chains(), None, "dm_chain")
