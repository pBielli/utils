"""Renders the liquid GIFs in imgs/anim/.

Run from the repo root:  python tools/anim/make.py            (all)
                         python tools/anim/make.py water honey (some)
Needs Python 3 with numpy and Pillow, and rsvg-convert (librsvg) to rasterise the logo.
"""
import math, os, subprocess, sys, tempfile
import numpy as np
from PIL import Image
from liquid import *

SIZE = 400
MS = 40  # 25 fps
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
OUT = os.path.join(ROOT, 'imgs', 'anim')
LOGO = os.path.join(ROOT, 'imgs', 'logos', 'pBielli.svg')

WHITE = hexcol('#FFFFFF')
BLACK = hexcol('#000000')
WATER = dict(top=hexcol('#45C8FF'), deep=hexcol('#0070D6'), highlight=hexcol('#FFFFFF'))
HONEY = dict(top=hexcol('#FFD54F'), deep=hexcol('#E09A00'), highlight=hexcol('#FFF4C8'))
AMBER, AMBER_DEEP, INK, PAPER = (hexcol(c) for c in ('#F5B301', '#C98A00', '#0B1220', '#F8FAFC'))

_mark = None


def mark(cv):
    global _mark
    if _mark is None:
        # the logo's black shapes only (ring, P, BIELLI), without the white disc
        svg = open(LOGO, encoding='utf-8').read()
        svg = svg.replace('fill="#FFFFFF"', 'fill="none"')
        with tempfile.TemporaryDirectory() as tmp:
            src, png = os.path.join(tmp, 'mark.svg'), os.path.join(tmp, 'mark.png')
            open(src, 'w', encoding='utf-8').write(svg)
            subprocess.run(['rsvg-convert', '-w', str(cv.n), '-h', str(cv.n), src, '-o', png], check=True)
            a = np.array(Image.open(png).convert('RGBA'))
        _mark = a[..., 3].astype(np.float32) / 255
    return _mark


def logo_base(cv):
    cv.clear()
    cv.paint(disc(cv, 0.5, 0.5, 0.49), WHITE)
    return disc(cv, 0.5, 0.5, 0.468)


def logo_top(cv):
    cv.paint(mark(cv), BLACK)


def level_fn(t, keys):
    """keys: list of (t, level); smoothstep between keys."""
    for (t0, l0), (t1, l1) in zip(keys, keys[1:]):
        if t0 <= t <= t1:
            return l0 + (l1 - l0) * ease((t - t0) / (t1 - t0))
    return keys[-1][1]


EMPTY, FULL = 0.985, -0.03

# ---------------------------------------------------------------- pBielli water (remake of the original)

def water(n=100):
    cv = Canvas(SIZE)
    keys = [(0, EMPTY), (0.06, EMPTY), (0.5, FULL), (0.6, FULL), (0.95, EMPTY), (1, EMPTY)]
    bub = [(0.25, 0.018, 2, 0.1, 0.02), (0.42, 0.012, 3, 0.5, 0.015), (0.6, 0.022, 2, 0.75, 0.025),
           (0.72, 0.010, 4, 0.3, 0.01), (0.35, 0.009, 3, 0.9, 0.012), (0.55, 0.014, 2, 0.4, 0.02)]
    frames = []
    for i in range(n):
        t = i / n
        L = level_fn(t, keys)
        dl = abs(level_fn(min(t + 0.01, 1), keys) - level_fn(max(t - 0.01, 0), keys)) / 0.02
        amp = 0.008 + 0.016 * min(dl / 2.5, 1)
        waves = [(amp, 1.0, 3, 0), (amp * 0.6, 2.3, -5, 1.3), (amp * 0.3, 4.1, 7, 2.1)]
        tilt = 0.05 * math.sin(TAU * 2 * t)
        sf = lambda x: surface(x, t, L, waves) + tilt * (x - 0.5)
        clip = logo_base(cv)
        liquid(cv, sf(cv.x), clip, **WATER)
        if 0.08 < t < 0.95:
            bubbles(cv, t, lambda x: float(sf(np.array([x]))[0]), clip, bub, WATER['highlight'])
        logo_top(cv)
        frames.append(cv.frame())
    save_gif(frames, f'{OUT}/pBielli_water.gif', MS)


# ---------------------------------------------------------------- pBielli slosh (endless loader)

def slosh(n=60):
    cv = Canvas(SIZE)
    bub = [(0.3, 0.014, 2, 0.0, 0.02), (0.5, 0.010, 3, 0.4, 0.015), (0.68, 0.017, 2, 0.7, 0.02),
           (0.42, 0.008, 4, 0.2, 0.01)]
    frames = []
    for i in range(n):
        t = i / n
        tilt = 0.32 * math.sin(TAU * t)
        waves = [(0.012, 1.5, 2, 0.4), (0.006, 3.2, -3, 1.0)]
        sf = lambda x: surface(x, t, 0.52, waves) + tilt * (x - 0.5) * math.cos(TAU * t * 0)
        clip = logo_base(cv)
        liquid(cv, sf(cv.x), clip, **WATER)
        bubbles(cv, t, lambda x: float(sf(np.array([x]))[0]), clip, bub, WATER['highlight'])
        logo_top(cv)
        frames.append(cv.frame())
    save_gif(frames, f'{OUT}/pBielli_slosh.gif', MS)


