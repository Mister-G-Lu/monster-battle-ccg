"""Golems, oozes, spirits and object-like monsters."""
from __future__ import annotations

import math

from .common import CREAM, GOLD, INK, STEEL, Canvas, darken, lighten, mix
from .scaled import eye


def draw_golem(g, rng, pal, opts=None):
    o = opts or {}
    kind = o.get("kind", "rock")
    body = o.get("body", pal["body"])
    accent = o.get("accent", pal["accent"])
    light = lighten(body, 0.28)
    dark = darken(body, 0.28)
    g.ell(0, 44, 80, 66, lighten(accent, 0.3), op=0.13)

    if kind == "kamicron":
        g.circ(0, 2, 78, "url(#halo)", op=0.7)
        for index in range(12):
            angle = index * math.pi / 6
            rad = 16
            x1, y1 = math.cos(angle) * 58, 2 + math.sin(angle) * 58
            x2, y2 = math.cos(angle) * 76, 2 + math.sin(angle) * 76
            g.poly([(x1, y1), (x2, y2 + rad), (x1, y1)], GOLD if index % 2 == 0 else accent, INK, 2.6)
            g.circ(x2, y2, 6, lighten(GOLD, 0.2), INK, 2.2)
        g.circ(0, 2, 52, GOLD, INK, 3.4)
        g.circ(0, 2, 42, darken(GOLD, 0.25), INK, 2.6)
        g.circ(0, 2, 34, mix(GOLD, accent, 0.35), INK, 2.6)
        for index in range(12):
            angle = index * math.pi / 6
            g.line(math.cos(angle) * 27, 2 + math.sin(angle) * 27, math.cos(angle) * 34, 2 + math.sin(angle) * 34, CREAM, 2.0, 0.7)
        g.line(0, 2, 18, -22, INK, 5.0)
        g.line(0, 2, -6, 30, INK, 4.0)
        g.circ(0, 2, 5, CREAM, INK, 2.0)
        eye(g, -14, 6, 4.8, "#fff6d8", white=False)
        eye(g, 14, 6, 4.8, "#fff6d8", white=False)
        g.path("M -8 20 Q 0 26 8 20", None, INK, 2.6)
        return

    if kind == "crystal":
        spikes = [(-32, 30, 0.85), (-10, 4, 1.15), (16, 18, 1.0), (38, 44, 0.8)]
        for x, top, scale in spikes:
            g.poly([(x - 22 * scale, 78), (x - 12 * scale, top + 28), (x, top), (x + 15 * scale, top + 32), (x + 24 * scale, 78)], body, INK, 3.2)
            g.poly([(x, top), (x + 15 * scale, top + 32), (x + 4, 66), (x - 3, 36)], light, op=0.55)
            g.line(x, top, x - 6, 74, darken(body, 0.3), 2.0, 0.6)
        g.ell(0, 22, 27, 9, darken(body, 0.35), op=0.4)
        eye(g, -12, 46, 5.2, "#fff6d8", white=False)
        eye(g, 12, 46, 5.2, "#fff6d8", white=False)
        g.path("M -9 58 Q 0 66 9 58", None, INK, 2.6)
        for x, y in ((-58, 30), (60, 20), (-50, 78), (54, 80)):
            g.poly([(x - 9, y + 22), (x, y - 8), (x + 10, y + 16), (x + 4, y + 24)], lighten(accent, 0.25), INK, 2.0)
        return

    if kind == "staglamite":
        for side in (-1, 1):
            g.path(f"M {side * 16} -42 Q {side * 46} -66 {side * 44} -92", None, INK, 13)
            g.path(f"M {side * 16} -42 Q {side * 46} -66 {side * 44} -92", None, lighten(accent, 0.28), 7)
            g.path(f"M {side * 34} -66 Q {side * 62} -74 {side * 68} -94", None, INK, 11)
            g.path(f"M {side * 34} -66 Q {side * 62} -74 {side * 68} -94", None, lighten(accent, 0.35), 5.5)
            g.path(f"M {side * 40} -82 Q {side * 30} -98 {side * 40} -110", None, INK, 9)
            g.path(f"M {side * 40} -82 Q {side * 30} -98 {side * 40} -110", None, lighten(accent, 0.4), 4.4)
        g.poly([(-34, -30), (-16, -66), (16, -66), (34, -30), (22, 14), (0, 34), (-22, 14)], body, INK, 3.2)
        g.poly([(-18, -54), (0, -60), (18, -54), (8, -34), (-8, -34)], light, op=0.55)
        g.ell(0, 10, 16, 9, dark, op=0.5)
        eye(g, -13, -18, 5.0, accent, slit=True)
        eye(g, 13, -18, 5.0, accent, slit=True)
        g.circ(0, 10, 3.2, INK)
        g.path("M -8 20 Q 0 26 8 20", None, INK, 2.4)
        for x, y, s in ((-54, 80, 1.0), (0, 88, 1.3), (54, 82, 0.9)):
            g.poly([(x - 14 * s, y + 4), (x, y - 34 * s), (x + 16 * s, y + 4)], dark, INK, 2.2)
        return

    if kind == "pliers":
        for side in (-1, 1):
            g.path(f"M {side * 26} 20 L {side * 54} 56 L {side * 68} 86", None, INK, 24)
            g.path(f"M {side * 26} 20 L {side * 54} 56 L {side * 68} 86", None, body, 16)
            g.path(f"M {side * 16} -8 Q {side * 12} -58 {side * 40} -82 L {side * 52} -56 Q {side * 30} -38 {side * 28} -6 Z", light, INK, 3.2)
            g.path(f"M {side * 24} -66 L {side * 40} -72", None, accent, 4.0)
        g.circ(0, 10, 22, dark, INK, 3.2)
        g.circ(0, 10, 10, body, INK, 2.8)
        g.circ(0, 10, 4.4, accent, INK, 1.8)
        for x, y in ((-18, -86), (0, -94), (18, -86)):
            g.poly([(x - 6, y), (x, y - 14), (x + 6, y)], accent, INK, 2.2)
        return

    if kind == "trash":
        g.circ(0, 50, 76, "url(#halo)", op=0.7)
        g.circ(0, 46, 72, "none", lighten(accent, 0.35), 2.0, 0.35)
        for index in range(8):
            angle = index * math.pi / 4
            g.circ(math.cos(angle) * 72, 46 + math.sin(angle) * 72, 4.5, lighten(accent, 0.4), INK, 1.6)
        shape_colors = [body, light, mix(body, accent, 0.35), dark]
        g.poly([(-58, 72), (-40, 22), (6, 30), (22, 78)], shape_colors[0], INK, 3.0)
        g.rect(-22, -18, 45, 54, shape_colors[1], 6, INK, 3.0, rot=14)
        g.poly([(18, 74), (26, 10), (66, 20), (72, 70)], shape_colors[2], INK, 3.0)
        g.poly([(-44, 8), (-22, -44), (-6, -14)], shape_colors[3], INK, 3.0)
        g.rect(-10, -68, 32, 30, shape_colors[0], 4, INK, 3.0, rot=-12)
        g.circ(28, -46, 19, shape_colors[1], INK, 3.0)
        g.circ(0, 28, 15, accent, INK, 2.6)
        g.circ(0, 28, 7, "#fff6d8", op=0.75)
        eye(g, -2, -12, 4.6, accent, white=False, slit=True)
        eye(g, 16, -8, 4.2, accent, white=False, slit=True)
        g.star(-40, -50, 8.0, GOLD, op=0.85)
        g.star(58, -12, 6.5, lighten(accent, 0.4), op=0.8)
        return

    # rock / ice / marble / statue golem
    if kind == "ice":
        body = o.get("body", "#79b7d4")
        accent = "#d9f4fb"
    elif kind in ("marble", "statue"):
        body = o.get("body", "#cfc9b8")
        accent = o.get("accent", "#e9a25a")
    light = lighten(body, 0.3)
    dark = darken(body, 0.28)
    g.rect(-34, 62, 28, 28, dark, 7, INK, 3.0)
    g.rect(6, 62, 28, 28, dark, 7, INK, 3.0)
    g.poly([(-46, -24), (-82, 0), (-88, 34), (-68, 44), (-52, 22), (-38, 10)], body, INK, 3.2)
    g.poly([(46, -24), (82, 0), (88, 34), (68, 44), (52, 22), (38, 10)], body, INK, 3.2)
    g.circ(-74, 28, 15, light, INK, 2.6)
    g.circ(74, 28, 15, light, INK, 2.6)
    g.poly([(-44, -28), (-22, -42), (22, -42), (46, -26), (50, 34), (32, 64), (0, 72), (-32, 64), (-48, 30)], body, INK, 3.4)
    g.poly([(-30, -28), (-10, -34), (-6, 26), (-26, 40)], light, op=0.45)
    g.poly([(24, -26), (38, -18), (40, 26), (24, 46)], dark, op=0.35)
    if kind == "ice":
        for x, y, s in ((-26, -46, 0.8), (26, -44, 0.9), (0, -56, 0.7)):
            g.poly([(x - 9 * s, y + 8), (x, y - 26 * s), (x + 10 * s, y)], lighten(accent, 0.2), INK, 2.0)
    elif kind == "rock":
        for x, y, r in ((-34, -28, 16), (26, -36, 13), (38, 52, 11)):
            g.ell(x, y, r, r * 0.65, "#5f8a58", INK, 2.0)
    if kind in ("rock", "ice"):
        g.path("M -12 -14 L 2 2 L -8 18 L 8 38", None, accent, 3.4, 0.85)
        g.path("M 24 8 L 16 22 L 30 36", None, accent, 2.6, 0.75)
    else:
        g.path("M -12 2 L 2 16 L -6 32", None, accent, 2.6, 0.7)
        g.path("M -34 50 L -24 58 M 26 62 L 34 54", None, dark, 2.2, 0.7)
        eye(g, -12, 10, 5.2, accent, white=False, slit=True)
        eye(g, 12, 10, 5.2, accent, white=False, slit=True)
        g.rect(-18, 24, 36, 6, dark, 2, INK, 1.8)
        for x in (-10, 0, 10):
            g.line(x, 25, x, 29, CREAM, 1.4, 0.7)
    g.poly([(-28, -72), (-14, -88), (18, -86), (32, -68), (26, -44), (-20, -44)], light, INK, 3.2)
    g.poly([(-12, -76), (-2, -84), (4, -62), (-8, -58)], dark, op=0.35)
    if kind == "rock":
        g.path("M -24 -64 L -16 -54 L -22 -48", None, dark, 2.2, 0.7)
    if o.get("one_eye"):
        g.circ(0, -60, 14, "#fff4d8", INK, 2.8)
        g.circ(0, -60, 7.5, accent, INK, 2.2)
        g.circ(0, -60, 3.4, INK)
        g.path("M -18 -74 Q 0 -84 18 -74", None, dark, 3.0, 0.8)
    else:
        eye(g, -11, -60, 5.0, accent, white=False, slit=True)
        eye(g, 11, -60, 5.0, accent, white=False, slit=True)
    g.circ(0, 14, 8.0 if kind != "ice" else 9.0, accent, INK, 2.2)
    g.poly([(0, -4), (8, 8), (0, 20), (-8, 8)], "#fff6d8", op=0.4)


