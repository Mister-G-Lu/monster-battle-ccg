"""Potions, bombs, thrown weapons, sound magic and dragon relics."""
from __future__ import annotations

import math

from .common import CREAM, GOLD, INK, LEATHER, STEEL, Canvas, darken, lighten, mix
from .props import place


def _sparkles(g, coords, color, op=0.85):
    for x, y, r in coords:
        g.star(x, y, r, color, op=op)


def item_potion(g, pal, rng, o):
    style = o.get("style", "vial")
    accent = pal["accent"]
    g.circ(0, 4, 96, "url(#halo)", op=0.72)
    g.ell(0, 82, 58, 12, "#05070c", op=0.32)
    if style == "ointment":
        g.path("M -48 -18 L 48 -18 L 42 58 Q 0 74 -42 58 Z", "#b7c6b0", INK, 3.4)
        g.ell(0, -18, 48, 15, "#d8e0cc", INK, 3.2)
        g.ell(0, -18, 33, 9, "#7d9548", INK, 2.4)
        g.rect(-16, -42, 32, 20, "#8a6a4a", 5, INK, 2.8)
        g.path("M -4 -42 L 6 -24 L -4 -8 M 14 -34 L 22 -22", None, INK, 2.6, 0.75)
        g.path("M -32 10 Q 0 22 32 10", None, "#f2e7c9", 9.0, 0.85)
        g.path("M -30 16 Q 0 28 30 16", None, darken("#f2e7c9", 0.35), 2.0, 0.6)
        g.path("M -20 40 Q -10 48 0 40 Q 12 48 22 38", None, "#7d9548", 3.6, 0.8)
        for x, y, r in ((-58, 20, 6), (56, 36, 5), (44, -42, 4.4)):
            g.circ(x, y, r, "none", "#cfe36a", 2.2, 0.7)
    elif style == "tear":
        g.circ(0, 10, 84, "url(#halo)", op=0.8)
        g.path("M -30 44 L 30 44 L 22 70 Q 0 78 -22 70 Z", GOLD, INK, 3.0)
        g.rect(-34, 38, 68, 10, lighten(GOLD, 0.25), 4, INK, 2.4)
        for index in range(5):
            x = -26 + index * 13
            g.circ(x, 64, 3.4, accent, INK, 1.4)
        g.path("M 0 -64 Q 30 -32 26 -6 Q 22 24 0 38 Q -22 24 -26 -6 Q -30 -32 0 -64 Z", "#7fc3e8", INK, 3.4)
        g.path("M 0 -56 Q 18 -32 16 -8 Q 12 12 0 24 Q -12 12 -16 -8 Q -18 -32 0 -56 Z", "#d6f4ff", op=0.65)
        g.path("M -8 -22 Q -10 0 0 16", None, "#ffffff", 5.0, 0.65)
        g.ell(0, -4, 82, 16, "none", "#c9f3ff", 2.2, 0.4, rot=-16)
        for x, y, r in ((-54, -42, 7), (52, -34, 6), (56, 14, 4.6), (-48, 18, 4.6)):
            g.star(x, y, r, "#e7f9ff", op=0.9)
    elif style == "blood":
        g.path("M -38 -8 L 38 -8 L 44 52 Q 0 76 -44 52 Z", "#c9d4dc", INK, 3.4)
        g.path("M -36 8 L 36 8 L 40 50 Q 0 68 -40 50 Z", "#7c1f2d", INK, 2.4)
        g.rect(-18, -34, 36, 28, "#c9d4dc", 6, INK, 3.0)
        g.rect(-20, -48, 40, 14, "#8a5a3a", 5, INK, 2.8)
        g.path("M -28 12 Q -32 34 -20 50", None, "#ff9a8a", 5.0, 0.6)
        g.path("M 0 16 Q 14 32 6 46 Q -2 36 0 16 Z", "#e35d5a", INK, 2.2)
        for x, y, r in ((10, 30, 4), (-12, 36, 3.4), (20, 8, 3.0)):
            g.circ(x, y, r, "#ffb0a0", op=0.7)
        for x, y, r in ((-58, -30, 6), (54, 24, 5), (44, -44, 4.4)):
            g.star(x, y, r, "#ff9a8a", op=0.85)
    elif style == "elixir":
        g.path("M -30 -18 Q -56 8 -48 44 Q -36 70 0 74 Q 36 70 48 44 Q 56 8 30 -18 Z", "#e9dcc0", INK, 3.4)
        g.rect(-18, -46, 36, 32, "#e9dcc0", 7, INK, 3.0)
        g.rect(-22, -58, 44, 14, GOLD, 5, INK, 2.8)
        g.circ(0, -66, 9.0, "#b48ae0", INK, 2.4)
        for row, col in ((42, "#e8c65a"), (30, "#6fd0f2"), (18, "#e35d6a")):
            g.path(f"M {-44 + (42 - row) * 0.2:.1f} {row} Q 0 {row + 14} {44 - (42 - row) * 0.2:.1f} {row} L {40 - (42 - row) * 0.3:.1f} {row + 14} Q 0 {row + 26} {-40 + (42 - row) * 0.3:.1f} {row + 14} Z", col, INK, 2.0, op=0.85)
        g.path("M -34 8 Q -42 34 -30 54", None, "#ffffff", 5.0, 0.55)
        for x, y, r in ((-58, -26, 7), (56, 26, 5.6), (42, -48, 4.8), (-48, 54, 4.4)):
            g.star(x, y, r, GOLD, op=0.9)
    else:
        liquid = o.get("liquid", "#5aaa78")
        if style == "round":
            g.path("M -18 -32 L 18 -32 L 18 -14 Q 52 0 48 36 Q 40 68 0 70 Q -40 68 -48 36 Q -52 0 -18 -14 Z", "#e9dcc0", INK, 3.4)
            g.rect(-20, -46, 40, 16, "#8a5a3a", 5, INK, 2.8)
            g.path("M -42 28 Q -38 58 0 62 Q 38 58 42 28 Q 0 42 -42 28 Z", liquid, INK, 2.2)
            g.circ(-4, 8, 6.0, lighten(liquid, 0.35), INK, 1.8)
            g.circ(12, 24, 4.0, lighten(liquid, 0.35), INK, 1.6)
            g.path("M -30 16 Q -38 34 -26 50", None, "#ffffff", 5.0, 0.5)
        elif style == "heal":
            g.path("M -20 -26 L 20 -26 L 20 -8 Q 46 8 40 48 Q 32 70 0 72 Q -32 70 -40 48 Q -46 8 -20 -8 Z", "#f2e7c9", INK, 3.4)
            g.rect(-14, -40, 28, 16, "#8a5a3a", 5, INK, 2.8)
            g.path("M -34 30 Q -24 64 0 66 Q 24 64 34 30 Q 0 44 -34 30 Z", liquid, INK, 2.2)
            g.path("M 0 16 Q 18 34 12 46 Q 6 58 0 58 Q -6 58 -12 46 Q -18 34 0 16 Z", "#ff8a80", INK, 2.2)
            g.path("M -28 16 Q -36 30 -28 44", None, "#ffffff", 4.6, 0.55)
            g.path("M 36 6 Q 50 -10 42 -28 Q 32 -14 36 6 Z", "#6fb35a", INK, 2.2)
            g.path("M 36 6 Q 32 -8 22 -12", None, "#4b8a55", 2.2, 0.8)
        else:
            g.path("M -16 -30 L 16 -30 L 16 -12 Q 46 4 42 40 Q 34 68 0 70 Q -34 68 -42 40 Q -46 4 -16 -12 Z", "#e9dcc0", INK, 3.4)
            g.rect(-18, -44, 36, 14, "#8a5a3a", 5, INK, 2.8)
            g.path("M -36 30 Q -26 60 0 62 Q 26 60 36 30 Q 0 44 -36 30 Z", liquid, INK, 2.2)
            g.path("M -26 12 Q -34 30 -26 46", None, "#ffffff", 4.6, 0.55)
        g.ell(0, 82, 48, 10, "#05070c", op=0.3)
        for x, y, r in ((-54, 10, 5.6), (52, 32, 4.6), (42, -36, 5)):
            g.star(x, y, r, lighten(liquid, 0.4), op=0.85)


