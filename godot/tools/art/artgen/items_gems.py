"""Gloves, bracers, rings, pendants, horn and flute items."""
from __future__ import annotations

import math

from . import props
from .common import CREAM, GOLD, INK, LEATHER, STEEL, WOOD, Canvas, darken, lighten, mix


def item_gloves(g, pal, rng, o):
    style = o.get("style", "heavy")
    accent = pal["accent"]
    colors = {"heavy": ("#8793a0", "#c9d4dc"), "unused": ("#5f8f8a", "#d9c46a"), "fighting": ("#9a6648", "#e0c08a"),
              "stalagmite": ("#74798a", "#d4cfc0")}
    body, trim = colors.get(style, colors["heavy"])
    g.circ(0, 0, 94, "url(#halo)", op=0.65)
    g.path("M -42 14 L 42 14 L 50 58 Q 0 74 -50 58 Z", body, INK, 3.4)
    g.rect(-46, 12, 92, 13, trim, 5, INK, 2.6)
    g.path("M -12 34 L 0 58 L 12 34 Z", accent, INK, 2.2)
    palm = Canvas()
    palm.rect(-40, -22, 80, 52, body, 16, INK, 3.4)
    palm.ell(-30, -10, 16, 26, body, INK, 3.0, rot=-14)
    for index in range(4):
        x = -32 + index * 17
        h = 34 if index in (1, 2) else 27
        palm.rect(x, -22 - h, 15, h + 10, body, 7, INK, 2.8)
        palm.line(x + 4, -14 - h, x + 4, -10, darken(body, 0.3), 2.0, 0.7)
    palm.path("M -30 16 Q 0 30 30 16", None, darken(body, 0.3), 2.8, 0.65)
    props.place(g, 0, -8, 0, 1.15, palm)
    if style == "heavy":
        for x, y in ((-30, -6), (0, -10), (30, -6), (-18, 20), (18, 20)):
            g.circ(x, y, 4.0, lighten(body, 0.3), INK, 1.8)
        g.path("M -36 44 Q 0 56 36 44", None, trim, 4.0, 0.85)
    elif style == "unused":
        g.star(-14, -34, 8.0, GOLD, op=0.9)
        g.star(22, -12, 5.5, trim, op=0.85)
        g.path("M -30 38 Q 0 50 30 38", None, trim, 3.0, 0.8)
        g.path("M 34 58 Q 58 78 44 96", None, trim, 3.2, 0.8)
        g.circ(42, 98, 5.0, trim, INK, 1.8)
    elif style == "fighting":
        for y in (-14, 2, 18):
            g.path(f"M -34 {y} Q 0 {y + 8} 34 {y}", None, trim, 4.4, 0.8)
        g.path("M -24 46 Q 0 56 24 46", None, trim, 3.4, 0.8)
        g.path("M 34 26 Q 54 34 50 54", None, trim, 3.0, 0.8)
    else:
        for x, h in ((-26, 24), (-6, 34), (16, 28), (34, 18)):
            g.poly([(x - 10, -52), (x, -52 - h), (x + 11, -52)], trim, INK, 2.4)
        g.path("M -34 28 L -22 18 L -14 34", None, accent, 3.2, 0.8)
        g.path("M 32 28 L 22 14 L 10 34", None, accent, 3.0, 0.8)
        g.path("M -20 48 L -12 40 L 0 52 L 12 42 L 24 48", None, darken(trim, 0.25), 2.4, 0.7)
    for x, y, r in ((-58, -40, 6), (60, 34, 5), (-50, 52, 4)):
        g.star(x, y, r, GOLD, op=0.8)


