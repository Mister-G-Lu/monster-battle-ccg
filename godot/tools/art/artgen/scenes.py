"""Backdrops, glow layers, particles and finishing overlays for card art."""
from __future__ import annotations

import math

from .common import (
    Canvas, CREAM, ENV_BASE, GOLD, INK, darken, lighten, mix, star_points,
)


def env_colors(env, pal):
    e0, e1, e2 = ENV_BASE[env]
    tint = pal["tint"]
    sky0 = mix(e0, darken(tint, 0.78), 0.30)
    sky1 = mix(e1, mix(tint, "#000000", 0.35), 0.32)
    sky2 = mix(e2, mix(tint, "#ffe9c4", 0.25), 0.28)
    halo = mix(lighten(pal["accent"], 0.35), "#ffe7b5", 0.30)
    return sky0, sky1, sky2, halo


def build_defs(env, pal):
    sky0, sky1, sky2, halo = env_colors(env, pal)
    return (
        "<defs>"
        f'<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">'
        f'<stop offset="0" stop-color="{sky0}"/><stop offset=".55" stop-color="{sky1}"/>'
        f'<stop offset="1" stop-color="{sky2}"/></linearGradient>'
        f'<radialGradient id="halo" cx=".5" cy=".5" r=".5">'
        f'<stop offset="0" stop-color="{halo}" stop-opacity=".9"/>'
        f'<stop offset=".48" stop-color="{halo}" stop-opacity=".32"/>'
        f'<stop offset="1" stop-color="{halo}" stop-opacity="0"/></radialGradient>'
        '<radialGradient id="vig" cx=".5" cy=".47" r=".72">'
        '<stop offset=".55" stop-color="#05070c" stop-opacity="0"/>'
        '<stop offset="1" stop-color="#05070c" stop-opacity=".78"/></radialGradient>'
        '<linearGradient id="fade" x1="0" y1="0" x2="0" y2="1">'
        '<stop offset="0" stop-color="#05070c" stop-opacity="0"/>'
        '<stop offset="1" stop-color="#05070c" stop-opacity=".62"/></linearGradient>'
        "</defs>"
    )


def ridge(c, y, amp, color, rng, step=30, bottom=330):
    pts = [(-12, bottom), (-12, y + rng.uniform(-5, 5))]
    for x in range(0, 341, step):
        pts.append((x, y - rng.uniform(0.25, 1.0) * amp))
    pts += [(332, bottom)]
    c.poly(pts, color, op=1.0)


def pine(c, x, base, height, color, detail=True):
    w = height * 0.34
    trunk = darken(color, 0.18)
    c.rect(x - height * 0.032, base - height * 0.2, height * 0.064, height * 0.22, trunk)
    for tier in range(5):
        t = tier / 4.0
        top = base - height + tier * height * 0.155
        width = w * (0.32 + t * 0.85)
        bottom = top + height * 0.34
        pts = [
            (x, top - height * 0.04), (x - width * 0.5, top + height * 0.16),
            (x - width, bottom), (x - width * 0.36, bottom - height * 0.025),
            (x, bottom + height * 0.02), (x + width * 0.36, bottom - height * 0.025),
            (x + width, bottom), (x + width * 0.5, top + height * 0.16),
        ]
        c.poly(pts, color, darken(color, 0.38), 1.2)
        if detail:
            c.poly([
                (x, top), (x - width * 0.68, bottom - height * 0.025),
                (x - width * 0.12, bottom - height * 0.06),
            ], lighten(color, 0.16), op=0.35)


def peak(c, x, base, width, height, color, snow=None):
    left = (x - width / 2, base)
    top = (x + width * 0.06, base - height)
    right = (x + width / 2, base)
    c.poly([left, top, right], color, darken(color, 0.35), 1.4)
    c.poly([top, (x + width * 0.20, base - height * 0.45), (x + width * 0.06, base - height * 0.62)], lighten(color, 0.28), op=0.45)
    if snow:
        sy = base - height * 0.70
        c.poly([(x + width * 0.015, base - height), (x - width * 0.13, sy + height * 0.05),
                (x - width * 0.03, sy + height * 0.02), (x + width * 0.04, sy + height * 0.08),
                (x + width * 0.12, sy + height * 0.02), (x + width * 0.17, sy + height * 0.07)],
               snow, op=0.85)


