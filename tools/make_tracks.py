#!/usr/bin/env python3
# Copyright (C) 2026 Zudryx. Part of Pixel Arcade, licensed under the GNU GPL v3 or later.
# SPDX-License-Identifier: GPL-3.0-or-later
"""Lays out Flats Rally's five tracks once and writes them as data.

Each track is a lap of ramps, mud and cool-down strips, raced twice, with
the gnome riders out on it. The tracks get harder in order: gentle ramps and
plenty of cool-down strips on the first, then bigger ramps, kickers, table
tops, runs of bumps, more mud and fewer places to cool the engine.

The qualifying times (the time for 1st, 2nd and 3rd place) are measured, not
guessed: tools/time_tracks.lua races a bot round each track and writes what
it managed to tools/track_times.txt; this script sets the places from that
(3rd a little slower than the bot, 1st a little faster). With no measurement
yet, it leaves the times out and the game uses a placeholder.

This script made the layouts; the data file it writes is the tracks now and
can be edited by hand (re-running it overwrites the file).
Writes PixelArcade/Games/FlatsTracks.lua.
"""
import os, random

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
RAMP_LEN = {"small": 24, "medium": 46, "big": 72, "table": 96, "kicker": 32, "bumps": 12}

TRACKS = [
    # name, lap length, ramp kinds to use (weights by repetition), mud chance, cool-down every N px,
    # gnomes in the qualifier, in the main race, chasers in the main race
    ("DUSTY START", 3000, ["small", "small", "medium", "medium", "bumps"], 0.15, 500, 3, 5, 1),
    ("SALT RUN", 3300, ["small", "medium", "medium", "big", "bumps", "kicker"], 0.25, 600, 4, 6, 2),
    ("PIT LANE", 3500, ["medium", "big", "table", "kicker", "bumps", "small"], 0.3, 700, 5, 7, 2),
    ("GOBLIN GULCH", 3700, ["big", "big", "table", "kicker", "bumps", "medium"], 0.35, 800, 5, 8, 3),
    ("MEKKATORQUE'S FOLLY", 4000, ["big", "table", "kicker", "kicker", "bumps", "big"], 0.4, 950, 6, 9, 4),
]

def layout(n, lap, kinds, mud, cool_every, rnd):
    pieces = []
    x = 260                                             # a run-up from the start line
    next_cool = 300
    while x < lap - 220:
        k = rnd.choice(kinds)
        if k == "bumps":                                # a run of bumps
            for i in range(rnd.randint(3, 5)):
                pieces.append((x, "ramp", "bumps"))
                x += RAMP_LEN["bumps"] + 6
        else:
            pieces.append((x, "ramp", k))
            x += RAMP_LEN[k]
        x += rnd.randint(70, 150) - n * 6               # landing room, tighter on later tracks
        if rnd.random() < mud:
            lanes = sorted(rnd.sample([1, 2, 3, 4], rnd.choice((1, 2, 2, 3))))
            length = rnd.choice((32, 48, 64))
            pieces.append((x, "mud", length, lanes))
            x += length + rnd.randint(40, 80)
        if x >= next_cool:
            pieces.append((x, "cool", rnd.randint(1, 4)))
            next_cool = x + cool_every + rnd.randint(-80, 80)
            x += 40
    return pieces

def riders(rnd, count, chasers, lap):
    out = []
    for i in range(count):                              # gnomes spread round the lap
        out.append((int(150 + i * (lap * 1.6 / max(1, count)) + rnd.randint(-40, 40)), rnd.randint(1, 4),
                    "gnome", rnd.randint(78, 100)))
    for i in range(chasers):                            # chasers come up from behind
        out.append((int(lap * (0.3 + 1.4 * (i + 0.5) / max(1, chasers))), rnd.randint(1, 4), "chaser", 0))
    out.sort()
    return out

def measured():
    path = os.path.join(ROOT, "tools", "track_times.txt")
    if not os.path.exists(path):
        return {}
    out = {}
    for line in open(path):
        parts = line.split()
        if len(parts) == 3:
            out[(int(parts[0]), parts[1])] = float(parts[2])
    return out

times = measured()
lines = [
    "-- Flats Rally tracks. Laid out by tools/make_tracks.py; this file is the",
    "-- tracks now and can be edited by hand. x is the distance along the lap.",
    "--   pieces: { x, \"ramp\", kind } { x, \"mud\", length, { lanes } } { x, \"cool\", lane }",
    "--   riders: { x, lane, \"gnome\" or \"chaser\", speed }: gnomes start at x on the",
    "--     course; a chaser comes up from behind when you reach x",
    "--   times: seconds for 1st, 2nd and 3rd place, measured by tools/time_tracks.lua",
    "local _, ns = ...",
    "ns.RALLY_TRACKS = {",
]
for n, (name, lap, kinds, mud, cool, g1, g2, ch) in enumerate(TRACKS, 1):
    rnd = random.Random(900 + n)
    lines.append("  { -- %d" % n)
    lines.append('    name = "%s", lap = %d, laps = 2,' % (name, lap))
    lines.append("    pieces = {")
    for p in layout(n, lap, kinds, mud, cool, rnd):
        if p[1] == "ramp":
            lines.append('      { %d, "ramp", "%s" },' % (p[0], p[2]))
        elif p[1] == "mud":
            lines.append('      { %d, "mud", %d, { %s } },' % (p[0], p[2], ", ".join(str(l) for l in p[3])))
        else:
            lines.append('      { %d, "cool", %d },' % (p[0], p[2]))
    lines.append("    },")
    for race, count, chasers in (("qualify", g1, 0), ("main", g2, ch)):
        lines.append("    %s = {" % race)
        for r in riders(rnd, count, chasers, lap):
            lines.append('      { %d, %d, "%s", %d },' % r)
        t = times.get((n, race))
        if t:
            # 3rd is a little slower than the bot, 1st a little quicker; the
            # main race asks a bit more than the qualifier
            # (the bot rides a clean line with nobody in its way, so the early
            # tracks leave a lot more room than the last)
            slack = (0.18, 0.14, 0.11, 0.08, 0.06)[n - 1] - (0 if race == "qualify" else 0.04)
            k = (1 + slack * 0.25, 1 + slack * 0.6, 1 + slack)
            lines.append("      times = { %.2f, %.2f, %.2f }," % (t * k[0], t * k[1], t * k[2]))
        lines.append("    },")
    lines.append("  },")
lines.append("}")
open(os.path.join(ROOT, "PixelArcade", "Games", "FlatsTracks.lua"), "w").write("\n".join(lines) + "\n")
print("5 tracks written", "(with measured times)" if times else "(no times measured yet)")