def draw_ooze(g, rng, pal, opts=None):
    o = opts or {}
    kind = o.get("kind", "ooze")
    body = o.get("body", pal["body"])
    accent = o.get("accent", pal["accent"])
    light = lighten(body, 0.34)
    g.ell(0, 50, 82, 62, lighten(accent, 0.3), op=0.14)
    g.ell(0, 78, 64, 12, darken(accent, 0.35), op=0.35)
    blob = (
        "M -68 62 Q -82 34 -58 18 Q -52 -12 -22 -20 Q -10 -44 18 -34 "
        "Q 46 -36 56 -10 Q 82 4 72 34 Q 86 60 56 70 Q 22 84 -20 74 Q -52 82 -68 62 Z"
    )
    g.path(blob, body, INK, 3.4)
    g.path("M -56 28 Q -40 2 -14 0 Q 2 -14 22 -8", None, lighten(body, 0.42), 6.0, 0.5)
    g.ell(-38, 10, 14, 8, "#fff8e8", op=0.35, rot=-24)
    if kind == "lava":
        for x, y, rx, ry in ((-44, 52, 16, 10), (30, 60, 20, 11), (8, 14, 12, 8), (54, 26, 10, 7)):
            g.ell(x, y, rx, ry, darken(body, 0.42), INK, 2.2, rot=rng.uniform(-25, 25))
        for x, y in ((-20, 44), (42, 40), (-52, 26)):
            g.circ(x, y, rng.uniform(3.0, 5.5), "#ffe06a", op=0.85)
        g.path("M -16 -12 Q 0 -22 16 -10 M -10 -20 Q 0 -28 10 -20", None, "#ffb45a", 3.0, 0.8)
    elif kind == "pile":
        for x, y, rot in ((-44, 52, -20), (34, 58, 24), (52, 20, 10)):
            g.rect(x, y, 24, 10, "#d8c9a5", 4, INK, 2.0, rot=rot)
        g.circ(-38, 30, 10, lighten(accent, 0.3), INK, 2.2)
        g.star(46, 0, 8.0, GOLD, op=0.8)
    else:
        for x, y, r in ((-34, 56, 8), (14, 66, 6), (48, 42, 9), (-52, 30, 5)):
            g.circ(x, y, r, "none", light, 2.0, 0.55)
            g.circ(x - r * 0.3, y - r * 0.3, r * 0.3, "#fff8e8", op=0.6)
    eye(g, -20, 14, 8.0, accent if kind != "lava" else "#ffe06a")
    eye(g, 20, 14, 8.0, accent if kind != "lava" else "#ffe06a")
    g.path("M -24 40 Q 0 58 26 38", None, INK, 3.2)
    if kind in ("lava", "pile", "ooze"):
        g.path("M -16 46 Q -10 40 -4 46 Q 2 40 8 46 Q 14 40 20 46", None, lighten(accent, 0.4), 2.4, 0.85)
    for x, y in ((-52, -10), (56, -14), (64, 44)):
        g.circ(x, y, rng.uniform(2.5, 5.0), lighten(body, 0.3), INK, 1.6, op=0.85)


