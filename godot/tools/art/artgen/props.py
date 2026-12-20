"""Hand-held props (weapons, shield, book, orb) drawn in local space."""
from __future__ import annotations

from .common import CREAM, GOLD, INK, LEATHER, STEEL, WOOD, Canvas, darken, lighten, mix


def place(g, x, y, rot=0.0, scale=1.0, inner=None):
    parts = []
    if scale != 1.0:
        parts.append(f"scale({scale:.2f})")
    if rot:
        parts.append(f"rotate({rot:.1f})")
    parts.append(f"translate({x:.1f} {y:.1f})")
    g.group(" ".join(parts), inner)


def sword(g, x=48, y=26, rot=-22, blade=STEEL, guard=GOLD, gem=None, length=1.0, short=False, glow=None):
    s = Canvas()
    w = 0.85 if short else 1.0
    if glow:
        s.path(f"M {-17 * w} 4 L {-17 * w} {-64 * length} L 0 {-96 * length} L {17 * w} {-64 * length} L {17 * w} 4 Z", glow, op=0.32)
    s.poly([(-11 * w, 2), (-12 * w, -62 * length), (0, -94 * length), (12 * w, -62 * length), (11 * w, 2)], blade, INK, 3.0)
    s.poly([(0, -92 * length), (8 * w, -62 * length), (4 * w, 2), (0, 2)], lighten(blade, 0.3), op=0.7)
    s.line(0, -84 * length, 0, -4, darken(blade, 0.28), 1.6, 0.8)
    s.rect(-26 * w, 0, 52 * w, 9, guard, 4, INK, 2.6)
    s.rect(-5.5 * w, 8, 11 * w, 38, LEATHER, 4, INK, 2.6)
    for i in range(4):
        s.line(-5 * w, 14 + i * 8, 5 * w, 17 + i * 8, "#3e2b22", 1.5, 0.7)
    s.circ(0, 49, 8.5 * w, guard, INK, 2.6)
    if gem:
        s.circ(0, 49, 3.4, gem)
    place(g, x, y, rot, 1.0, s)


def axe(g, x=44, y=34, rot=-18, blade=STEEL, double=False, glow=None, long=False):
    s = Canvas()
    shaft_top = -82 if long else -64
    s.line(0, 52, 0, shaft_top, INK, 12)
    s.line(0, 52, 0, shaft_top, WOOD, 7)
    s.line(0, -30, 0, 30, "#3e2b22", 2.0, 0.5)
    if glow:
        s.path(f"M 4 {shaft_top + 10} Q 44 {shaft_top - 8} 54 {shaft_top + 26} Q 48 {shaft_top + 58} 8 {shaft_top + 56} Z", glow, op=0.3)
    s.path(
        f"M 3 {shaft_top} Q 42 {shaft_top - 18} 52 {shaft_top + 22} "
        f"Q 48 {shaft_top + 58} 8 {shaft_top + 50} Q 20 {shaft_top + 28} 3 {shaft_top + 14} Z",
        blade, INK, 3.0,
    )
    s.path(f"M 40 {shaft_top + 6} Q 48 {shaft_top + 26} 42 {shaft_top + 48}", None, lighten(blade, 0.4), 2.4, 0.75)
    if double:
        s.path(
            f"M -3 {shaft_top} Q -42 {shaft_top - 18} -52 {shaft_top + 22} "
            f"Q -48 {shaft_top + 58} -8 {shaft_top + 50} Q -20 {shaft_top + 28} -3 {shaft_top + 14} Z",
            blade, INK, 3.0,
        )
        s.path(f"M -40 {shaft_top + 6} Q -48 {shaft_top + 26} -42 {shaft_top + 48}", None, lighten(blade, 0.4), 2.4, 0.75)
    s.poly([(0, shaft_top - 14), (8, shaft_top + 4), (-8, shaft_top + 4)], blade, INK, 2.2)
    s.rect(-8, 34, 16, 16, darken(WOOD, 0.25), 4, INK, 2.2)
    place(g, x, y, rot, 1.0, s)