def crystal(c, x, y, scale, color, flip=1):
    c.poly([(x - 11 * scale, y), (x - 4 * scale, y - 34 * scale), (x + 8 * scale, y - 18 * scale), (x + 9 * scale, y)], color, INK, 1.8)
    c.poly([(x - 4 * scale, y - 34 * scale), (x + 8 * scale, y - 18 * scale), (x + 2 * scale * flip, y - 5 * scale)], lighten(color, 0.38), op=0.65)
    c.line(x - 4 * scale, y - 34 * scale, x - 6 * scale * flip, y - 3 * scale, lighten(color, 0.5), 1.2, 0.55)


def cloud_cluster(c, x, y, scale, color, op=0.9):
    for dx, dy, r in ((-26, 5, 20), (-6, -4, 27), (20, 3, 22), (38, 9, 14), (-42, 10, 13)):
        c.circ(x + dx * scale, y + dy * scale, r * scale, color, op=op)
    c.rect(x - 48 * scale, y + 4 * scale, 98 * scale, 22 * scale, color, 11 * scale, op=op)


def draw_environment(c, env, pal, rng):
    """Paint a full-bleed 320x320 storybook backdrop."""
    sky0, sky1, sky2, halo = env_colors(env, pal)
    accent = pal["accent"]
    c.rect(0, 0, 320, 320, "url(#sky)")
    # Soft halo and light rays behind the subject.
    c.ell(160, 152, 148, 134, "url(#halo)")
    c.ell(160, 154, 100, 100, "url(#halo)", op=0.65)
    ray_rot = rng.uniform(0, 30)
    for index in range(10):
        angle = math.radians(ray_rot + index * 36)
        width = 0.055 if index % 2 == 0 else 0.028
        pts = [
            (160 + math.cos(angle - width) * 30, 154 + math.sin(angle - width) * 30),
            (160 + math.cos(angle) * 220, 154 + math.sin(angle) * 220),
            (160 + math.cos(angle + width) * 30, 154 + math.sin(angle + width) * 30),
        ]
        c.poly(pts, halo, op=0.07)
    sun_x = rng.uniform(82, 238)

    if env == "forest":
        c.circ(sun_x, 62, 34, lighten(accent, 0.55), op=0.55)
        c.circ(sun_x, 62, 22, "#fff0c0", op=0.55)
        ridge(c, 194, 24, darken(sky1, 0.16), rng, 44)
        ridge(c, 208, 20, darken(sky1, 0.30), rng, 36)
        for x in range(-8, 330, 25):
            pine(c, x + rng.uniform(-5, 5), 224, rng.uniform(28, 52), darken(sky1, 0.46), False)
        c.path("M 0 222 Q 76 206 160 220 T 320 216 L 320 320 L 0 320 Z", mix(sky2, "#1d3229", 0.62))
        c.path("M 118 320 Q 150 268 160 238 Q 172 268 210 320 Z", lighten(mix(sky2, "#8b8a66", 0.5), 0.18), op=0.40)
        pine(c, 18, 300, 150, darken(sky1, 0.55), True)
        pine(c, 300, 304, 168, darken(sky1, 0.52), True)
        for x in range(20, 310, 22):
            c.line(x, 312 + rng.uniform(-3, 3), x + rng.uniform(-7, 7), 292, darken(sky2, 0.35), 2.2, 0.55)
    elif env == "mountain":
        c.circ(sun_x, 64, 32, "#ffe8b2", op=0.62)
        peak(c, 42, 232, 150, 148, mix(sky1, "#33404f", 0.4), "#e8e4d2")
        peak(c, 275, 236, 168, 172, mix(sky1, "#2c3948", 0.35), "#e8e4d2")
        peak(c, 158, 238, 190, 124, mix(sky1, "#3c4a58", 0.2), "#f0ead6")
        ridge(c, 236, 22, darken(sky1, 0.24), rng, 32)
        for x, y, s in ((58, 226, 1.0), (282, 220, 0.9)):
            pine(c, x, y, 52 * s, darken(sky1, 0.5), False)
        cloud_cluster(c, sun_x - 46, 96, 0.55, lighten(sky1, 0.28), 0.35)
        for _ in range(5):
            x, y = rng.uniform(30, 290), rng.uniform(205, 300)
            c.line(x, y, x + rng.uniform(14, 32), y - 2, lighten(sky2, 0.2), 1.4, 0.35)
    elif env == "cave":
        c.poly([(0, 0), (74, 0), (58, 52), (86, 112), (64, 172), (92, 242), (70, 320), (0, 320)], darken(sky0, 0.10))
        c.poly([(320, 0), (246, 0), (262, 52), (234, 112), (256, 172), (228, 242), (250, 320), (320, 320)], darken(sky0, 0.10))
        for x, w, h in ((20, 26, 54), (66, 18, 38), (118, 20, 48), (198, 24, 42), (252, 28, 62), (296, 18, 40)):
            c.poly([(x - w / 2, 0), (x + w / 2, 0), (x + rng.uniform(-4, 4), h)], darken(sky0, 0.02), darken(sky0, 0.35), 1.4)
        c.path("M 0 252 Q 80 236 160 250 T 320 246 L 320 320 L 0 320 Z", mix(sky0, "#161a24", 0.45))
        c.ell(160, 286, 120, 30, halo, op=0.16)
        for x, y, s, col, flip in ((34, 270, 1.25, accent, 1), (58, 282, 0.85, lighten(accent, 0.2), 1),
                                   (286, 268, 1.3, accent, -1), (260, 284, 0.82, lighten(accent, 0.25), -1)):
            crystal(c, x, y, s, col, flip)
        for _ in range(22):
            c.circ(rng.uniform(26, 294), rng.uniform(70, 230), rng.uniform(0.8, 2.0), lighten(accent, 0.55), op=rng.uniform(0.2, 0.55))
    elif env == "sea":
        c.circ(sun_x, 76, 34, "#ffe8b8", op=0.62)
        c.circ(sun_x, 76, 24, "#fff3cf", op=0.5)
        c.poly([(0, 184), (62, 166), (112, 184)], darken(sky1, 0.42), darken(sky1, 0.55), 1.4)
        c.poly([(224, 184), (272, 154), (320, 184)], darken(sky1, 0.42), darken(sky1, 0.55), 1.4)
        c.rect(0, 184, 320, 136, mix(sky1, sky2, 0.42))
        c.rect(0, 184, 320, 22, "#ffe8b8", op=0.18)
        for row in range(7):
            y = 194 + row * 17
            c.path(f"M -10 {y} Q 30 {y - 7} 70 {y} T 150 {y} T 230 {y} T 330 {y}", None, lighten(sky2, 0.35), 2.0 + row * 0.35, 0.35)
        for _ in range(12):
            x, y, r = rng.uniform(24, 296), rng.uniform(190, 304), rng.uniform(2, 5.5)
            c.circ(x, y, r, "none", lighten(sky2, 0.55), 1.4, 0.48)
        for x, y, s in ((46, 292, 0.8), (278, 300, 0.95)):
            c.ell(x, y, 54 * s, 16 * s, darken(sky2, 0.45), INK, 1.4, 0.8)
            c.ell(x - 8 * s, y - 6 * s, 30 * s, 9 * s, lighten(sky2, 0.15), op=0.25)
    elif env == "sky":
        for _ in range(34):
            x, y = rng.uniform(10, 310), rng.uniform(8, 190)
            c.star(x, y, rng.uniform(1.0, 2.6), "#fff2cf", op=rng.uniform(0.25, 0.75))
        moon_x = sun_x * 0.5 + 90
        c.circ(moon_x, 66, 38, "url(#halo)", op=0.8)
        c.circ(moon_x, 66, 28, "#f5e9c2", op=0.92)
        c.circ(moon_x + 12, 58, 25, sky0, op=0.9)
        cloud_cluster(c, 60, 220, 0.9, mix(sky2, "#d5d2cc", 0.55), 0.7)
        cloud_cluster(c, 262, 234, 1.0, mix(sky2, "#c9c4bc", 0.45), 0.6)
        cloud_cluster(c, 156, 282, 1.1, mix(sky1, "#a9b8ce", 0.5), 0.6)
        c.ell(160, 256, 88, 18, mix(sky2, "#7f8f7a", 0.5), darken(sky1, 0.3), 2.0)
        c.ell(152, 250, 56, 10, lighten(mix(sky2, "#7f8f7a", 0.4), 0.2), op=0.6)
        c.poly([(84, 262), (106, 306), (160, 318), (214, 304), (236, 262)], darken(sky1, 0.35), INK, 2.0)
        c.path("M 132 320 Q 148 288 138 268 M 184 320 Q 170 290 184 268", None, darken(sky1, 0.55), 2.6, 0.6)
        for x, y in ((58, 148), (80, 136), (248, 124)):
            c.path(f"M {x - 8} {y} Q {x} {y - 7} {x + 8} {y} Q {x} {y - 3} {x - 8} {y}", None, darken(sky2, 0.35), 1.8, 0.6)
    elif env == "desert":
        c.circ(sun_x, 108, 56, lighten(accent, 0.45), op=0.45)
        c.circ(sun_x, 108, 42, "#ffe2a2", op=0.9)
        for i, (base, col) in enumerate(((224, mix(sky1, "#c2814d", 0.55)), (246, mix(sky1, "#a86a3f", 0.62)), (272, mix(sky1, "#7b4c34", 0.65)))):
            c.path(f"M 0 {base} Q 80 {base - 30 - i * 7} 160 {base - 4} T 320 {base - 14 - i * 5} L 320 320 L 0 320 Z", col)
        for x, h in ((38, 112), (282, 92)):
            c.rect(x - 13, 232 - h, 26, h, "#6f5a49", 4, INK, 2.0)
            c.rect(x - 19, 232 - h - 8, 38, 12, "#84705c", 3, INK, 2.0)
            c.line(x - 4, 196, x + 5, 168, "#3f332b", 1.8, 0.7)
            c.line(x + 7, 214, x + 2, 196, "#3f332b", 1.6, 0.6)
        for _ in range(14):
            x, y = rng.uniform(20, 300), rng.uniform(190, 305)
            c.line(x, y, x + rng.uniform(8, 24), y - rng.uniform(1, 4), lighten(sky2, 0.3), 1.4, 0.35)
    elif env == "ruins":
        c.circ(sun_x, 68, 30, "#d9e3ea", op=0.35)
        stone = mix(sky1, "#737b80", 0.45)
        lime = darken(stone, 0.30)
        for x, top in ((20, 104), (276, 84)):
            c.rect(x, top, 34, 150, stone, 2, INK, 2.2)
            c.rect(x - 7, top - 10, 48, 13, lighten(stone, 0.1), 2, INK, 2.2)
            c.rect(x - 5, top + 142, 44, 12, lighten(stone, 0.06), 2, INK, 2.2)
            for yy in range(top + 24, top + 130, 28):
                c.line(x + 2, yy, x + 32, yy, lime, 1.4, 0.6)
            c.line(x + 12, top + 18, x + 22, top + 52, lime, 1.8, 0.6)
        c.path("M 46 100 Q 104 44 160 40 Q 216 44 274 98 L 274 114 Q 214 62 160 58 Q 106 62 46 116 Z", stone, INK, 2.2)
        c.path("M 50 112 Q 102 66 142 58 M 178 58 Q 222 68 270 114", None, darken(stone, 0.35), 1.8, 0.6)
        c.rect(0, 238, 320, 82, mix(stone, darken(sky1, 0.35), 0.55))
        for x in range(0, 330, 46):
            c.line(x, 238, x - 18, 320, lime, 1.6, 0.5)
        c.line(0, 264, 320, 264, lime, 1.4, 0.45)
        for x in (60, 256):
            c.path(f"M 0 0", None, None)
        for x, top in ((36, 126), (288, 108)):
            c.ell(x, top + 16, 20, 28, lighten(accent, 0.25), op=0.16)
            c.circ(x, top + 16, 7, "#ffd98a", op=0.75)
        for x, y in ((40, 90), (290, 70), (70, 208)):
            c.path(f"M {x} {y} Q {x + 16} {y + 22} {x + 8} {y + 44}", None, "#4f7a56", 2.4, 0.7)
            c.ell(x + 8, y + 20, 6, 3, "#6f9a62", op=0.75, rot=35)
            c.ell(x + 12, y + 34, 6, 3, "#6f9a62", op=0.75, rot=-25)
    elif env == "astral":
        for _ in range(46):
            x, y = rng.uniform(8, 312), rng.uniform(8, 312)
            c.star(x, y, rng.uniform(0.9, 3.0), "#fff2cf", op=rng.uniform(0.2, 0.8))
        for rot, rx, ry, col in ((24, 138, 46, accent), (-26, 124, 38, lighten(accent, 0.3))):
            c.raw(f'<g transform="rotate({rot} 160 152)"><ellipse cx="160" cy="152" rx="{rx}" ry="{ry}" fill="none" stroke="{col}" stroke-width="1.4" opacity=".35"/></g>')
        for x, y, r in ((58, 92, 13), (258, 206, 9), (250, 82, 6)):
            c.circ(x, y, r, mix(accent, "#b8b5e8", 0.45), INK, 1.6, 0.85)
            c.ell(x - r * 3, y - r * 3, r * 2.2, r * 0.55, "#fff3d0", op=0.5, rot=-24)
        for _ in range(4):
            x1, y1 = rng.uniform(24, 296), rng.uniform(30, 230)
            x2, y2 = x1 + rng.uniform(-46, 46), y1 + rng.uniform(-36, 36)
            c.line(x1, y1, x2, y2, lighten(accent, 0.5), 1.2, 0.28)
            c.circ(x1, y1, 2.0, "#fff3d0", op=0.8)
            c.circ(x2, y2, 1.6, "#fff3d0", op=0.7)
        c.ell(160, 266, 106, 22, mix(sky1, "#a696e0", 0.35), INK, 2.0)
        c.ell(160, 260, 86, 13, lighten(mix(sky1, "#b8a8ee", 0.45), 0.18), op=0.75)
        for i in range(9):
            x = 80 + i * 20
            c.star(x, 260, 4.0, lighten(accent, 0.45), op=0.65)
    elif env == "volcano":
        c.ell(160, 190, 150, 80, "#d9542b", op=0.16)
        c.poly([(0, 204), (44, 118), (88, 166), (134, 88), (176, 170), (222, 108), (270, 176), (320, 140), (320, 244), (0, 244)], darken(sky1, 0.22), darken(sky0, 0.2), 1.6)
        c.path("M 118 108 L 130 112 L 124 144 L 138 150 L 132 182 L 146 190", None, "#ff9b4a", 3.0, 0.7)
        c.path("M 222 122 L 214 142 L 226 150 L 216 176", None, "#ffb45a", 2.6, 0.65)
        c.rect(0, 244, 320, 76, mix(sky0, "#1d1116", 0.5))
        c.path("M 84 320 Q 128 286 148 264 Q 170 288 228 320 Z", "#e8662d", op=0.75)
        c.path("M 122 320 Q 150 294 160 278 Q 174 298 196 320 Z", "#ffd05a", op=0.55)
        c.path("M 0 296 L 56 280 L 96 302 L 128 282 M 198 286 L 234 302 L 282 282 L 320 298", None, "#ff9b4a", 2.6, 0.65)
        for x, h in ((26, 76), (296, 88), (70, 42), (252, 52)):
            c.poly([(x - 14, 250), (x, 250 - h), (x + 15, 250)], darken(sky0, 0.15), darken(sky0, 0.4), 1.4)
        for _ in range(26):
            x, y = rng.uniform(16, 304), rng.uniform(18, 250)
            c.circ(x, y, rng.uniform(1.0, 2.4), "#ffb45a" if rng.random() < 0.6 else "#ff7b45", op=rng.uniform(0.3, 0.85))
    else:  # swamp
        c.circ(sun_x, 70, 32, "#d8dcb4", op=0.35)
        for x, flip in ((26, 1), (294, -1)):
            c.path(f"M {x} 320 Q {x - 8 * flip} 250 {x + 8 * flip} 180 Q {x + 22 * flip} 120 {x - 4 * flip} 66", None, INK, 19)
            c.path(f"M {x} 320 Q {x - 8 * flip} 250 {x + 8 * flip} 180 Q {x + 22 * flip} 120 {x - 4 * flip} 66", None, darken(sky1, 0.5), 13)
            c.path(f"M {x + 6 * flip} 176 Q {x + 46 * flip} 154 {x + 58 * flip} 118", None, INK, 11)
            c.path(f"M {x + 6 * flip} 176 Q {x + 46 * flip} 154 {x + 58 * flip} 118", None, darken(sky1, 0.48), 6)
            for dx, r in ((30, 30), (62, 24), (44, 40)):
                c.ell(x + dx * flip, 92 + (dx % 3) * 12, r, r * 0.62, darken(sky1, 0.52), op=0.9)
            for dx in (16, 38, 54):
                c.path(f"M {x + dx * flip} 132 Q {x + (dx + 5) * flip} 168 {x + (dx - 6) * flip} 200", None, darken(sky1, 0.38), 2.2, 0.7)
        c.ell(160, 244, 190, 44, lighten(sky1, 0.25), op=0.22)
        c.ell(86, 268, 136, 28, lighten(sky2, 0.2), op=0.16)
        c.rect(0, 252, 320, 68, mix(sky1, darken(sky0, 0.2), 0.55), op=0.85)
        for row in range(4):
            y = 266 + row * 14
            c.path(f"M 0 {y} Q 56 {y - 5} 110 {y} T 220 {y} T 330 {y}", None, lighten(sky2, 0.25), 1.8, 0.32)
        for x in range(26, 310, 40):
            c.path(f"M {x} 300 Q {x - 5} 274 {x + 3} 254", None, "#6f8454", 2.2, 0.7)
            c.ell(x - 3, 282, 3, 9, "#7c935e", op=0.7, rot=-18)
        for _ in range(9):
            c.ell(rng.uniform(26, 294), rng.uniform(196, 244), rng.uniform(34, 62), rng.uniform(8, 16), "#c4d2b2", op=0.10)


