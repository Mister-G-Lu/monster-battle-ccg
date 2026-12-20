"""Draw the battle forest-clearing backdrop as an SVG.

The battle screen keeps only the living light (shafts, fireflies) in code;
this script paints the illustrated clearing once so the scene matches the
Shadow Road title landscape instead of flat shapes.
"""
from pathlib import Path
import math
import random

r = random.Random(4177)
W, H = 1600, 900
parts = []


def add(s):
    parts.append(s)


def poly(points, fill, opacity=1.0, stroke=None, sw=0.0):
    pts = " ".join(f"{x:.1f},{y:.1f}" for x, y in points)
    s = f'<polygon points="{pts}" fill="{fill}"'
    if opacity < 0.999:
        s += f' opacity="{opacity:.3f}"'
    if stroke:
        s += f' stroke="{stroke}" stroke-width="{sw:.1f}" stroke-linejoin="round" stroke-linecap="round"'
    add(s + "/>")


def path(d, fill="none", opacity=1.0, stroke=None, sw=0.0, cap="round", join="round"):
    s = f'<path d="{d}" fill="{fill}"'
    if opacity < 0.999:
        s += f' opacity="{opacity:.3f}"'
    if stroke:
        s += f' stroke="{stroke}" stroke-width="{sw:.1f}" stroke-linecap="{cap}" stroke-linejoin="{join}"'
    add(s + "/>")


def circle(x, y, rad, fill, opacity=1.0, stroke=None, sw=0.0):
    s = f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{rad:.1f}" fill="{fill}"'
    if opacity < 0.999:
        s += f' opacity="{opacity:.3f}"'
    if stroke:
        s += f' stroke="{stroke}" stroke-width="{sw:.1f}"'
    add(s + "/>")


def ellipse(x, y, rx, ry, fill, opacity=1.0, stroke=None, sw=0.0):
    s = f'<ellipse cx="{x:.1f}" cy="{y:.1f}" rx="{rx:.1f}" ry="{ry:.1f}" fill="{fill}"'
    if opacity < 0.999:
        s += f' opacity="{opacity:.3f}"'
    if stroke:
        s += f' stroke="{stroke}" stroke-width="{sw:.1f}"'
    add(s + "/>")


def rect(x, y, w, h, fill, opacity=1.0, rx=0):
    s = f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" fill="{fill}"'
    if rx:
        s += f' rx="{rx:.1f}"'
    if opacity < 0.999:
        s += f' opacity="{opacity:.3f}"'
    add(s + "/>")


def leaf(x, y, angle, length, width, fill, opacity=1.0, stroke=None, sw=0.0):
    """A pointed leaf polygon starting at (x, y) and pointing along angle."""
    ax, ay = math.cos(angle), math.sin(angle)
    nx, ny = -ay, ax
    upper = []
    lower = []
    for t, w in [(0.0, 0.0), (0.2, 0.75), (0.48, 1.0), (0.78, 0.62), (1.0, 0.0)]:
        bx, by = x + ax * length * t, y + ay * length * t
        upper.append((bx + nx * width * w * 0.5, by + ny * width * w * 0.5))
        lower.append((bx - nx * width * w * 0.5, by - ny * width * w * 0.5))
    poly(upper + lower[::-1], fill, opacity, stroke, sw)


def quad(p0, p1, p2, t):
    u = 1.0 - t
    return (
        u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0],
        u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1],
    )


