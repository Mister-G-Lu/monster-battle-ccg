"""Dragon, bird and reptile subject drawings (local coords around 0,0)."""
from __future__ import annotations

from .common import (
    CREAM, GOLD, INK, LEATHER, METAL_DARK, STEEL, Canvas, darken, lighten, mix,
)


def eye(g, x, y, r, color, sleepy=False, angry=False, white=True, slit=False):
    if sleepy:
        g.path(f"M {x - r} {y} Q {x} {y + r * 0.85} {x + r} {y}", None, INK, 2.8)
        return
    if white:
        g.ell(x, y, r * 1.15, r, "#fff4d8", INK, 2.0)
        if slit:
            g.ell(x, y, r * 0.42, r * 0.82, color)
            g.ell(x, y, r * 0.16, r * 0.62, INK)
        else:
            g.circ(x, y, r * 0.56, color)
            g.circ(x, y, r * 0.26, INK)
        g.circ(x - r * 0.35, y - r * 0.35, r * 0.2, "#ffffff", op=0.9)
    else:
        g.ell(x, y, r * 1.05, r * 0.9, color, INK, 2.0)
        if slit:
            g.ell(x, y, r * 0.2, r * 0.64, INK)
        else:
            g.circ(x, y, r * 0.34, INK)
    if angry:
        g.line(x - r * 1.5, y - r * 1.25, x + r * 1.35, y - r * 0.45, INK, 2.8)


def draw_dragon(g, rng, pal, opts=None):
    o = opts or {}
    body = o.get("body", pal["body"])
    accent = o.get("accent", pal["accent"])
    light = lighten(body, 0.30)
    belly = mix(lighten(body, 0.42), CREAM, 0.55)
    wing = mix(body, accent, 0.38)
    sleepy = o.get("sleepy", False)
    g.ell(0, 52, 86, 70, lighten(accent, 0.3), op=0.14)
    for side in (-1, 1):
        w = Canvas()
        w.path(
            f"M {side * 16} -6 Q {side * 54} -82 {side * 104} -74 "
            f"Q {side * 78} -54 {side * 90} -34 Q {side * 62} -40 {side * 54} -12 "
            f"Q {side * 36} -22 {side * 16} -6 Z", wing, INK, 3.2,
        )
        w.path(f"M {side * 20} -10 Q {side * 50} -52 {side * 88} -64", None, lighten(wing, 0.35), 2.2, 0.55)
        w.path(f"M {side * 22} -4 Q {side * 46} -32 {side * 74} -40", None, lighten(wing, 0.35), 1.8, 0.45)
        w.path(f"M {side * 26} 4 Q {side * 38} -12 {side * 54} -14", None, lighten(wing, 0.35), 1.8, 0.4)
        g.raw(w.render())
    g.path("M 30 62 Q 86 88 98 56 Q 108 34 90 22", None, INK, 24)
    g.path("M 30 62 Q 86 88 98 56 Q 108 34 90 22", None, body, 16)
    g.poly([(86, 30), (106, 14), (99, 36), (114, 46), (92, 46)], accent, INK, 2.6)
    g.ell(0, 50, 46, 38, body, INK, 3.2)
    g.ell(0, 64, 29, 21, belly)
    for index in range(4):
        x, y = -34 + index * 9, 18 + index * 2
        g.poly([(x - 6, y + 12), (x - 1, y - 8), (x + 5, y + 12)], accent, INK, 2.0)
    g.ell(-26, 82, 17, 11, body, INK, 2.6)
    g.ell(24, 82, 17, 11, body, INK, 2.6)
    for cx in (-34, -24, 16, 26):
        g.poly([(cx - 3, 86), (cx, 94), (cx + 3, 86)], CREAM, INK, 1.4)
    g.path("M 6 32 Q 18 0 34 -30", None, INK, 27)
    g.path("M 6 32 Q 18 0 34 -30", None, body, 20)
    g.path("M 13 28 Q 22 2 37 -22", None, belly, 9, 0.9)
    g.ell(32, -42, 31, 23, body, INK, 3.2, rot=10)
    g.path("M 44 -54 Q 76 -52 88 -34 Q 82 -18 56 -20 Q 40 -22 34 -34 Z", body, INK, 3.0)
    g.path("M 48 -22 Q 70 -18 84 -30 Q 76 -14 56 -12 Q 44 -14 38 -22 Z", belly, op=0.85)
    g.path("M 46 -47 Q 58 -51 70 -41", None, lighten(body, 0.35), 3.0, 0.55)
    g.circ(79, -37, 2.2, INK)
    g.poly([(65, -22), (69, -14), (72, -22)], CREAM, INK, 1.4)
    g.poly([(75, -24), (79, -16), (82, -25)], CREAM, INK, 1.4)
    eye(g, 50, -43, 6.0, accent, sleepy=sleepy, angry=not sleepy, white=False, slit=True)
    for hx, hy, hdx in ((22, -58, -16), (34, -62, 10)):
        g.path(f"M {hx} {hy} Q {hx - 10} {hy - 22} {hx + hdx} {hy - 30}", None, INK, 9)
        g.path(f"M {hx} {hy} Q {hx - 10} {hy - 22} {hx + hdx} {hy - 30}", None, CREAM, 5)
    g.poly([(10, -42), (0, -56), (18, -52)], accent, INK, 2.2)
    if o.get("crown"):
        g.poly([(18, -68), (22, -86), (30, -74), (38, -90), (46, -74), (54, -84), (52, -62), (34, -58)], GOLD, INK, 2.4)
        g.circ(36, -68, 3.2, "#e35d6a")
        g.circ(47, -69, 2.4, "#6bc6e8")


