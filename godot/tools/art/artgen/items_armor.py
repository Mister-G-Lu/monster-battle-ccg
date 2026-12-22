"""Armor chestpieces, helmets, masks and tiaras."""
from __future__ import annotations

from .common import CREAM, GOLD, INK, LEATHER, STEEL, darken, lighten, mix


def _plate(g, body, accent, light):
    g.path("M -44 -52 Q -20 -64 0 -58 Q 20 -64 44 -52 L 48 14 Q 42 44 28 62 Q 0 74 -28 62 Q -42 44 -48 14 Z", body, INK, 3.4)
    g.path("M -30 -40 Q 0 -30 30 -40 L 32 10 Q 0 22 -32 10 Z", light, None, op=0.5)
    g.path("M -20 -56 Q 0 -40 20 -56 Q 10 -38 0 -36 Q -10 -38 -20 -56 Z", light, INK, 2.6)
    g.poly([(0, -24), (16, -6), (0, 14), (-16, -6)], accent, INK, 2.4)
    g.poly([(0, -17), (9, -6), (0, 6), (-9, -6)], CREAM, op=0.35)
    g.path("M -34 54 Q 0 68 34 54", None, accent, 5.0, 0.8)


def item_armor(g, pal, rng, o):
    style = o.get("style", "plain")
    colors = {
        "plain": ("#c9b58a", "#8a6a4a"), "thief": ("#3c4a48", "#8fb0a0"),
        "fur": ("#8a5d3d", "#efe1c4"), "leather": ("#8b5a3a", "#d2a15e"),
        "chain": ("#98a5b0", "#dbe4ea"), "monk": ("#b07a45", "#e0c48a"),
        "spiked": ("#5f6672", "#d0a45e"), "rock": ("#6f7480", "#b9b1a0"),
        "darkness": ("#2e2a4a", "#9b7ae0"), "infectious": ("#6f8f4a", "#d6e36a"),
        "repair": ("#8f9aa3", "#e8b85a"), "trophy": ("#7a3530", "#f0cf7a"),
    }
    body, accent = colors.get(style, colors["plain"])
    if style == "darkness":
        g.path("M -62 40 Q -76 -30 -36 -72 Q 0 -98 36 -72 Q 76 -30 62 40 Q 44 -34 0 -40 Q -44 -34 -62 40 Z", "#1e1b33", INK, 3.2)
    if style == "thief":
        g.path("M -66 48 Q -66 -38 0 -60 Q 66 -38 66 48 Q 46 26 34 4 L -34 4 Q -46 26 -66 48 Z", darken(body, 0.15), INK, 3.0)
    g.circ(0, 0, 96, "url(#halo)", op=0.7)
    for side in (-1, 1):
        g.path(f"M {side * 36} -42 Q {side * 74} -34 {side * 82} 10 L {side * 58} 24 Q {side * 52} -8 {side * 32} -12 Z", darken(body, 0.15), INK, 3.0)
        g.rect(side * 66 - 8, 4, 16, 7, accent, 3, INK, 2.0, rot=side * 18)
    light = lighten(body, 0.22)
    if style == "darkness":
        _plate(g, body, accent, light)
        g.path("M -20 -60 Q -28 -92 0 -98 Q 28 -92 20 -60 Q 0 -50 -20 -60 Z", "#141122", INK, 3.0, op=0.92)
        g.ell(-8, -74, 5.0, 3.0, accent)
        g.ell(8, -74, 5.0, 3.0, accent)
    elif style == "rock":
        for pts in ([(-42, -44), (-8, -56), (-16, -8), (-44, 4)], [(-8, -56), (36, -46), (30, -2), (-16, -8)],
                    [(-44, 6), (-18, 0), (-24, 44), (-42, 34)], [(-16, 0), (30, 4), (26, 48), (-22, 46)],
                    [(30, -2), (46, 6), (42, 34), (26, 48)]):
            g.poly(pts, lighten(body, rng.uniform(0.0, 0.2)), INK, 2.6)
        g.path("M -10 -40 L 2 -24 L -8 -10 L 8 8", None, accent, 3.2, 0.8)
        g.path("M 24 8 L 16 22 L 28 34", None, accent, 2.4, 0.7)
    elif style == "infectious":
        _plate(g, body, accent, light)
        for x, y, r in ((-26, -20, 9), (22, 6, 11), (-6, 34, 8), (32, -32, 6), (-32, 24, 6)):
            g.ell(x, y, r, r * 0.72, darken(accent, 0.15), INK, 2.0, op=0.85, rot=rng.uniform(-25, 25))
            g.circ(x - r * 0.25, y - r * 0.2, r * 0.24, lighten(accent, 0.45), op=0.75)
        for x, y, r in ((-56, -40, 6), (58, 16, 5), (48, 52, 4)):
            g.circ(x, y, r, "none", lighten(accent, 0.35), 2.0, 0.65)
    elif style == "chain":
        _plate(g, body, accent, light)
        for row in range(7):
            y = -40 + row * 13
            for col in range(5):
                x = -28 + col * 14 + (row % 2) * 7
                if abs(x) < 30:
                    g.path(f"M {x - 6} {y} q 6 8 12 0", None, darken(body, 0.32), 2.2, 0.75)
        for x, y in ((-44, -38), (42, -36), (-42, 22), (42, 28)):
            g.circ(x, y, 4.0, light, INK, 1.6)
    elif style == "fur":
        _plate(g, body, accent, light)
        for x in range(-44, 48, 15):
            g.circ(x, -56 + abs(x) * 0.12, 12, accent, INK, 2.4)
            g.circ(x - 2, -58 + abs(x) * 0.12, 6, lighten(accent, 0.4), op=0.65)
        for x in range(-36, 40, 14):
            g.circ(x, 62 - abs(x) * 0.14, 10, accent, INK, 2.2)
        g.path("M -20 -28 Q 0 -18 20 -28 M -14 12 Q 0 20 14 12", None, darken(body, 0.25), 2.2, 0.6)
    elif style == "spiked":
        _plate(g, body, accent, light)
        for side in (-1, 1):
            for dy in (-14, 2):
                g.poly([(side * 46, -44 + dy), (side * 74, -58 + dy), (side * 56, -26 + dy)], STEEL, INK, 2.6)
            g.circ(side * 46, -18, 12, light, INK, 2.6)
        for x in (-18, 0, 18):
            g.poly([(x - 6, -54), (x, -70), (x + 6, -54)], STEEL, INK, 2.2)
    elif style == "leather":
        _plate(g, body, accent, light)
        for x, y, rot in ((-26, -14, -10), (18, 18, 8)):
            g.rect(x, y, 22, 18, lighten(body, 0.12), 4, INK, 1.8, rot=rot)
            for dx, dy in ((4, 4), (18, 4), (4, 14), (18, 14)):
                g.circ(x + dx, y + dy, 1.6, accent)
        g.path("M -34 50 Q 0 62 34 50", None, accent, 2.8, 0.8, )
        g.path("M -34 56 Q 0 68 34 56", None, darken(accent, 0.25), 2.0, 0.7)
    elif style == "thief":
        _plate(g, body, accent, light)
        g.path("M -38 -30 L 34 44 M 38 -30 L -34 44", None, LEATHER, 7.0)
        g.path("M -38 -30 L 34 44 M 38 -30 L -34 44", None, INK, 2.0, 0.5)
        g.circ(0, 6, 8.0, GOLD, INK, 2.2)
        g.circ(0, 6, 3.0, INK)
    elif style == "monk":
        g.path("M -38 -40 Q -20 -54 0 -50 Q 20 -54 38 -40 L 54 64 Q 0 82 -54 64 Z", body, INK, 3.2)
        g.path("M -4 -42 L 0 70 M 8 -42 L 14 68", None, darken(body, 0.3), 2.4, 0.7)
        g.rect(-48, 26, 96, 10, accent, 4, INK, 2.4)
        g.path("M 0 36 Q 18 50 6 66 Q -2 56 -4 40 Z", darken(accent, 0.15), INK, 2.2)
        for index in range(6):
            g.circ(-16 + index * 6.4, -36 + index * 3.4, 3.4, accent, INK, 1.4)
        g.poly([(0, -10), (12, 4), (0, 18), (-12, 4)], light, INK, 2.2)
    elif style == "trophy":
        _plate(g, body, accent, light)
        g.path("M -16 -42 Q -20 -20 -10 -4 Q 0 6 10 -4 Q 20 -20 16 -42 Z", accent, INK, 2.4)
        g.rect(-16, -48, 32, 7, accent, 3, INK, 2.0)
        g.path("M -16 -34 Q -34 -34 -30 -14 Q -26 -2 -14 -4", None, GOLD, 3.4)
        g.path("M 16 -34 Q 34 -34 30 -14 Q 26 -2 14 -4", None, GOLD, 3.4)
        g.rect(-4, 0, 8, 14, accent, 2, INK, 1.8)
        g.rect(-14, 12, 28, 7, GOLD, 3, INK, 2.0)
        for x, y, r in ((-26, -18, 5), (22, -10, 4), (-10, 32, 4)):
            g.circ(x, y, r, lighten(accent, 0.35), INK, 1.6)
    elif style == "repair":
        _plate(g, body, accent, light)
        for x, y, rot in ((-32, 12, -8), (12, -22, 12), (16, 26, -4)):
            g.rect(x, y, 24, 18, lighten(body, 0.16), 3, INK, 2.0, rot=rot)
            for dx, dy in ((4, 4), (20, 4), (4, 14), (20, 14)):
                g.circ(x + dx, y + dy, 1.8, darken(body, 0.35), INK, 1.0)
        g.path("M -20 -44 L -12 -34 M 28 4 L 34 14", None, darken(body, 0.35), 2.2, 0.8)
        for index in range(8):
            import math
            angle = index * math.pi / 4
            g.circ(0, 30 + math.sin(angle) * 2, 3.0, accent)
        g.circ(0, -4, 9.0, accent, INK, 2.0)
    else:
        _plate(g, body, accent, light)
        g.rect(-42, 30, 84, 8, LEATHER, 3, INK, 2.0)
        g.path("M -30 -30 Q -34 10 -22 44 M 26 -28 Q 34 8 22 44", None, darken(body, 0.28), 2.0, 0.6)
    for x, y, r in ((-62, -44, 5.5), (64, 44, 5.0), (48, -56, 4.0)):
        g.star(x, y, r, lighten(accent, 0.25), op=0.75)


