"""Armored, robed and monstrous humanoid characters."""
from __future__ import annotations

from . import props
from .common import CREAM, GOLD, INK, LEATHER, STEEL, WOOD, Canvas, darken, lighten, mix
from .scaled import eye


def _horns(g, color=CREAM):
    for side in (-1, 1):
        d = f"M {side * 20} -58 Q {side * 48} -68 {side * 44} -96 Q {side * 36} -78 {side * 12} -70"
        g.path(d, None, INK, 11)
        g.path(d, None, color, 6)


def _headgear(g, pal, o, body, accent):
    hg = o.get("headgear", "none")
    if hg == "none" and (o.get("skeleton") or o.get("bald")):
        if o.get("horns"):
            _horns(g, o.get("horn_color", CREAM))
        return
    hood_col = o.get("hood_color", darken(body, 0.18))
    if hg in ("hood", "beak_hood"):
        g.path("M -37 -20 Q -42 -82 0 -88 Q 42 -82 37 -20 Q 28 -48 18 -54 Q 0 -66 -18 -54 Q -28 -48 -37 -20 Z", hood_col, INK, 3.2)
        g.path("M -27 -28 Q -30 -66 0 -70 Q 30 -66 27 -28", None, accent, 2.2, 0.55)
        if o.get("hood_ears"):
            for side in (-1, 1):
                g.poly([(side * 24, -76), (side * 44, -104), (side * 10, -86)], hood_col, INK, 2.8)
                g.poly([(side * 25, -80), (side * 38, -96), (side * 16, -86)], accent, op=0.65)
            g.ell(0, -26, 20, 13, hood_col, INK, 2.6)
            g.ell(0, -18, 12, 7, lighten(hood_col, 0.3), op=0.7)
            g.poly([(-7, -30), (7, -30), (0, -21)], "#241c22", INK, 1.8)
            g.line(0, -22, 0, -14, INK, 2.0)
            for side in (-1, 1):
                g.poly([(side * 8, -17), (side * 11, -6), (side * 14, -17)], CREAM, INK, 1.6)
        if hg == "beak_hood":
            g.poly([(-4, -46), (30, -36), (-4, -28)], GOLD, INK, 2.4)
            g.poly([(-4, -28), (22, -25), (-4, -18)], "#d89a37", INK, 2.0)
            for x, y, rot in ((-12, -84, -24), (2, -92, 0), (16, -84, 24)):
                g.ell(x, y, 6, 15, o.get("feather", "#e9e1cd"), INK, 2.0, rot=rot)
        return
    if hg == "wizard":
        hat = o.get("hat_color", "#4f3d7a")
        g.ell(0, -63, 46, 11, hat, INK, 3.0)
        g.path("M -28 -66 Q -22 -98 2 -118 Q 24 -124 34 -104 Q 20 -96 22 -66 Z", hat, INK, 3.2)
        g.path("M -26 -76 Q 0 -68 26 -76 L 24 -66 Q 0 -58 -24 -66 Z", accent, INK, 2.2)
        g.star(-2, -90, 6.0, GOLD)
        g.circ(12, -102, 2.4, lighten(accent, 0.5))
        return
    if hg == "admiral":
        g.ell(0, -62, 42, 9, "#27313f", INK, 2.6)
        g.path("M -28 -64 Q -28 -88 0 -88 Q 28 -88 28 -64 Z", "#f0e9d8", INK, 2.8)
        g.rect(-29, -70, 58, 8, "#27313f", 3, INK, 2.2)
        g.circ(0, -78, 6.0, GOLD, INK, 1.8)
        g.path("M 20 -84 Q 46 -100 58 -78 Q 40 -86 26 -74 Z", "#f7f0dc", INK, 2.0)
        return
    if hg in ("pith", "souwest"):
        khaki = o.get("hat_color", "#c9b27e")
        g.ell(0, -58, 44, 10, khaki, INK, 2.8)
        g.path("M -26 -60 Q -24 -86 0 -86 Q 24 -86 26 -60 Z", khaki, INK, 3.0)
        g.rect(-27, -66, 54, 7, darken(khaki, 0.25), 3, INK, 2.0)
        return
    if hg == "turban":
        wrap = o.get("hat_color", "#e9dcc0")
        g.ell(0, -78, 36, 16, wrap, INK, 3.0)
        g.ell(0, -66, 38, 13, wrap, INK, 2.8)
        g.path("M -28 -72 Q 0 -88 30 -70", None, darken(wrap, 0.25), 2.2, 0.7)
        g.circ(0, -82, 7.0, accent, INK, 2.0)
        g.path("M 0 -88 Q 22 -112 34 -98 Q 20 -98 8 -82 Z", CREAM, INK, 2.0)
        return
    if hg == "top_hat":
        g.ell(0, -64, 38, 8, "#23252f", INK, 2.6)
        g.rect(-22, -106, 44, 44, "#2c2e3a", 5, INK, 3.0)
        g.rect(-22, -74, 44, 8, accent, 2, INK, 2.0)
        return
    if hg == "crown":
        g.poly([(-26, -60), (-30, -84), (-14, -72), (0, -94), (14, -72), (30, -84), (26, -60)], GOLD, INK, 2.8)
        for x, col in ((-14, "#e35d6a"), (0, "#6bc6e8"), (14, "#e35d6a")):
            g.circ(x, -70, 3.4, col, INK, 1.4)
        if o.get("horns"):
            _horns(g)
        return
    if hg in ("bandana", "ninja"):
        band = o.get("band_color", accent)
        g.rect(-26, -56, 52, 9, band, 3, INK, 2.2, rot=-3)
        g.path("M 24 -52 Q 44 -44 50 -60 M 24 -48 Q 40 -32 54 -38", None, band, 3.4)
        if hg == "ninja":
            g.poly([(-24, -38), (24, -38), (18, -12), (0, -6), (-18, -12)], "#2f3244", INK, 2.4)
        return
    if hg in ("helmet", "horned", "cat_helm", "plume_helm"):
        metal = o.get("helm_color", STEEL)
        if hg == "horned" or o.get("horns"):
            _horns(g, o.get("horn_color", CREAM))
        g.path(
            "M -29 -44 Q -30 -78 0 -82 Q 30 -78 29 -44 L 32 -28 L 20 -26 L 15 -12 L -15 -12 "
            "L -20 -26 L -32 -28 Z", metal, INK, 3.2,
        )
        g.poly([(-22, -56), (22, -56), (18, -42), (-18, -42)], "#18202b", INK, 2.0)
        g.ell(-8, -49, 5.0, 3.2, accent)
        g.ell(8, -49, 5.0, 3.2, accent)
        g.rect(-4, -44, 8, 30, lighten(metal, 0.2), 3, INK, 2.0)
        g.path("M -26 -68 Q 0 -86 26 -68", None, lighten(metal, 0.35), 2.6, 0.6)
        for x in (-22, 22):
            g.circ(x, -38, 2.4, darken(metal, 0.35))
        if hg == "cat_helm":
            for side in (-1, 1):
                g.poly([(side * 18, -74), (side * 28, -104), (side * 6, -82)], metal, INK, 2.8)
                g.poly([(side * 18, -77), (side * 24, -95), (side * 11, -82)], accent, op=0.65)
        if hg == "plume_helm" or o.get("plume"):
            g.path("M 0 -80 Q -8 -112 -30 -106 Q -12 -98 -8 -78 Z", o.get("plume_color", "#c9433d"), INK, 2.4)
        return
    if o.get("horns"):
        _horns(g, o.get("horn_color", CREAM))
    hair = o.get("hair", darken(accent, 0.35))
    g.path("M -24 -48 Q -30 -76 0 -80 Q 30 -76 24 -48 Q 12 -62 0 -60 Q -12 -62 -24 -48 Z", hair, INK, 2.6)