def item_bomb(g, pal, rng, o):
    accent = pal["accent"]
    wolf = o.get("wolf", False)
    g.circ(0, 4, 96, "url(#halo)", op=0.78)
    if wolf:
        for x, y, s in ((-42, 32, 0.62), (42, 34, 0.58)):
            g.circ(x, y, 32 * s, "#3a3f4c", INK, 2.8)
            g.ell(x - 8 * s, y - 10 * s, 12 * s, 7 * s, "#8a97a6", op=0.4, rot=-25)
            g.path(f"M {x - 4} {y - 28 * s} Q {x} {y - 58 * s} {x + 14 * s} {y - 36 * s}", None, INK, 7)
            g.star(x + 16 * s, y - 48 * s, 6.5, "#ffe17a", op=0.95)
    g.circ(0, 10, 54, "#363b48", INK, 3.6)
    g.path("M -34 -22 Q -46 8 -30 34", None, "#8f9cac", 8.0, 0.4)
    g.rect(-18, -58, 36, 22, "#5f6672", 6, INK, 3.0)
    g.path("M 0 -58 Q 12 -78 30 -78 Q 22 -64 12 -54", None, INK, 9)
    g.path("M 0 -58 Q 12 -78 30 -78 Q 22 -64 12 -54", None, "#a47647", 5)
    g.star(32, -80, 14.0, "#ffe17a", op=0.95)
    g.star(32, -80, 7.5, "#ffffff")
    if wolf:
        for side in (-1, 1):
            g.poly([(side * 22, -38), (side * 40, -70), (side * 8, -54)], "#5b6470", INK, 2.8)
            g.poly([(side * 24, -42), (side * 34, -60), (side * 14, -52)], "#d0a0a0", op=0.7)
        g.ell(-18, 10, 10, 8, "#ffe17a", INK, 2.2)
        g.ell(18, 10, 10, 8, "#ffe17a", INK, 2.2)
        g.ell(-18, 10, 3.0, 5.6, INK)
        g.ell(18, 10, 3.0, 5.6, INK)
        g.ell(0, 28, 12, 9, "#d8c9b0", INK, 2.6)
        g.poly([(0, 22), (8, 12), (14, 26)], "#d8c9b0", INK, 2.0)
        for x in (-18, -6, 6, 18):
            g.poly([(x - 5, 34), (x, 48), (x + 5, 34)], CREAM, INK, 1.8)
        g.path("M 30 40 Q 66 54 58 84", None, "#d95a4a", 3.4, 0.85)
    else:
        for x, y, r in ((-46, -30, 5.6), (52, 22, 4.8), (-48, 46, 4.4)):
            g.circ(x, y, r, accent, op=0.65)