def item_headgear(g, pal, rng, o):
    style = o.get("style", "cap")
    accent = pal["accent"]
    g.circ(0, 0, 92, "url(#halo)", op=0.65)
    if style == "cap":
        g.path("M -44 -4 Q -46 -58 0 -66 Q 46 -58 44 -4 L 50 10 L 24 14 L 20 34 L -20 34 L -24 14 L -50 10 Z", STEEL, INK, 3.4)
        g.path("M -38 -22 Q 0 -36 38 -22 L 36 4 Q 0 -8 -36 4 Z", lighten(STEEL, 0.16), INK, 2.6)
        g.rect(-5, -10, 10, 42, lighten(STEEL, 0.25), 4, INK, 2.4)
        g.path("M -28 -48 Q 0 -64 28 -48", None, lighten(STEEL, 0.4), 3.0, 0.7)
        for x in (-36, 34):
            g.circ(x, -18, 3.4, GOLD, INK, 1.4)
        for x in (-32, 34):
            g.circ(x, -4, 3.0, GOLD, INK, 1.4)
    elif style == "feather":
        hat = o.get("hat", "#6b8f5a")
        g.path("M -48 4 Q -46 -54 0 -62 Q 46 -54 48 4 Q 20 18 -48 4 Z", hat, INK, 3.2)
        g.ell(0, 8, 54, 13, darken(hat, 0.15), INK, 2.8)
        g.rect(-44, -12, 88, 10, accent, 4, INK, 2.2)
        g.path("M 10 -40 Q 46 -92 76 -86 Q 62 -58 34 -28 Z", CREAM, INK, 3.0)
        g.path("M 12 -36 Q 44 -68 68 -80", None, darken(CREAM, 0.35), 2.2, 0.7)
        for i in range(4):
            g.line(22 + i * 10, -44 - i * 8, 34 + i * 10, -44 - i * 8, "#7a9a68", 2.0, 0.7)
        g.path("M -28 -32 Q -44 -62 -64 -64 Q -50 -42 -30 -22 Z", "#8fb07a", INK, 2.6)
        g.circ(0, -14, 7.0, GOLD, INK, 2.0)
    elif style == "spiked":
        g.path("M -46 8 Q -48 -56 0 -66 Q 48 -56 46 8 L 52 20 L 28 20 L 22 40 L -22 40 L -28 20 L -52 20 Z", "#5b6470", INK, 3.4)
        g.path("M -40 -24 Q 0 -38 40 -24 L 38 2 Q 0 -8 -38 2 Z", lighten("#5b6470", 0.2), INK, 2.6)
        g.rect(-24, -16, 48, 10, "#151c26", 4, INK, 2.2)
        g.ell(-11, -11, 5.0, 2.8, accent)
        g.ell(11, -11, 5.0, 2.8, accent)
        g.rect(-5, -8, 10, 42, lighten("#5b6470", 0.25), 4, INK, 2.4)
        for x, h in ((-30, 26), (0, 34), (30, 26)):
            g.poly([(x - 8, -54), (x, -54 - h), (x + 8, -54)], STEEL, INK, 2.8)
        g.path("M 0 -64 Q -6 -90 -26 -88 Q -10 -78 -8 -58 Z", accent, INK, 2.6)
        for x in (-36, 34):
            g.circ(x, -2, 3.2, darken(STEEL, 0.3), INK, 1.4)
    elif style == "mask":
        g.path("M -44 -26 Q -30 -76 0 -72 Q 30 -76 44 -26 Q 50 30 22 48 Q 0 62 -22 48 Q -50 30 -44 -26 Z", "#6f4a3d", INK, 3.4)
        g.path("M -32 -34 Q -40 -68 -24 -86 Q -22 -62 -8 -52 Z", CREAM, INK, 2.8)
        g.path("M 32 -34 Q 40 -68 24 -86 Q 22 -62 8 -52 Z", CREAM, INK, 2.8)
        for side in (-1, 1):
            g.path(f"M {side * 26} -58 Q {side * 54} -86 {side * 46} -104 Q {side * 40} -78 {side * 16} -66", None, INK, 9)
            g.path(f"M {side * 26} -58 Q {side * 54} -86 {side * 46} -104 Q {side * 40} -78 {side * 16} -66", None, CREAM, 5)
        g.poly([(-36, -22), (-6, -34), (-16, 2)], accent, INK, 2.2)
        g.poly([(36, -22), (6, -34), (16, 2)], accent, INK, 2.2)
        g.ell(-18, -12, 9.0, 5.0, "#ffe57a", INK, 2.0, rot=-14)
        g.ell(18, -12, 9.0, 5.0, "#ffe57a", INK, 2.0, rot=14)
        g.ell(-18, -12, 2.8, 4.0, INK)
        g.ell(18, -12, 2.8, 4.0, INK)
        g.path("M -24 20 Q 0 36 24 20 Q 12 46 0 44 Q -12 46 -24 20 Z", "#2a1c20", INK, 2.6)
        for x in (-16, -6, 6, 16):
            g.poly([(x - 4, 22), (x, 32), (x + 4, 22)], CREAM, INK, 1.6)
        g.poly([(0, -32), (10, -20), (0, -10), (-10, -20)], GOLD, INK, 2.0)
    else:  # tiara
        battle = style == "battle"
        metal = GOLD if not battle else mix(GOLD, STEEL, 0.45)
        g.path("M -62 6 Q -46 -26 0 -30 Q 46 -26 62 6 L 60 18 Q 44 -8 0 -12 Q -44 -8 -60 18 Z", metal, INK, 3.2)
        peaks = [(-44, -8, 16), (-22, -20, 22), (0, -30, 32), (22, -20, 22), (44, -8, 16)]
        for x, y, h in peaks:
            if battle:
                g.poly([(x - 9, y), (x, y - h), (x + 9, y)], lighten(metal, 0.25), INK, 2.4)
            else:
                g.poly([(x, y - h * 0.35), (x + 7, y), (x, y + h * 0.3), (x - 7, y)], lighten(metal, 0.25), INK, 2.0)
        for x, col in ((-30, accent), (0, "#e35d6a" if battle else "#6bc6e8"), (30, accent)):
            g.poly([(x, -22), (x + 7, -12), (x, -2), (x - 7, -12)], col, INK, 1.8)
            g.circ(x - 2, -14, 1.8, "#ffffff", op=0.8)
        for x in (-52, -40, 40, 52):
            g.circ(x, -2, 3.2, lighten(metal, 0.3), INK, 1.4)
        if battle:
            g.path("M -50 18 Q -56 40 -42 48 M 50 18 Q 56 40 42 48", None, accent, 5.0)
            for x, y in ((-52, -36), (52, -34), (0, -62)):
                g.star(x, y, 6.0, GOLD, op=0.85)