def draw_bird(g, rng, pal, opts=None):
    o = opts or {}
    kind = o.get("kind", "eagle")
    body = o.get("body", pal["body"])
    accent = o.get("accent", pal["accent"])
    light = lighten(body, 0.32)
    wing = o.get("wing", mix(body, accent, 0.32))
    g.ell(0, 30, 74, 68, lighten(accent, 0.3), op=0.13)
    if kind == "penguin":
        body = o.get("body", "#27313f")
        wing = "#1a222e"
        g.path("M -30 -2 Q -62 22 -58 58 Q -40 38 -26 26 Z", wing, INK, 3.0)
        g.path("M 30 -2 Q 62 22 58 58 Q 40 38 26 26 Z", wing, INK, 3.0)
        g.ell(0, 28, 46, 54, body, INK, 3.2)
        g.ell(0, 38, 30, 41, "#f2ead6")
        g.ell(-24, 84, 17, 8, "#e7913e", INK, 2.4)
        g.ell(24, 84, 17, 8, "#e7913e", INK, 2.4)
        g.ell(0, -42, 34, 30, body, INK, 3.2)
        g.ell(-11, -48, 11, 13, "#f2ead6")
        g.ell(11, -48, 11, 13, "#f2ead6")
        eye(g, -11, -48, 4.0, "#2e3d52")
        eye(g, 11, -48, 4.0, "#2e3d52")
        g.poly([(-8, -34), (0, -20), (8, -34)], "#e7913e", INK, 2.4)
        g.poly([(0, -26), (16, -28), (2, -34), (16, -38), (0, -38)], "#d87f31", INK, 1.8)
        g.poly([(-26, -4), (0, 6), (-26, 12)], "#b73545", INK, 2.0)
        g.poly([(26, -4), (0, 6), (26, 12)], "#b73545", INK, 2.0)
        g.circ(0, 2, 4.4, "#7c1f2d", INK, 1.8)
        if o.get("pistol"):
            p = Canvas()
            p.rect(0, -7, 34, 10, "#586272", 3, INK, 2.2)
            p.rect(26, -4, 22, 8, "#8a97a6", 3, INK, 2.2, rot=-16)
            p.rect(6, 2, 10, 20, "#4b3528", 4, INK, 2.2, rot=-14)
            g.group("translate(44 14) rotate(-10)", p)
            g.circ(58, 28, 5, "#d9a85a", INK, 2.2)
        return
    if kind == "griffin":
        body = o.get("body", "#b98a4e")
        accent = o.get("accent", "#f0cf8a")
        g.path("M 36 58 Q 82 76 96 46 Q 104 28 86 22", None, INK, 16)
        g.path("M 36 58 Q 82 76 96 46 Q 104 28 86 22", None, body, 10)
        g.poly([(86, 26), (104, 18), (96, 40)], accent, INK, 2.2)
        wing = mix(body, accent, 0.3)
        for side in (-1, 1):
            g.path(
                f"M {side * 12} -2 Q {side * 56} -84 {side * 106} -70 "
                f"Q {side * 80} -48 {side * 90} -26 Q {side * 62} -32 {side * 50} -2 "
                f"Q {side * 32} -12 {side * 12} 6 Z", wing, INK, 3.2,
            )
            g.path(f"M {side * 18} -6 Q {side * 48} -48 {side * 88} -58", None, lighten(wing, 0.32), 2.2, 0.55)
        g.ell(0, 46, 46, 34, body, INK, 3.2)
        g.ell(0, 58, 28, 20, lighten(accent, 0.2))
        for cx in (-30, -10, 12, 30):
            g.ell(cx, 81, 12, 8, body, INK, 2.4)
        g.ell(0, -30, 34, 28, "#f4ead0", INK, 3.2)
        g.path("M -24 -46 Q -32 -70 -18 -58 Q -12 -68 -8 -48 Z", "#efe3c6", INK, 2.4)
        g.path("M 24 -46 Q 32 -70 18 -58 Q 12 -68 8 -48 Z", "#efe3c6", INK, 2.4)
        g.poly([(10, -32), (40, -22), (12, -12)], GOLD, INK, 2.4)
        g.poly([(12, -12), (34, -8), (10, -2)], "#d89a37", INK, 2.0)
        eye(g, -10, -38, 5.6, accent, angry=True)
        eye(g, 12, -38, 5.6, accent, angry=True)
        return
    if kind == "turkey":
        fan_pts = []
        for index in range(7):
            angle = -90 + (index - 3) * 24
            import math
            rad = math.radians(angle)
            cx, cy = math.cos(rad) * 62, 6 + math.sin(rad) * 62
            g.ell(cx, cy, 19, 43, mix(body, accent, 0.25 + index * 0.05), INK, 2.6, rot=angle + 90)
            g.ell(cx, cy, 8, 30, lighten(accent, 0.25), op=0.5, rot=angle + 90)
        g.ell(0, 44, 40, 42, body, INK, 3.2)
        g.ell(0, 54, 24, 27, light)
        g.path("M -36 32 Q -56 50 -46 66 Q -34 54 -26 50 Z", wing, INK, 2.6)
        g.path("M 36 32 Q 56 50 46 66 Q 34 54 26 50 Z", wing, INK, 2.6)
        g.ell(0, -2, 20, 26, body, INK, 3.0)
        g.ell(0, -30, 23, 21, body, INK, 3.0)
        g.poly([(0, -30), (30, -24), (2, -16)], GOLD, INK, 2.4)
        g.path("M 4 -20 Q 16 -10 8 4 Q 0 -6 4 -20 Z", "#c9433d", INK, 2.0)
        g.path("M -10 -40 Q 0 -48 12 -42", None, accent, 3.2)
        eye(g, -9, -32, 4.8, pal["accent"], angry=o.get("vigilant", False))
        eye(g, 11, -32, 4.8, pal["accent"], angry=o.get("vigilant", False))
        if o.get("helmet"):
            g.path("M -26 -38 Q -26 -66 0 -68 Q 26 -66 26 -38 L 30 -32 L -30 -32 Z", STEEL, INK, 2.8)
            g.rect(-4, -46, 8, 28, lighten(STEEL, 0.2), 3, INK, 2.0)
            g.path("M -6 -64 Q -22 -82 -34 -70 Q -20 -64 -8 -58 Z", "#c9433d", INK, 2.2)
        if o.get("spear"):
            g.line(48, 80, 36, -70, INK, 8)
            g.line(48, 80, 36, -70, LEATHER, 4.5)
            g.poly([(36, -70), (42, -98), (48, -68)], STEEL, INK, 2.2)
        return
    if kind == "pelican":
        body = o.get("body", "#e9e1cd")
        wing = mix(body, accent, 0.25)
        for side in (-1, 1):
            g.path(
                f"M {side * 12} 0 Q {side * 52} -56 {side * 96} -44 "
                f"Q {side * 76} -26 {side * 84} -8 Q {side * 56} -14 {side * 44} 10 Z",
                wing, INK, 3.0,
            )
        g.ell(0, 42, 42, 40, body, INK, 3.2)
        g.path("M -26 60 Q 0 78 28 60", None, darken(wing, 0.25), 2.4, 0.6)
        g.ell(0, -24, 28, 26, body, INK, 3.0)
        g.path("M 2 -30 Q 56 -34 78 -8 Q 68 25 24 24 Q 6 18 0 -8 Z", accent, INK, 3.0)
        g.path("M 20 -2 Q 46 18 66 2 Q 48 24 20 18 Z", darken(accent, 0.2), op=0.55)
        g.poly([(28, -20), (58, -8), (28, -6)], GOLD, INK, 2.4)
        eye(g, -9, -34, 5.2, pal["accent"])
        g.poly([(44, 10), (66, 2), (52, 20)], "#78b4cc", INK, 1.8)
        return
    # eagle / owl / default
    is_owl = kind == "owl"
    body = o.get("body", "#e9e3d2" if kind == "eagle" else pal["body"])
    wing = o.get("wing", mix(pal["body"], pal["accent"], 0.35))
    for side in (-1, 1):
        g.path(
            f"M {side * 10} -4 Q {side * 52} -76 {side * 100} -68 "
            f"Q {side * 78} -48 {side * 90} -28 Q {side * 62} -34 {side * 52} -6 "
            f"Q {side * 34} -18 {side * 10} 6 Z", wing, INK, 3.2,
        )
        g.path(f"M {side * 16} -6 Q {side * 46} -48 {side * 84} -58", None, lighten(wing, 0.34), 2.2, 0.55)
        g.path(f"M {side * 20} 0 Q {side * 40} -24 {side * 66} -30", None, lighten(wing, 0.34), 1.8, 0.45)
    g.poly([(-30, 58), (-42, 88), (-12, 76), (0, 92), (12, 76), (42, 88), (30, 58)], wing, INK, 2.8)
    g.ell(0, 32, 40, 44, mix(body, pal["body"], 0.45), INK, 3.2)
    g.ell(0, 44, 23, 27, lighten(mix(body, pal["body"], 0.3), 0.3), op=0.8)
    if is_owl:
        for side in (-1, 1):
            g.poly([(side * 18, -50), (side * 38, -86), (side * 36, -44)], mix(body, pal["body"], 0.4), INK, 3.0)
        g.ell(0, -30, 37, 32, mix(body, pal["body"], 0.4), INK, 3.2)
        g.ell(-15, -34, 15, 15, "#f7ecd0", INK, 2.4)
        g.ell(15, -34, 15, 15, "#f7ecd0", INK, 2.4)
        g.circ(-15, -34, 7.0, o.get("eye", GOLD), INK, 2.0)
        g.circ(15, -34, 7.0, o.get("eye", GOLD), INK, 2.0)
        g.circ(-15, -34, 3.0, INK)
        g.circ(15, -34, 3.0, INK)
        g.poly([(-7, -22), (0, -8), (7, -22)], GOLD, INK, 2.2)
        if o.get("ghost"):
            g.path("M -38 58 Q -42 92 -26 84 Q -12 104 0 86 Q 14 104 28 84 Q 42 92 38 58 Z", mix(body, "#dce8f0", 0.6), INK, 2.6, op=0.86)
        return
    g.ell(0, -34, 30, 28, body, INK, 3.0)
    g.path("M -22 -52 Q -30 -76 -16 -62 Q -8 -72 -4 -52 Z", body, INK, 2.6)
    g.path("M 22 -52 Q 30 -76 16 -62 Q 8 -72 4 -52 Z", body, INK, 2.6)
    g.poly([(4, -36), (38, -28), (22, -20), (36, -18), (10, -12)], GOLD, INK, 2.6)
    eye(g, -11, -40, 5.4, pal["accent"], angry=True)
    eye(g, 12, -40, 5.4, pal["accent"], angry=True)
    if o.get("admiral"):
        g.ell(0, -62, 42, 9, "#27313f", INK, 2.6)
        g.path("M -28 -64 Q -28 -88 0 -88 Q 28 -88 28 -64 Z", "#f0e9d8", INK, 2.8)
        g.rect(-29, -70, 58, 8, "#27313f", 3, INK, 2.2)
        g.circ(0, -78, 6.0, GOLD, INK, 1.8)
        g.path("M 20 -84 Q 46 -100 58 -78 Q 40 -86 26 -74 Z", "#f7f0dc", INK, 2.0)
        g.poly([(22, -86), (48, -98), (40, -84)], "#f7f0dc", INK, 1.8)