def draw_particles(c, env, pal, rng):
    """Foreground motes and sparkles that give depth around the subject."""
    accent = pal["accent"]
    gold = GOLD
    count = 16 if env in ("astral", "sky", "volcano", "swamp") else 12
    for index in range(count):
        side = rng.choice((-1, 1))
        x = 160 + side * rng.uniform(62, 142)
        if not 12 <= x <= 308:
            x = 160 - side * rng.uniform(62, 142)
        y = rng.uniform(38, 276)
        if env == "sea":
            c.circ(x, y, rng.uniform(2.0, 5.0), "none", lighten(accent, 0.45), 1.4, 0.5)
        elif env == "forest":
            if index % 2 == 0:
                c.ell(x, y, rng.uniform(4, 7), rng.uniform(1.8, 3.2), mix(accent, gold, 0.4), op=0.7, rot=rng.uniform(-50, 50))
            else:
                c.circ(x, y, rng.uniform(1.2, 2.4), lighten(accent, 0.6), op=0.8)
        elif env in ("volcano",):
            c.circ(x, y, rng.uniform(1.2, 2.8), rng.choice(("#ffb45a", "#ff7b45", gold)), op=rng.uniform(0.4, 0.9))
        elif env in ("swamp",):
            c.circ(x, y, rng.uniform(2.0, 3.5), "url(#halo)", op=0.7)
            c.circ(x, y, rng.uniform(0.9, 1.7), "#f3e39a", op=0.85)
        elif env == "mountain" and index % 3 == 0:
            c.circ(x, y, rng.uniform(1.3, 2.6), "#fff5dc", op=0.7)
        elif env == "cave":
            c.star(x, y, rng.uniform(2.5, 5.0), gold, op=rng.uniform(0.35, 0.75), rot=rng.uniform(-15, 15))
        else:
            if index % 2 == 0:
                c.star(x, y, rng.uniform(3.0, 6.0), rng.choice((gold, lighten(accent, 0.5), CREAM)), op=rng.uniform(0.5, 0.9), rot=rng.uniform(-12, 12))
            else:
                c.circ(x, y, rng.uniform(1.2, 2.4), lighten(accent, 0.55), op=rng.uniform(0.45, 0.85))


def finish(c, env):
    """Floor shade and edge vignette added after the subject."""
    c.rect(0, 218, 320, 102, "url(#fade)")
    if env in ("sea", "sky"):
        c.rect(0, 250, 320, 70, "url(#fade)", op=0.6)
    c.rect(0, 0, 320, 320, "url(#vig)")


def item_aura(c, pal, rng, strong=False):
    accent = pal["accent"]
    halo = lighten(accent, 0.4)
    c.circ(160, 158, 116, "url(#halo)", op=0.85 if strong else 0.55)
    c.circ(160, 158, 92, "none", halo, 1.6, 0.28)
    for index in range(12):
        angle = math.radians(index * 30 + rng.uniform(-6, 6))
        inner = 78 if index % 2 == 0 else 92
        outer = 140 if index % 2 == 0 else 124
        c.line(160 + math.cos(angle) * inner, 158 + math.sin(angle) * inner,
               160 + math.cos(angle) * outer, 158 + math.sin(angle) * outer,
               halo, 2.0, 0.22)
    c.ell(160, 274, 74, 15, "#05070c", op=0.34)