def item_legs(g, pal, rng, o):
    accent = pal["accent"]
    g.circ(0, 0, 90, "url(#halo)", op=0.6)
    g.path("M -58 -44 Q 0 -62 58 -44 L 52 -24 Q 0 -40 -52 -24 Z", LEATHER, INK, 3.0)
    g.rect(-14, -32, 28, 14, GOLD, 4, INK, 2.2)
    for side in (-1, 1):
        g.path(f"M {side * 8} -24 L {side * 40} -20 Q {side * 46} 8 {side * 40} 26 L {side * 34} 68 Q {side * 20} 74 {side * 6} 68 L {side * 4} 20 Z", "#6b5948", INK, 3.2)
        g.path(f"M {side * 12} 6 L {side * 38} 10 L {side * 34} 34 L {side * 8} 30 Z", STEEL, INK, 2.6)
        g.path(f"M {side * 12} 58 L {side * 36} 58 L {side * 32} 68 L {side * 8} 68 Z", darken("#6b5948", 0.25), INK, 2.2)
        for yy in (10, 18, 26):
            g.circ(side * 23, yy, 2.6, GOLD, INK, 1.2)
        for dx in (-12, 0, 12):
            g.poly([(side * (22 + dx * 0.4), 8 + dx), (side * 22, -10 + dx * 0.5), (side * (26 + dx * 0.4), 8 + dx)], STEEL, INK, 2.2)
        g.line(side * 14, -16, side * 10, 58, accent, 3.0, 0.75)
    for x, y in ((-62, 30), (62, 34), (-52, -52)):
        g.star(x, y, 5.5, GOLD, op=0.8)


