#!/usr/bin/env python3
# Copyright (C) 2026 Zudryx. Part of Pixel Arcade, licensed under the GNU GPL v3 or later.
# SPDX-License-Identifier: GPL-3.0-or-later
"""Lays out the five Tanaris Outlaws maps once and writes them as data.

The maps follow how the old arcade Western shooters built their stages
(measured from full maps of them): the street is mostly open, about half of
it with nothing at either side; buildings or rocks stand in clusters of one
to three, usually on one side at a time; short fences, rock spires and the
like stand out in the open street and block the way; barrels sit in groups
of one to three with set contents; rivers cross the whole street and are
crossed on bridges.

Each map is fixed: the same street every run. This script made the layouts;
the data file it writes is the map now and can be edited by hand (re-running
this script overwrites it). Writes PixelArcade/Games/OutlawsMaps.lua.
"""
import os, random, re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
LENGTH = 3000              # the street's length before the boss
SCROLL = 20                # pixels a second it moves
ROAD_L, ROAD_R = 64, 192   # where outlaws walk
W = 256

# per place: the side scenery, the obstacles for the open street (with how
# wide they are), the decoration, and the pattern of stretches along the
# street: L/R a cluster on that side, B both sides, O open street, ~ a
# river (the docks)
LEVELS = [
    dict(name="TANARIS TOWN",
         sides=["store0", "store1", "saloon0", "saloon1", "adobe0", "adobe1", "bank0", "bank1"],
         blocks=[("out_fence", 38), ("out_fenceshort", 17), ("out_fenceshort", 17)],
         decor=["out_trough", "out_hitch", "out_wheel", "out_signpost", "out_crates"],
         scatter=["out_tuft", "out_scrub", "out_pebbles", "out_pebbles"],
         pattern="O L O R O B O L O O R O L B O R O"),
    dict(name="THOUSAND NEEDLES",
         sides=["cliff0", "cliff1", "MESA", "cliff2", "MESA", "cliff3", "MESA"],
         blocks=[("out_spire0", 20), ("out_spire1", 20), ("out_boulder", 11)],
         decor=["out_saguaro", "out_skull", "out_cactus", "out_boulder", "out_saguaro"],
         scatter=["out_tuft", "out_saguaro", "out_scrub", "out_saguaro", "out_minicactus", "out_pebbles"],
         pattern="O L O R O O L O R B O L O R O O L"),
    dict(name="STEAMWHEEDLE DOCKS",
         sides=["shack0", "shack1", "warehouse0", "warehouse1"],
         blocks=[("out_cratestack", 16), ("out_cratestack", 16)],
         decor=["out_bollard", "out_rope", "out_crates", "out_barrels"],
         scatter=["out_rope", "out_bollard"],
         pattern="O L ~ R O B ~ L O R ~ O L ~ R O"),
    dict(name="GADGETZAN BY NIGHT",
         sides=["nstore0", "nstore1", "nsaloon0", "nsaloon1", "nadobe0", "nadobe1", "nbank0", "nbank1"],
         blocks=[("out_fence", 38), ("out_fenceshort", 17)],
         decor=["out_lamp", "out_lamp", "out_trough", "out_hitch", "out_signpost"],
         scatter=["out_pebbles", "out_scrub", "out_tuft"],
         pattern="O B O L O R B O L O B R O L O B O"),
    dict(name="GOBLIN FORT",
         sides=["fort0", "fort1", "fort2", "fort3"],
         blocks=[("out_tent", 22), ("out_kegpile", 14), ("out_cratestack", 16), ("out_tent", 22)],
         decor=["out_keg", "out_spikes", "out_crates"],
         scatter=["out_pebbles", "out_scrub", "out_pebbles"],
         pattern="O L O R B O O L R O B O L O R B O"),
]
MESAS = [("out_mesa0", 104, 120), ("out_mesa1", 88, 96)]

def heights():
    text = open(os.path.join(ROOT, "PixelArcade", "Atlas.lua")).read()
    return {m.group(1): int(m.group(2)) for m in re.finditer(r'\["(\w+)"\] = \{ h = (\d+)', text)}