def draw_humanoid(g, rng, pal, opts=None):
    o = opts or {}
    body = o.get("body", pal["body"])
    accent = o.get("accent", pal["accent"])
    skin = o.get("skin", "#e2b38c")
    light = lighten(body, 0.28)
    dark = darken(body, 0.25)
    robe = o.get("robe", False)
    cape_col = o.get("cape_color", darken(accent, 0.2))
    weapon = o.get("weapon")
    offhand = o.get("offhand")
    g.ell(0, 44, 78, 68, lighten(accent, 0.3), op=0.14)

    if o.get("wings"):
        for side in (-1, 1):
            g.path(
                f"M {side * 14} -4 Q {side * 56} -72 {side * 94} -62 Q {side * 74} -44 {side * 84} -26 "
                f"Q {side * 58} -34 {side * 48} -8 Q {side * 30} -16 {side * 14} 4 Z",
                mix(body, accent, 0.35), INK, 3.0,
            )
    if o.get("tentacles"):
        for index, (sx, ex, curl) in enumerate(((-30, -78, -18), (-8, -48, 14), (14, 52, -12), (34, 82, 20))):
            d = f"M {sx} 48 Q {sx + curl} 82 {ex} 86 Q {ex + (-16 if ex < 0 else 16)} 110 {ex + (-4 if ex < 0 else 4)} 118"
            g.path(d, None, INK, 21)
            g.path(d, None, mix(body, "#5c3d7d", 0.6), 14)
            for t in (0.55, 0.78):
                px = sx + (ex - sx) * t
                py = 48 + (86 - 48) * t + 4
                g.circ(px, py, 3.2, lighten(accent, 0.35), op=0.75)
    if o.get("cape"):
        for side in (-1, 1):
            g.path(f"M {side * 24} -10 Q {side * 58} 6 {side * 66} 80 L {side * 36} 74 Q {side * 26} 34 {side * 10} 16 Z", cape_col, INK, 2.8)
    if o.get("tail"):
        g.path("M 30 62 Q 78 80 92 48 Q 98 30 82 26", None, INK, 16)
        g.path("M 30 62 Q 78 80 92 48 Q 98 30 82 26", None, body, 10)
    if weapon == "twin_axes":
        props.axe(g, x=-40, y=44, rot=26, blade=o.get("blade", STEEL), long=True, glow=o.get("glow"))
        props.axe(g, x=40, y=44, rot=-26, blade=o.get("blade", STEEL), long=True, glow=o.get("glow"))

    if not o.get("ghost_tail"):
        g.rect(-22, 58, 16, 28, LEATHER, 5, INK, 2.6)
        g.rect(6, 58, 16, 28, LEATHER, 5, INK, 2.6)
        g.ell(-14, 84, 15, 8, darken(LEATHER, 0.25), INK, 2.4)
        g.ell(14, 84, 15, 8, darken(LEATHER, 0.25), INK, 2.4)

    if robe:
        g.path("M -32 -8 Q 0 -18 32 -8 L 52 76 Q 0 90 -52 76 Z", body, INK, 3.2)
        g.path("M -14 2 L 0 26 L 14 2 L 8 -6 L 0 8 L -8 -6 Z", light, INK, 2.0)
        g.rect(-34, 32, 68, 9, o.get("sash", accent), 4, INK, 2.2)
        g.line(0, 40, 0, 82, darken(body, 0.28), 2.4, 0.65)
        g.path("M -44 70 Q 0 82 44 70", None, accent, 3.2, 0.8)
        if o.get("trim"):
            g.path("M -34 -4 L -50 74 M 34 -4 L 50 74", None, accent, 3.4, 0.85)
    else:
        g.path("M -30 -8 Q 0 -18 30 -8 L 40 58 Q 22 70 0 66 Q -22 70 -40 58 Z", body, INK, 3.2)
        g.path("M -20 8 Q 0 0 20 8 L 24 40 Q 0 48 -24 40 Z", light, INK, 2.2, op=0.75)
        g.rect(-34, 44, 68, 10, o.get("belt", LEATHER), 4, INK, 2.4)
        g.rect(-8, 43, 16, 13, GOLD, 4, INK, 2.0)
        g.path("M -12 56 L -20 84 L -4 84 L 0 62 L 4 84 L 20 84 L 12 56 Z", accent, INK, 2.4)
        for side in (-1, 1):
            g.poly([(side * 28, -6), (side * 46, 2), (side * 40, 20), (side * 24, 12)], light, INK, 2.6)
            g.circ(side * 35, 6, 2.6, GOLD)

    g.path("M -30 -6 Q -50 10 -52 38 Q -54 48 -46 50", None, INK, 24)
    g.path("M -30 -6 Q -50 10 -52 38 Q -54 48 -46 50", None, skin if o.get("bare_arms") else body, 17)
    g.path("M 30 -6 Q 50 10 52 38 Q 54 48 46 50", None, INK, 24)
    g.path("M 30 -6 Q 50 10 52 38 Q 54 48 46 50", None, skin if o.get("bare_arms") else body, 17)
    g.circ(-46, 50, 9.0, skin, INK, 2.6)
    g.circ(46, 50, 9.0, skin, INK, 2.6)
    if not o.get("bare_arms"):
        g.rect(-56, 39, 20, 7, accent, 3, INK, 2.0, rot=10)
        g.rect(36, 39, 20, 7, accent, 3, INK, 2.0, rot=-10)

    g.rect(-7, -23, 14, 18, skin, 4, INK, 2.4)
    if o.get("extra_heads"):
        for side in (-1, 1):
            hx, hy = side * 34, -16
            g.ell(hx, hy, 21, 20, mix(skin, body, 0.25), INK, 2.8)
            for dx in (-22, -10, 4, 16):
                g.poly([(hx + dx, hy - 12), (hx + dx + side * 10, hy - 34), (hx + dx + 12, hy - 14)], darken(body, 0.2), INK, 2.0)
            eye(g, hx + side * 4, hy - 2, 3.8, accent, angry=True)
            eye(g, hx + side * 14, hy - 2, 3.2, accent, angry=True)
            g.poly([(hx - 4, hy + 8), (hx + 6, hy + 8), (hx + 2, hy + 16)], CREAM, INK, 1.4)
            g.path(f"M {hx - 30} 62 Q {hx - 44} 4 {hx - 26} -4", None, INK, 10)
            g.path(f"M {hx - 30} 62 Q {hx - 44} 4 {hx - 26} -4", None, WOOD, 5.4)

    if o.get("headless"):
        g.rect(-9, -28, 18, 12, dark, 4, INK, 2.4)
        g.circ(0, -34, 16, "url(#halo)", op=0.85)
        g.path("M -6 -30 Q 0 -56 8 -44 Q 14 -34 4 -26 Z", accent, INK, 2.2)
        g.circ(0, -38, 4.0, "#fff6d8", op=0.8)
    else:
        _draw_head(g, pal, o, body, accent, skin, dark, rng)

    if o.get("halo"):
        g.ell(0, -100, 36, 9, "none", GOLD, 3.4, 0.9)
        g.star(0, -122, 7.5, GOLD, op=0.9)
    if o.get("ghost_tail"):
        tail_body = fuse_body(body, accent)
        g.path("M -34 40 Q -40 76 -26 96 Q -10 76 2 96 Q 16 76 30 96 Q 40 76 34 38 Z", tail_body, INK, 2.8, op=0.78)

    if weapon == "sword":
        props.sword(g, x=o.get("weapon_x", 46), y=28, rot=-22, blade=o.get("blade", STEEL), guard=o.get("guard", GOLD), gem=o.get("gem", accent), length=o.get("sword_length", 1.0), glow=o.get("glow"))
    elif weapon == "dagger":
        props.sword(g, x=44, y=36, rot=-30, blade=o.get("blade", STEEL), guard=o.get("guard", GOLD), gem=o.get("gem", accent), short=True, length=0.72, glow=o.get("glow"))
    elif weapon == "axe":
        props.axe(g, x=44, y=34, rot=-18, blade=o.get("blade", STEEL), double=o.get("double_axe", False), glow=o.get("glow"))
    elif weapon == "hammer":
        props.hammer(g, x=46, y=34, rot=-14, glow=o.get("glow"))
    elif weapon == "staff":
        props.staff(g, x=o.get("weapon_x", 44), y=30, rot=8, orb_color=o.get("orb_color", accent), shaft=o.get("shaft", WOOD), leafy=o.get("leafy", False), wing=o.get("winged_staff", False), combat=o.get("combat_staff", False), gem=o.get("gem"))
    elif weapon == "spear":
        props.spear(g, x=44, y=38, rot=6, blade=o.get("blade", STEEL), glow=o.get("glow"), long=o.get("long_spear", True))
    elif weapon == "bow":
        props.bow(g, x=40, y=8, rot=10, wood=o.get("bow_wood", WOOD), glow=o.get("glow"))
    elif weapon == "crossbow":
        props.crossbow(g, x=42, y=8, rot=8, wood=o.get("bow_wood", WOOD), glow=o.get("glow"))
    elif weapon == "club":
        props.club(g, x=44, y=26, rot=14, wood=o.get("wood", WOOD))
    elif weapon == "torch":
        props.torch(g, x=44, y=30, rot=12)
    elif weapon == "pistol":
        props.pistol(g, x=44, y=26, rot=-6)
    elif weapon == "trident":
        props.trident(g, x=44, y=32, rot=6)
    elif weapon == "flute":
        props.flute(g, x=36, y=26, rot=-30)
    elif weapon == "rod":
        props.rod(g, x=42, y=26, rot=-24)

    if offhand == "shield":
        props.shield(g, x=o.get("shield_x", -46), y=26, scale=o.get("shield_scale", 0.66), color=o.get("shield_color", mix(body, accent, 0.3)), rim=o.get("shield_rim", STEEL), emblem=o.get("shield_emblem", accent), style=o.get("shield_style", "kite"))
    elif offhand == "orb":
        props.orb(g, x=-52, y=4, color=o.get("orb_color", accent))
    elif offhand == "book":
        props.book(g, x=-44, y=26, rot=-10, cover=o.get("book_color", accent), glow=o.get("glow"))

    if o.get("snake"):
        g.path("M -18 76 Q -38 42 -22 16 Q -6 -6 -26 -28 Q -38 -42 -22 -52", None, INK, 25)
        g.path("M -18 76 Q -38 42 -22 16 Q -6 -6 -26 -28 Q -38 -42 -22 -52", None, "#5e9a55", 17)
        g.ell(-22, -46, 24, 14, "#7cb86a", INK, 2.8, rot=-34)
        g.ell(-22, -58, 20, 15, "#6da85c", INK, 2.8)
        g.circ(-28, -62, 3.2, "#ffe57a", INK, 1.4)
        g.circ(-16, -60, 3.0, "#ffe57a", INK, 1.4)
        g.path("M -22 -44 L -30 -34 M -22 -44 L -14 -34", None, "#d95a5a", 2.4)
    if o.get("raised_finger"):
        g.rect(-4, -36, 8, 24, skin, 4, INK, 2.2)
        g.circ(0, -10, 10, skin, INK, 2.4)
        g.path("M -16 -12 Q 0 -2 16 -12", None, INK, 2.2)
        for side in (-1, 1):
            g.path(f"M {side * 34} -40 Q {side * 46} -56 {side * 34} -70", None, accent, 2.6, 0.65)