# --------------------------------------------------------------------- defs
add(f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">
<defs>
<linearGradient id="sky" x2="0" y2="1"><stop stop-color="#071220"/><stop offset=".34" stop-color="#102a34"/><stop offset=".56" stop-color="#214744"/><stop offset=".74" stop-color="#4c6d5a"/><stop offset=".88" stop-color="#8a9a6c"/></linearGradient>
<radialGradient id="sunGlow"><stop stop-color="#fff2c0" stop-opacity=".85"/><stop offset=".28" stop-color="#ffe6a6" stop-opacity=".45"/><stop offset=".58" stop-color="#a9d2a4" stop-opacity=".16"/><stop offset="1" stop-color="#a9d2a4" stop-opacity="0"/></radialGradient>
<radialGradient id="sunCore" cx=".42" cy=".38" r=".7"><stop stop-color="#fffbe8"/><stop offset=".55" stop-color="#f8eab4"/><stop offset="1" stop-color="#dcc282"/></radialGradient>
<linearGradient id="ridgeFar" x2="0" y2="1"><stop stop-color="#416663"/><stop offset="1" stop-color="#213f41"/></linearGradient>
<linearGradient id="ridgeMid" x2="0" y2="1"><stop stop-color="#2c4d4a"/><stop offset="1" stop-color="#153030"/></linearGradient>
<linearGradient id="ground" x2="0" y2="1"><stop stop-color="#3a6247"/><stop offset=".28" stop-color="#28503a"/><stop offset=".62" stop-color="#163226"/><stop offset="1" stop-color="#091a16"/></linearGradient>
<linearGradient id="path" x2="0" y2="1"><stop stop-color="#a99f7c"/><stop offset=".4" stop-color="#7d765e"/><stop offset="1" stop-color="#3d463c"/></linearGradient>
<linearGradient id="trunkL" x2="1" y2="0"><stop stop-color="#0a1616"/><stop offset=".45" stop-color="#213a31"/><stop offset=".8" stop-color="#3d5946"/><stop offset="1" stop-color="#172a25"/></linearGradient>
<linearGradient id="trunkR" x2="1" y2="0"><stop stop-color="#172a25"/><stop offset=".2" stop-color="#3d5946"/><stop offset=".55" stop-color="#213a31"/><stop offset="1" stop-color="#0a1616"/></linearGradient>
<radialGradient id="leafDark" cx=".4" cy=".3" r=".8"><stop stop-color="#33604a"/><stop offset=".55" stop-color="#1c3f35"/><stop offset="1" stop-color="#0c2421"/></radialGradient>
<radialGradient id="leafMid" cx=".4" cy=".3" r=".8"><stop stop-color="#4b7d5c"/><stop offset=".55" stop-color="#275044"/><stop offset="1" stop-color="#122f29"/></radialGradient>
<radialGradient id="leafLit" cx=".38" cy=".28" r=".8"><stop stop-color="#a8cf86"/><stop offset=".42" stop-color="#5d9168"/><stop offset="1" stop-color="#224b3e"/></radialGradient>
<radialGradient id="glade"><stop stop-color="#e2edb0" stop-opacity=".42"/><stop offset=".42" stop-color="#89b87c" stop-opacity=".22"/><stop offset="1" stop-color="#89b87c" stop-opacity="0"/></radialGradient>
<linearGradient id="mist" x2="0" y2="1"><stop stop-color="#d7e8c0" stop-opacity="0"/><stop offset=".5" stop-color="#d7e8c0" stop-opacity=".24"/><stop offset="1" stop-color="#d7e8c0" stop-opacity="0"/></linearGradient>
<linearGradient id="topShade" x2="0" y2="1"><stop stop-color="#030b12" stop-opacity=".86"/><stop offset=".55" stop-color="#030b12" stop-opacity=".4"/><stop offset="1" stop-color="#030b12" stop-opacity="0"/></linearGradient>
<linearGradient id="bottomShade" x2="0" y2="1"><stop stop-color="#04100e" stop-opacity="0"/><stop offset=".42" stop-color="#04100e" stop-opacity=".34"/><stop offset="1" stop-color="#020b0b" stop-opacity=".86"/></linearGradient>
<linearGradient id="sideShadeL" x2="1" y2="0"><stop stop-color="#020a0d" stop-opacity=".58"/><stop offset="1" stop-color="#020a0d" stop-opacity="0"/></linearGradient>
<linearGradient id="sideShadeR" x2="1" y2="0"><stop stop-color="#020a0d" stop-opacity="0"/><stop offset="1" stop-color="#020a0d" stop-opacity=".58"/></linearGradient>
<radialGradient id="capGlow"><stop stop-color="#8ff0d0" stop-opacity=".55"/><stop offset="1" stop-color="#8ff0d0" stop-opacity="0"/></radialGradient>
<linearGradient id="beam" x2="0" y2="1"><stop stop-color="#fff0c2" stop-opacity=".22"/><stop offset=".55" stop-color="#ffe7a8" stop-opacity=".10"/><stop offset="1" stop-color="#ffe7a8" stop-opacity="0"/></linearGradient>
<linearGradient id="beamCool" x2="0" y2="1"><stop stop-color="#d9f2d0" stop-opacity=".14"/><stop offset=".6" stop-color="#b9e0bd" stop-opacity=".06"/><stop offset="1" stop-color="#b9e0bd" stop-opacity="0"/></linearGradient>
</defs>''')

# --------------------------------------------------------------------- sky
rect(0, 0, W, H, "url(#sky)")
for _ in range(130):
    x, y = r.uniform(0, W), r.uniform(0, 360)
    rad = r.uniform(0.5, 2.1)
    col = r.choice(["#e9eed3", "#fff0be", "#bcd7d6", "#d6e6c4"])
    circle(x, y, rad, col, r.uniform(0.16, 0.72))


def sparkle(x, y, size, opacity):
    path(
        f"M {x:.1f} {y - size:.1f} L {x + size * 0.22:.1f} {y - size * 0.22:.1f} L {x + size:.1f} {y:.1f} "
        f"L {x + size * 0.22:.1f} {y + size * 0.22:.1f} L {x:.1f} {y + size:.1f} "
        f"L {x - size * 0.22:.1f} {y + size * 0.22:.1f} L {x - size:.1f} {y:.1f} "
        f"L {x - size * 0.22:.1f} {y - size * 0.22:.1f} Z",
        "#fff5cf",
        opacity,
    )


for _ in range(14):
    sparkle(r.uniform(40, W - 40), r.uniform(20, 300), r.uniform(3, 6.5), r.uniform(0.45, 0.9))

# Moon halo behind the canopy opening.
ellipse(800, 198, 520, 350, "url(#sunGlow)")
ellipse(800, 198, 250, 195, "url(#sunGlow)", 0.85)
circle(800, 192, 86, "url(#sunCore)")
circle(800, 192, 86, "none", 0.55, "#fff7d6", 2.0)
circle(776, 172, 12, "#caa964", 0.28)
circle(824, 214, 17, "#caa964", 0.22)
circle(792, 232, 8, "#caa964", 0.22)
circle(838, 168, 6, "#caa964", 0.24)

# Soft anime cloud ribbons.
for cx, cy, width, alpha in [(300, 118, 320, 0.42), (1230, 86, 280, 0.36), (1100, 206, 210, 0.3)]:
    col = "#3d6263"
    ellipse(cx, cy, width * 0.5, 22, col, alpha)
    ellipse(cx - width * 0.18, cy - 12, width * 0.26, 24, col, alpha * 0.9)
    ellipse(cx + width * 0.2, cy - 16, width * 0.2, 20, col, alpha * 0.8)
    ellipse(cx - width * 0.08, cy - 18, width * 0.3, 12, "#a9c6a6", alpha * 0.5)
for bx, by, s in [(640, 132, 7), (664, 122, 6), (1210, 150, 7), (1232, 142, 5), (600, 238, 5)]:
    path(f"M {bx - s} {by} Q {bx - s * 0.4} {by - s * 0.8} {bx} {by} Q {bx + s * 0.4} {by - s * 0.8} {bx + s} {by}", "none", 0.6, "#0c2028", 1.8)

# --------------------------------------------------------------- far ridges
far_pts = [(0, 470)]
for x in range(0, W + 1, 40):
    y = 388 - 62 * math.sin(x * 0.0041 + 0.5) - 28 * math.sin(x * 0.011 + 1.8) - r.uniform(0, 26)
    far_pts.append((x, y))
far_pts += [(W, 520), (0, 520)]
poly(far_pts, "url(#ridgeFar)", 0.92)
rect(0, 330, W, 130, "url(#mist)", 0.85)

mid_pts = [(0, 500)]
for x in range(0, W + 1, 40):
    y = 428 - 42 * math.sin(x * 0.0052 + 2.1) - 20 * math.sin(x * 0.014 + 0.3) - r.uniform(0, 18)
    mid_pts.append((x, y))
mid_pts += [(W, 560), (0, 560)]
poly(mid_pts, "url(#ridgeMid)", 0.96)
# Lit ridge edges facing the moon.
for i in range(0, len(mid_pts) - 3, 4):
    x, y = mid_pts[i + 1]
    if abs(x - 800) < 470:
        path(f"M {x} {y + 4} Q {x + 26} {y - 14} {x + 52} {y + 2}", "none", 0.22, "#9dc28d", 2.2)
rect(0, 392, W, 120, "url(#mist)", 0.8)


# --------------------------------------------------------------------- pines
def pine(x, base_y, height, width_factor=0.36, color="#143330", rim="#5c8b6d", detail=True, tiers=6, outline=None, outline_w=0.0, rim_side=0, rim_opacity=0.3):
    w = height * width_factor
    tw = max(1.6, w * 0.1)
    poly(
        [(x - tw, base_y), (x + tw, base_y), (x + tw * 0.42, base_y - height * 0.86), (x - tw * 0.42, base_y - height * 0.86)],
        "#10231f",
    )
    if rim_side == 0:
        rim_side = -1 if x < W * 0.5 else 1
    for k in range(tiers):
        t = k / float(tiers)
        top = base_y - height + t * height * 0.78
        width = w * (0.16 + t * 0.98)
        tier_h = height * (0.25 + t * 0.05)
        bottom = top + tier_h
        pts = [
            (x, top - height * 0.05),
            (x + rim_side * width * 0.28, top + tier_h * 0.24),
            (x + rim_side * width * 0.78, bottom - tier_h * 0.22),
            (x + rim_side * width, bottom),
            (x + rim_side * width * 0.55, bottom - tier_h * 0.12),
            (x + rim_side * width * 0.24, bottom + tier_h * 0.06),
            (x, bottom - tier_h * 0.03),
            (x - rim_side * width * 0.26, bottom + tier_h * 0.08),
            (x - rim_side * width * 0.58, bottom - tier_h * 0.10),
            (x - rim_side * width, bottom),
            (x - rim_side * width * 0.74, bottom - tier_h * 0.26),
            (x - rim_side * width * 0.30, top + tier_h * 0.22),
        ]
        poly(pts, color, stroke=outline, sw=outline_w)
        if detail:
            lit = [
                (x, top - height * 0.035),
                (x + rim_side * width * 0.26, top + tier_h * 0.28),
                (x + rim_side * width * 0.72, bottom - tier_h * 0.24),
                (x + rim_side * width * 0.9, bottom - tier_h * 0.06),
                (x + rim_side * width * 0.5, bottom - tier_h * 0.2),
                (x + rim_side * width * 0.2, top + tier_h * 0.42),
            ]
            poly(lit, rim, rim_opacity)


# Far hazy pine wall along the horizon.
x = -20.0
while x < W + 30:
    pine(
        x,
        470 + r.uniform(-12, 16),
        r.uniform(58, 138),
        width_factor=r.uniform(0.34, 0.44),
        color="#1b3c3b",
        rim="#4f7d68",
        detail=False,
        tiers=4,
        rim_opacity=0.24,
    )
    x += r.uniform(26, 42)
# Mid pine rows, with a brighter gap for the clearing in the middle.
x = -40.0
while x < W + 60:
    if not 610 < x < 1000:
        pine(
            x,
            512 + r.uniform(-14, 18),
            r.uniform(150, 290),
            width_factor=r.uniform(0.33, 0.42),
            color="#143130",
            rim="#62926f",
            detail=True,
            tiers=6,
            outline="#0b2221",
            outline_w=1.6,
            rim_opacity=0.3,
        )
    x += r.uniform(50, 74)
# Side mid-ground pines behind the arena frames.
for side in [-1, 1]:
    for i in range(3):
        px = 800 + side * (455 + i * 105 + r.uniform(-14, 14))
        pine(
            px,
            585 + r.uniform(-8, 22),
            r.uniform(260, 390),
            width_factor=r.uniform(0.32, 0.4),
            color="#0f2a28",
            rim="#5f8f6c",
            detail=True,
            tiers=6,
            outline="#081b1a",
            outline_w=2.0,
            rim_side=-side,
            rim_opacity=0.34,
        )

# ------------------------------------------------------------------- ground
path(
    "M 0 472 C 190 448 400 466 610 456 C 770 448 950 462 1120 452 "
    "C 1300 442 1470 468 1600 450 L 1600 900 L 0 900 Z",
    "url(#ground)",
)
# Low mist where the treeline meets the clearing, so the ground melts in.
for mx, my, mrx, mry, ma in [
    (250, 478, 260, 22, 0.12), (560, 470, 220, 16, 0.13), (800, 468, 240, 14, 0.09),
    (1050, 470, 230, 16, 0.13), (1360, 478, 250, 22, 0.12), (700, 486, 300, 20, 0.07),
    (930, 492, 280, 18, 0.06),
]:
    ellipse(mx, my, mrx, mry, "#c6dfb4", ma)
# Soft moonlit glade in the centre.
ellipse(800, 588, 660, 185, "url(#glade)")
for _ in range(26):
    ex, ey = r.uniform(80, W - 80), r.uniform(560, 870)
    col = r.choice(["#7fae72", "#0d2620", "#4c7d55"])
    ellipse(ex, ey, r.uniform(70, 180), r.uniform(14, 32), col, r.uniform(0.06, 0.13))

# Winding dirt path from the glade to the hand at the bottom.
path(
    "M 758 462 C 748 500 758 540 742 590 C 718 662 696 742 648 900 L 1010 900 "
    "C 962 768 934 688 882 604 C 852 552 842 504 852 462 Z",
    "url(#path)",
    0.95,
    "#1f352b",
    3.0,
)
path(
    "M 782 468 C 774 508 780 548 764 600 C 742 668 720 756 686 898 L 944 898 "
    "C 902 764 876 678 836 604 C 812 552 806 510 812 468 Z",
    "#b3a986",
    0.35,
)
for _ in range(26):
    t = r.uniform(0.05, 0.95)
    py = 468 + t * 420
    half = 26 + t * 120
    px = 800 + r.uniform(-half, half)
    rx = r.uniform(3, 12) * (0.6 + t)
    ellipse(px, py + 3, rx * 1.25, rx * 0.55, "#2c392f", 0.5)
    ellipse(px, py, rx, rx * 0.45, r.choice(["#c3b791", "#8f8a70", "#d6c9a0"]), 0.55)

# Soft god-rays fanning down from the moon gap across the glade.
for bx, bw, reach, bend, grad in [
    (742, 52, 520, -70, "url(#beam)"),
    (786, 74, 600, 26, "url(#beam)"),
    (824, 46, 560, 96, "url(#beam)"),
    (868, 60, 500, 150, "url(#beamCool)"),
    (706, 36, 430, -140, "url(#beamCool)"),
]:
    poly([(bx, 286), (bx + bw, 286), (bx + bw * 1.9 + bend, 286 + reach), (bx - bw * 0.5 + bend, 286 + reach)], grad, 0.9)
# Drifting motes of light in the air above the clearing.
for _ in range(26):
    gx, gy = r.uniform(320, W - 320), r.uniform(360, 720)
    gr = r.uniform(6, 16)
    circle(gx, gy, gr, "#fff0b8", 0.05)
    circle(gx, gy, gr * 0.42, "#ffe8a0", r.uniform(0.18, 0.42))
    circle(gx, gy, max(1.2, gr * 0.18), "#fff8dc", r.uniform(0.5, 0.85))


# ------------------------------------------------------------ grass helpers
def blade(x, y, height, lean, width, fill, opacity=1.0):
    d = (
        f"M {x - width * 0.5:.1f} {y:.1f} "
        f"Q {x - width * 0.5 + lean * 0.25:.1f} {y - height * 0.55:.1f} {x + lean:.1f} {y - height:.1f} "
        f"Q {x + width * 0.5 + lean * 0.35:.1f} {y - height * 0.5:.1f} {x + width * 0.5:.1f} {y:.1f} Z"
    )
    path(d, fill, opacity)


def tuft(x, y, scale, base="#1a4433", mid="#2e6346", light="#6ea36a", count=5, dark=None):
    half = (count - 1) / 2.0
    for i in range(count):
        t = i - half
        height = scale * (24 + 11 * (1 - abs(t) / max(1.0, half)) + r.uniform(-4, 5))
        lean = t * scale * 9.5 + r.uniform(-3.5, 3.5)
        width = scale * r.uniform(4.4, 6.8)
        color = dark if dark is not None and i == 0 else (base if i % 2 == 0 else mid)
        blade(x + t * scale * 4.2, y, height, lean, width, color)
        if i == int(half) or i % 3 == 0:
            blade(x + t * scale * 4.2 + lean * 0.22, y - 1.5, height * 0.8, lean * 0.7, width * 0.42, light, 0.85)


def flower(x, y, s, petal, center="#f7d67c", stem="#2c5a43"):
    fy = y - s * 3.6
    path(f"M {x:.1f} {y:.1f} Q {x + s * 1.2:.1f} {y - s * 2.0:.1f} {x:.1f} {fy:.1f}", "none", 0.9, stem, max(1.0, s * 0.75))
    for k in range(5):
        a = k * math.tau / 5.0 + 0.3
        circle(x + math.cos(a) * s * 1.25, fy + math.sin(a) * s * 1.25, s * 1.0, petal, 0.96)
    circle(x, fy, s * 0.72, center, 0.98)


def fern(x, y, side, scale, stem="#356a4c", leaf_col="#4d8258", light="#86b674"):
    tip = (x + side * scale * 60, y - scale * 78)
    ctrl = (x + side * scale * 16, y - scale * 58)
    path(f"M {x:.1f} {y:.1f} Q {ctrl[0]:.1f} {ctrl[1]:.1f} {tip[0]:.1f} {tip[1]:.1f}", "none", 0.95, stem, max(1.6, scale * 3.0))
    for i in range(8):
        t = 0.14 + i * 0.105
        px, py = quad((x, y), ctrl, tip, t)
        nx, ny = quad((x, y), ctrl, tip, min(1.0, t + 0.02))
        ang = math.atan2(ny - py, nx - px)
        length = scale * (34 - i * 2.6)
        width = scale * 9.5
        for turn in [-1, 1]:
            leaf(px, py, ang + turn * 1.08, length, width, leaf_col if i % 2 == 0 else light, 0.95)


def rock(x, y, w, h, seed):
    rr = random.Random(seed)
    pts = [
        (x - w * 0.5, y),
        (x - w * 0.43 + rr.uniform(-4, 4), y - h * 0.55),
        (x - w * 0.12, y - h),
        (x + w * 0.22, y - h * 0.92),
        (x + w * 0.48, y - h * 0.5),
        (x + w * 0.5, y),
    ]
    poly(pts, "#46584f", stroke="#1e312d", sw=2.0)
    poly(
        [(x - w * 0.43, y - h * 0.55), (x - w * 0.12, y - h), (x + w * 0.22, y - h * 0.92), (x + w * 0.05, y - h * 0.6), (x - w * 0.2, y - h * 0.48)],
        "#8ea190",
        0.42,
    )
    ellipse(x - w * 0.08, y - h * 0.97, w * 0.24, h * 0.16, "#5c8b4e", 0.82)
    ellipse(x + w * 0.26, y - h * 0.7, w * 0.15, h * 0.18, "#6a9d58", 0.6)


def mushroom(x, y, s, cap="#74d6bb", rim="#dbfff1", stem="#e8e1c5"):
    circle(x, y - s * 2.0, s * 5.2, "url(#capGlow)", 0.65)
    path(f"M {x:.1f} {y:.1f} Q {x - s * 0.5:.1f} {y - s * 1.2:.1f} {x:.1f} {y - s * 2.0:.1f} Q {x + s * 0.5:.1f} {y - s * 1.2:.1f} {x:.1f} {y:.1f} Z", stem)
    path(
        f"M {x - s * 1.7:.1f} {y - s * 1.95:.1f} Q {x:.1f} {y - s * 3.7:.1f} {x + s * 1.7:.1f} {y - s * 1.95:.1f} "
        f"Q {x:.1f} {y - s * 1.6:.1f} {x - s * 1.7:.1f} {y - s * 1.95:.1f} Z",
        cap,
        stroke="#1d4a42",
        sw=1.2,
    )
    path(f"M {x - s * 1.2:.1f} {y - s * 2.15:.1f} Q {x - s * 0.2:.1f} {y - s * 3.15:.1f} {x + s * 0.85:.1f} {y - s * 2.55:.1f}", "none", 0.8, rim, max(1.1, s * 0.32))
    circle(x - s * 0.55, y - s * 2.35, s * 0.22, rim, 0.9)
    circle(x + s * 0.5, y - s * 2.2, s * 0.16, rim, 0.8)


# Grass across side margins and lower corners, plus glade scatter.
for _ in range(64):
    x = r.choice([r.uniform(0, 210), r.uniform(W - 210, W), r.uniform(0, 360), r.uniform(W - 360, W)])
    y = r.uniform(560, 898)
    s = r.uniform(0.7, 1.45) * (1.0 + (y - 560) / 900)
    tuft(x, y, s, base=r.choice(["#173e30", "#1b4433", "#143a2d"]), mid=r.choice(["#2b5f45", "#2f6648"]), light="#6ea36a")
for _ in range(30):
    x = r.uniform(240, W - 240)
    y = r.uniform(520, 890)
    s = r.uniform(0.45, 0.95)
    tuft(x, y, s, base="#1d4736", mid="#2f6648", light="#79ad70", count=4)

# Path-edge grass tufts.
for _ in range(34):
    t = r.uniform(0.0, 1.0)
    py = 478 + t * 415
    half = 34 + t * 128
    side = r.choice([-1, 1])
    px = 800 + side * (half + r.uniform(-8, 16))
    tuft(px, py, r.uniform(0.5, 0.95), base="#1b4534", mid="#2d6146", light="#74a96c", count=4)

# Ferns and flowers along the side banks.
for side in [-1, 1]:
    edge = 800 + side * 790
    for i, y in enumerate([640, 730, 815, 880]):
        fern(edge - side * (40 + i * 14), y, -side, 0.95 + i * 0.12, stem="#33684b", leaf_col="#4b8058", light="#89ba76")
    for i in range(3):
        fx = 800 + side * (600 - i * 32)
        fy = 640 + i * 74
        for _ in range(3):
            flower(
                fx + r.uniform(-34, 34),
                fy + r.uniform(-18, 18),
                r.uniform(2.6, 4.0),
                r.choice(["#a9cdf0", "#f5e6b0", "#eaa9a4", "#cdb8f2"]),
            )
# Bottom corner flower beds.
for _ in range(24):
    side = r.choice([-1, 1])
    fx = r.uniform(30, 330) if side < 0 else r.uniform(W - 330, W - 30)
    fy = r.uniform(790, 892)
    flower(fx, fy, r.uniform(2.8, 4.4), r.choice(["#a9cdf0", "#f5e6b0", "#eaa9a4", "#cdb8f2", "#fff0c4"]))

# Rocks and glowing mushrooms.
rock(176, 772, 92, 54, 11)
rock(1420, 748, 78, 46, 21)
rock(270, 862, 64, 36, 31)
rock(1345, 868, 70, 40, 41)
rock(110, 690, 48, 28, 51)
rock(1498, 660, 52, 30, 61)
rock(690, 884, 44, 24, 71)
for mx, my, ms in [(214, 786, 9.5), (232, 800, 6.0), (1388, 772, 8.5), (1368, 786, 5.5), (300, 872, 6.5), (1310, 882, 7.5)]:
    mushroom(mx, my, ms)


# ------------------------------------------------------------- framing trees
def canopy(cx, cy, rx, ry, seed, fills=("url(#leafDark)", "url(#leafMid)", "url(#leafLit)"), rim="#b9dd94"):
    rr = random.Random(seed)
    ellipse(cx, cy, rx, ry, fills[0])
    lobes = 10
    for i in range(lobes):
        a = rr.uniform(0, math.tau)
        d = rr.uniform(0.25, 0.72)
        lx = cx + math.cos(a) * rx * d
        ly = cy + math.sin(a) * ry * d
        lr = min(rx, ry) * rr.uniform(0.32, 0.48)
        circle(lx, ly, lr, fills[1] if i % 3 else fills[0], 0.95)
    for i in range(7):
        a = rr.uniform(math.pi * 1.05, math.pi * 1.95)
        d = rr.uniform(0.3, 0.68)
        lx = cx + math.cos(a) * rx * d
        ly = cy + math.sin(a) * ry * d
        lr = min(rx, ry) * rr.uniform(0.22, 0.38)
        circle(lx, ly, lr, fills[2], rr.uniform(0.72, 0.95))
    for i in range(6):
        a = rr.uniform(math.pi * 1.08, math.pi * 1.92)
        lx = cx + math.cos(a) * rx * 0.86 + rr.uniform(-rx * 0.2, rx * 0.2)
        ly = cy + math.sin(a) * ry * 0.86 + rr.uniform(-ry * 0.12, ry * 0.16)
        ellipse(lx, ly, rx * rr.uniform(0.12, 0.2), ry * rr.uniform(0.05, 0.09), rim, rr.uniform(0.35, 0.6))
    # Pointed leaves breaking the silhouette.
    for i in range(12):
        a = rr.uniform(0, math.tau)
        lx = cx + math.cos(a) * rx * rr.uniform(0.78, 1.02)
        ly = cy + math.sin(a) * ry * rr.uniform(0.78, 1.02)
        leaf(lx, ly, a + rr.uniform(-0.4, 0.4), min(rx, ry) * rr.uniform(0.34, 0.5), min(rx, ry) * rr.uniform(0.18, 0.26), fills[0] if i % 2 else fills[1])


def big_tree(side):
    """Foreground trunk, roots, branches and canopy on one side."""
    grad = "url(#trunkL)" if side < 0 else "url(#trunkR)"
    if side < 0:
        trunk_d = (
            "M 20 900 C 46 776 40 630 64 494 C 84 374 46 170 12 -20 "
            "L 82 -20 C 104 160 138 332 128 492 C 140 640 160 772 186 900 Z"
        )
        roots = [
            [(36, 900), (118, 900), (212, 856), (168, 826), (104, 848), (58, 850)],
            [(120, 900), (186, 900), (270, 890), (214, 858), (152, 864)],
            [(4, 884), (-30, 862), (-40, 900), (30, 900)],
        ]
        branch_d = "M 98 272 C 168 218 248 176 348 150 C 300 194 214 244 108 322 Z"
        twig_d = "M 232 190 C 286 168 332 132 372 92 C 346 132 312 178 262 214 Z"
        branch_side = 1
    else:
        trunk_d = (
            "M 1580 900 C 1554 776 1560 630 1536 494 C 1516 374 1554 170 1588 -20 "
            "L 1518 -20 C 1496 160 1462 332 1472 492 C 1460 640 1440 772 1414 900 Z"
        )
        roots = [
            [(1564, 900), (1482, 900), (1388, 856), (1432, 826), (1496, 848), (1542, 850)],
            [(1480, 900), (1414, 900), (1330, 890), (1386, 858), (1448, 864)],
            [(1596, 884), (1630, 862), (1640, 900), (1570, 900)],
        ]
        branch_d = "M 1502 272 C 1432 218 1352 176 1252 150 C 1300 194 1386 244 1492 322 Z"
        twig_d = "M 1368 190 C 1314 168 1268 132 1228 92 C 1254 132 1288 178 1338 214 Z"
        branch_side = -1
    for root in roots:
        poly(root, grad, stroke="#071415", sw=2.2)
    path(trunk_d, grad, 1.0, "#071415", 3.0)
    # Bark ridges and lit inner edge.
    for i in range(11):
        bx = (48 if side < 0 else 1552) + r.uniform(-22, 22)
        by = 90 + i * 72
        length = r.uniform(46, 86)
        path(
            f"M {bx:.1f} {by:.1f} C {bx + side * -6:.1f} {by + length * 0.35:.1f} "
            f"{bx + side * 8:.1f} {by + length * 0.7:.1f} {bx + side * 2:.1f} {by + length:.1f}",
            "none",
            r.uniform(0.35, 0.6),
            "#0a1a19",
            r.uniform(2.5, 4.5),
        )
    edge_x = 122 if side < 0 else 1478
    path(
        f"M {edge_x} 470 C {edge_x + side * 10} 590 {edge_x + side * 26} 760 {edge_x + side * 50} 890",
        "none",
        0.32,
        "#8fbb7d",
        4.0,
    )
    path(branch_d, grad, 1.0, "#071415", 2.6)
    path(twig_d, grad, 0.95, "#071415", 2.0)
    # canopy clusters, bigger near the corner and tapering inward
    if side < 0:
        clusters = [
            (54, 42, 168, 124, 1),
            (196, 26, 128, 96, 2),
            (298, 96, 86, 70, 3),
            (368, 140, 52, 44, 4),
            (128, 152, 96, 74, 5),
        ]
        hanging = [(404, 176, 54), (340, 214, 44), (150, 250, 46)]
    else:
        clusters = [
            (1546, 46, 172, 128, 11),
            (1402, 24, 128, 96, 12),
            (1302, 100, 86, 70, 13),
            (1232, 144, 52, 44, 14),
            (1474, 156, 98, 76, 15),
        ]
        hanging = [(1198, 178, 54), (1262, 216, 44), (1452, 252, 46)]
    for cx, cy, rx, ry, seed in clusters:
        canopy(cx, cy, rx, ry, seed)
    for hx, hy, length in hanging:
        path(f"M {hx} {hy - length} Q {hx + r.uniform(-14, 14):.1f} {hy - length * 0.4:.1f} {hx + r.uniform(-10, 10):.1f} {hy:.1f}", "none", 0.8, "#36664d", 2.2)
        leaf(hx, hy, math.pi * 0.5 + r.uniform(-0.4, 0.4), length * 0.55, length * 0.26, "#4d805c", 0.95, "#102a25", 1.0)
        leaf(hx + 6, hy - length * 0.42, math.pi * 0.5 + r.uniform(-0.6, 0.6), length * 0.42, length * 0.22, "#6b9c6c", 0.95)
    # Low bushes at the roots.
    if side < 0:
        bush = [(140, 786, 92, 62, 21), (232, 826, 66, 46, 22), (72, 830, 70, 48, 23)]
    else:
        bush = [(1462, 786, 92, 62, 24), (1370, 826, 66, 46, 25), (1530, 830, 70, 48, 26)]
    for cx, cy, rx, ry, seed in bush:
        canopy(cx, cy, rx, ry, seed, fills=("url(#leafDark)", "url(#leafMid)", "url(#leafLit)"))
    # Tiny pale berries in the bushes.
    for _ in range(9):
        side_sign = side
        bx = (58 if side_sign < 0 else 1542) + r.uniform(-80, 80)
        by = r.uniform(752, 842)
        circle(bx, by, r.uniform(1.8, 3.2), r.choice(["#ffe6a3", "#ffd0c2", "#c9f5d8"]), 0.9)


big_tree(-1)
big_tree(1)

# Small drifting leaves in the clearing air.
for _ in range(16):
    lx, ly = r.uniform(180, W - 180), r.uniform(250, 720)
    leaf(lx, ly, r.uniform(0, math.tau), r.uniform(8, 16), r.uniform(4, 7), r.choice(["#7fb06c", "#c9d98c", "#4e8760"]), r.uniform(0.35, 0.6))

# --------------------------------------------------------------- vignettes
rect(0, 0, W, 210, "url(#topShade)")
rect(0, 520, W, 380, "url(#bottomShade)")
rect(0, 0, 190, H, "url(#sideShadeL)")
rect(W - 190, 0, 190, H, "url(#sideShadeR)")
add("</svg>")

out = Path(__file__).resolve().parents[2] / "art" / "forest_arena.svg"
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text("\n".join(parts), encoding="utf-8")
print(f"wrote {out} ({out.stat().st_size} bytes)")
