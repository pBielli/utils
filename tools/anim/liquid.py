"""Frame-by-frame liquid animations for the pBielli logo and the Hive mark.

Every frame is drawn from scratch at 2x and downsampled (anti-aliasing). Motion uses whole
cycles per loop, so every GIF loops without a jump.
"""
import math
import numpy as np
from PIL import Image

TAU = 2 * math.pi
SS = 2  # supersampling


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def ease(x):  # scalar smoothstep
    x = min(max(x, 0.0), 1.0)
    return x * x * (3 - 2 * x)


def hexcol(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32) / 255


class Canvas:
    def __init__(self, size):
        self.n = size * SS
        self.size = size
        y, x = np.mgrid[0:self.n, 0:self.n].astype(np.float32)
        self.x = (x + 0.5) / self.n  # 0..1
        self.y = (y + 0.5) / self.n
        self.rgb = np.zeros((self.n, self.n, 3), np.float32)
        self.a = np.zeros((self.n, self.n), np.float32)

    def clear(self):
        self.rgb[:] = 0
        self.a[:] = 0

    def paint(self, mask, color):
        """mask: float 0..1 coverage; color: rgb or HxWx3."""
        m = mask[..., None]
        self.rgb = self.rgb * (1 - m) + np.asarray(color, np.float32) * m
        self.a = self.a + (1 - self.a) * mask

    def frame(self):
        n, s = self.n, self.size
        rgb = self.rgb.reshape(s, SS, s, SS, 3).mean(axis=(1, 3))
        a = self.a.reshape(s, SS, s, SS).mean(axis=(1, 3))
        return rgb, a


def disc(cv, cx, cy, r):
    return ((cv.x - cx) ** 2 + (cv.y - cy) ** 2 <= r * r).astype(np.float32)


def hexagon(cv, cx, cy, r):
    """Pointy-top regular hexagon, circumradius r."""
    dx = np.abs(cv.x - cx)
    dy = np.abs(cv.y - cy)
    s3 = math.sqrt(3) / 2
    # |dx| <= r*sqrt3/2 and |dy| + |dx|/sqrt3 <= r
    inside = (dx <= r * s3) & (dy + dx / math.sqrt(3) <= r)
    return inside.astype(np.float32)


def surface(x, t, level, waves):
    """waves: list of (amplitude, k cycles across 0..1, loop cycles, phase)."""
    y = np.full_like(x, level)
    for amp, k, cyc, ph in waves:
        y += amp * np.sin(TAU * (k * x + cyc * t) + ph)
    return y


def liquid(cv, surf_y, clip, top, deep, highlight, depth_scale=0.35):
    """Paint liquid below surf_y (per-pixel array) within clip."""
    below = (cv.y >= surf_y).astype(np.float32) * clip
    depth = np.clip((cv.y - surf_y) / depth_scale, 0, 1)
    col = top * (1 - depth[..., None]) + deep * depth[..., None]
    cv.paint(below, col)
    # bright meniscus line just under the surface
    band = ((cv.y >= surf_y + 0.006) & (cv.y < surf_y + 0.016)).astype(np.float32) * clip
    cv.paint(band * 0.55, highlight)
    return below


def bubbles(cv, t, surf_y_fn, clip, specs, color, bottom=0.95):
    """specs: (x, radius, loop cycles, phase, wobble). Bubble rises from bottom to surface."""
    for bx, r, cyc, ph, wob in specs:
        f = (cyc * t + ph) % 1.0
        y = bottom - f * (bottom - 0.05)
        x = bx + wob * math.sin(TAU * (2 * f + ph))
        sy = surf_y_fn(x)
        if y - r < sy + 0.01:
            continue
        d = np.sqrt((cv.x - x) ** 2 + (cv.y - y) ** 2)
        ring = ((d <= r) & (d >= r * 0.62)).astype(np.float32) * clip
        cv.paint(ring * 0.8, color)
        glint = (np.sqrt((cv.x - x + r * 0.35) ** 2 + (cv.y - y + r * 0.35) ** 2) <= r * 0.22)
        cv.paint(glint.astype(np.float32) * clip, color)


def drop(cv, x, y, r, color, clip=None):
    """Teardrop pointing up, round bottom centred at (x, y)."""
    d = np.sqrt((cv.x - x) ** 2 + (cv.y - y) ** 2)
    body = d <= r
    h = 1.9 * r
    ty = cv.y - (y - h)  # 0 at tip
    cone = (ty >= 0) & (cv.y <= y) & (np.abs(cv.x - x) <= r * np.clip(ty / h, 0, 1) ** 1.4)
    m = (body | cone).astype(np.float32)
    if clip is not None:
        m = m * clip
    cv.paint(m, color)
    return m


def save_gif(frames, path, ms):
    """frames: list of (rgb float, alpha float). Binary transparency, one shared palette."""
    imgs = []
    for rgb, a in frames:
        im = Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGB')
        imgs.append((im, a))
    # shared palette from a sample of frames
    sample = [imgs[i][0] for i in range(0, len(imgs), max(1, len(imgs) // 12))]
    w, h = sample[0].size
    sheet = Image.new('RGB', (w * len(sample), h))
    for i, im in enumerate(sample):
        sheet.paste(im, (i * w, 0))
    pal = sheet.quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    out = []
    for im, a in imgs:
        q = im.quantize(palette=pal, dither=Image.Dither.NONE)
        arr = np.array(q)
        arr[a < 0.5] = 255
        p = Image.fromarray(arr, 'P')
        palette = pal.getpalette()[:765] + [0, 0, 0]
        p.putpalette(palette)
        p.info['transparency'] = 255
        out.append(p)
    out[0].save(path, save_all=True, append_images=out[1:], duration=ms, loop=0,
                transparency=255, disposal=1, optimize=False)