def draw_spirit(g, rng, pal, opts=None):
    o = opts or {}
    kind = o.get("kind", "ghost")
    body = o.get("body", pal["body"])
    accent = o.get("accent", pal["accent"])
    light = lighten(body, 0.35)
    g.ell(0, 44, 78, 66, lighten(accent, 0.32), op=0.16)

    if kind == "whisp":
        g.circ(0, 10, 74, "url(#halo)", op=0.85)
        g.path("M -28 30 Q -46 70 -16 92 Q -8 70 2 84 Q 14 64 22 88 Q 38 62 24 30 Z", accent, INK, 2.8, op=0.85)
        g.circ(0, 6, 44, body, INK, 3.2)
        g.circ(-4, -2, 31, light, op=0.55)
        eye(g, -15, 2, 6.4, accent, white=False, slit=True)
        eye(g, 15, 2, 6.4, accent, white=False, slit=True)
        g.path("M -8 20 Q 0 28 8 20", None, INK, 2.8)
        for x, y in ((-56, -30), (52, -42), (66, 28), (-66, 40)):
            g.circ(x, y, rng.uniform(3.5, 6.0), "url(#halo)", op=0.85)
            g.star(x, y, 5.0, lighten(accent, 0.5), op=0.85)
        return

    if kind == "cloud":
        for x, y, r in ((-50, 24, 30), (-22, -4, 36), (16, -14, 38), (48, 8, 30), (32, 40, 30), (-14, 46, 32)):
            g.circ(x, y, r, body, INK, 3.0)
        g.ell(0, 36, 58, 32, body, INK, 3.0)
        for x, y, r in ((-36, 4, 20), (0, -18, 22), (34, 0, 18)):
            g.circ(x, y, r, light, op=0.55)
        eye(g, -18, 12, 5.6, accent)
        eye(g, 18, 12, 5.6, accent)
        g.path("M -12 30 Q 0 40 12 30", None, INK, 2.8)
        g.ell(-36, 30, 8, 4.4, accent, op=0.45)
        g.ell(36, 30, 8, 4.4, accent, op=0.45)
        for x, y in ((-30, 68), (-4, 74), (24, 66)):
            g.path(f"M {x} {y} L {x - 5} {y + 12} L {x + 2} {y + 12} L {x - 3} {y + 24}", None, lighten(accent, 0.3), 3.2, 0.75)
        return

    if kind == "snooze":
        g.ell(0, 34, 68, 48, body, INK, 3.4)
        g.ell(-22, 16, 34, 20, light, op=0.45, rot=-16)
        for x, y, r in ((-42, 46, 16), (42, 48, 16)):
            g.circ(x, y, r, lighten(body, 0.2), op=0.7)
        eye(g, -20, 26, 6.5, accent, sleepy=True)
        eye(g, 20, 26, 6.5, accent, sleepy=True)
        g.ell(0, 44, 7.5, 10, darken(body, 0.28), INK, 2.2)
        g.path("M -12 62 Q 0 68 12 62", None, INK, 2.6)
        g.poly([(-26, -8), (-22, -48), (-2, -36)], accent, INK, 2.6)
        g.poly([(-22, -48), (30, -64), (52, -32), (14, -28), (-4, -36)], accent, INK, 3.0)
        g.ell(30, -58, 13, 10, CREAM, INK, 2.2)
        for x, y, s in ((50, -52, 0.8), (66, -66, 0.6), (72, -40, 0.5)):
            g.path(f"M {x - 9 * s} {y - 8 * s} L {x + 9 * s} {y - 8 * s} L {x - 9 * s} {y + 8 * s} L {x + 9 * s} {y + 8 * s}", None, lighten(accent, 0.5), 3.2, 0.75)
        return

    if kind == "dust":
        g.path("M -72 78 Q -20 46 20 76 Q 62 60 76 86 Q 30 98 -18 90 Q -54 96 -72 78 Z", lighten(body, 0.25), INK, 2.6, op=0.55)
        g.ell(0, 4, 24, 26, mix(body, "#e8c8a8", 0.6), INK, 3.0)
        g.path("M -26 0 Q -38 -34 -8 -40 Q 20 -46 34 -18 Q 44 -2 30 14 Q 24 -8 8 -16 Q -10 -22 -22 4 Z", darken(accent, 0.25), INK, 2.8)
        g.path("M -30 -18 Q -52 0 -50 36 M 28 -14 Q 52 8 44 46", None, accent, 8, 0.8)
        eye(g, -8, 2, 4.4, accent)
        eye(g, 9, 2, 4.4, accent)
        g.path("M -5 14 Q 1 19 8 13", None, INK, 2.2)
        g.path("M -20 28 Q 0 40 22 26 L 34 68 Q 8 82 -22 70 Q -36 52 -20 28 Z", accent, INK, 3.0, op=0.86)
        g.path("M -22 58 Q 0 68 26 56 M -16 42 Q 4 50 24 40", None, lighten(accent, 0.35), 2.4, 0.65)
        for x, y, r in ((-56, 54, 13), (54, 62, 15), (-44, 78, 9), (66, 36, 8)):
            g.circ(x, y, r, lighten(body, 0.2), op=0.6)
        return

    if kind == "calamity":
        g.circ(0, 8, 80, "url(#halo)", op=0.75)
        c = Canvas()
        c.circ(0, 8, 46, darken(body, 0.35), INK, 3.4)
        c.circ(0, 8, 38, body, INK, 2.6)
        c.path("M -28 -12 Q 0 -36 28 -12", None, accent, 4.0, 0.8)
        c.circ(0, 6, 22, "#070a10", op=0.7)
        c.circ(-4, 0, 8, accent, INK, 2.0)
        c.circ(4, 0, 8, accent, INK, 2.0)
        c.path("M -8 18 Q 0 24 8 18", None, CREAM, 2.6, 0.8)
        g.group("rotate(-14)", c)
        g.raw('<g transform="rotate(24 0 10)"><ellipse cx="0" cy="10" rx="92" ry="24" fill="none" stroke="' + accent + '" stroke-width="3" opacity=".55"/></g>')
        for side in (-1, 1):
            g.path(f"M {side * 38} -24 Q {side * 68} -46 {side * 58} -82 Q {side * 40} -58 {side * 24} -46 Z", darken(body, 0.2), INK, 2.8)
            g.path(f"M {side * 30} 62 Q {side * 66} 84 {side * 58} 108 Q {side * 42} 88 {side * 22} 78 Z", darken(body, 0.2), INK, 2.8)
        for x, y, r in ((-58, -44, 5), (70, 40, 4), (-72, 44, 3.4), (54, -38, 4.6)):
            g.star(x, y, r, lighten(accent, 0.4), op=0.8)
        return

    # ghost / shield ghost
    g.path(
        "M -48 36 Q -50 -22 -34 -48 Q -18 -74 10 -66 Q 40 -66 50 -34 Q 60 0 54 38 "
        "Q 62 62 44 74 Q 28 62 16 78 Q 2 64 -14 80 Q -30 64 -46 76 Q -60 60 -48 36 Z",
        body, INK, 3.4, op=0.94,
    )
    g.path("M -36 14 Q -34 -28 -14 -46 Q 0 -58 18 -54", None, light, 6.0, 0.5)
    g.ell(0, 2, 44, 44, "none", lighten(body, 0.3), 2.0, 0.35)
    g.ell(-18, 4, 8.0, 11.0, "#1d2430")
    g.ell(18, 4, 8.0, 11.0, "#1d2430")
    g.circ(-16, 1, 3.0, accent)
    g.circ(20, 1, 3.0, accent)
    g.ell(0, 28, 10, 13, "#1d2430")
    g.ell(0, 33, 5.0, 5.0, accent, op=0.75)
    g.ell(-34, 22, 9, 5.0, accent, op=0.35, rot=-12)
    g.ell(34, 22, 9, 5.0, accent, op=0.35, rot=12)
    if kind == "shield_ghost":
        g.poly([(0, -26), (40, -14), (36, 34), (0, 70), (-36, 34), (-40, -14)], mix(STEEL, accent, 0.35), INK, 3.2)
        g.poly([(0, -14), (26, -6), (24, 26), (0, 50), (-24, 26), (-26, -6)], "none", CREAM, 2.4, 0.7)
        g.circ(0, 14, 14, accent, INK, 2.4)
        g.path("M -8 14 Q 0 6 8 14 Q 0 22 -8 14 Z", CREAM, INK, 1.8)