def hammer(g, x=48, y=34, rot=-14, glow=None):
    s = Canvas()
    s.line(0, 56, 0, -52, INK, 13)
    s.line(0, 56, 0, -52, WOOD, 7.5)
    s.rect(-8, 44, 16, 18, darken(WOOD, 0.25), 4, INK, 2.2)
    if glow:
        s.rect(-38, -82, 76, 46, glow, 8, op=0.3)
    s.rect(-34, -78, 68, 42, STEEL, 8, INK, 3.2)
    s.rect(-34, -78, 14, 42, mix(STEEL, "#8a95a2", 0.6), 4, INK, 2.4)
    s.rect(20, -78, 14, 42, mix(STEEL, "#8a95a2", 0.6), 4, INK, 2.4)
    s.rect(-16, -66, 32, 18, darken(STEEL, 0.25), 4, INK, 2.0)
    s.poly([(0, -63), (7, -57), (0, -51), (-7, -57)], GOLD, INK, 1.8)
    place(g, x, y, rot, 1.0, s)


def staff(g, x=46, y=28, rot=8, orb_color=None, shaft=WOOD, leafy=False, wing=False, combat=False, gem=None):
    s = Canvas()
    orb_color = orb_color or GOLD
    s.line(0, 62, 0, -56, INK, 13)
    s.line(0, 62, 0, -56, shaft, 7.5)
    for yy in (-40, 44):
        s.rect(-7, yy, 14, 8, GOLD, 3, INK, 2.0)
    if combat:
        s.poly([(0, -54), (16, -82), (0, -116), (-16, -82)], STEEL, INK, 3.0)
        s.line(0, -108, 0, -58, lighten(STEEL, 0.3), 2.0, 0.7)
    else:
        s.circ(0, -72, 34, "url(#halo)", op=0.85)
        s.path("M -24 -68 Q -36 -96 -14 -104 M 24 -68 Q 36 -96 14 -104", None, INK, 9)
        s.path("M -24 -68 Q -36 -96 -14 -104 M 24 -68 Q 36 -96 14 -104", None, GOLD, 5)
        s.circ(0, -76, 19, orb_color, INK, 3.0)
        s.circ(-6, -82, 6, lighten(orb_color, 0.45), op=0.75)
        s.star(18, -98, 6.0, lighten(orb_color, 0.5), op=0.85)
        if leafy:
            s.path("M -14 -86 Q -36 -98 -30 -78 Q -18 -72 -14 -86 Z", "#6fa95b", INK, 2.2)
            s.path("M 14 -86 Q 38 -100 32 -78 Q 20 -72 14 -86 Z", "#6fa95b", INK, 2.2)
            s.path("M 0 -96 Q -4 -116 8 -112 Q 14 -100 0 -96 Z", "#8fc57a", INK, 2.0)
        if wing:
            s.path("M -18 -76 Q -52 -98 -54 -72 Q -38 -68 -18 -66 Z", CREAM, INK, 2.4)
            s.path("M 18 -76 Q 52 -98 54 -72 Q 38 -68 18 -66 Z", CREAM, INK, 2.4)
    if gem:
        s.circ(0, -56, 5.0, gem, INK, 1.8)
    place(g, x, y, rot, 1.0, s)


def spear(g, x=46, y=38, rot=6, blade=STEEL, glow=None, long=True):
    s = Canvas()
    top = -104 if long else -74
    s.line(0, 54, 0, top + 28, INK, 10)
    s.line(0, 54, 0, top + 28, WOOD, 5.5)
    s.rect(-5, 32, 10, 8, GOLD, 2, INK, 1.8)
    if glow:
        s.poly([(0, top - 8), (20, top + 30), (0, top + 64), (-20, top + 30)], glow, op=0.3)
    s.poly([(0, top - 8), (18, top + 28), (0, top + 62), (-18, top + 28)], blade, INK, 3.0)
    s.line(0, top + 2, 0, top + 52, lighten(blade, 0.35), 2.2, 0.75)
    s.path(f"M 0 {top + 54} Q -18 {top + 66} -22 {top + 84} M 0 {top + 54} Q 18 {top + 66} 22 {top + 84}", None, "#c9433d", 3.6)
    place(g, x, y, rot, 1.0, s)


