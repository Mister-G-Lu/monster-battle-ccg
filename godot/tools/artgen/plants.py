"""Mushroom, cactus and sapling drawings."""
from __future__ import annotations

import math

from .common import CREAM, GOLD, INK, LEATHER, darken, lighten, mix
from .scaled import eye


def draw_plant(g, rng, pal, opts=None):
    o = opts or {}
    kind = o.get("kind", "mushroom")
    body = o.get("body", pal["body"])
    accent = o.get("accent", pal["accent"])
    light = lighten(body, 0.32)
    g.ell(0, 46, 76, 66, lighten(accent, 0.3), op=0.14)

    if kind == "cactus":
        body = o.get("body", "#5b9a5f")
        light = "#8fc58a"
        g.rect(-24, -34, 48, 106, body, 24, INK, 3.4)
        g.rect(-58, -4, 30, 56, body, 15, INK, 3.0, rot=-4)
        g.rect(-62, 28, 34, 26, body, 13, INK, 3.0, rot=-4)
        g.rect(34, -18, 30, 62, body, 15, INK, 3.0, rot=4)
        g.rect(40, 20, 30, 28, body, 13, INK, 3.0, rot=4)
        for x in (-10, 0, 10):
            g.line(x, -24, x, 64, darken(body, 0.28), 2.2, 0.6)
        for x, y in ((-38, 4), (-36, 30), (46, -2), (48, 28)):
            g.line(x - 6, y, x - 12, y - 4, light, 1.8, 0.8)
        for _ in range(20):
            x, y = rng.uniform(-24, 24), rng.uniform(-24, 64)
            g.line(x, y, x + rng.choice((-1, 1)) * 5, y - 3, light, 1.5, 0.7)
        eye(g, -9, 2, 4.8, pal["accent"])
        eye(g, 9, 2, 4.8, pal["accent"])
        g.path("M -8 16 Q 0 24 8 16", None, INK, 2.6)
        g.ell(-16, 32, 5, 3, accent, op=0.5)
        g.ell(14, 42, 4, 2.6, accent, op=0.5)
        if o.get("captain"):
            g.ell(0, -34, 42, 8, "#27313f", INK, 2.4)
            g.path("M -24 -36 Q -22 -58 0 -58 Q 22 -58 24 -36 Z", "#f0e9d8", INK, 2.6)
            g.rect(-25, -42, 50, 7, "#27313f", 3, INK, 2.0)
            g.circ(0, -48, 5.0, GOLD, INK, 1.8)
            g.line(48, 54, 56, -46, INK, 8)
            g.line(48, 54, 56, -46, "#cfd7dc", 4.4)
            g.rect(44, 40, 22, 6, GOLD, 3, INK, 1.8, rot=12)
        else:
            for index in range(5):
                angle = index * math.pi * 2 / 5
                g.ell(math.cos(angle) * 9, -44 + math.sin(angle) * 7, 8, 5, accent, INK, 1.8)
            g.circ(0, -44, 5.0, GOLD, INK, 1.6)
        return

    if kind == "sapling":
        g.poly([(-9, 86), (-6, 18), (6, 18), (11, 86)], LEATHER, INK, 3.0)
        g.path("M -2 54 Q -16 68 -28 80 M 4 56 Q 18 68 30 82", None, INK, 5.0)
        g.path("M -2 54 Q -16 68 -28 80 M 4 56 Q 18 68 30 82", None, LEATHER, 2.6)
        blobs = [(-34, -14, 34), (32, -18, 36), (0, -46, 42), (-10, -6, 32), (20, 4, 30)]
        for x, y, r in blobs:
            g.circ(x, y, r, body, INK, 3.0)
        for x, y, r in blobs:
            g.circ(x - r * 0.14, y - r * 0.16, r * 0.68, light, op=0.55)
        for x, y, rot in ((-38, -28, -30), (36, -34, 24), (4, -64, 0), (38, 0, 40)):
            g.ell(x, y, 13, 6, accent, INK, 1.8, rot=rot)
        eye(g, -5, 42, 4.8, pal["accent"])
        eye(g, 7, 41, 4.8, pal["accent"])
        g.path("M -5 52 Q 2 58 9 51", None, INK, 2.4)
        g.ell(0, 70, 8, 4.4, darken(LEATHER, 0.2), op=0.7)
        for x, y in ((-52, 30), (58, 14), (46, -58), (-52, -52)):
            g.star(x, y, 5.0, lighten(accent, 0.45), op=0.8)
        return

    # mushroom family
    stem = mix(body, CREAM, 0.68)
    g.path("M -22 70 Q -32 86 -38 88 L 38 88 Q 30 80 22 70 L 18 0 Q 0 -8 -18 0 Z", stem, INK, 3.2)
    g.ell(0, 84, 58, 9, darken(accent, 0.35), op=0.32)
    g.path("M -26 0 Q -64 -4 -68 34 Q -66 72 0 76 Q 66 72 68 34 Q 64 -4 26 0 Z", body, INK, 3.4)
    g.path("M -52 30 Q -24 6 0 8 Q 28 6 54 30", None, lighten(body, 0.28), 5.0, 0.55)
    g.ell(0, 36, 70, 12, accent, op=0.35)
    for x, y, rx, ry in ((-34, 28, 11, 8), (10, 22, 13, 9), (38, 42, 9, 7), (-14, 48, 8, 6), (-46, 52, 6, 4)):
        g.ell(x, y, rx, ry, CREAM, INK, 1.8, op=0.92, rot=-14)
    g.path("M -40 70 Q 0 82 40 70", None, darken(body, 0.35), 2.4, 0.6)
    for index in range(7):
        x = -48 + index * 16
        g.line(x, 72 - abs(x) * 0.12, x, 60 - abs(x) * 0.16, stem, 2.4, 0.7)
    eye(g, -9, 36, 5.0, pal["accent"])
    eye(g, 9, 36, 5.0, pal["accent"])
    g.path("M -9 48 Q 0 56 9 48", None, INK, 2.6)
    g.ell(-17, 46, 4.4, 2.8, accent, op=0.5)
    g.ell(17, 45, 4.4, 2.8, accent, op=0.5)
    for x in (-32, -20):
        g.path(f"M {x} 88 Q {x - 12} 78 {x - 14} 66", None, "#4f7a4d", 3.2)
        g.ell(x - 14, 64, 6, 3, "#6f9a62", op=0.8, rot=-34)
    if o.get("king"):
        g.poly([(-30, -2), (-34, -34), (-16, -18), (0, -42), (16, -18), (34, -34), (30, -2)], GOLD, INK, 3.0)
        for x, col in ((-16, "#e35d6a"), (0, "#6bc6e8"), (16, "#e35d6a")):
            g.circ(x, -14, 3.6, col, INK, 1.4)
        g.path("M 34 58 Q 82 64 72 92 Q 52 82 40 80 Z", accent, INK, 2.6)
        g.poly([(40, 84), (76, 98), (42, 104)], CREAM, op=0.35)
    if o.get("heal"):
        g.circ(0, 26, 88, "url(#halo)", op=0.55)
        for x, y in ((-58, 10), (58, 12), (-44, -34), (50, -40)):
            g.star(x, y, 7.5, "#d8f7c9", op=0.85, rot=15)
            g.line(x + 10, y, x + 18, y, "#d8f7c9", 2.6, 0.75)
            g.line(x + 14, y - 4, x + 14, y + 4, "#d8f7c9", 2.6, 0.75)
        for index in range(3):
            g.circ(0, 40, 62 + index * 14, "none", "#c8f4c1", 1.6, 0.28 - index * 0.06)