# ---------------------------------------------------------------- pBielli drops (drops fill it, then it drains)

def ripple(x, t, x0, t0, strength):
    """Two damped wave packets leaving the impact point."""
    if t < t0:
        return 0 * x
    dt = t - t0
    out = 0 * x
    for sgn in (-1, 1):
        c = x0 + sgn * dt * 2.2
        out = out + strength * np.exp(-((x - c) / 0.10) ** 2) * np.cos(TAU * (x - c) / 0.16)
    centre = -strength * 1.2 * np.exp(-((x - x0) / 0.06) ** 2) * math.cos(TAU * dt * 7)
    return (out + centre) * math.exp(-dt * 7)


def drops(n=110):
    cv = Canvas(SIZE)
    xs = [0.80, 0.52, 0.86, 0.52, 0.78]
    period, fall = 0.14, 0.06
    step = (EMPTY - 0.12) / len(xs)
    frames = []
    rnd = np.random.default_rng(7)
    splash = [[(rnd.uniform(-1, 1), rnd.uniform(0.6, 1.0)) for _ in range(7)] for _ in xs]
    for i in range(n):
        t = i / n
        L = EMPTY
        for k in range(len(xs)):
            hit = 0.04 + k * period + fall
            L -= step * ease((t - hit) / 0.06)
        if t > 0.8:
            L = L + (EMPTY - L) * ease((t - 0.8) / 0.17)
        base = lambda x: L + 0.006 * np.sin(TAU * (1.2 * x + 2 * t))
        rip = lambda x: sum(ripple(x, t, xs[k], 0.04 + k * period + fall, 0.018) for k in range(len(xs)))
        sf = lambda x: base(x) + rip(x)
        clip = logo_base(cv)
        liquid(cv, sf(cv.x), clip, **WATER)
        for k, x0 in enumerate(xs):
            t0 = 0.04 + k * period
            hit = t0 + fall
            if t0 <= t < hit:
                f = (t - t0) / fall
                surf_here = float(base(np.array([x0]))[0])
                y0 = 0.5 - math.sqrt(0.459 ** 2 - (x0 - 0.5) ** 2) + 0.03
                y = y0 + (surf_here - 0.02 - y0) * f * f
                drop(cv, x0, y, 0.026 * min(1, 0.4 + f * 3), WATER['top'], clip)
            elif hit <= t < hit + 0.07:
                f = (t - hit) / 0.07
                sy = float(base(np.array([x0]))[0])
                for vx, vy in splash[k]:
                    px = x0 + vx * 0.09 * f
                    py = sy - vy * 0.16 * f + 0.45 * f * f * 0.5
                    if py < sy:
                        cv.paint(disc(cv, px, py, 0.011 * (1 - f * 0.5)) * clip, WATER['top'])
        logo_top(cv)
        frames.append(cv.frame())
    save_gif(frames, f'{OUT}/pBielli_drops.gif', MS)


# ---------------------------------------------------------------- pBielli honey (for Hive: a honey pour)

def honey(n=110):
    cv = Canvas(SIZE)
    keys = [(0, EMPTY), (0.08, EMPTY), (0.55, 0.03), (0.72, 0.03), (0.96, EMPTY), (1, EMPTY)]
    sx = 0.5
    bub = [(0.3, 0.012, 1, 0.2, 0.01), (0.65, 0.016, 1, 0.6, 0.012), (0.45, 0.009, 2, 0.85, 0.008)]
    frames = []
    for i in range(n):
        t = i / n
        L = level_fn(t, keys)
        pouring = 0.02 <= t < 0.56
        mound = 0.035 * math.sin(math.pi * min(max((t - 0.08) / 0.5, 0), 1))
        waves = [(0.006, 0.8, 1, 0), (0.003, 1.7, -2, 1.1)]
        sf = lambda x: surface(x, t, L, waves) - mound * np.exp(-((x - sx) / 0.12) ** 2)
        clip = logo_base(cv)
        # the stream: starts at the top, tail falls off at the end
        head = min((t - 0.02) / 0.05, 1) if t >= 0.02 else 0
        tail = (t - 0.56) / 0.05 if t >= 0.56 else 0
        if (pouring or tail < 1) and t >= 0.02:
            ytop = -0.02 + max(tail, 0) * (L + 0.05)
            ybot = -0.02 + head * (L + 0.05)
            w = 0.022 + 0.005 * np.sin(TAU * (cv.y * 3 - t * 6))
            narrow = 1 - 0.35 * np.clip((cv.y - ytop) / max(ybot - ytop, 1e-3), 0, 1)
            stream = ((np.abs(cv.x - sx - 0.006 * np.sin(TAU * (cv.y * 2 + t * 4))) <= w * narrow)
                      & (cv.y >= ytop) & (cv.y <= ybot)).astype(np.float32) * clip
            shade = HONEY['top'] * 0.75 + HONEY['deep'] * 0.25
            cv.paint(stream, shade)
            glint = ((np.abs(cv.x - sx + w * 0.4) <= 0.004) & (cv.y >= ytop) & (cv.y <= ybot)).astype(np.float32) * clip
            cv.paint(glint * 0.7, HONEY['highlight'])
        liquid(cv, sf(cv.x), clip, depth_scale=0.5, **HONEY)
        if 0.12 < t < 0.9:
            bubbles(cv, t, lambda x: float(sf(np.array([x]))[0]), clip, bub, HONEY['highlight'])
        logo_top(cv)
        frames.append(cv.frame())
    save_gif(frames, f'{OUT}/pBielli_honey.gif', MS)


