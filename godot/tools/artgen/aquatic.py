"""Fish, shark and squid drawings."""
from __future__ import annotations

from .common import CREAM, GOLD, INK, STEEL, darken, lighten, mix
from .scaled import eye


def draw_fish(g, rng, pal, opts=None):
    o = opts or {}
    kind = o.get("kind", "fish")
    body = o.get("body", pal["body"])
    accent = o.get("accent", pal["accent"])
    light = lighten(body, 0.34)
    belly = mix(light, CREAM, 0.5)
    g.ell(0, 20, 82, 60, lighten(accent, 0.3), op=0.12)

    if kind == "shark":
        body = o.get("body", "#6d8798")
        light = "#c5d5dc"
        g.poly([(32, 14), (86, -34), (66, 14), (86, 52), (26, 34)], body, INK, 3.0)
        g.poly([(-6, -20), (8, -74), (34, -16)], body, INK, 3.0)
        g.ell(-8, 16, 58, 34, body, INK, 3.2)
        g.ell(-14, 28, 42, 18, light, op=0.7)
        g.poly([(-48, 4), (-96, 8), (-52, 24)], body, INK, 2.8)
        g.path("M -38 16 Q -18 30 -2 18", None, INK, 3.0)
        for x in (-34, -24, -14):
            g.poly([(x, 17), (x + 5, 25), (x + 10, 17)], CREAM, INK, 1.4)
        g.path("M 4 8 Q 14 28 6 44", None, darken(body, 0.3), 2.6, 0.7)
        g.path("M 16 12 Q 24 30 18 44", None, darken(body, 0.3), 2.4, 0.6)
        eye(g, -34, 0, 5.6, accent, angry=True)
        for side in (-1, 1):
            g.path(f"M {side * 24} 46 L {side * 66} 86", None, INK, 10)
            g.path(f"M {side * 24} 46 L {side * 66} 86", None, STEEL, 5)
            g.rect(side * 22 - 14, 40, 28, 7, GOLD, 3, INK, 2.0, rot=side * 18)
        return

    if kind == "squid":
        g.ell(0, -30, 36, 44, body, INK, 3.2)
        g.poly([(-34, -42), (-68, -24), (-32, -12)], accent, INK, 2.8)
        g.poly([(34, -42), (68, -24), (32, -12)], accent, INK, 2.8)
        g.ell(0, -24, 20, 26, light, op=0.4, rot=14)
        g.circ(0, 8, 28, body, INK, 3.0)
        if o.get("diver"):
            g.circ(0, 4, 31, GOLD, INK, 3.2)
            g.circ(0, 4, 22, "#7fb5c9", INK, 2.6)
            g.circ(-9, 0, 8, "#d8f1f7", INK, 2.0)
            g.circ(9, 0, 8, "#d8f1f7", INK, 2.0)
            g.circ(-9, 0, 3.2, INK)
            g.circ(9, 0, 3.2, INK)
            g.rect(-4, 20, 8, 12, "#6f5a3e", 3, INK, 2.0)
            g.path("M 22 -14 Q 56 -34 62 -4", None, INK, 7)
            g.path("M 22 -14 Q 56 -34 62 -4", None, "#8a6a4a", 3.6)
            for x, y, r in ((68, -20, 5), (76, -30, 3.6), (82, -42, 2.8)):
                g.circ(x, y, r, "none", "#c9ecf5", 1.8, 0.7)
        else:
            eye(g, -12, 2, 8.0, accent, slit=True)
            eye(g, 12, 2, 8.0, accent, slit=True)
            g.path("M -8 20 Q 0 26 8 20", None, INK, 2.6)
        for index in range(6):
            side = -1 if index < 3 else 1
            start = (side * (8 + (index % 3) * 11), 34)
            swing = 22 * side if index % 2 == 0 else -14 * side
            curl = 18 * side if index % 2 == 1 else -10 * side
            d = f"M {start[0]} {start[1]} Q {start[0] + swing} 54 {start[0] + swing * 0.6} 72 Q {start[0] + curl} 88 {start[0] + curl - side * 6} 98"
            g.path(d, None, INK, 13)
            g.path(d, None, body, 8)
            for t in (0.55, 0.8):
                g.circ(start[0] + swing * t, start[1] + (72 - start[1]) * t, 2.4, light, op=0.8)
        return

    if kind == "fishmon":
        g.poly([(36, 22), (86, -28), (70, 22), (88, 62), (34, 42)], accent, INK, 3.0)
        g.ell(-8, 20, 58, 44, body, INK, 3.2)
        g.ell(-14, 34, 40, 22, belly, op=0.7)
        g.path("M -66 16 Q -44 -4 -10 10 L -10 40 Q -44 50 -66 28 Z", darken(body, 0.45), INK, 3.0)
        for x, sign in ((-58, 1), (-48, -1), (-38, 1), (-28, -1), (-18, 1)):
            g.poly([(x, 22 + (sign + 1) * 4), (x + 6, 10 + (sign + 1) * 4), (x + 11, 22 + (sign + 1) * 4)], CREAM, INK, 1.4)
            g.poly([(x, 30 + (sign + 1) * 3), (x + 6, 42 + (sign + 1) * 3), (x + 11, 30 + (sign + 1) * 3)], CREAM, INK, 1.4)
        g.circ(-28, -6, 11, "#fff4d8", INK, 2.4)
        g.circ(-30, -6, 5.0, accent, INK, 1.8)
        g.path("M 4 -22 Q 34 -72 62 -58", None, INK, 7)
        g.path("M 4 -22 Q 34 -72 62 -58", None, body, 3.6)
        g.circ(64, -56, 13, "url(#halo)", op=0.9)
        g.circ(64, -56, 8.0, "#fff29a", INK, 2.2)
        return

    # fish / fishcat
    g.poly([(36, 10), (90, -30), (72, 12), (90, 52), (34, 32)], accent, INK, 3.0)
    g.poly([(-12, -16), (6, -62), (30, -14)], accent, INK, 2.8)
    g.poly([(-6, 46), (10, 74), (26, 44)], accent, INK, 2.6)
    g.ell(-8, 14, 54, 36, body, INK, 3.2)
    g.ell(-14, 28, 36, 18, belly, op=0.75)
    for row in range(3):
        for col in range(4):
            g.path(f"M {-30 + col * 17} {2 + row * 13} q 8 9 16 0", None, lighten(body, 0.36), 2.0, 0.55)
    g.path("M -50 2 Q -28 12 -48 26", None, INK, 4.0)
    g.poly([(-28, 28), (-4, 44), (-24, 46)], body, INK, 2.4)
    if kind == "fishcat":
        g.poly([(-28, -22), (-36, -54), (-8, -32)], body, INK, 2.8)
        g.poly([(8, -22), (16, -54), (-6, -34)], body, INK, 2.8)
        g.poly([(-24, -24), (-29, -42), (-12, -30)], accent, op=0.7)
        g.poly([(6, -24), (11, -42), (-5, -32)], accent, op=0.7)
        for side in (-1, 1):
            for dy in (-3, 3):
                g.line(-24, 16 + dy, -46, 14 + dy * 2.4, lighten(accent, 0.3), 1.6, 0.8)
        g.poly([(-24, 12), (-20, 6), (-16, 12)], "#3a2b2d", INK, 1.4)
    eye(g, -30, 4, 6.2, accent, slit=kind == "fishcat")
    g.path("M -44 18 Q -34 24 -26 16", None, INK, 2.4)
    for x, y, r in ((64, -22, 4.4), (76, -38, 3.4), (84, -54, 2.6)):
        g.circ(x, y, r, "none", lighten(accent, 0.4), 1.8, 0.65)
