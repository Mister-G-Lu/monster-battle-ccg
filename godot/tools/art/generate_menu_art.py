"""Draw the original Shadow Road title landscape as an SVG."""
from pathlib import Path
import math
import random

r = random.Random(42)
parts = ['''<svg xmlns="http://www.w3.org/2000/svg" width="1600" height="900" viewBox="0 0 1600 900">
<defs>
<linearGradient id="sky" x2="0" y2="1"><stop stop-color="#101b2a"/><stop offset=".48" stop-color="#46605b"/><stop offset="1" stop-color="#142620"/></linearGradient>
<radialGradient id="halo"><stop stop-color="#e4d295" stop-opacity=".7"/><stop offset=".35" stop-color="#9abf9b" stop-opacity=".28"/><stop offset="1" stop-color="#7aaf98" stop-opacity="0"/></radialGradient>
<radialGradient id="portal"><stop stop-color="#c0f2c5"/><stop offset=".3" stop-color="#78c5ac"/><stop offset=".7" stop-color="#398777"/><stop offset="1" stop-color="#1c4c47"/></radialGradient>
<linearGradient id="shade"><stop stop-color="#0c171c" stop-opacity=".94"/><stop offset=".42" stop-color="#102023" stop-opacity=".72"/><stop offset=".72" stop-color="#102023" stop-opacity="0"/></linearGradient>
<linearGradient id="floor" x2="0" y2="1"><stop stop-color="#344c3c"/><stop offset="1" stop-color="#101d1d"/></linearGradient>
</defs>''']

def add(s):
    parts.append(s)

def poly(points, fill, opacity=1):
    p = ' '.join(f'{x:.1f},{y:.1f}' for x, y in points)
    add(f'<polygon points="{p}" fill="{fill}" opacity="{opacity:.3f}"/>')

def ellipse(x, y, rx, ry, fill, opacity=1):
    add(f'<ellipse cx="{x:.1f}" cy="{y:.1f}" rx="{rx:.1f}" ry="{ry:.1f}" fill="{fill}" opacity="{opacity:.3f}"/>')

add('<rect width="1600" height="900" fill="url(#sky)"/>')
ellipse(1150, 270, 420, 360, 'url(#halo)')
ellipse(1150, 224, 93, 93, '#c4c69c', .78)
ellipse(1135, 212, 78, 77, '#d8d5a7', .35)
for _ in range(150):
    x, y = r.uniform(0, 1600), r.uniform(0, 330)
    ellipse(x, y, r.uniform(.5, 2), r.uniform(.5, 1.8), '#e2d6a6', r.uniform(.15, .65))
for base, amplitude, color in [(345, 130, '#344c50'), (410, 115, '#294146'), (470, 95, '#243c3a')]:
    points = [(0, 650), (0, base)]
    points += [(x, base - r.uniform(.1, 1) * amplitude) for x in range(0, 1650, 65)]
    points += [(1600, 650)]
    poly(points, color)
    for x in range(40, 1600, 115):
        poly([(x, base - amplitude * .75), (x + 90, base + 55), (x + 25, base + 30)], '#8a9c83', .09)

def pine(x, y, h, color, detail):
    w = h * r.uniform(.22, .34)
    poly([(x - h*.025, y), (x + h*.023, y), (x + 2, y-h*.8), (x-2, y-h*.8)], color)
    for k in range(7):
        t = k / 7
        top = y - h + t*h*.83
        width = w * (.28 + t*.92)
        bottom = top + h*(.24 + t*.05)
        poly([(x, top-h*.07), (x-width*.45, top+h*.08), (x-width, bottom),
              (x-width*.44, bottom-h*.025), (x-width*.18, bottom+h*.025),
              (x+width*.28, bottom-h*.02), (x+width, bottom), (x+width*.38, top+h*.07)], color)
        if detail:
            poly([(x, top-h*.045), (x-width*.76, bottom-h*.025), (x-width*.15, bottom-h*.055)], '#799278', .18)

for x in range(-30, 1650, 23):
    pine(x, 510+r.uniform(-12, 18), r.uniform(55, 125), '#294139', False)
