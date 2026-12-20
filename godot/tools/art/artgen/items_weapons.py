"""Weapon, staff and shield item illustrations."""
from __future__ import annotations

import math

from . import props
from .common import CREAM, GOLD, INK, LEATHER, STEEL, WOOD, darken, lighten, mix


def weapon_sword(g, pal, rng, o):
    accent = pal["accent"]
    blade = o.get("blade", STEEL)
    guard = o.get("guard", GOLD)
    glow = o.get("glow")
    short = o.get("short", False)
    length = o.get("length", 1.0)
    if glow:
        g.circ(0, -6, 92, glow, op=0.18)
        for index in range(10):
            angle = index * math.pi / 5 + rng.uniform(-0.1, 0.1)
            g.line(math.cos(angle) * 56, -4 + math.sin(angle) * 56, math.cos(angle) * 104, -4 + math.sin(angle) * 104, glow, 2.6, 0.35)
    if o.get("twin"):
        props.sword(g, x=-16, y=20, rot=-32, blade=blade, guard=guard, gem=o.get("gem", accent), length=0.86, glow=glow)
        props.sword(g, x=18, y=20, rot=32, blade=blade, guard=guard, gem=o.get("gem", accent), length=0.86, glow=glow)
    else:
        props.sword(g, x=o.get("x", 0), y=24, rot=o.get("rot", 24), blade=blade, guard=guard, gem=o.get("gem", accent), length=length, short=short, glow=glow)
    if o.get("stars"):
        for x, y, r in ((-58, -44, 7), (52, 32, 6), (44, -62, 4.6)):
            g.star(x, y, r, o.get("spark", GOLD), op=0.85)
    if o.get("bubbles"):
        for x, y, r in ((38, 42, 6), (46, 20, 4), (28, 56, 3.4), (-34, 38, 4.6)):
            g.circ(x, y, r, "none", lighten(accent, 0.35), 2.0, 0.7)
    if o.get("rays"):
        for index in range(12):
            angle = index * math.pi / 6
            g.line(math.cos(angle) * 78, 6 + math.sin(angle) * 78, math.cos(angle) * 112, 6 + math.sin(angle) * 112, o.get("spark", GOLD), 2.8, 0.42)
    if o.get("ribbon"):
        g.path("M 4 46 Q 42 58 34 86 Q 22 70 6 66 Z", o["ribbon"], INK, 2.4)
        g.path("M -2 48 Q -34 64 -26 88 Q -16 72 -4 64 Z", o["ribbon"], INK, 2.4)
    if o.get("ring_pommel"):
        g.circ(0, 74, 12, "none", INK, 8)
        g.circ(0, 74, 12, "none", STEEL, 4)


def weapon_bow(g, pal, rng, o):
    accent = pal["accent"]
    glow = o.get("glow")
    if o.get("crossbow"):
        if glow:
            g.circ(0, 0, 94, glow, op=0.18)
        props.crossbow(g, x=-4, y=8, rot=18, wood=o.get("wood", WOOD), glow=glow, metal=o.get("metal", STEEL))
        if o.get("embers"):
            for x, y, r in ((-48, 50, 4), (56, -46, 5), (40, 54, 3.4)):
                g.circ(x, y, r, "#ffb45a", op=0.85)
    else:
        if glow:
            g.circ(0, 0, 92, glow, op=0.18)
        props.bow(g, x=-2, y=4, rot=14, wood=o.get("wood", WOOD), glow=glow, arrow=True)
        if o.get("drip"):
            g.path("M 60 4 Q 68 20 62 32 Q 56 20 60 4 Z", o["drip"], INK, 2.0)
            for x, y, r in ((46, 44, 4.4), (32, 58, 3.2), (58, 16, 3.0)):
                g.circ(x, y, r, o["drip"], op=0.8)
        if o.get("feather"):
            g.path("M 26 -70 Q 6 -96 22 -112 Q 34 -94 40 -70 Z", o["feather"], INK, 2.4)
            g.line(30, -72, 24, -102, darken(o["feather"], 0.3), 1.8, 0.7)
        if o.get("wings"):
            for side in (-1, 1):
                g.path(f"M {side * 16} -4 Q {side * 52} -38 {side * 74} -20 Q {side * 48} -16 {side * 24} 4 Z", CREAM, INK, 2.6)
                g.path(f"M {side * 18} 10 Q {side * 44} 4 {side * 58} 22 Q {side * 36} 22 {side * 18} 20 Z", CREAM, INK, 2.4)
        if o.get("rings"):
            for x, y, r in ((-70, -34, 16), (-74, 24, 12)):
                g.path(f"M {x - r} {y} Q {x} {y - r} {x + r} {y} M {x - r * 0.7} {y + 8} Q {x} {y + 8 - r * 0.8} {x + r * 0.7} {y + 8}", None, GOLD, 2.6, 0.7)
        if o.get("stars"):
            for x, y, r in ((-58, -58, 6), (56, 50, 5), (40, -66, 4)):
                g.star(x, y, r, GOLD, op=0.85)