def item_boots(g, pal, rng, o):
    style = o.get("style", "light")
    colors = {"violent": ("#8a4338", "#e0a25a"), "light": ("#d8d2c0", "#cfe8f2"), "lucky": ("#4f8a5c", "#e8c65a")}
    body, accent = colors.get(style, colors["light"])
    g.circ(0, 0, 92, "url(#halo)", op=0.62)
    for side, yoff, rot in ((-1, 4, -10), (1, -4, 8)):
        x = side * 38
        boot = []
        from .common import Canvas
        s = Canvas()
        s.path("M -18 -44 L 16 -44 L 18 -6 Q 46 0 48 26 L 48 38 L -22 38 L -20 4 Z", body, INK, 3.2)
        s.rect(-22, -52, 42, 14, darken(body, 0.14), 5, INK, 2.6)
        s.path("M -22 34 L 48 34 L 48 44 L -22 44 Z", "#2f2a2c", INK, 2.6)
        s.path("M -16 -4 Q 4 8 22 2", None, accent, 3.0, 0.85)
        for i in range(3):
            s.line(-6, -30 + i * 9, 12, -26 + i * 9, darken(body, 0.35), 2.0, 0.8)
        if style == "violent":
            for dx in (-12, 0, 12):
                s.poly([(dx - 4, -42), (dx + 2, -62), (dx + 6, -42)], STEEL, INK, 2.2)
            s.path("M 20 -2 Q 32 8 42 4", None, "#d95a4a", 3.0, 0.8)
        elif style == "light":
            s.path("M 16 -18 Q 44 -42 58 -24 Q 40 -22 26 -2 Z", CREAM, INK, 2.6)
            s.path("M 16 -6 Q 38 -18 46 0 Q 32 2 22 10 Z", CREAM, INK, 2.4)
        else:
            s.path("M 22 -14 Q 38 -22 44 -8", None, accent, 2.8, 0.85)
            s.star(26, -16, 8.0, accent, op=0.85)
            s.star(-12, 12, 5.5, accent, op=0.8)
        from .props import place
        place(g, x, 12 + yoff, rot, 1.25, s)
    for x, y, r in ((-66, -38, 6.0), (64, 48, 5.0), (52, -50, 4.4)):
        g.star(x, y, r, GOLD if style != "light" else "#e7f9ff", op=0.85)