# ---------------------------------------------------------------- Hive mark filling with honey drips

def hive_mark(n=110):
    cv = Canvas(SIZE)
    R = 0.48
    Ri, Rc = R * 23 / 30, R * 12 / 30
    top_in = 0.5 - Ri  # top vertex of the inner hexagon
    low, high = 0.5 + Ri, 0.5 - Ri - 0.02
    drips = [0.06, 0.15, 0.24, 0.33]
    frames = []
    for i in range(n):
        t = i / n
        keys = [(0, low), (0.08, low), (0.6, high), (0.74, high), (0.96, low), (1, low)]
        L = level_fn(t, keys)
        waves = [(0.006, 0.9, 1, 0), (0.003, 2.0, -2, 0.7)]
        sf = lambda x: surface(x, t, L, waves)
        cv.clear()
        cv.paint(hexagon(cv, 0.5, 0.5, R), AMBER)
        inner = hexagon(cv, 0.5, 0.5, Ri)
        cv.paint(inner, PAPER)
        # drips hang from the top vertex, stretch, let go and fall
        for d0 in drips:
            f = (t - d0) / 0.09
            if 0 <= f < 1:
                if f < 0.45:
                    g = f / 0.45
                    y = top_in + 0.03 + 0.05 * g
                    neck = ((np.abs(cv.x - 0.5) <= 0.01 * (1 - g * 0.5)) & (cv.y >= top_in) & (cv.y <= y)).astype(np.float32)
                    cv.paint(neck * inner, HONEY['top'])
                    cv.paint(disc(cv, 0.5, y, 0.016 + 0.01 * g) * inner, HONEY['top'])
                else:
                    g = (f - 0.45) / 0.55
                    y = top_in + 0.08 + g * g * (float(sf(np.array([0.5]))[0]) - top_in - 0.08)
                    drop(cv, 0.5, y, 0.024, HONEY['top'])
        liquid(cv, sf(cv.x), inner, depth_scale=0.6, **HONEY)
        cv.paint(hexagon(cv, 0.5, 0.5, Rc + 0.012), AMBER_DEEP * 0.82)
        cv.paint(hexagon(cv, 0.5, 0.5, Rc), AMBER_DEEP)
        frames.append(cv.frame())
    save_gif(frames, f'{OUT}/hive_honey.gif', MS)


# ---------------------------------------------------------------- Hive comb: seven cells fill one by one

def hive_comb(n=120):
    cv = Canvas(SIZE)
    r = 0.178
    d = math.sqrt(3) * r
    ring = [(0.5 + d * math.cos(math.radians(a)), 0.5 + d * math.sin(math.radians(a)))
            for a in (180, 240, 300, 0, 60, 120)]
    cells = ring + [(0.5, 0.5)]
    frames = []
    for i in range(n):
        t = i / n
        cv.clear()
        for k, (cx, cy) in enumerate(cells):
            cv.paint(hexagon(cv, cx, cy, r * 0.97), AMBER)
            inner = hexagon(cv, cx, cy, r * 0.80)
            cv.paint(inner, PAPER)
            top, bot = cy - r * 0.8 - 0.01, cy + r * 0.8
            t0 = 0.04 + k * 0.075
            fill = ease((t - t0) / 0.14)
            drain = ease((t - (0.74 + (6 - k) * 0.025)) / 0.1)
            lvl = fill * (1 - drain)
            L = bot - lvl * (bot - top)
            amp = 0.004 + 0.006 * (1 - abs(2 * fill - 1)) if 0 < fill < 1 else 0.003
            sf = surface((cv.x - cx) / (2 * r), t, L, [(amp, 1.0, 2, k), (amp * 0.5, 2.1, -3, k * 0.7)])
            if lvl > 0.001:
                liquid(cv, sf, inner, depth_scale=0.3, **HONEY)
        frames.append(cv.frame())
    save_gif(frames, f'{OUT}/hive_comb.gif', MS)


if __name__ == '__main__':
    which = sys.argv[1:] or ['water', 'slosh', 'drops', 'honey', 'hive_mark', 'hive_comb']
    for w in which:
        globals()[w]()
        print('done', w)
