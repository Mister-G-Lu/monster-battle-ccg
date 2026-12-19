"""Spider, snail, worm, lobster and eel drawings."""
from __future__ import annotations

from .common import CREAM, GOLD, INK, STEEL, Canvas, darken, lighten, mix
from .scaled import eye


def draw_insect(g, rng, pal, opts=None):
    o = opts or {}
    kind = o.get("kind", "spider")
    body = o.get("body", pal["body"])
    accent = o.get("accent", pal["accent"])
    light = lighten(body, 0.32)
    g.ell(0, 40, 74, 66, lighten(accent, 0.3), op=0.12)

    if kind == "spider":
        for side in (-1, 1):
            for index in range(4):
                y = 8 + index * 15
                spread = 76 if index % 2 == 0 else 62
                g.path(
                    f"M {side * 22} {y} Q {side * 58} {y - 22} {side * spread} {y - 10} Q {side * (spread + 8)} {y + 8} {side * (spread - 6)} {y + 22}",
                    None, INK, 8,
                )
                g.path(
                    f"M {side * 22} {y} Q {side * 58} {y - 22} {side * spread} {y - 10} Q {side * (spread + 8)} {y + 8} {side * (spread - 6)} {y + 22}",
                    None, body, 4.4,
                )
        if o.get("armored"):
            g.ell(0, 38, 44, 40, mix(STEEL, body, 0.35), INK, 3.4)
            for yy in (20, 40, 58):
                g.path(f"M -36 {yy} Q 0 {yy + 12} 36 {yy}", None, darken(STEEL, 0.25), 2.6, 0.8)
            for x, y in ((-24, 28), (24, 28), (-20, 48), (20, 48)):
                g.circ(x, y, 3.0, lighten(STEEL, 0.3), INK, 1.4)
        else:
            pts = []
            import math
            for index in range(22):
                angle = index * math.pi * 2 / 22
                radius = 42 + (6 if index % 2 == 0 else 0)
                pts.append((math.cos(angle) * radius, 38 + math.sin(angle) * radius * 0.94))
            g.poly(pts, body, INK, 3.2)
            g.ell(0, 40, 27, 25, light, op=0.6)
            g.poly([(0, 24), (14, 42), (0, 62), (-14, 42)], accent, INK, 2.2)
        g.ell(0, -20, 26, 22, body, INK, 3.0)
        for x, y, r in ((-15, -28, 4.2), (0, -31, 5.0), (15, -28, 4.2)):
            g.circ(x, y, r, "#fff4d8", INK, 1.8)
            g.circ(x, y, r * 0.5, o.get("eye", "#e65a4a"), INK, 1.0)
        g.poly([(-10, -8), (-6, 8), (-1, -4)], CREAM, INK, 1.8)
        g.poly([(10, -8), (6, 8), (1, -4)], CREAM, INK, 1.8)
        return

    if kind == "snail":
        g.path("M -70 58 Q -78 36 -52 32 Q -40 30 -36 46 Q -10 62 34 60 Q 76 58 82 68 Q 40 84 -30 78 Q -64 76 -70 58 Z", body, INK, 3.0)
        g.ell(0, 70, 52, 8, darken(body, 0.3), op=0.45)
        g.circ(18, 20, 46, mix(body, accent, 0.35), INK, 3.4)
        g.path("M 18 20 m 0 -2 a 2 2 0 1 1 0 4 a 8 8 0 1 1 0 -16 a 16 16 0 1 1 0 32 a 25 25 0 1 1 0 -50 a 34 34 0 1 1 0 68", None, lighten(body, 0.35), 3.2, 0.7)
        g.ell(4, 2, 13, 7, "#fff4dc", op=0.28, rot=-28)
        if o.get("mail"):
            g.rect(-66, 40, 42, 28, "#f2e7c9", 4, INK, 2.4, rot=-10)
            g.path("M -64 44 L -46 58 L -26 38", None, INK, 2.2)
        if o.get("flower"):
            g.line(22, -24, 22, -54, "#4f8a55", 3.4)
            for index in range(5):
                import math
                angle = index * math.pi * 2 / 5
                g.circ(22 + math.cos(angle) * 10, -58 + math.sin(angle) * 10, 7, accent, INK, 1.8)
            g.circ(22, -58, 5.5, GOLD, INK, 1.6)
        for x in (-54, -44):
            g.line(x, 36, x - 6, 8, INK, 7)
            g.line(x, 36, x - 6, 8, body, 3.6)
            g.circ(x - 6, 6, 5.4, "#fff4d8", INK, 2.0)
            g.circ(x - 6, 6, 2.4, INK)
        g.path("M -34 56 Q -22 49 -12 56", None, INK, 2.2)
        return

    if kind == "worm":
        points = [(-46, 72), (-30, 58), (-10, 62), (10, 54), (24, 38), (22, 18), (10, 0), (16, -22), (34, -34)]
        for x, y in points:
            g.circ(x, y, 23, body, INK, 3.0)
            g.circ(x - 2, y - 3, 15, light, op=0.4)
        for (x1, y1), (x2, y2) in zip(points, points[1:]):
            g.ell((x1 + x2) / 2, (y1 + y2) / 2, 20, 12, body, op=0.96, rot=0)
        hx, hy = 40, -40
        g.circ(hx, hy, 25, body, INK, 3.0)
        g.circ(hx - 3, hy - 4, 17, light, op=0.4)
        eye(g, hx + 2, hy - 6, 5.4, accent)
        eye(g, hx + 15, hy - 5, 4.6, accent)
        g.path(f"M {hx + 2} {hy + 8} Q {hx + 10} {hy + 15} {hx + 18} {hy + 8}", None, INK, 2.4)
        g.path(f"M {hx + 2} {hy - 24} Q {hx - 4} {hy - 40} {hx - 14} {hy - 42}", None, INK, 2.6)
        g.circ(hx - 15, hy - 42, 3.6, accent, INK, 1.6)
        if o.get("book"):
            g.poly([(-64, 24), (-14, 14), (-6, 58), (-58, 68)], "#f2e7c9", INK, 2.8)
            g.poly([(-14, 14), (38, 22), (32, 66), (-6, 58)], "#f7eed5", INK, 2.8)
            g.poly([(-68, 28), (-62, 24), (-56, 66), (-62, 72)], accent, INK, 2.4)
            g.poly([(38, 22), (44, 26), (38, 68), (32, 66)], accent, INK, 2.4)
            for i in range(4):
                g.line(-54 + i * 2, 32 + i * 8, -18 + i, 25 + i * 8, darken(CREAM, 0.35), 1.6, 0.65)
                g.line(-8 + i, 25 + i * 8, 28 + i, 31 + i * 8, darken(CREAM, 0.35), 1.6, 0.65)
            g.line(-14, 14, -6, 58, darken(CREAM, 0.4), 2.0, 0.8)
            g.circ(hx + 3, hy - 6, 9, "none", INK, 2.2)
            g.circ(hx + 16, hy - 5, 8, "none", INK, 2.0)
        if o.get("magic"):
            g.poly([(18, -56), (36, -92), (54, -54)], "#5d4da4", INK, 2.8)
            g.ell(36, -56, 24, 6, "#5d4da4", INK, 2.2)
            g.star(36, -62, 6.0, GOLD)
            for x, y in ((58, -16), (-4, -52), (64, 34)):
                g.star(x, y, 6.0, lighten(accent, 0.45), op=0.85)
        return

    if kind == "lobster":
        g.path("M 0 24 Q -10 54 0 86 Q 18 66 14 26 Z", mix(body, accent, 0.3), INK, 3.0)
        for y in (38, 52, 66):
            g.path(f"M -6 {y} Q 8 {y + 6} 12 {y}", None, darken(body, 0.3), 2.2, 0.7)
        g.poly([(-24, 70), (-42, 96), (0, 84), (42, 96), (24, 70)], accent, INK, 2.8)
        g.ell(0, 8, 30, 30, body, INK, 3.2)
        g.ell(0, 12, 17, 19, light, op=0.5)
        for side in (-1, 1):
            g.path(f"M {side * 24} 0 Q {side * 58} -22 {side * 72} -48", None, INK, 16)
            g.path(f"M {side * 24} 0 Q {side * 58} -22 {side * 72} -48", None, body, 10)
            cx, cy = side * 74, -54
            g.path(
                f"M {cx} {cy - 12} Q {cx + side * 34} {cy - 30} {cx + side * 40} {cy + 2} "
                f"Q {cx + side * 22} {cy + 22} {cx} {cy + 10} Q {cx + side * 14} {cy} {cx} {cy - 12} Z",
                accent, INK, 3.0,
            )
            g.line(cx, cy - 4, cx + side * 30, cy - 8, darken(accent, 0.3), 2.0, 0.7)
            g.path(f"M {side * 10} -20 Q {side * 26} -58 {side * 48} -66", None, INK, 3.0)
            g.line(side * 15, -22, side * 10, -42, INK, 5)
            g.circ(side * 10, -44, 6, "#fff4d8", INK, 2.0)
            g.circ(side * 10, -44, 2.6, INK)
        g.poly([(-28, -50), (0, -92), (30, -50)], "#2f3244", INK, 3.0)
        g.rect(-34, -54, 70, 9, accent, 4, INK, 2.2)
        g.poly([(-8, -34), (10, -34), (2, -26)], CREAM, INK, 1.8)
        return

    # eel
    path = "M -62 58 Q -40 12 4 24 Q 52 38 40 -10 Q 28 -48 64 -58"
    g.path(path, None, INK, 32)
    g.path(path, None, body, 24)
    g.path("M -42 66 Q -28 26 6 34 Q 38 42 36 6 Q 30 -22 56 -40", None, light, 8, 0.55)
    g.ell(64, -58, 24, 18, body, INK, 3.0, rot=-18)
    g.path("M 74 -58 Q 94 -60 98 -48 Q 84 -42 68 -46 Z", body, INK, 2.8)
    g.poly([(76, -46), (80, -36), (84, -46)], CREAM, INK, 1.4)
    g.poly([(86, -47), (90, -38), (93, -48)], CREAM, INK, 1.4)
    eye(g, 66, -66, 5.2, accent, angry=True, slit=True)
    g.path("M -20 8 Q 0 -10 20 4 M -52 34 Q -44 4 -30 6", None, accent, 7, 0.85)
    if o.get("electric"):
        for x, y in ((-52, -22), (46, 42), (66, 10)):
            g.poly([(x, y), (x + 12, y - 20), (x + 8, y - 2), (x + 22, y - 8), (x + 6, y + 18), (x + 10, y + 2)], "#fff29a", INK, 2.0)
        for _ in range(6):
            g.circ(rng.uniform(-70, 80), rng.uniform(-70, 60), rng.uniform(1.5, 3), "#fff29a", op=0.8)
    if o.get("ice"):
        for x, y, s in ((-34, 12, 0.8), (-8, 16, 0.9), (22, 18, 0.7)):
            g.poly([(x - 8 * s, y), (x, y - 26 * s), (x + 9 * s, y - 4 * s), (x + 4 * s, y + 4 * s)], "#b7e6f2", INK, 1.8)
        for x, y in ((-64, -34), (58, 48), (84, -72)):
            g.star(x, y, 6.0, "#e7f9ff", op=0.85, rot=20)