def draw_object_monster(g, rng, pal, opts=None):
    o = opts or {}
    kind = o.get("kind", "carpet")
    body = o.get("body", pal["body"])
    accent = o.get("accent", pal["accent"])
    light = lighten(body, 0.34)
    g.ell(0, 48, 80, 62, lighten(accent, 0.32), op=0.18)
    if kind == "drums":
        g.circ(0, 12, 78, "url(#halo)", op=0.7)
        for x, y, r, col in ((-46, 34, 28, mix(body, accent, 0.25)), (46, 34, 28, mix(body, accent, 0.25))):
            g.rect(x - r, y - r * 0.8, r * 2, r * 1.8, col, 8, INK, 3.0)
            g.ell(x, y - r * 0.8, r, r * 0.3, light, INK, 2.8)
            g.ell(x, y + r * 0.95, r * 0.9, r * 0.24, darken(col, 0.3), INK, 2.4)
            g.path(f"M {x - r * 0.7} {y - r * 0.4} L {x + r * 0.7} {y + r * 0.4} M {x + r * 0.7} {y - r * 0.4} L {x - r * 0.7} {y + r * 0.4}", None, accent, 3.0, 0.8)
        g.rect(-34, -46, 68, 92, body, 10, INK, 3.4)
        g.ell(0, -46, 34, 12, lighten(body, 0.15), INK, 3.0)
        g.ell(0, 46, 30, 10, darken(body, 0.3), INK, 2.6)
        g.path("M -32 -16 L 32 14 M 32 -16 L -32 14", None, accent, 4.0, 0.8)
        for cx in (-20, 0, 20):
            g.poly([(cx - 6, 0), (cx, -16), (cx + 6, 0), (cx, 16)], CREAM, INK, 1.8, op=0.85)
        g.line(-40, 86, 36, -70, INK, 8)
        g.line(-40, 86, 36, -70, "#c79a61", 4.4)
        g.circ(38, -74, 10, "#e8dcc0", INK, 2.4)
        g.line(40, 84, -34, -70, INK, 8)
        g.line(40, 84, -34, -70, "#c79a61", 4.4)
        g.circ(-36, -74, 10, "#e8dcc0", INK, 2.4)
        for x, y, r in ((-66, -24, 18), (66, -28, 18), (-44, -52, 11), (48, -54, 11)):
            g.path(f"M {x - r} {y} Q {x} {y - r} {x + r} {y} M {x - r * 0.7} {y + 8} Q {x} {y + 8 - r * 0.7} {x + r * 0.7} {y + 8}", None, GOLD, 2.8, 0.7)
        for x, y in ((-62, 56), (62, 46), (0, -76)):
            g.star(x, y, 7.0, lighten(accent, 0.45))
        return
    # flying carpet
    g.raw(f'<g transform="rotate(-8)">')
    g.path("M -82 -16 Q -48 -34 0 -28 Q 50 -34 86 -18 L 66 44 Q 26 68 -10 58 Q -48 66 -70 38 Z", body, INK, 3.4)
    g.path("M -70 -8 Q -40 -24 0 -19 Q 44 -24 76 -10 L 60 34 Q 24 54 -10 46 Q -44 52 -58 30 Z", accent, INK, 2.8, op=0.9)
    g.path("M -58 0 Q -34 -12 0 -8 Q 36 -12 62 0 L 48 26 Q 20 40 -10 34 Q -38 38 -48 22 Z", body, INK, 2.4)
    for x, y in ((-38, 8), (0, 10), (38, 8), (-18, 22), (20, 22)):
        g.poly([(x, y - 8), (x + 8, y), (x, y + 8), (x - 8, y)], GOLD if x == 0 else light, INK, 1.8)
    for x in range(-64, 70, 18):
        g.line(x, 46, x - 2, 64, GOLD, 2.8, 0.85)
        g.circ(x - 2, 66, 3.2, gold_color if (gold_color := GOLD) else GOLD, INK, 1.4)
    g.raw("</g>")
    for x, y in ((-62, 72), (56, 66), (0, 82)):
        g.ell(x, y, 28, 7, lighten(body, 0.3), op=0.5)
    for x, y, r in ((-58, -44, 7), (62, -34, 6), (36, -58, 4.6), (-36, 62, 5)):
        g.star(x, y, r, GOLD, op=0.85)