def item_boomerang(g, pal, rng, o):
    accent = pal["accent"]
    g.circ(0, 4, 96, "url(#halo)", op=0.7)
    c = Canvas()
    c.path("M -70 -24 Q -42 -58 0 -44 Q 42 -58 70 -24 Q 82 0 68 16 Q 42 -8 0 8 Q -42 -8 -68 16 Q -82 0 -70 -24 Z", "#b37b47", INK, 3.6)
    c.path("M -58 -22 Q -34 -44 0 -32 Q 34 -44 58 -22", None, "#e0b57a", 5.0, 0.6)
    for pts in ([(-48, -38), (-26, -30), (-22, -16), (-42, -22)], [(22, -16), (26, -30), (48, -38), (42, -22)]):
        c.poly(pts, accent, INK, 2.0)
    c.poly([(0, -40), (10, -28), (0, -14), (-10, -28)], CREAM, INK, 2.0)
    c.path("M -62 4 Q 0 30 62 4", None, GOLD, 4.0, 0.8)
    place(g, 0, 6, -18, 1.05, c)
    for x, y, r in ((-74, -44, 24), (64, -48, 20), (72, 28, 15)):
        g.path(f"M {x - r} {y} Q {x} {y - r} {x + r} {y}", None, lighten(accent, 0.35), 3.2, 0.55)
    _sparkles(g, [(-52, 54, 6), (54, 42, 5), (24, -62, 4.4)], GOLD)