def fuse_body(body, accent):
    return mix(body, accent, 0.35)


def _draw_head(g, pal, o, body, accent, skin, dark, rng):
    if o.get("skeleton"):
        g.ell(0, -42, 25, 27, "#e9e0c8", INK, 3.2)
        g.ell(-10, -46, 8.0, 10.0, "#1d1a22")
        g.ell(10, -46, 8.0, 10.0, "#1d1a22")
        g.circ(-10, -46, 2.6, accent)
        g.circ(10, -46, 2.6, accent)
        g.poly([(0, -38), (4, -30), (-4, -30)], "#1d1a22")
        g.line(-13, -22, 13, -22, INK, 2.4)
        for x in (-9, -3, 3, 9):
            g.line(x, -24, x, -14, INK, 1.8)
        if o.get("headgear", "none") != "helmet":
            g.rect(-4, -64, 8, 12, GOLD, 2, INK, 1.8, rot=18)
        _headgear(g, pal, o, body, accent)
        return
    g.ell(0, -42, 24, 25, skin, INK, 3.0)
    for side in (-1, 1):
        g.ell(side * 24, -40, 5.5, 8.0, skin, INK, 2.2)
    if o.get("glow_eyes"):
        eye(g, -9, -44, 4.6, o.get("eye_color", accent), white=False, slit=True)
        eye(g, 9, -44, 4.6, o.get("eye_color", accent), white=False, slit=True)
    else:
        eye(g, -9, -44, 4.6, accent, angry=o.get("angry", False))
        eye(g, 9, -44, 4.6, accent, angry=o.get("angry", False))
    g.path("M 0 -42 L -3 -34 L 2 -34", None, darken(skin, 0.35), 2.0, 0.8)
    if o.get("grin"):
        g.path("M -11 -27 Q 0 -16 12 -27 Q 0 -22 -11 -27 Z", "#2a1c20", INK, 2.0)
        for x in (-7, 0, 7):
            g.poly([(x - 3, -25), (x, -19), (x + 3, -25)], CREAM, INK, 1.0)
    else:
        g.path("M -8 -27 Q 0 -22 8 -27", None, INK, 2.4)
    if o.get("beard"):
        beard = o.get("beard_color", CREAM if o.get("old") else darken(skin, 0.3))
        if o.get("long_beard"):
            g.path("M -22 -26 Q -30 16 -8 42 Q 0 46 8 42 Q 30 16 22 -26 Q 10 -14 0 -16 Q -10 -14 -22 -26 Z", beard, INK, 2.8)
            g.path("M -6 2 Q -4 24 0 32 M 6 2 Q 4 24 0 32", None, darken(beard, 0.25), 2.0, 0.6)
        else:
            g.path("M -21 -30 Q -24 2 0 10 Q 24 2 21 -30 Q 10 -20 0 -22 Q -10 -20 -21 -30 Z", beard, INK, 2.6)
    if o.get("tusks"):
        for side in (-1, 1):
            g.poly([(side * 12, -24), (side * 17, -36), (side * 20, -22)], CREAM, INK, 1.8)
    if o.get("cat_whiskers"):
        for side in (-1, 1):
            for dy in (-3, 3):
                g.line(side * 12, -28 + dy, side * 38, -30 + dy * 2.2, lighten(skin, 0.4), 1.8, 0.85)
    _headgear(g, pal, o, body, accent)