def layout(n, lv, h):
    rnd = random.Random(500 * n + 3)
    m = dict(scenery=[], decor=[], blocks=[], water=[], barrels=[])
    taken = []                                          # street-middle spots in use (x, y, half width)

    def free(x, y, half, pad=10):
        return all(abs(y - ty) > 22 or abs(x - tx) > half + th + pad for tx, ty, th in taken)

    def put_block(kind, half, y):
        for _ in range(12):
            x = rnd.randint(78 + half, 178 - half)
            if free(x, y, half):
                m["blocks"].append(dict(kind=kind, x=x, y=y))
                taken.append((x, y, half))
                return

    def barrels(y, count, items):
        # try the near side, the middle and the far side, then nudge up or down
        for x0, dy in [(x, d) for d in (0, 24, -24, 48) for x in rnd.sample((76, 128, 180), 3)]:
            xs = [x0 + (i - (count - 1) / 2) * 13 for i in range(count)]
            if all(free(x, y + dy, 6, 2) for x in xs):
                for x in xs:
                    m["barrels"].append(dict(x=int(x), y=y + dy, item=items.pop(0) if items else "empty"))
                    taken.append((x, y + dy, 6))
                return

    # what the barrels hold, in order along the street: power-ups early,
    # the horse about a third of the way, empty barrels between
    items = ["boots", "empty", "rifle", "empty", "horse", "empty", "bullets", "boots", "empty",
             "rifle", "empty", "ale", "bullets", "empty", "empty", "rifle", "empty", "boots"]
    y = 200
    for step in lv["pattern"].split():
        if y > LENGTH - 260:
            break
        if step in ("L", "R", "B"):
            top = y
            for side in (("left", "right") if step == "B" else ("left" if step == "L" else "right",)):
                yy = y
                for _ in range(rnd.randint(1, 3 if step != "B" else 2)):
                    kind = rnd.choice(lv["sides"])
                    if kind == "MESA":                  # a mesa pushes out into the street
                        mk, mw, mh = rnd.choice(MESAS)
                        m["blocks"].append(dict(kind=mk, x=mw // 2 if side == "left" else W - mw // 2,
                                                y=yy + mh // 2, flip=side == "right"))
                        taken.append((mw // 2 if side == "left" else W - mw // 2, yy + mh // 2, mw // 2))
                        yy += mh
                    else:
                        m["scenery"].append(dict(side=side, kind=kind, y=yy))
                        if rnd.random() < 0.5:          # something by the porch
                            dx = 72 if side == "left" else W - 72
                            m["decor"].append(dict(kind=rnd.choice(lv["decor"]), x=dx, y=yy + rnd.randint(14, h[kind] - 14)))
                        yy += h[kind]
                top = max(top, yy)
            if rnd.random() < 0.6:
                barrels(rnd.randint(y + 20, top - 20), rnd.randint(1, 2), items)
            y = top + rnd.randint(10, 40)
        elif step == "O":
            span = rnd.randint(170, 320)
            many = 3 if n == 5 else 2
            for k in range(rnd.randint(1, many)):
                kind, half = rnd.choice(lv["blocks"])
                put_block(kind, half // 2 + 1, y + 40 + k * (span - 80) // many + rnd.randint(-10, 10))
            barrels(y + rnd.randint(30, span - 30), rnd.randint(1, 3), items)
            for _ in range(rnd.randint(0, 2)):
                m["decor"].append(dict(kind=rnd.choice(lv["decor"]), x=rnd.choice((20, 236, 40, 216)),
                                       y=y + rnd.randint(20, span - 20)))
            # scrub, pebbles and the like strewn over the open ground
            for _ in range(rnd.randint(4, 8) if n != 3 else rnd.randint(1, 2)):
                sx, sy = rnd.randint(14, 242), y + rnd.randint(10, span - 10)
                if free(sx, sy, 5, 4):
                    m["decor"].append(dict(kind=rnd.choice(lv["scatter"]), x=sx, y=sy))
            y += span
        elif step == "~":                               # a channel of water, bridged
            wh = rnd.choice((112, 128, 144))           # a wide channel, like a river
            spots = [rnd.choice((44, 212, 128, 44, 212))]
            if rnd.random() < 0.3:
                spots.append(128 if spots[0] != 128 else rnd.choice((44, 212)))
            m["water"].append(dict(y=y + 30, h=wh, bridges=sorted(spots)))
            y += wh + 70
    # the poster: hidden in open ground about halfway, clear of everything
    for _ in range(200):
        px, py = rnd.randint(80, 176), rnd.randint(LENGTH // 3, LENGTH * 2 // 3)
        clear = free(px, py, 10, 14)
        clear = clear and all(not (w["y"] - 20 < py < w["y"] + w["h"] + 20) for w in m["water"])
        if clear:
            m["poster"] = dict(x=px, y=py)
            break
    for key in ("scenery", "decor", "blocks", "barrels"):
        m[key].sort(key=lambda e: e["y"])
    return m

def waves(rnd, level):
    out = []
    def every(start, gap_fn, make, after=0, until=LENGTH - 150):
        d = start * SCROLL
        while d < until:
            if d >= after:
                out.append(make(d))
            d += gap_fn(d) * SCROLL
    every(1.5, lambda d: max(1.0, 2.8 - d / 2500 - level * 0.15) + rnd.random() * 0.8,
          lambda d: (round(d), "bandits", rnd.randint(1, min(3, 1 + int(d // 1000) + level - 1)), rnd.randint(ROAD_L + 20, ROAD_R - 20)))
    every(4, lambda d: max(2.2, 4.5 - level * 0.3) + rnd.random() * 2, lambda d: (round(d), "alley"))
    every(5, lambda d: max(3.0, 6.5 - level * 0.5) + rnd.random() * 3, lambda d: (round(d), "sniper", rnd.randint(1, 9)))
    every(7, lambda d: max(3.0, 6.5 - level * 0.5) + rnd.random() * 2,
          lambda d: (round(d), "goblin", rnd.randint(ROAD_L + 16, ROAD_R - 16)), after=400)
    out.sort(key=lambda w: w[0])
    return out

def lua(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, str):
        return '"%s"' % v
    return str(v)

def entry(d, order):
    return "{ " + ", ".join("%s = %s" % (k, lua(d[k])) for k in order if k in d) + " }"

h = heights()
lines = [
    "-- Tanaris Outlaws maps: the five fixed streets. Laid out by tools/make_maps.py",
    "-- after the stage maps of the old arcade Western shooters; this file is the",
    "-- map now and can be edited by hand. y is the distance along the street.",
    "--   scenery: buildings or rocks at a side of the street",
    "--   decor: things standing about that don't get in the way",
    "--   blocks: what stands in the street and blocks walking (flip: mirrored)",
    "--   water: channels across the whole street (h tall), crossed on bridges at x",
    "--   barrels: what each one holds (boots, rifle, bullets, ale, horse or empty)",
    "--   poster: where the wanted poster is hidden",
    "--   waves: { distance, what, ... }: bandits (how many, x), alley (one runs in",
    "--     from a side), sniper (which window, counting those on screen), goblin (x)",
    "local _, ns = ...",
    "ns.OUTLAW_MAPS = {",
]
for n, lv in enumerate(LEVELS, 1):
    m = layout(n, lv, h)
    lines.append("  { -- %d %s" % (n, lv["name"]))
    lines.append("    length = %d," % LENGTH)
    for key, order in (("scenery", ("side", "kind", "y")), ("decor", ("kind", "x", "y")),
                       ("blocks", ("kind", "x", "y", "flip")), ("barrels", ("x", "y", "item"))):
        lines.append("    %s = {" % key)
        for e in m[key]:
            if "flip" in e and not e["flip"]:
                del e["flip"]
            lines.append("      %s," % entry(e, order))
        lines.append("    },")
    lines.append("    water = {")
    for wt in m["water"]:
        lines.append("      { y = %d, h = %d, bridges = { %s } }," % (wt["y"], wt["h"], ", ".join(str(b) for b in wt["bridges"])))
    lines.append("    },")
    lines.append("    poster = { x = %d, y = %d }," % (m["poster"]["x"], m["poster"]["y"]))
    lines.append("    waves = {")
    for w in waves(random.Random(77 * n), n):
        lines.append("      { %s }," % ", ".join(lua(v) for v in w))
    lines.append("    },")
    lines.append("  },")
lines.append("}")
open(os.path.join(ROOT, "PixelArcade", "Games", "OutlawsMaps.lua"), "w").write("\n".join(lines) + "\n")
print("5 maps written")