def weapon_staff(g, pal, rng, o):
    accent = pal["accent"]
    orb = o.get("orb_color", accent)
    glow = o.get("glow")
    if glow:
        g.circ(0, -8, 94, glow, op=0.18)
    props.staff(
        g, x=o.get("x", -4), y=16, rot=o.get("rot", 22), orb_color=orb,
        shaft=o.get("shaft", WOOD), leafy=o.get("leafy", False),
        wing=o.get("winged", False), combat=o.get("combat", False),
        gem=o.get("gem"),
    )
    if o.get("rings"):
        for x, y, r in ((44, -48, 22), (58, -12, 16), (-58, 28, 14)):
            g.path(f"M {x - r} {y} Q {x} {y - r} {x + r} {y} M {x - r * 0.72} {y + 8} Q {x} {y + 8 - r * 0.75} {x + r * 0.72} {y + 8}", None, lighten(orb, 0.35), 2.8, 0.7)
    if o.get("feathers"):
        for x, y, rot in ((30, -92, 28), (50, -78, 54)):
            g.ell(x, y, 7, 19, CREAM, INK, 2.2, rot=rot)
    if o.get("stars"):
        for x, y, r in ((-54, -42, 6.5), (48, 44, 5), (-40, 54, 4.2)):
            g.star(x, y, r, lighten(orb, 0.4), op=0.85)


def weapon_axe(g, pal, rng, o):
    accent = pal["accent"]
    glow = o.get("glow")
    if glow:
        g.circ(0, 0, 92, glow, op=0.18)
    props.axe(g, x=o.get("x", 0), y=o.get("y", 16), rot=o.get("rot", 24), blade=o.get("blade", STEEL), double=o.get("double", False), glow=glow, long=o.get("long", True))
    if o.get("runes"):
        for x, y in ((-44, -38), (42, 34), (-52, 24)):
            g.poly([(x, y - 7), (x + 6, y), (x, y + 7), (x - 6, y)], GOLD, INK, 1.8)
    if o.get("sparks"):
        for x, y in ((-56, -30), (56, -34), (44, 56)):
            g.star(x, y, 6.0, GOLD, op=0.85)


def weapon_hammer(g, pal, rng, o):
    accent = pal["accent"]
    glow = o.get("glow")
    if glow:
        g.circ(0, 0, 90, glow, op=0.16)
    props.hammer(g, x=-2, y=14, rot=22, glow=glow)
    for x, y in ((-48, -34), (52, 44), (48, -36)):
        g.star(x, y, 5.5, GOLD, op=0.8)


def weapon_spear(g, pal, rng, o):
    accent = pal["accent"]
    glow = o.get("glow")
    if glow:
        g.circ(0, -10, 92, glow, op=0.2)
        for index in range(8):
            angle = index * math.pi / 4
            g.line(math.cos(angle) * 60, -18 + math.sin(angle) * 60, math.cos(angle) * 98, -18 + math.sin(angle) * 98, glow, 2.4, 0.35)
    props.spear(g, x=o.get("x", -2), y=o.get("y", 20), rot=o.get("rot", 24), blade=o.get("blade", STEEL), glow=glow, long=True)
    if o.get("stars"):
        for x, y, r in ((-50, -46, 6), (52, 28, 5), (-40, 50, 4)):
            g.star(x, y, r, lighten(accent, 0.4), op=0.85)


def item_shield(g, pal, rng, o):
    accent = pal["accent"]
    color = o.get("color", mix(pal["body"], accent, 0.3))
    rim = o.get("rim", STEEL)
    style = o.get("style", "kite")
    g.circ(0, 0, 96, "url(#halo)", op=0.75)
    props.shield(g, x=0, y=0, scale=o.get("scale", 1.65), rot=o.get("rot", 0), color=color, rim=rim, emblem=o.get("emblem", accent), style=style)
    if style == "mirror":
        for x, y in ((-44, -48), (42, -36), (46, 32), (-38, 44)):
            g.star(x, y, 8.0, "#d9f4fb", op=0.9)
        g.path("M -38 -44 L -18 -58", None, "#ffffff", 5.0, 0.55)
    if o.get("snakes"):
        for side in (-1, 1):
            g.path(f"M {side * 62} -56 Q {side * 92} -72 {side * 86} -40 Q {side * 80} -24 {side * 64} -32", None, INK, 11)
            g.path(f"M {side * 62} -56 Q {side * 92} -72 {side * 86} -40 Q {side * 80} -24 {side * 64} -32", None, "#5e9a55", 6)
            g.circ(side * 76, -62, 8.0, "#6da85c", INK, 2.2)
            g.circ(side * 74, -64, 2.4, "#ffe57a")
            g.path(f"M {side * 80} -56 L {side * 88} -48 M {side * 80} -56 L {side * 86} -64", None, "#d95a5a", 2.0)
    if o.get("wings"):
        for side in (-1, 1):
            g.path(f"M {side * 58} -24 Q {side * 98} -54 {side * 112} -22 Q {side * 86} -22 {side * 68} -4 Z", CREAM, INK, 2.8)
            g.path(f"M {side * 58} 20 Q {side * 94} 16 {side * 104} 42 Q {side * 82} 38 {side * 62} 38 Z", CREAM, INK, 2.6)
    if o.get("stars"):
        for x, y, r in ((-56, -50, 6.5), (58, 42, 5), (46, -58, 4.2)):
            g.star(x, y, r, GOLD, op=0.85)