def item_shuriken(g, pal, rng, o):
    accent = pal["accent"]
    g.circ(0, 4, 96, "url(#halo)", op=0.72)
    big = Canvas()
    for index in range(4):
        angle = index * math.pi / 2 - math.pi / 2
        tip = (math.cos(angle) * 76, math.sin(angle) * 76)
        left = (math.cos(angle - 0.55) * 26, math.sin(angle - 0.55) * 26)
        right = (math.cos(angle + 0.55) * 26, math.sin(angle + 0.55) * 26)
        mid = (math.cos(angle + 0.95) * 22, math.sin(angle + 0.95) * 22)
        mid2 = (math.cos(angle - 0.95) * 22, math.sin(angle - 0.95) * 22)
        big.poly([left, tip, right, mid, mid2], STEEL, INK, 3.2)
        big.line(math.cos(angle) * 24, math.sin(angle) * 24, math.cos(angle) * 62, math.sin(angle) * 62, lighten(STEEL, 0.4), 2.6, 0.75)
    big.circ(0, 0, 16, darken(STEEL, 0.35), INK, 2.8)
    big.circ(0, 0, 7.0, "#1a2028", INK, 2.2)
    place(g, 0, 2, 18, 1.04, big)
    for x, y, s in ((-42, 44, 0.42), (44, -34, 0.38)):
        small = Canvas()
        for index in range(4):
            angle = index * math.pi / 2 - math.pi / 2
            small.poly([(math.cos(angle - 0.5) * 24, math.sin(angle - 0.5) * 24),
                        (math.cos(angle) * 58, math.sin(angle) * 58),
                        (math.cos(angle + 0.5) * 24, math.sin(angle + 0.5) * 24)], STEEL, INK, 3.0)
        small.circ(0, 0, 8.0, "#1a2028", INK, 2.0)
        place(g, x, y, 30, s, small)
    for x, y, r in ((-62, -44, 22), (60, 34, 16)):
        g.path(f"M {x - r} {y} Q {x} {y - r} {x + r} {y}", None, lighten(accent, 0.35), 2.8, 0.6)
    _sparkles(g, [(-56, 28, 5.6), (58, -50, 5), (44, 56, 4.2)], lighten(accent, 0.35))


def item_music(g, pal, rng, o):
    style = o.get("style", "soothing")
    accent = "#7fb5d8" if style == "soothing" else "#8fd9a8"
    g.circ(0, 4, 96, "url(#halo)", op=0.75)
    lyre = Canvas()
    lyre.path("M -46 46 Q -66 0 -38 -52 Q -28 -68 -16 -54 Q -28 -22 -22 18 Q -16 42 0 48 Q 16 42 22 18 Q 28 -22 16 -54 Q 28 -68 38 -52 Q 66 0 46 46 Z", GOLD, INK, 3.2)
    lyre.path("M -30 -42 Q -20 -14 -18 20 Q -14 42 0 50 Q 14 42 18 20 Q 20 -14 30 -42", None, CREAM, 2.4, 0.8)
    for x in (-15, -5, 5, 15):
        lyre.line(x, -42 + abs(x) * 0.8, x, 44 - abs(x) * 0.4, CREAM, 1.8, 0.75)
    lyre.rect(-34, 42, 68, 10, darken(GOLD, 0.2), 4, INK, 2.4)
    lyre.circ(0, -46, 9.0, accent, INK, 2.2)
    place(g, 0, 8, -6, 1.08, lyre)
    for ox, oy, sc in ((-58, -46, 1.0), (48, -52, 0.85), (60, 42, 0.7)):
        note = Canvas()
        note.ell(0, 0, 12, 9, accent, INK, 2.6, rot=-20)
        note.line(10, -3, 10, -42, INK, 4.4)
        note.path("M 10 -42 Q 32 -34 26 -10", None, INK, 4.4)
        place(g, ox, oy, 0, sc, note)
    for x, y, r in ((58, -16, 18), (-64, 22, 16), (34, 58, 12)):
        g.path(f"M {x - r} {y} Q {x} {y - r} {x + r} {y} M {x - r * 0.72} {y + 8} Q {x} {y + 8 - r * 0.76} {x + r * 0.72} {y + 8}", None, lighten(accent, 0.35), 2.8, 0.65)
    _sparkles(g, [(-40, -62, 6), (70, -52, 5), (-52, 60, 4.6)], lighten(accent, 0.3))