for x in range(-50, 1680, 48):
    if not 930 < x < 1370:
        pine(x, 590+r.uniform(-10, 22), r.uniform(150, 290), '#1c332b', True)
add('<path d="M0 553 Q400 500 780 560 T1600 525 V900 H0Z" fill="url(#floor)"/>')
poly([(1065,535),(1215,535),(1320,660),(1490,900),(740,900),(960,700)], '#59634d')
poly([(1093,540),(1185,540),(1260,675),(1395,900),(820,900),(1000,710)], '#73745a', .65)
for _ in range(310):
    y = r.uniform(555, 900)
    t = (y-535)/365
    x = r.uniform(1070-300*t, 1210+280*t)
    length = r.uniform(2, 18) * (.4+t)
    poly([(x,y),(x+length,y-2*t),(x+length*.7,y+3*t)], r.choice(['#a19a73','#343f35','#879070']), .35)

# The gate is built from individual weathered stones around a luminous opening.
cx, cy, rx, ry = 1140, 403, 174, 218
ellipse(cx, 600, 265, 30, '#102421', .8)
add('<path d="M985 569 L985 407 A155 193 0 0 1 1295 407 L1295 569Z" fill="url(#portal)"/>')
for i in range(28):
    angle = i*.72
    rad = 13 + i*5
    x, y = cx + math.cos(angle)*rad*.78, 408 + math.sin(angle)*rad*1.03
    ellipse(x, y, r.uniform(1, 4), r.uniform(2, 6), '#d0f4ca', .65)
for k in range(6):
    x = 1000+k*49
    add(f'<path d="M{x} 558 Q{x+90} 460 {x+22} 378 Q{x-15} 333 {x+50} 293" fill="none" stroke="#a7e7bc" stroke-width="{2+k%2}" opacity=".35"/>')
for i in range(15):
    a, b = math.pi + math.pi*i/15, math.pi + math.pi*(i+1)/15
    def arc(rad_x, rad_y, angle):
        return (cx+rad_x*math.cos(angle), cy+rad_y*math.sin(angle))
    pts = [arc(rx+48,ry+46,a+.009),arc(rx+48,ry+46,b-.009),arc(rx-12,ry-15,b-.009),arc(rx-12,ry-15,a+.009)]
    poly(pts, r.choice(['#586353','#626b58','#48584b','#6d7159']))
    poly([pts[0],pts[1],((pts[1][0]+pts[2][0])/2,(pts[1][1]+pts[2][1])/2)], '#a7a581', .24)
for side in [-1, 1]:
    for i in range(4):
        x = cx + side*(rx+17)
        y = 406+i*47
        poly([(x-30,y),(x+30,y-4),(x+34,y+41),(x-33,y+46)], r.choice(['#515e4d','#626b55','#495747']))
        poly([(x-30,y),(x+30,y-4),(x+12,y+8),(x-28,y+12)], '#a2a07a', .35)
    for j in range(13):
        x = cx+side*r.uniform(154,224)
        y = r.uniform(285,570)
        poly([(x,y),(x+side*9,y+16),(x+side*3,y+34),(x-side*4,y+14)], '#71804f', .8)
poly([(1108,169),(1141,146),(1173,171),(1160,218),(1121,218)], '#929273')
poly([(1131,180),(1142,168),(1152,181),(1141,200)], '#a7efbe')

for x in list(range(-80, 230, 35)) + list(range(1430, 1720, 35)):
    pine(x, r.uniform(770, 910), r.uniform(310, 610), '#122722', True)
for _ in range(180):
    x, y = r.uniform(0,1600), r.uniform(735,920)
    h = r.uniform(8,35)
    poly([(x,y),(x-r.uniform(3,12),y-h),(x+2,y-4),(x+r.uniform(5,17),y-h*.8),(x+4,y)], '#253d30', .85)
add('<rect width="1600" height="900" fill="url(#shade)"/>')
add('</svg>')
output = Path(__file__).resolve().parents[2] / 'art' / 'shadow_road_title.svg'
output.parent.mkdir(parents=True, exist_ok=True)
output.write_text('\n'.join(parts), encoding='utf-8')