def bow(g, x=44, y=4, rot=10, wood=WOOD, arrow=True, glow=None):
    s = Canvas()
    arc = "M 0 -68 Q -50 0 0 68"
    if glow:
        s.path("M 16 -68 Q -74 0 16 68", None, glow, 16, 0.3)
    s.path(arc, None, INK, 13)
    s.path(arc, None, wood, 7.5)
    s.path("M 0 -68 Q -20 -28 -24 0 M 0 68 Q -20 28 -24 0", None, GOLD, 3.2, 0.8)
    s.line(0, -68, 0, 68, CREAM, 1.8, 0.85)
    s.rect(-27, -13, 10, 26, LEATHER, 4, INK, 2.0)
    if arrow:
        s.line(-32, 0, 56, 0, INK, 5.2)
        s.line(-32, 0, 56, 0, lighten(wood, 0.3), 2.8)
        s.poly([(62, 0), (46, -8), (46, 8)], STEEL, INK, 2.2)
        s.poly([(-34, 0), (-24, -8), (-26, 0), (-24, 8)], "#c9433d", INK, 1.8)
    place(g, x, y, rot, 1.0, s)


def crossbow(g, x=44, y=4, rot=8, wood=WOOD, glow=None, metal=STEEL):
    s = Canvas()
    s.rect(-8, -58, 16, 126, wood, 5, INK, 2.8)
    s.rect(-12, 44, 24, 10, darken(wood, 0.25), 4, INK, 2.2)
    s.path("M -58 -26 Q 0 -58 58 -26", None, INK, 12)
    s.path("M -58 -26 Q 0 -58 58 -26", None, metal, 6.5)
    s.line(-58, -26, 0, 16, CREAM, 1.8, 0.85)
    s.line(58, -26, 0, 16, CREAM, 1.8, 0.85)
    if glow:
        s.line(-10, -54, -10, 42, glow, 14, 0.3)
    s.line(-10, 48, -10, -62, INK, 5.6)
    s.line(-10, 48, -10, -62, lighten(wood, 0.3), 3.0)
    s.poly([(-10, -78), (-20, -58), (-10, -62), (0, -58)], STEEL, INK, 2.2)
    s.circ(4, 26, 7, GOLD, INK, 2.0)
    place(g, x, y, rot, 1.0, s)


def club(g, x=44, y=24, rot=14, wood=WOOD):
    s = Canvas()
    s.path("M -5 54 Q -16 10 -14 -26 Q -18 -60 0 -72 Q 18 -60 14 -26 Q 16 10 5 54 Z", wood, INK, 3.0)
    s.path("M -8 22 Q -10 -18 -8 -48 M 8 18 Q 10 -14 8 -42", None, darken(wood, 0.28), 2.0, 0.7)
    for x, y, r in ((-10, -50, 3.4), (8, -30, 3.0), (-6, -6, 2.8)):
        s.circ(x, y, r, darken(wood, 0.32), INK, 1.4)
    s.rect(-9, 44, 18, 12, darken(wood, 0.25), 4, INK, 2.2)
    place(g, x, y, rot, 1.0, s)


def torch(g, x=46, y=28, rot=12):
    s = Canvas()
    s.line(0, 50, 0, -12, INK, 11)
    s.line(0, 50, 0, -12, LEATHER, 6)
    s.rect(-9, -18, 18, 16, GOLD, 4, INK, 2.2)
    s.path("M 0 -82 Q 26 -50 14 -26 Q 0 -8 -16 -26 Q -28 -48 0 -82 Z", "#f08a3e", INK, 2.8)
    s.path("M 0 -64 Q 12 -46 6 -32 Q 0 -22 -8 -32 Q -14 -46 0 -64 Z", "#ffe17a")
    place(g, x, y, rot, 1.0, s)


def pistol(g, x=48, y=24, rot=-6):
    s = Canvas()
    s.rect(-2, -8, 40, 12, "#4b5665", 4, INK, 2.4)
    s.rect(30, -11, 22, 8, "#9aa7b4", 4, INK, 2.4, rot=-12)
    s.rect(4, 2, 13, 24, "#6b4734", 5, INK, 2.4, rot=-16)
    s.line(12, -2, 26, -2, GOLD, 2.2, 0.7)
    s.path("M 36 -14 Q 44 -34 56 -38", None, "#8a97a6", 4.0, 0.5)
    place(g, x, y, rot, 1.0, s)


def trident(g, x=46, y=32, rot=6):
    s = Canvas()
    s.line(0, 54, 0, -76, INK, 10)
    s.line(0, 54, 0, -76, "#6d7a88", 5.5)
    s.path("M -22 -74 L -22 -102 L -12 -86 L -10 -98 L 0 -118 L 10 -98 L 12 -86 L 22 -102 L 22 -74 Z", STEEL, INK, 2.8)
    s.poly([(0, -118), (8, -96), (-8, -96)], GOLD, INK, 2.0)
    place(g, x, y, rot, 1.0, s)