def item_bracer(g, pal, rng, o):
    style = o.get("style", "wood")
    accent = pal["accent"]
    colors = {"sight": ("#6b7f8a", "#dff2f7"), "ranged": ("#7a6a4e", "#e0b56a"), "wood": ("#8b623d", "#d9b37a")}
    body, trim = colors.get(style, colors["wood"])
    g.circ(0, 0, 92, "url(#halo)", op=0.65)
    g.path("M -40 -56 Q 0 -68 40 -56 L 34 48 Q 0 62 -34 48 Z", body, INK, 3.4)
    g.path("M -34 -42 Q 0 -52 34 -42 L 30 32 Q 0 44 -30 32 Z", lighten(body, 0.18), None, op=0.45)
    for y in (-48, -30, 34, 46):
        g.path(f"M -39 {y} Q 0 {y - 10} 39 {y}", None, darken(body, 0.3), 4.0, 0.8)
        g.rect(-10, y - 8, 20, 10, trim, 3, INK, 2.0)
    if style == "sight":
        g.path("M -30 -6 Q 0 -34 30 -6 Q 0 22 -30 -6 Z", CREAM, INK, 2.8)
        g.circ(0, -6, 13, accent, INK, 2.6)
        g.circ(0, -6, 6.0, INK)
        g.circ(-4, -10, 2.8, "#ffffff", op=0.8)
        for x, y in ((-44, -38), (42, 34), (42, -40)):
            g.star(x, y, 5.5, lighten(trim, 0.2), op=0.85)
    elif style == "ranged":
        g.path("M -6 24 L -6 -26 M -6 -26 L -20 -8 M -6 -26 L 8 -8", None, trim, 5.0)
        g.poly([(-6, -36), (8, -20), (-6, -26), (-20, -20)], trim, INK, 2.2)
        g.path("M -22 34 L 22 34 M -4 34 Q 4 24 12 34", None, darken(trim, 0.15), 3.2, 0.85)
        for x, y in ((-46, -30), (46, 28), (40, -44)):
            g.star(x, y, 5.5, trim, op=0.85)
    else:
        for x in (-18, -4, 10, 22):
            g.path(f"M {x} -38 Q {x - 5} -12 {x + 2} 14", None, darken(body, 0.3), 2.0, 0.7)
        g.poly([(0, -8), (14, 4), (0, 18), (-14, 4)], trim, INK, 2.4)
        g.path("M -28 52 Q 0 62 28 52", None, trim, 3.2, 0.85)
    g.path("M 30 40 Q 56 56 46 76", None, trim, 3.4, 0.8)
    g.circ(45, 78, 5.0, trim, INK, 1.8)


def item_ring(g, pal, rng, o):
    style = o.get("style", "poison")
    accent = pal["accent"]
    g.circ(0, 0, 94, "url(#halo)", op=0.68)
    band = Canvas()
    band.ell(0, 14, 44, 52, "none", INK, 22)
    band.ell(0, 14, 44, 52, "none", GOLD, 14)
    band.path("M -36 -14 Q -44 16 -30 46", None, lighten(GOLD, 0.45), 4.0, 0.7)
    band.path("M 36 -6 Q 42 20 32 44", None, darken(GOLD, 0.3), 3.0, 0.6)
    props.place(g, 0, 8, 0, 1.18, band)
    gem_col = {"poison": "#7dbb4e", "balance": "#5aa7e8", "mages": "#b48ae0"}.get(style, accent)
    g.poly([(-22, -44), (-22, -20), (0, 6), (22, -20), (22, -44)], GOLD, INK, 2.6)
    g.poly([(-14, -40), (-14, -22), (0, -4), (14, -22), (14, -40)], gem_col, INK, 3.0)
    g.poly([(-8, -36), (-8, -24), (0, -12)], lighten(gem_col, 0.5), op=0.7)
    if style == "poison":
        g.circ(-8, -28, 3.0, "#1f3a20", op=0.65)
        g.circ(6, -22, 2.2, "#1f3a20", op=0.65)
        for x, y, r in ((0, 18, 6), (12, 34, 4), (-16, 8, 4.4)):
            g.circ(x, y, r, "none", "#a8d96a", 2.2, 0.75)
        g.path("M 34 -10 Q 44 4 38 18 Q 30 6 34 -10 Z", "#a8d96a", INK, 2.0)
    elif style == "balance":
        g.poly([(0, -40), (14, -22), (0, -4), (0, -22)], CREAM, op=0.8)
        g.poly([(-14, -40), (0, -22), (0, -4), (-14, -22)], "#f2c14e", op=0.7)
        g.path("M -58 6 Q -46 22 -34 6 M 58 6 Q 46 22 34 6", None, GOLD, 3.4, 0.85)
        g.circ(-58, 2, 5, GOLD, INK, 1.8)
        g.circ(58, 2, 5, GOLD, INK, 1.8)
    else:
        g.star(0, -24, 9.0, "#f4e6ff", op=0.9)
        for x, y, r in ((-46, -38, 6), (44, -30, 5), (40, 46, 4.4)):
            g.star(x, y, r, lighten(gem_col, 0.4), op=0.85)
    for x, y, r in ((-52, -10, 5.5), (52, -6, 4.4)):
        g.star(x, y, r, lighten(gem_col, 0.35), op=0.8)


