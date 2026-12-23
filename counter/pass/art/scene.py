"""The kitchen behind The Pass: neon on the wall, a steel shelf with heat lamps, plates waiting on the counter.

One unit is 100 points of the app, x to the right and z up from the top of the window at 0. The camera is level, so
anything at y = 0 lands exactly where the app draws it: the rail at z -1.70, the top of the counter at z -5.20.

This only builds the scene. The Grill renders it, because a render bogs down the Mac. From an empty folder:

  BLEND=pass.blend uv run --no-project --python 3.13 --with bpy --with numpy --with scipy --with pillow <here>/scene.py
  cp <here>/shoot.py . && cook grill run blender -b pass.blend --python shoot.py -- --cycles-device OPTIX
  uv run --no-project --with numpy --with scipy --with pillow --with openexr <here>/finish.py out
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / 'brand/wallpapers/src'))
from blib import *

W, H = 17.6, 7.6
if not os.environ.get('BLEND'): sys.exit('Set BLEND to the file to write. See the top of this script.')
reset(); R = random.Random(8); pi = math.pi
HK = os.path.expanduser('~/Library/Fonts/HackNerdFont-BoldItalic.ttf')
JP = sorted(Path('/System/Library/Fonts').glob('*W6.ttc'))[0]

wall = mat('wall', '#1c2544', .55, 0, cvar=.2, rscale=1.5)
tile = mat('tile', '#33406a', .12, 0, coat_weight=.8, cvar=.15, rscale=3)
band = mat('band', '#d8301f', .14, 0, coat_weight=.8)
steel = mat('steel', '#a9b6c6', .24, 1, rvar=.1, rscale=4)
dark = mat('dark', '#2b323d', .3, 1, rvar=.08)
black = mat('black', '#07080c', .16, .2, coat_weight=.7)
carb = mat('carb', '#141822', .4, .4)
wood = mat('wood', '#8a5a36', .42, 0, cvar=.4, rscale=6)
red, cob = mat('red', '#e02c1a', .28, 0, coat_weight=.6), mat('cob', '#2f66e8', .28, 0, coat_weight=.6)
cop, brs = mat('cop', '#d0683a', .2, 1), mat('brs', '#d8a650', .22, 1)
white, grn = mat('white', '#eef1f5', .35), mat('grn', '#4f9a3c', .5)
glass = mat('glass', '#dfeaf5', .02, 0, transmission_weight=1., ior=1.3)
Lr, Lb, Lc, Lw, Lg = glow('Lr', '#ff3322', 9.5), glow('Lb', '#3a76ff', 11), glow('Lc', '#5fd4ff', 8), glow('Lw', '#ffb060', 9), glow('Lg', '#5fe0a0', 6.5)
eyes = glow('eyes', '#5fd4ff', 13)
Sr, Sb = glow('Sr', '#ff2a18', 8), glow('Sb', '#2f6cff', 11)
bulb = glow('bulb', '#ffb25c', 42)
g = Geo('p')

# Back wall: painted above the shelf, glazed tile below it, with one scarlet course.
BACK, TOP, SHELF = 3.2, -5.2, -1.62
g.rbox(wall, (-3, BACK, -8), (21, BACK + .3, 2), 0)
w, h, z, r = .62, .27, TOP, 0
while z < SHELF:
    x = -2 - (r % 2) * w / 2
    while x < 10.2:
        g.box(band if r == 8 else tile, (x + w / 2, BACK - .02, z + h / 2), (w - .02, .05, h - .02), .012); x += w
    z += h; r += 1

# The shelf and the rail on its front edge.
g.rbox(steel, (-3, .1, SHELF - .08), (21, 1.9, SHELF), .015); g.rbox(dark, (-3, .05, SHELF - .12), (21, .12, SHELF + .04), .01)
g.tube(steel, [(-3, 0, SHELF - .09), (21, 0, SHELF - .09)], .09, 24)
g.rbox(Sb, (-3, 1.86, SHELF + .01), (21, 1.92, SHELF + .04), 0)
for x in np.arange(-.6, 19, 3.2): g.rbox(dark, (x, 1.7, -8), (x + .09, 1.8, 2), .01)

# Copper heat lamps under it. shoot.py turns these off for the idle picture: they are the only spots and points.
for i in range(10):
    x, z = .9 + i * 1.92, SHELF - .08
    g.tube(black, [(x, .95, z), (x, .95, z - .34)], .022, 8)
    g.lathe(cop, [(.06, 0), (.11, -.03), (.16, -.14), (.40, -.42), (.42, -.47), (.39, -.42), (.14, -.14), (.0, -.12)], 48, (x, .95, z - .30))
    g.lathe(bulb, [(.0, -.56), (.09, -.53), (.13, -.44), (.09, -.3), (.0, -.26)], 24, (x, .95, z - .30))
    dim = .3 if i == 6 else 1                   # Sous stands right under this one.
    spot((x, .95, z - .9), (x, 1.05, -6), 820 * dim, '#ff8a34', 100, .8, .12); point((x, .7, z - .95), 45 * dim, '#ff9040', .12)

# The counter, and the plates on it.
g.rbox(mat('top', '#5b3f3a', .2, .35, rvar=.1, rscale=5, coat_weight=.7), (-3, -.35, TOP - .12), (21, BACK, TOP), .03)
fill = [mat('fa', '#ff9d2e', .4), mat('fb', '#d8301f', .35, coat_weight=.5), mat('fc', '#f3e2b8', .5), mat('fd', '#63b043', .45), mat('fe', '#ffcf4a', .4)]
def plate(x, y, seed):
    q = random.Random(seed)
    g.lathe(white, [(.0, .02), (.24, .02), (.30, .035), (.46, .085), (.47, .1), (.45, .1), (.29, .055), (.0, .045)], 48, (x, y, TOP))
    for k in range(15):
        a, d = q.random() * 6.28, q.random() ** .5 * .2
        g.lathe(q.choice(fill), [(.0, 0), (.06, .015), (.075, .06), (.04, .11), (.0, .12)], 14, (x + d * math.cos(a), y + d * math.sin(a), TOP + .05 + .07 * (1 - d / .2)))
    for k in range(5):
        a = q.random() * 6.28; g.box(grn, (x + .1 * math.cos(a), y + .1 * math.sin(a), TOP + .19), (.12, .03, .012), .004, a)
def bowl(x, y, soup, chips=()):
    g.lathe(black, [(.16, 0), (.18, .03), (.36, .24), (.41, .36), (.39, .36), (.34, .25), (.0, .24)], 48, (x, y, TOP)); g.cyl(soup, (x, y, TOP + .27), .355, .02, 48, .002)
    for a, m in chips: g.box(m, (x + .17 * math.cos(a), y + .17 * math.sin(a), TOP + .31), (.17, .1, .05), .01, a)
    g.ring(Lr, (x, y, TOP + .015), .2, .185, .012, 40, .002)
soup = mat('soup', '#d86a1c', .08, 0, coat_weight=1.)
for i in range(9):
    x = 1.1 + i * 1.92
    if i % 3 == 1: bowl(x, .85, soup, ((.4, white), (2.2, red), (3.9, grn), (5.2, fill[4])))
    else: plate(x, .8, i)
    g.box(steel, (x + .72, .75, TOP + .012), (.03, .7, .012), .004); g.box(steel, (x + .80, .75, TOP + .012), (.03, .7, .012), .004)
for x, m in ((2.0, red), (2.16, grn), (7.75, brs), (7.92, red), (13.5, red)):
    g.lathe(m, [(.06, 0), (.065, .02), (.065, .26), (.025, .36), (.025, .46), (.0, .47)], 18, (x, 2.2, TOP))
def pot(x, y, r, h, m):
    g.lathe(m, [(r * .92, 0), (r, .03), (r, h), (r + .015, h + .01), (r * .8, h + .06), (.03, h + .1), (.04, h + .16), (.0, h + .17)], 40, (x, y, TOP))
    for s in (-1, 1): g.tube(m, [(x + s * r, y - .08, TOP + h * .75), (x + s * (r + .1), y - .06, TOP + h * .8), (x + s * (r + .1), y + .06, TOP + h * .8), (x + s * r, y + .08, TOP + h * .75)], .016, 8)
for x, r, h, m in ((3.4, .42, .6, cop), (4.35, .34, .42, red), (6.6, .46, .7, steel), (9.4, .4, .55, cop)): pot(x, 2.45, r, h, m)

# Server racks fill the wall to the right, wired up like spaghetti.
def rack(x0, x1, seed, hot):
    q = random.Random(seed); y, lo, hi = 2.6, TOP, SHELF - .15
    g.rbox(black, (x0, y, lo), (x1, BACK, hi), .02)
    for u in (x0, x1 - .06): g.rbox(dark, (u, y - .06, lo), (u + .06, y, hi), .006)
    z = lo + .1
    while z < hi - .15:
        u = q.choice((.12, .12, .2, .34)); z1 = min(z + u - .015, hi - .05); g.rbox(carb, (x0 + .08, y - .035, z), (x1 - .08, y, z1), .005); n = 14; s = (x1 - x0 - .28) / n
        if u < .3:
            for i in range(n):
                p = x0 + .14 + i * s; g.rbox(black, (p, y - .04, z + .02), (p + s * .7, y - .034, z1 - .02), 0)
                if q.random() < .7: g.rbox(hot if q.random() < .7 else q.choice((Lg, Lc, Lw)), (p, y - .05, z1 - .03), (p + .035, y - .036, z1 - .014), 0)
            if q.random() < .75:
                for i in range(q.randint(3, 6)):
                    p = x0 + .15 + q.randrange(n) * s; t = np.linspace(0, 1, 10)
                    g.tube(q.choice((red, cob, brs, white)), np.c_[p * (1 - t) + (x0 + .04) * t, y - .05 - .16 * np.sin(t * pi), z + .06 - .5 * t ** 2 * q.uniform(.3, 1.1)], .016, 6)
        else:
            for i in range(3):
                p, zc = x0 + (x1 - x0) * (.2 + .3 * i), (z + z1) / 2
                g.ring(steel, (p, y - .055, zc), .135, .12, .02, 32, .003, 'y'); g.ring(hot, (p, y - .06, zc), .115, .1, .012, 32, .001, 'y'); g.cyl(black, (p, y - .055, zc), .05, .015, 16, .003, 'y')
        z += u
for i, c in enumerate((Lr, Lb, Lc, Lr, Lb)): rack(10.3 + i * 1.62, 11.86 + i * 1.62, 31 + i, c)

# Sous, watching the pass.
g.M = TR(12.45, 1.75, TOP - .95, rz=.12, s=1.75)
shell = mat('shell', '#eef2f8', .2, 0, coat_weight=.8)
g.lathe(shell, [(.14, .13), (.23, .2), (.26, .42), (.24, .66), (.13, .76)], 40); g.cyl(steel, (0, 0, .76), .06, .07, 16, .005)
g.box(shell, (0, 0, 1.02), (.46, .36, .36), .09); g.box(black, (0, -.176, 1.02), (.38, .02, .24), .012)
for s in (-1, 1): g.lathe(eyes, [(.0, 0), (.04, .002), (.04, .008), (.0, .01)], 22, (s * .09, -.196, 1.04), 'y'); g.cyl(steel, (s * .23 if s > 0 else -.27, 0, 1.02), .06, .04, 18, .01, 'x')
t = np.linspace(-.7, .7, 9); g.tube(eyes, np.c_[.07 * np.sin(t), 0 * t - .19, .965 - .03 * np.cos(t)], .007, 6)
g.lathe(shell, [(.17, 1.19), (.175, 1.34), (.18, 1.36), (.27, 1.44), (.29, 1.54), (.24, 1.63), (.1, 1.67), (.0, 1.67)], 36); g.ring(red, (0, 0, 1.2), .182, .17, .05, 32, .004)
g.box(red, (0, -.262, .62), (.12, .012, .05), .004); g.M = None

# Above the shelf: the sign, pans, jars, and the city through a window.
def neon(s, m, x, z, size, font=HK, y=1.45): text(s, m, TR(x, y, z, rx=pi / 2), size, .03, str(font))
neon('COOK', glow('nr', '#ff2f1c', 13), 5.95, -.86, 1.08); neon('OS', glow('nb', '#3d7bff', 17), 7.55, -.86, 1.08)
g.rbox(mat('board', '#0b0d16', .6), (4.6, 1.52, -1.42), (8.45, 1.58, -.28), .03)
for x in (5.0, 8.1): g.tube(black, [(x, 1.55, -.28), (x, 1.55, 1)], .02, 6)
g.tube(steel, [(9.35, 1.2, -.42), (12.3, 1.2, -.42)], .025, 10)
for i in range(6):
    x, r, m = 9.65 + i * .48, (.2, .16, .21, .17, .2, .15)[i], (cop, steel, red, brs, dark, cop)[i]
    g.tube(steel, [(x, 1.2, -.42), (x, 1.14, -.52)], .012, 6); g.box(black, (x, 1.14, -.68), (.05, .025, .36), .01); g.lathe(m, [(.0, 0), (r * .8, 0), (r, .07), (r - .015, .07), (r * .78, .015), (.0, .015)], 36, (x, 1.12, -.86 - r), 'y')
for i in range(9):
    x = 9.5 + i * .33; a = R.uniform(.09, .13); b = R.uniform(.2, .32)
    g.lathe(glass, [(a * .95, 0), (a, .02), (a, b), (a * .8, b + .03)], 24, (x, 1.45, SHELF + .01)); g.cyl(R.choice(fill), (x, 1.45, SHELF + .02), a * .92, b * R.uniform(.5, .9), 24, .01); g.cyl(R.choice((red, brs, black)), (x, 1.45, SHELF + .04 + b), a * .85, .04, 20, .005)
wx0, wx1, wz0, wz1, wy = 12.85, 17.9, -1.5, .3, 2.6
g.rbox(glow('sky', '#1a1040', 1.3), (wx0, wy + .4, wz0), (wx1, wy + .45, wz1), 0)
for layer, (yy, m, hh) in enumerate(((wy + .35, mat('far', '#1a1c3c', .6), 1.5), (wy + .2, black, 1.05))):
    x = wx0
    while x < wx1:
        bw = R.uniform(.16, .38); bh = R.uniform(.3, hh); g.rbox(m, (x, yy, wz0), (x + bw - .02, yy + .1, wz0 + bh), 0)
        if layer and R.random() < .75: g.rbox(R.choice((Lr, Lb, Lb, Lc)), (x, yy - .012, wz0 + bh - .03), (x + bw - .02, yy, wz0 + bh - .008), 0)
        for a in range(int(bw / .06)):
            for b in range(int(bh / .085)):
                if R.random() < .33: g.box(R.choice((Lw, Lw, Lc, Lr)), (x + .035 + a * .06, yy - .004, wz0 + .05 + b * .085), (.02, .004, .032), 0)
        x += bw
g.cyl(glow('moon', '#ffd9b0', 7), (15.3, wy + .38, -.5), .26, .01, 48, .001, 'y')
for x in (wx0, 14.5, 16.15, wx1): g.rbox(dark, (x - .05, wy - .08, wz0 - .05), (x + .05, wy, wz1), .01)
g.rbox(dark, (wx0 - .05, wy - .12, wz0 - .1), (wx1 + .05, wy, wz0), .01)

# The front of the counter. The app hangs its status strip at the top, 536 to 588 points down, and below that is the cuff from the HeWillCook mark, then gold pins like the ones in Chip City.
g.rbox(black, (-3, -.3, -9), (21, .2, TOP - .12), .02)
g.rbox(Sr, (-3, -.34, TOP - .77), (10.4, -.29, TOP - .70), 0); g.rbox(Sb, (10.7, -.34, TOP - .77), (21, -.29, TOP - .70), 0)
for i in range(190): g.rbox(brs, (-.5 + i * .1, -.33, TOP - 1.02), (-.46 + i * .1, -.29, TOP - .88), .003)
for i in range(70): g.rbox(carb, (-.6 + i * .27, -.33, TOP - 1.7), (-.42 + i * .27, -.28, TOP - 1.12), .02)
g.rbox(glow('bar', '#d4e2ff', 7), (-6, -6, 1.3), (24, -5.9, 1.75), 0)          # Out of sight. Its reflection is the shine on the rail.
g.build(35)

text('営業中', glow('jp', '#ff2f1c', 12), TR(4.3, BACK - .06, -4.0, rx=pi / 2), .62, .02, str(JP))
world('#1b2350', .35)
area((6, 1.0, .2), (6, 3.2, -1.2), 3, 60, '#ff4030'); area((7.8, .8, .2), (8.6, 3.2, -1.2), 2, 70, '#3f74ff')
area((3, -3, 1.5), (3, 2, -2), 5, 120, '#5a3cff'); area((14, -4, 1.5), (13, 2, -3), 6, 190, '#3a6cff'); area((1, -5, -6), (3, 1, -5), 5, 90, '#ff3a50'); area((9, -6, -3), (9, 1, -5), 10, 60, '#7a8cff')
cam((W / 2, -22, .9), (W / 2, 0, .9), 36 * 22 / W, f=.17, focus=(W / 2, .3, .9), shift=(0, (-H / 2 - .9) / W))
render('pass')