def flute(g, x=40, y=28, rot=-34, wood=WOOD):
    s = Canvas()
    s.rect(-56, -6, 112, 13, wood, 6, INK, 2.8)
    for i in range(5):
        s.circ(-32 + i * 16, 0, 3.2, darken(wood, 0.45))
    for xx in (-48, 44):
        s.rect(xx, -7, 7, 15, GOLD, 3, INK, 1.8)
    s.path("M 56 -4 Q 82 -24 76 -48", None, "#c9433d", 3.6)
    place(g, x, y, rot, 1.0, s)
    for ox, oy, sc in ((68, -52, 0.9), (88, -72, 0.65)):
        note = Canvas()
        note.ell(0, 0, 8, 6, GOLD, INK, 1.8, rot=-20)
        note.line(7, -2, 7, -28, INK, 3.0)
        note.path("M 7 -28 Q 22 -22 18 -6", None, INK, 3.0)
        place(g, ox, oy, 0, sc, note)
    s2 = Canvas()


def shield(g, x=-44, y=26, scale=0.62, rot=-10, color=None, rim=STEEL, emblem=None, style="kite"):
    s = Canvas()
    color = color or "#8a5a3a"
    emblem = emblem or GOLD
    outline = "M 0 -64 Q 38 -56 48 -32 Q 50 24 0 66 Q -50 24 -48 -32 Q -38 -56 0 -64 Z"
    s.path(outline, color, INK, 3.4)
    s.path("M 0 -52 Q 30 -46 38 -26 Q 40 18 0 52 Q -40 18 -38 -26 Q -30 -46 0 -52 Z", "none", rim, 3.2, 0.9)
    s.line(0, -52, 0, 52, rim, 2.4, 0.7)
    s.circ(0, -2, 15, emblem, INK, 2.4)
    if style == "mirror":
        s.poly([(-20, -36), (-4, -44), (-10, 22), (-28, 4)], "#ffffff", op=0.4)
        s.poly([(12, -38), (26, -28), (20, 28), (8, 40)], "#d9f4fb", op=0.35)
    if style == "medusa":
        for index, (dx, dy) in enumerate(((-16, -26), (16, -26))):
            s.circ(dx, dy, 8, "#4f9b7a", INK, 1.8)
            s.circ(dx + (-3 if dx < 0 else 3), dy, 2.6, "#e8dc60")
    if style == "star":
        s.star(0, -2, 13, CREAM)
    place(g, x, y, rot, scale, s)


def book(g, x=-42, y=28, rot=-10, cover="#5d4da4", glow=None):
    s = Canvas()
    if glow:
        s.circ(0, 0, 44, glow, op=0.35)
    s.poly([(-32, -22), (0, -28), (0, 28), (-32, 32)], "#f4ead0", INK, 2.8)
    s.poly([(0, -28), (32, -22), (32, 32), (0, 28)], "#fbf2d9", INK, 2.8)
    s.poly([(-36, -24), (-32, -22), (-32, 32), (-36, 34)], cover, INK, 2.4)
    s.poly([(32, -22), (36, -24), (36, 34), (32, 32)], cover, INK, 2.4)
    for i in range(3):
        s.line(-26, -12 + i * 10, -6, -15 + i * 10, darken(CREAM, 0.4), 1.8, 0.7)
        s.line(6, -15 + i * 10, 26, -12 + i * 10, darken(CREAM, 0.4), 1.8, 0.7)
    s.star(0, -44, 7.0, GOLD, op=0.85)
    place(g, x, y, rot, 1.0, s)


def orb(g, x=54, y=4, color=None, scale=1.0):
    s = Canvas()
    color = color or GOLD
    s.circ(0, 0, 34, "url(#halo)", op=0.9)
    s.circ(0, 0, 16, color, INK, 2.8)
    s.circ(-5, -5, 5.2, "#fff8e8", op=0.7)
    s.star(18, -16, 5.5, lighten(color, 0.45), op=0.85)
    place(g, x, y, 0, scale, s)


def rod(g, x=48, y=26, rot=-24):
    s = Canvas()
    s.line(0, 50, -28, -78, INK, 9)
    s.line(0, 50, -28, -78, WOOD, 5)
    s.path("M -28 -78 Q 8 -64 22 -20", None, CREAM, 1.8, 0.85)
    s.circ(22, -20, 4.0, GOLD, INK, 1.6)
    place(g, x, y, rot, 1.0, s)