def _chain(g, color=GOLD):
    pts = []
    for index in range(13):
        angle = math.radians(200 + index * 140 / 12)
        pts.append((math.cos(angle) * 58, -18 + math.sin(angle) * 58))
    for index in range(len(pts) - 1):
        g.line(pts[index][0], pts[index][1], pts[index + 1][0], pts[index + 1][1], INK, 6.0)
        g.line(pts[index][0], pts[index][1], pts[index + 1][0], pts[index + 1][1], color, 3.0)
    for x, y in pts:
        g.circ(x, y, 4.2, color, INK, 1.8)


def item_pendant(g, pal, rng, o):
    style = o.get("style", "courage")
    accent = pal["accent"]
    g.circ(0, 4, 94, "url(#halo)", op=0.68)
    _chain(g)
    g.circ(0, 16, 8.0, GOLD, INK, 2.4)
    gem = "#f2c14e" if style == "courage" else "#8fb35a"
    g.poly([(0, 14), (30, 40), (0, 90), (-30, 40)], GOLD, INK, 3.0)
    g.poly([(0, 24), (20, 42), (0, 78), (-20, 42)], gem, INK, 2.8)
    g.poly([(0, 30), (10, 42), (0, 60), (-8, 42)], lighten(gem, 0.5), op=0.7)
    if style == "courage":
        g.star(0, 48, 12.0, CREAM)
        g.path("M -58 10 Q -44 -16 -32 8 M 58 10 Q 44 -16 32 8", None, lighten(accent, 0.3), 3.6, 0.8)
        for x, y, r in ((-50, 44, 6), (52, 40, 5), (34, 76, 4.4)):
            g.star(x, y, r, GOLD, op=0.85)
    else:
        for x, y in ((0, 48), (-8, 56), (7, 62)):
            g.circ(x, y, 3.4, darken(gem, 0.35), INK, 1.6)
        for x, y, r in ((-44, 42, 6), (44, 56, 4.6), (26, 82, 4)):
            g.circ(x, y, r, "none", "#b8d96a", 2.2, 0.7)
        g.path("M -36 74 Q -20 86 -8 78", None, darken(gem, 0.2), 3.0, 0.7)


def item_horn(g, pal, rng, o):
    accent = pal["accent"]
    g.circ(0, 4, 96, "url(#halo)", op=0.7)
    g.path(
        "M -62 58 Q -50 4 -10 -36 Q 30 -76 82 -78 Q 60 -46 48 -18 Q 28 26 -8 46 Q -34 64 -62 58 Z",
        CREAM, INK, 3.4,
    )
    g.path("M -52 48 Q -38 2 -2 -32 Q 28 -58 62 -68", None, lighten(CREAM, 0.35), 8.0, 0.55)
    g.ell(-56, 50, 17, 21, darken(CREAM, 0.3), INK, 3.0, rot=-24)
    g.ell(-56, 50, 10, 13, "#2a2028", INK, 2.0, rot=-24)
    for x, y, rot in ((-34, 28, -42), (-12, 2, -46), (12, -22, -52)):
        g.rect(x - 7, y - 6, 14, 20, GOLD, 4, INK, 2.2, rot=rot)
        g.circ(x, y + 4, 3.0, accent, INK, 1.4, op=0.9)
    g.poly([(82, -78), (102, -92), (92, -68)], GOLD, INK, 2.6)
    for x, y, r in ((-78, -34, 6), (-66, 4, 4.4), (-48, -56, 5)):
        g.star(x, y, r, lighten(accent, 0.35), op=0.85)
    for index in range(8):
        angle = index * math.pi / 4
        g.line(-84 + math.cos(angle) * 42, 24 + math.sin(angle) * 42, -84 + math.cos(angle) * 74, 24 + math.sin(angle) * 74, GOLD, 2.2, 0.22)


def item_flute(g, pal, rng, o):
    accent = pal["accent"]
    g.circ(0, 4, 94, "url(#halo)", op=0.7)
    props.flute(g, x=-12, y=14, rot=-22, wood=o.get("wood", "#a47647"))
    g.path("M 34 44 Q 68 56 62 84 Q 46 68 28 64 Z", "#4b9f78", INK, 2.4)
    g.path("M 46 52 Q 72 48 84 30", None, "#8fd9a8", 3.6, 0.75)
    for x, y, r in ((-66, -32, 24), (-52, 26, 17)):
        g.path(f"M {x - r} {y} Q {x} {y - r} {x + r} {y} M {x - r * 0.72} {y + 8} Q {x} {y + 8 - r * 0.76} {x + r * 0.72} {y + 8}", None, "#8fd9a8", 3.0, 0.7)
    for x, y in ((-42, -56), (64, -54), (-54, 56)):
        g.star(x, y, 6.0, "#d8f7c9", op=0.85)
    g.circ(0, 4, 76, "none", "#8fd9a8", 2.0, 0.3)