def draw_reptile(g, rng, pal, opts=None):
    o = opts or {}
    kind = o.get("kind", "lizard")
    body = o.get("body", pal["body"])
    accent = o.get("accent", pal["accent"])
    light = lighten(body, 0.32)
    belly = mix(lighten(body, 0.4), CREAM, 0.5)
    g.ell(0, 44, 76, 64, lighten(accent, 0.3), op=0.12)
    if kind == "croc":
        mad = o.get("mad", False)
        g.path("M 34 58 Q 86 86 104 54 Q 112 34 94 24", None, INK, 24)
        g.path("M 34 58 Q 86 86 104 54 Q 112 34 94 24", None, body, 16)
        g.ell(0, 48, 42, 32, body, INK, 3.2)
        g.ell(0, 60, 26, 18, belly)
        for cx in (-28, -14, 4, 20):
            g.poly([(cx - 5, 24), (cx, 8), (cx + 6, 24)], accent, INK, 2.0)
        g.ell(-24, 82, 14, 9, body, INK, 2.4)
        g.ell(22, 82, 14, 9, body, INK, 2.4)
        g.path("M -2 -24 Q 20 -46 42 -24", None, body, 26)
        g.path("M -6 -22 L -82 -8 Q -100 -4 -84 6 L 4 14 Z", body, INK, 3.2)
        g.path("M -80 4 Q -46 20 -10 18", None, belly, 8, 0.8)
        if mad:
            g.path("M -78 4 Q -50 32 -12 26 L -6 12 Q -44 16 -70 -4 Z", body, INK, 2.8)
            g.poly([(-64, 4), (-58, 14), (-52, 6)], CREAM, INK, 1.4)
            g.poly([(-40, 8), (-34, 18), (-28, 10)], CREAM, INK, 1.4)
            g.path("M -10 30 Q 4 44 -4 58", None, "#f0f5e6", 3.0, 0.6)
        for x in (-54, -40, -26):
            g.poly([(x, -4), (x + 6, 8), (x + 12, -2)], CREAM, INK, 1.4)
        g.ell(-10, -34, 16, 13, body, INK, 2.6)
        g.ell(10, -34, 16, 13, body, INK, 2.6)
        eye(g, -10, -36, 5.0, "#e65a4a" if mad else accent, angry=True)
        eye(g, 10, -36, 5.0, "#e65a4a" if mad else accent, angry=True)
        g.circ(-64, -10, 2.2, INK)
        g.circ(-48, -13, 1.8, INK)
        return
    if kind == "turtle":
        g.ell(0, 34, 66, 56, mix(STEEL, body, 0.35), INK, 3.4)
        g.path("M -56 40 Q -40 -4 0 -20 Q 40 -4 56 40 Q 36 74 0 80 Q -36 74 -56 40 Z", body, INK, 3.0)
        g.path("M 0 -18 L 0 78 M -42 8 L 42 8 M -50 40 L 50 40 M -28 -8 L -22 66 M 28 -8 L 22 66", None, darken(body, 0.25), 2.4, 0.7)
        for x in (-24, 24):
            g.ell(x, 26, 11, 10, lighten(body, 0.18), INK, 2.2)
        g.ell(-48, 68, 22, 14, body, INK, 2.8, rot=-18)
        g.ell(48, 68, 22, 14, body, INK, 2.8, rot=18)
        g.path("M -12 82 Q 0 98 12 82", None, body, 8)
        g.ell(0, -42, 25, 22, body, INK, 3.0)
        g.ell(0, -32, 17, 13, belly)
        eye(g, -9, -46, 4.8, accent)
        eye(g, 9, -46, 4.8, accent)
        g.path("M -8 -30 Q 0 -24 8 -30", None, INK, 2.2)
        if o.get("ninja"):
            g.rect(-26, -54, 52, 8, accent, 3, INK, 2.0)
            g.path("M 24 -50 Q 44 -42 48 -58 M 24 -48 Q 40 -30 54 -36", None, accent, 3.4)
            g.path("M -52 10 L -72 -44", None, INK, 8)
            g.path("M -52 10 L -72 -44", None, STEEL, 4.4)
            g.rect(-74, -50, 20, 6, "#3e2b24", 2, INK, 1.8, rot=-20)
            g.star(44, -6, 10, STEEL, rot=15)
            g.circ(44, -6, 2.6, INK)
        return
    if kind == "frog":
        g.poly([(-70, 88), (-52, 42), (-10, 34), (34, 42), (74, 86)], "#70757a", INK, 3.0)
        g.poly([(-52, 54), (-20, 42), (12, 46), (-10, 66)], "#8a8f8f", op=0.6)
        g.ell(0, 36, 50, 40, body, INK, 3.2)
        g.ell(0, 58, 32, 20, lighten(belly, 0.15))
        g.ell(-34, 74, 20, 11, body, INK, 2.6, rot=-14)
        g.ell(34, 74, 20, 11, body, INK, 2.6, rot=14)
        for x, y, r in ((-26, -4, 17), (26, -4, 17)):
            g.circ(x, y, r, body, INK, 2.8)
            g.circ(x, y - 2, r * 0.62, "#fff4d8", INK, 2.0)
            g.circ(x, y - 2, r * 0.32, INK)
            g.circ(x - r * 0.2, y - r * 0.3, r * 0.12, "#ffffff")
        g.path("M -30 36 Q 0 58 30 36", None, INK, 3.0)
        g.ell(-8, 16, 4.5, 2.8, darken(body, 0.3), op=0.6)
        g.ell(16, 22, 5.0, 3.0, darken(body, 0.3), op=0.6)
        for x, y in ((-44, 42), (46, 60), (-22, 24)):
            g.ell(x, y, 10, 4, "#6f9a62", op=0.8, rot=rng.uniform(-25, 25))
        return
    if kind == "muscular":
        g.path("M 34 54 Q 86 78 98 48 Q 104 28 88 20", None, INK, 24)
        g.path("M 34 54 Q 86 78 98 48 Q 104 28 88 20", None, body, 16)
        g.ell(0, 48, 42, 42, body, INK, 3.2)
        g.ell(0, 60, 26, 25, belly)
        for cx in (-30, 22):
            g.ell(cx, 42, 20, 24, light, INK, 2.4)
        g.ell(-52, 4, 22, 34, body, INK, 3.0, rot=26)
        g.ell(52, 4, 22, 34, body, INK, 3.0, rot=-26)
        g.ell(-62, -34, 19, 19, body, INK, 2.8)
        g.ell(62, -34, 19, 19, body, INK, 2.8)
        g.ell(0, -34, 26, 24, body, INK, 3.0)
        eye(g, 11, -40, 4.8, accent, angry=True)
        g.path("M 4 -26 Q 22 -18 36 -26", None, INK, 2.6)
        for cx in (-34, -18, 0, 18, 34):
            g.poly([(cx - 5, 12), (cx, -2), (cx + 6, 12)], accent, INK, 2.0)
        g.ell(-18, 84, 16, 10, body, INK, 2.4)
        g.ell(18, 84, 16, 10, body, INK, 2.4)
        return
    # lizard
    g.path("M 28 62 Q 76 84 98 62 Q 108 46 92 32", None, INK, 23)
    g.path("M 28 62 Q 76 84 98 62 Q 108 46 92 32", None, body, 15)
    g.ell(0, 48, 43, 33, body, INK, 3.2)
    g.ell(0, 62, 27, 20, belly)
    for index in range(4):
        x = -26 + index * 12
        g.poly([(x - 5, 22), (x, 4 - index * 2), (x + 6, 22)], accent, INK, 2.0)
    g.ell(-24, 82, 15, 10, body, INK, 2.4)
    g.ell(22, 82, 15, 10, body, INK, 2.4)
    g.ell(-2, -32, 30, 25, body, INK, 3.2)
    g.ell(14, -22, 24, 16, body, INK, 2.8)
    g.path("M -2 -14 Q 16 -4 34 -16", None, INK, 2.2)
    g.circ(30, -28, 2.0, INK)
    eye(g, -12, -40, 5.4, accent, angry=o.get("fierce", False), slit=True)
    if o.get("polar"):
        for x, y, s in ((-34, 12, 0.7), (-8, 4, 0.85), (20, 8, 0.75)):
            g.poly([(x - 9 * s, y), (x, y - 26 * s), (x + 10 * s, y - 4 * s), (x + 4 * s, y + 4 * s)], "#b7e6f2", INK, 1.8)
        for x, y in ((-66, -60), (60, -62), (70, 22)):
            g.star(x, y, 6.0, "#e7f9ff", op=0.8, rot=15)
        g.circ(44, -18, 4.4, "#e7f9ff", op=0.45)
        g.circ(52, -28, 3.0, "#e7f9ff", op=0.4)
    elif o.get("qigong"):
        g.rect(-30, -48, 54, 8, accent, 3, INK, 2.0, rot=-8)
        g.path("M 22 -48 Q 40 -36 46 -52 M 22 -44 Q 36 -28 52 -32", None, accent, 3.2)
        g.circ(48, 4, 22, "url(#halo)", op=0.9)
        g.circ(48, 4, 12, lighten(accent, 0.3), INK, 2.4)
        g.path("M 36 4 Q 48 -12 60 4", None, CREAM, 2.2, 0.8)
        g.ell(24, 26, 11, 7, body, INK, 2.2)
        g.ell(64, 22, 11, 7, body, INK, 2.2)
    else:
        for x, y in ((-18, 42), (6, 54), (26, 36), (-28, 64)):
            g.ell(x, y, 5.0, 3.4, accent, op=0.65, rot=rng.uniform(-30, 30))
