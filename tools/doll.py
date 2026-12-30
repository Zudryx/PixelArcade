# Copyright (C) 2026 Zudryx. Part of Pixel Arcade, licensed under the GNU GPL v3 or later.
# SPDX-License-Identifier: GPL-3.0-or-later
"""Paper-doll pixel figures for make_art.py.

A character is built from rounded parts (ellipses for bodies and heads,
tapered capsules for limbs) placed at joint positions, then filled in pixel
by pixel at 1x. That gives the soft, stepped silhouettes of the old arcade
sprites instead of stacked rectangles, and a pose is just different joints.
"""
import math
from PIL import Image

def inside_ellipse(px, py, cx, cy, rx, ry, ang=0.0):
    dx, dy = px - cx, py - cy
    if ang:
        c, s = math.cos(ang), math.sin(ang)
        dx, dy = dx * c + dy * s, -dx * s + dy * c
    return (dx / rx) ** 2 + (dy / ry) ** 2 <= 1.0

def inside_capsule(px, py, ax, ay, bx, by, r0, r1=None):
    r1 = r0 if r1 is None else r1
    vx, vy = bx - ax, by - ay
    L = vx * vx + vy * vy
    t = 0.0 if L == 0 else max(0.0, min(1.0, ((px - ax) * vx + (py - ay) * vy) / L))
    qx, qy = ax + vx * t, ay + vy * t
    r = r0 + (r1 - r0) * t
    return (px - qx) ** 2 + (py - qy) ** 2 <= r * r

class Doll:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = [["."] * w for _ in range(h)]

    def fill(self, test, ch):
        got = set()
        for y in range(self.h):
            for x in range(self.w):
                if test(x + 0.5, y + 0.5):
                    if ch:
                        self.px[y][x] = ch
                    got.add((x, y))
        return got

    def ellipse(self, cx, cy, rx, ry, ch, ang=0.0):
        return self.fill(lambda x, y: inside_ellipse(x, y, cx, cy, rx, ry, ang), ch)

    def limb(self, a, b, r, ch, r1=None):
        return self.fill(lambda x, y: inside_capsule(x, y, a[0], a[1], b[0], b[1], r, r1), ch)

    def dots(self, pts, ch):
        for x, y in pts:
            if 0 <= x < self.w and 0 <= y < self.h:
                self.px[y][x] = ch

    def line(self, a, b, ch):
        (x0, y0), (x1, y1) = a, b
        n = max(abs(x1 - x0), abs(y1 - y0))
        for i in range(n + 1):
            t = 0 if n == 0 else i / n
            self.dots([(round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t))], ch)

    def edge(self, ch, of, where="below"):
        """Detail line: pixels of color `of` whose neighbour in a direction is empty/other."""
        src = [r[:] for r in self.px]
        for y in range(self.h):
            for x in range(self.w):
                if src[y][x] != of:
                    continue
                nx, ny = {"below": (x, y + 1), "above": (x, y - 1), "left": (x - 1, y), "right": (x + 1, y)}[where]
                outside = not (0 <= nx < self.w and 0 <= ny < self.h) or src[ny][nx] != of
                if outside:
                    self.px[y][x] = ch

    def rows(self):
        return ["".join(r) for r in self.px]

def rim(mask, side):
    """Pixels of a mask whose neighbour on that side is outside it."""
    d = {"below": (0, 1), "above": (0, -1), "left": (-1, 0), "right": (1, 0)}[side]
    return {(x, y) for (x, y) in mask if (x + d[0], y + d[1]) not in mask}
