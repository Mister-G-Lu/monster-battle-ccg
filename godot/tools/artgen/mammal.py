"""Mammal and furry creature drawings."""
from __future__ import annotations

from .common import CREAM, GOLD, INK, LEATHER, STEEL, Canvas, darken, lighten, mix
from .scaled import eye


def draw_mammal(g, rng, pal, opts=None):
    o = opts or {}
    kind = o.get("kind", "cat")
    body = o.get("body", pal["body"])
    accent = o.get("accent", pal["accent"])
    light = lighten(body, 0.34)
    belly = mix(light, CREAM, 0.55)
    g.ell(0, 42, 78, 68, lighten(accent, 0.3), op=0.12)

    if kind in ("monkey", "chimp", "moonkey"):
        g.path("M 36 62 Q 86 84 94 46 Q 100 20 78 14", None, INK, 16)
        g.path("M 36 62 Q 86 84 94 46 Q 100 20 78 14", None, body, 10)
    elif kind in ("cat", "fox", "wolf", "tiger", "rat", "gerbil", "rabbit", "bull"):
        tail_up = kind in ("cat", "rabbit")
        g.path("M 36 58 Q 82 76 92 46" + (" Q 98 26 82 22" if tail_up else ""), None, INK, 18)
        g.path("M 36 58 Q 82 76 92 46" + (" Q 98 26 82 22" if tail_up else ""), None, body, 11)
        if kind == "bulb":
            g.circ(84, 30, 8, accent, INK, 2.2)

    if kind == "yeti":
        fur = o.get("fur", body)
        pts = []
        import math
        for index in range(20):
            angle = index * math.pi * 2 / 20
            radius = 54 + (10 if index % 2 == 0 else -2)
            pts.append((math.cos(angle) * radius, 46 + math.sin(angle) * radius * 0.82))
        g.poly(pts, fur, INK, 3.0)
        g.ell(-44, 36, 34, 22, fur, INK, 2.8, rot=24)
        g.ell(44, 36, 34, 22, fur, INK, 2.8, rot=-24)
        g.ell(-58, 62, 22, 18, fur, INK, 2.6)
        g.ell(58, 62, 22, 18, fur, INK, 2.6)
        g.ell(0, 58, 30, 32, lighten(fur, 0.3), op=0.7)
        g.ell(0, -30, 35, 31, fur, INK, 3.0)
        eye(g, -13, -38, 5.6, accent, angry=True)
        eye(g, 13, -38, 5.6, accent, angry=True)
        g.path("M -22 -16 Q 0 -2 22 -16 Q 0 -8 -22 -16 Z", darken(fur, 0.3), INK, 2.0)
        for x in (-14, -5, 5, 14):
            g.poly([(x - 4, -15), (x, -2), (x + 4, -15)], CREAM, INK, 1.4)
        g.path("M -16 -50 Q 0 -60 16 -50", None, lighten(fur, 0.35), 3.0, 0.6)
        if o.get("frosty"):
            for x, y, s in ((-34, -52, 0.7), (26, -56, 0.85), (48, 14, 0.65)):
                g.poly([(x - 8 * s, y), (x, y - 26 * s), (x + 9 * s, y - 4 * s), (x + 4 * s, y + 4 * s)], "#b9e8f5", INK, 1.8)
        return

    g.ell(0, 52, 44, 32, body, INK, 3.2)
    g.ell(0, 62, 29, 21, belly)
    g.ell(-27, 82, 16, 10, body, INK, 2.6)
    g.ell(27, 82, 16, 10, body, INK, 2.6)

    if kind in ("rabbit",):
        for side in (-1, 1):
            g.ell(side * 18, -68, 11, 25, body, INK, 3.0, rot=side * 8)
            g.ell(side * 18, -67, 5.5, 17, accent, op=0.75, rot=side * 8)
    elif kind in ("rat", "gerbil", "monkey", "chimp", "moonkey"):
        if kind in ("rat", "gerbil"):
            for side in (-1, 1):
                g.circ(side * 32, -48, 18, body, INK, 3.0)
                g.circ(side * 32, -48, 10, accent, op=0.7)
        else:
            for side in (-1, 1):
                g.circ(side * 34, -40, 17, body, INK, 3.0)
                g.circ(side * 34, -40, 9.5, accent, op=0.7)
    elif kind == "bull":
        for side in (-1, 1):
            g.path(f"M {side * 24} -50 Q {side * 52} -62 {side * 48} -88 Q {side * 40} -68 {side * 14} -62", None, INK, 10)
            g.path(f"M {side * 24} -50 Q {side * 52} -62 {side * 48} -88 Q {side * 40} -68 {side * 14} -62", None, CREAM, 5.5)
    else:
        for side in (-1, 1):
            g.poly([(side * 24, -48), (side * 38, -86), (side * 7, -60)], body, INK, 3.0)
            g.poly([(side * 24, -53), (side * 32, -74), (side * 14, -60)], accent, op=0.7)

    g.ell(0, -24, 39, 35, body, INK, 3.2)
    if kind in ("yeti",):
        pass
    if kind in ("fox", "wolf"):
        g.poly([(-34, -30), (-16, -6), (-2, -26)], light, op=0.85)
        g.poly([(34, -30), (16, -6), (2, -26)], light, op=0.85)
    if kind in ("cat", "tiger", "rabbit", "rat", "gerbil"):
        g.ell(0, -8, 22, 15, belly if kind != "tiger" else light, INK, 2.4)
    elif kind in ("monkey", "chimp", "moonkey"):
        g.ell(0, -6, 27, 21, accent, INK, 2.6)
    elif kind == "bull":
        g.ell(0, -2, 27, 20, accent, INK, 2.8)
    else:
        g.ell(0, -8, 23, 16, belly, INK, 2.4)

    nose_y = -12 if kind != "bull" else -4
    g.poly([(-7, nose_y - 4), (7, nose_y - 4), (0, nose_y + 5)], "#3a2b2d", INK, 1.8)
    if kind in ("cat", "tiger", "rabbit", "rat", "gerbil", "fox", "wolf", "monkey", "chimp", "moonkey"):
        for side in (-1, 1):
            for dy in (-3, 3):
                g.line(side * 16, nose_y + dy, side * 40, nose_y + dy * 2.2 - 2, lighten(accent, 0.3), 1.6, 0.8)
    if kind == "tiger":
        for x, y in ((-22, -42), (-12, -52), (0, -54), (12, -52), (22, -42), (-31, -26), (31, -26)):
            g.poly([(x - 4, y - 12), (x + 2, y - 18), (x + 4, y - 2)], "#3a2620", INK, 1.2)
        for x in (-18, 0, 18):
            g.poly([(x - 5, 32), (x, 20), (x + 5, 32)], "#3a2620", op=0.85)
    if kind in ("rat",):
        g.rect(-6, nose_y + 5, 6, 10, "#fff4dc", 2, INK, 1.6)
        g.rect(1, nose_y + 5, 6, 10, "#fff4dc", 2, INK, 1.6)
    eye_angry = kind in ("wolf", "bull", "fox") and not o.get("ninja")
    eye(g, -15, -32, 5.6, accent if kind not in ("cat", "tiger") else "#f2c14e", angry=eye_angry, slit=kind in ("cat", "tiger", "fox"))
    eye(g, 15, -32, 5.6, accent if kind not in ("cat", "tiger") else "#f2c14e", angry=eye_angry, slit=kind in ("cat", "tiger", "fox"))
    g.path("M -10 -16 Q 0 -8 10 -16", None, INK, 2.4)
    if kind == "bull" and o.get("zombie"):
        g.circ(0, nose_y + 12, 7.5, "none", GOLD, 2.6)
        for sx, sy in ((-30, 4), (28, 24)):
            g.line(sx - 5, sy - 5, sx + 5, sy + 5, "#1f2b24", 2.2, 0.75)
            g.line(sx + 5, sy - 5, sx - 5, sy + 5, "#1f2b24", 2.2, 0.75)
        g.path("M 8 -2 Q 16 10 10 20", None, "#bfe58a", 3.0, 0.75)
    if kind in ("monkey", "chimp", "moonkey"):
        g.ell(0, -48, 20, 10, light, op=0.5)
        if kind == "chimp":
            g.path("M 28 -34 Q 34 -14 52 -18", None, "#2f2622", 2.4, 0.7)
    if kind == "moonkey":
        g.circ(0, -74, 46, "url(#halo)", op=0.8)
        g.circ(0, -74, 36, "#f3dc9a", INK, 2.8)
        g.circ(10, -82, 30, "#f3dc9a", op=0.55)
    if kind == "fox" and o.get("ninja"):
        g.rect(-38, -50, 76, 10, accent, 4, INK, 2.2, rot=-3)
        g.path("M 34 -48 Q 56 -42 60 -58 M 34 -44 Q 52 -28 66 -34", None, accent, 3.6)
        g.poly([(-28, -18), (0, -4), (28, -18), (22, 4), (0, 10), (-22, 4)], "#2f3244", INK, 2.2)
        g.path("M -46 46 L 58 -70", None, INK, 8)
        g.path("M -46 46 L 58 -70", None, STEEL, 4.2)
    if kind == "chimp" or o.get("bow"):
        g.path("M 50 -58 Q 88 0 50 58", None, INK, 11)
        g.path("M 50 -58 Q 88 0 50 58", None, LEATHER, 6)
        g.line(50, -58, 50, 58, CREAM, 1.6, 0.8)
        g.line(30, 0, 96, 0, INK, 4.6)
        g.poly([(96, 0), (82, -7), (82, 7)], STEEL, INK, 2.0)
    if o.get("knight"):
        g.path("M -32 -34 Q -34 -72 0 -78 Q 34 -72 32 -34 L 38 -28 L 24 -24 L 16 -10 L -16 -10 L -24 -24 L -38 -28 Z", STEEL, INK, 3.0)
        g.rect(-4, -44, 8, 30, lighten(STEEL, 0.22), 3, INK, 2.0)
        for side in (-1, 1):
            g.poly([(side * 22, -64), (side * 32, -94), (side * 8, -72)], STEEL, INK, 2.6)
        g.path("M 0 -78 Q -8 -104 -24 -98 Q -10 -90 -6 -72 Z", accent, INK, 2.4)
        g.path("M 42 40 L 62 -46", None, INK, 9)
        g.path("M 42 40 L 62 -46", None, STEEL, 4.8)
        g.rect(48, -2, 28, 7, GOLD, 3, INK, 2.0, rot=22)
        g.poly([(-46, -4), (-72, -2), (-76, 32), (-58, 62), (-40, 34), (-42, 2)], mix(STEEL, accent, 0.35), INK, 3.0)
        g.path("M -58 8 L -58 42", None, accent, 4.4)
