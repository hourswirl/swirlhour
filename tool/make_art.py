"""Swirl Hour - draws every image in docs/DESIGN_LANGUAGE.md "Art style".

Style: a cheerful 1950s cake-decorating manual plate. Chocolate ink outlines,
flat fills from the palette only, halftone dot shading in inkSoft, slight paper
grain on backgrounds, registration marks on the paper. Everything is drawn at
2x and box-downsampled for clean anti-aliasing.

Run:  python tool/make_art.py      -> assets/art/*.png + tool/out/contact_sheet.png

Notes for the code that uses these images (Phase 8):
- bag_left.png / bag_right.png (260x420): the bag "window" is a transparent
  hole; draw the frosting colour + pattern BEHIND the bag inside
  BAG_WINDOW (x0, y0, x1, y1 in image pixels, printed at the end of a run).
  The nozzle tip points straight down and ends at (130, 419).
- stand_*.png (600x300): the cake's base sits on the plate top at y ~= 50,
  centred at x = 300.
- turntable.png (900x180): the cake's base sits at y ~= 46, centred.
- sponge_tile.png tiles seamlessly in both directions.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..'))
ART = os.path.join(ROOT, 'assets', 'art')
OUT = os.path.join(HERE, 'out')
FONT = os.path.join(ROOT, 'assets', 'fonts', 'Baloo2-ExtraBold.ttf')


def hx(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


# ---- Palette (DESIGN_LANGUAGE.md) - the only colours used ----------------
PAPER = hx('FFF4E0')
PAPER_DEEP = hx('F8E2BC')
INK = hx('3A2117')
INK_SOFT = hx('6E4A3A')
PINK = hx('EE6F98')
PINK_DEEP = hx('B93A64')
MINT = hx('4FBF9F')
MINT_DEEP = hx('1F7A60')
CREAM = hx('FFFBF2')
CHERRY = hx('C9283E')
CARAMEL = hx('B4541F')
GOLD = hx('E3A12B')
SPONGE = hx('F1C27A')
BOARD = hx('8A5537')
PALETTE = [PAPER, PAPER_DEEP, INK, INK_SOFT, PINK, PINK_DEEP, MINT, MINT_DEEP,
           CREAM, CHERRY, CARAMEL, GOLD, SPONGE, BOARD]


def A(c, a):
    """Same colour, new alpha (0..1)."""
    return c[:3] + (int(round(a * 255)),)


SS = 2  # supersampling factor


# ---- Geometry helpers (all in final-pixel units) ---------------------------
def ell_pts(cx, cy, rx, ry, a0=0.0, a1=360.0, n=72, rot=0.0):
    out = []
    cr, sr = math.cos(math.radians(rot)), math.sin(math.radians(rot))
    for i in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * i / n)
        x, y = rx * math.cos(a), ry * math.sin(a)
        out.append((cx + x * cr - y * sr, cy + x * sr + y * cr))
    return out


def bez(p0, p1, p2, p3, n=24):
    out = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        out.append((u ** 3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t ** 3 * p3[0],
                    u ** 3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t ** 3 * p3[1]))
    return out


def rot_pts(pts, ang, cx, cy):
    c, s = math.cos(math.radians(ang)), math.sin(math.radians(ang))
    return [(cx + (x - cx) * c - (y - cy) * s, cy + (x - cx) * s + (y - cy) * c) for x, y in pts]


def mirror_pts(pts, w):
    return [(w - x, y) for x, y in pts]


def resample(pts, step, closed=False):
    """Points every `step` px along a polyline."""
    if closed:
        pts = list(pts) + [pts[0]]
    out = [pts[0]]
    acc = 0.0
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        seg = math.hypot(x1 - x0, y1 - y0)
        d = step - acc
        while d <= seg:
            t = d / seg
            out.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t))
            d += step
        acc = (acc + seg) % step if seg > 0 else acc
        acc = seg - (d - step) if seg > 0 else acc
    return out


# ---- Blending draw -----------------------------------------------------------
def _flat(xy, out):
    if isinstance(xy, (int, float)):
        out.append(xy)
    else:
        for v in xy:
            _flat(v, out)
    return out


def _shift(xy, dx, dy, k=None):
    k = k if k is not None else [0]
    if isinstance(xy, (int, float)):
        v = xy - (dx if k[0] % 2 == 0 else dy)
        k[0] += 1
        return v
    t = [_shift(v, dx, dy, k) for v in xy]
    return tuple(t) if isinstance(xy, tuple) else t


class BlendDraw:
    """ImageDraw for RGBA images that alpha-blends translucent colours
    (Pillow replaces pixels instead when drawing onto RGBA)."""

    def __init__(self, im):
        self.im = im
        self.raw = ImageDraw.Draw(im)

    def __getattr__(self, name):
        fn = getattr(self.raw, name)

        def call(xy, *a, **k):
            cols = [k.get('fill'), k.get('outline')]
            if not any(isinstance(c, tuple) and len(c) == 4 and c[3] < 255 for c in cols):
                return fn(xy, *a, **k)
            nums = _flat(xy, [])
            xs, ys = nums[0::2], nums[1::2]
            pad = int(k.get('width', 1) or 1) + 4
            x0, y0 = max(0, int(min(xs)) - pad), max(0, int(min(ys)) - pad)
            x1 = min(self.im.width, int(max(xs)) + pad + 1)
            y1 = min(self.im.height, int(max(ys)) + pad + 1)
            if x1 <= x0 or y1 <= y0:
                return None
            lay = Image.new('RGBA', (x1 - x0, y1 - y0), (0, 0, 0, 0))
            getattr(ImageDraw.Draw(lay), name)(_shift(xy, x0, y0), *a, **k)
            self.im.alpha_composite(lay, (x0, y0))
            return None

        return call


# ---- Canvas -----------------------------------------------------------------
class Cv:
    """A 2x supersampled canvas. All coordinates are given in final pixels."""

    def __init__(self, w, h, bg=(0, 0, 0, 0), ss=SS, mode='RGBA'):
        self.w, self.h, self.s, self.mode = w, h, ss, mode
        self.im = Image.new(mode, (w * ss, h * ss), bg)
        self.d = BlendDraw(self.im) if mode == 'RGBA' else ImageDraw.Draw(self.im)

    # conversion
    def p(self, pts):
        return [(x * self.s, y * self.s) for x, y in pts]

    def _ol(self, ol):
        if self.mode == 'L':
            return ol if isinstance(ol, int) else None
        return ol

    # primitives
    def poly(self, pts, fill=None, ol=INK, w=6):
        P = self.p(pts)
        if fill is not None:
            self.d.polygon(P, fill=fill)
        ol = self._ol(ol)
        if ol is not None and w:
            self.line(pts + [pts[0], pts[1]], ol, w)

    def line(self, pts, col=INK, w=6, cap=True):
        P = self.p(pts)
        W = max(1, int(round(w * self.s)))
        if len(P) > 1:
            self.d.line(P, fill=col, width=W, joint='curve')
        if cap:
            r = W / 2.0
            for x, y in (P[0], P[-1]):
                self.d.ellipse((x - r, y - r, x + r, y + r), fill=col)

    def tube(self, pts, col=INK, w=6):
        """Thick smooth stroke made of stamped discs (no join artefacts)."""
        for x, y in resample(pts, max(0.5, w / 8.0)):
            self.dot(x, y, w / 2.0, col)
        self.dot(pts[-1][0], pts[-1][1], w / 2.0, col)

    def joints(self, pts, col=INK, w=6):
        r = w * self.s / 2.0
        for x, y in self.p(pts):
            self.d.ellipse((x - r, y - r, x + r, y + r), fill=col)

    def stroke(self, pts, col=INK, w=6):
        """Polyline with round caps and round joins (icons)."""
        self.line(pts, col, w)
        self.joints(pts, col, w)

    def ell(self, cx, cy, rx, ry, fill=None, ol=INK, w=6):
        s = self.s
        box = ((cx - rx) * s, (cy - ry) * s, (cx + rx) * s, (cy + ry) * s)
        ol = self._ol(ol)
        W = int(round(w * s)) if ol is not None and w else 0
        if W:
            # outline centred on the edge
            hw = w / 2.0
            if fill is None:
                self.ring(cx, cy, rx, ry, ol, w)
                return
            self.d.ellipse(((cx - rx - hw) * s, (cy - ry - hw) * s, (cx + rx + hw) * s, (cy + ry + hw) * s), fill=ol)
            inner = ((cx - rx + hw) * s, (cy - ry + hw) * s, (cx + rx - hw) * s, (cy + ry - hw) * s)
            if fill is not None and inner[2] > inner[0] and inner[3] > inner[1]:
                self.d.ellipse(inner, fill=fill)
        if fill is not None:
            self.d.ellipse(box, fill=fill)

    def ring(self, cx, cy, rx, ry, col=INK, w=6):
        pts = ell_pts(cx, cy, rx, ry, n=max(48, int((rx + ry) / 2)))
        self.line(pts, col, w, cap=False)

    def arc(self, cx, cy, rx, ry, a0, a1, col=INK, w=6, rot=0.0):
        self.line(ell_pts(cx, cy, rx, ry, a0, a1, n=max(16, int(abs(a1 - a0) / 4)), rot=rot), col, w)

    def rect(self, x0, y0, x1, y1, fill=None, ol=INK, w=6, r=0):
        s = self.s
        ol = self._ol(ol)
        hw = w / 2.0 if ol is not None and w else 0
        if hw and fill is None:
            self.d.rounded_rectangle((x0 * s, y0 * s, x1 * s, y1 * s), radius=r * s, outline=ol,
                                     width=max(1, int(round(w * s))))
        elif hw:
            self.d.rounded_rectangle(((x0 - hw) * s, (y0 - hw) * s, (x1 + hw) * s, (y1 + hw) * s),
                                     radius=(r + hw) * s, fill=ol)
            if fill is not None:
                self.d.rounded_rectangle(((x0 + hw) * s, (y0 + hw) * s, (x1 - hw) * s, (y1 - hw) * s),
                                         radius=max(0, r - hw) * s, fill=fill)
        elif fill is not None:
            self.d.rounded_rectangle((x0 * s, y0 * s, x1 * s, y1 * s), radius=r * s, fill=fill)

    def dot(self, x, y, r, col=INK):
        s = self.s
        self.d.ellipse(((x - r) * s, (y - r) * s, (x + r) * s, (y + r) * s), fill=col)

    def dotted(self, pts, col=INK, r=2.0, step=9.0, closed=False):
        for x, y in resample(pts, step, closed):
            self.dot(x, y, r, col)

    def dashed(self, pts, col=INK, w=2.0, dash=10.0, gap=7.0, closed=False):
        pp = resample(pts, (dash + gap) / 4.0, closed)
        seg = []
        per = int(round((dash + gap) / ((dash + gap) / 4.0)))
        on = max(1, int(round(per * dash / (dash + gap))))
        for i, pt in enumerate(pp):
            if i % per < on + 1:
                seg.append(pt)
            else:
                if len(seg) > 1:
                    self.line(seg, col, w)
                seg = []
        if len(seg) > 1:
            self.line(seg, col, w)

    def text(self, x, y, txt, size, col=INK, anchor='mm', font=FONT):
        f = ImageFont.truetype(font, int(size * self.s))
        self.d.text((x * self.s, y * self.s), txt, font=f, fill=col, anchor=anchor)

    # layers
    def layer(self):
        return Cv(self.w, self.h, ss=self.s)

    def mask(self):
        return Cv(self.w, self.h, bg=0, ss=self.s, mode='L')

    def comp(self, lay, mask=None):
        src = lay.im if isinstance(lay, Cv) else lay
        if mask is not None:
            m = mask.im if isinstance(mask, Cv) else mask
            a = ImageChops.multiply(src.getchannel('A'), m)
            src = src.copy()
            src.putalpha(a)
        self.im.alpha_composite(src)

    def clip_to(self, mask):
        """Keep only pixels inside mask."""
        m = mask.im if isinstance(mask, Cv) else mask
        self.im.putalpha(ImageChops.multiply(self.im.getchannel('A'), m))

    def punch(self, mask):
        """Make pixels inside mask transparent."""
        m = mask.im if isinstance(mask, Cv) else mask
        self.im.putalpha(ImageChops.subtract(self.im.getchannel('A'), m))

    # halftone dot shading
    _dot_cache = {}

    def dots(self, pitch, rad):
        W, H = self.im.size
        key = (W, H, pitch, rad, self.s)
        if key not in Cv._dot_cache:
            P, R = pitch * self.s, rad * self.s
            yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
            u = (xx + yy) * 0.70710678
            v = (xx - yy) * 0.70710678
            du = np.mod(u, P) - P / 2
            dv = np.mod(v, P) - P / 2
            d = np.sqrt(du * du + dv * dv)
            Cv._dot_cache[key] = np.clip(R - d + 0.5, 0, 1)
        return Cv._dot_cache[key]

    def halftone(self, mask=None, alpha=0.42, pitch=8, rad=2.0, col=INK_SOFT, clip=True):
        a = self.dots(pitch, rad).copy()
        if mask is not None:
            m = mask.im if isinstance(mask, Cv) else mask
            a *= np.asarray(m, np.float32) / 255.0
        arr = np.asarray(self.im, np.float32)
        if clip:
            a *= arr[..., 3] / 255.0
        # never dot over the ink linework
        dist = np.abs(arr[..., 0] - INK[0]) + np.abs(arr[..., 1] - INK[1]) + np.abs(arr[..., 2] - INK[2])
        a *= np.clip((dist - 40) / 40.0, 0, 1)
        a *= alpha
        lay = np.zeros(arr.shape, np.uint8)
        lay[..., 0], lay[..., 1], lay[..., 2] = col[0], col[1], col[2]
        lay[..., 3] = np.clip(a * 255, 0, 255).astype(np.uint8)
        self.im.alpha_composite(Image.fromarray(lay, 'RGBA'))

    def radial_light(self, cx, cy, r, col=CREAM, alpha=0.8, mask=None):
        """Soft round light (only for glass)."""
        W, H = self.im.size
        yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
        d = np.sqrt((xx - cx * self.s) ** 2 + (yy - cy * self.s) ** 2) / (r * self.s)
        a = np.clip(1 - d, 0, 1) ** 1.6 * alpha
        if mask is not None:
            m = mask.im if isinstance(mask, Cv) else mask
            a *= np.asarray(m, np.float32) / 255.0
        lay = np.zeros((H, W, 4), np.uint8)
        lay[..., 0], lay[..., 1], lay[..., 2] = col[0], col[1], col[2]
        lay[..., 3] = (a * 255).astype(np.uint8)
        self.im.alpha_composite(Image.fromarray(lay, 'RGBA'))

    def out(self):
        return self.im.reduce(self.s)


def save(img, name, folder=ART):
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, name)
    img.save(path, optimize=True)
    return path


def grain(img, amount=1.0, seed=3):
    """Slight paper grain: blends toward paperDeep and inkSoft specks."""
    rng = np.random.default_rng(seed)
    arr = np.asarray(img, np.float32)
    h, w = arr.shape[:2]
    n = rng.random((h // 2 + 1, w // 2 + 1)).astype(np.float32)
    n = np.kron(n, np.ones((2, 2), np.float32))[:h, :w]
    n2 = rng.random((h, w)).astype(np.float32)
    t = (n * 0.22 + n2 * 0.03) * amount
    deep = np.array(PAPER_DEEP[:3], np.float32)
    soft = np.array(INK_SOFT[:3], np.float32)
    rgb = arr[..., :3] * (1 - t[..., None]) + deep * t[..., None]
    speck = (rng.random((h, w)) > 0.9965).astype(np.float32) * 0.16 * amount
    rgb = rgb * (1 - speck[..., None]) + soft * speck[..., None]
    arr[..., :3] = rgb
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), 'RGBA')


def fibres(c, n, seed, col=PAPER_DEEP, w=1.4):
    rnd = random.Random(seed)
    for _ in range(n):
        x, y = rnd.uniform(0, c.w), rnd.uniform(0, c.h)
        a = rnd.uniform(0, math.pi)
        L = rnd.uniform(8, 26)
        mx, my = x + math.cos(a) * L / 2 + rnd.uniform(-3, 3), y + math.sin(a) * L / 2 + rnd.uniform(-3, 3)
        ex, ey = x + math.cos(a) * L, y + math.sin(a) * L
        c.line(bez((x, y), (mx, my), (mx, my), (ex, ey), 8), col, w)


def reg_mark(c, x, y, r=16, col=INK_SOFT, w=2.2):
    c.ring(x, y, r, r, col, w)
    c.line([(x - r - 12, y), (x + r + 12, y)], col, w, cap=False)
    c.line([(x, y - r - 12), (x, y + r + 12)], col, w, cap=False)
    c.ring(x, y, r * 0.45, r * 0.45, col, w)


# ============================================================================
# Backgrounds
# ============================================================================
def paper_bg():
    W, H = 1080, 1920
    c = Cv(W, H, PAPER)
    fibres(c, 260, 11)
    m = 64
    for x, y in ((m, m), (W - m, m), (m, H - m), (W - m, H - m)):
        reg_mark(c, x, y)
    # crop marks
    for x, y, dx, dy in ((26, 26, 1, 1), (W - 26, 26, -1, 1), (26, H - 26, 1, -1), (W - 26, H - 26, -1, -1)):
        c.line([(x + dx * 70, y), (x + dx * 104, y)], INK_SOFT, 2, cap=False)
        c.line([(x, y + dy * 70), (x, y + dy * 104)], INK_SOFT, 2, cap=False)
    # printer's colour bar, small, along the bottom edge
    cols = [INK, PINK, MINT, GOLD, CHERRY, SPONGE]
    x0 = W / 2 - len(cols) * 26 / 2
    for i, col in enumerate(cols):
        c.rect(x0 + i * 26 + 3, H - 40, x0 + i * 26 + 23, H - 24, fill=col, ol=INK_SOFT, w=1.5)
    return grain(c.out(), 1.0, 5)


def shop_facade():
    W, H = 1080, 1920
    c = Cv(W, H, PAPER)
    fibres(c, 160, 21)
    # --- plaster texture: little trowel strokes + soft dot patches
    rnd = random.Random(4)
    for _ in range(70):
        x, y = rnd.uniform(70, 1010), rnd.uniform(400, 1660)
        L = rnd.uniform(14, 34)
        c.line(bez((x, y), (x + L * 0.3, y - 4), (x + L * 0.7, y + 4), (x + L, y), 6), A(INK_SOFT, 0.22), 1.6)
    # --- cornice
    c.rect(-10, -10, W + 10, 52, fill=BOARD, w=6)
    for x in range(10, W, 40):
        c.rect(x, 58, x + 22, 76, fill=PAPER_DEEP, w=3)
    c.line([(-10, 54), (W + 10, 54)], INK, 4, cap=False)
    # --- empty awning band (the awning image sits on it)
    c.rect(-10, 82, W + 10, 384, fill=PAPER_DEEP, w=6)
    sh = c.mask()
    sh.rect(0, 82, W, 132, fill=255, ol=None)
    c.halftone(sh, alpha=0.4)
    # --- pilasters
    for x0 in (8, W - 72):
        c.rect(x0, 384, x0 + 64, 1660, fill=PAPER_DEEP, w=5)
        c.rect(x0 - 8, 384, x0 + 72, 420, fill=PAPER_DEEP, w=5)  # capital
        c.rect(x0 - 8, 1620, x0 + 72, 1664, fill=PAPER_DEEP, w=5)  # base
        for fx in (x0 + 18, x0 + 32, x0 + 46):
            c.line([(fx, 440), (fx, 1600)], A(INK_SOFT, 0.7), 2.2)
        m = c.mask()
        m.rect(x0 + 40, 420, x0 + 64, 1620, fill=255, ol=None)
        c.halftone(m, alpha=0.45)
    # --- window
    wx0, wy0, wx1, wy1 = 104, 410, 976, 1078
    c.rect(wx0, wy0, wx1, wy1, fill=BOARD, w=6, r=6)
    gx0, gy0, gx1, gy1 = wx0 + 28, wy0 + 28, wx1 - 28, wy1 - 28
    c.rect(gx0, gy0, gx1, gy1, fill=PAPER_DEEP, w=5)
    glass = c.mask()
    glass.rect(gx0 + 3, gy0 + 3, gx1 - 3, gy1 - 3, fill=255, ol=None)
    c.radial_light(gx0 + 300, gy0 + 220, 560, CREAM, 0.95, glass)
    # transom panes along the top of the window
    ty = gy0 + 86
    c.line([(gx0, ty), (gx1, ty)], INK, 5, cap=False)
    c.rect(gx0, ty - 4, gx1, ty + 8, fill=BOARD, w=4)
    for i in range(1, 6):
        x = gx0 + (gx1 - gx0) * i / 6
        c.rect(x - 5, gy0, x + 5, ty, fill=BOARD, w=3)
    # glare streaks on the glass
    for (x, y, L) in ((gx1 - 210, gy0 + 140, 150), (gx1 - 160, gy0 + 140, 90), (gx0 + 60, gy1 - 120, 70)):
        c.line([(x, y + L), (x + L * 0.55, y)], A(CREAM, 0.9), 9)
    # inner shadow on the glass (top + left)
    m = c.mask()
    m.rect(gx0, gy0, gx1, gy0 + 22, fill=255, ol=None)
    m.rect(gx0, gy0, gx0 + 20, gy1, fill=255, ol=None)
    c.halftone(m, alpha=0.5)
    # dotted guide arcs marking the window, manual-plate style
    c.dotted([(gx0 + 24, gy1 - 18), (gx1 - 24, gy1 - 18)], A(INK_SOFT, 0.55), 1.8, 12)
    # sill
    c.rect(wx0 - 22, wy1 - 4, wx1 + 22, wy1 + 26, fill=PAPER_DEEP, w=5, r=4)
    c.rect(wx0 - 8, wy1 + 26, wx1 + 8, wy1 + 40, fill=BOARD, w=4)
    for x in range(wx0 + 30, wx1 - 10, 120):
        if 280 < x < 770:
            continue
        c.poly([(x, wy1 + 40), (x + 30, wy1 + 40), (x + 15, wy1 + 64)], fill=PAPER_DEEP, w=3)
    m = c.mask()
    m.rect(wx0, wy1 + 40, wx1, wy1 + 80, fill=255, ol=None)
    c.halftone(m, alpha=0.45)
    # --- brick zone (sketched bricks, not every brick)
    rnd = random.Random(9)
    for row, y in enumerate(range(1150, 1630, 34)):
        off = 0 if row % 2 == 0 else 42
        for x in range(72 - off, 1010, 84):
            if 330 < x + 42 < 750:  # behind the door frame
                continue
            if rnd.random() < 0.42:
                bx0, bx1 = max(74, x), min(1006, x + 78)
                if bx1 - bx0 < 20:
                    continue
                c.rect(bx0, y, bx1, y + 28, fill=PAPER_DEEP, ol=A(INK_SOFT, 0.85), w=2.2, r=3)
                if rnd.random() < 0.5:
                    c.line([(bx0 + 8, y + 22), (bx0 + 30, y + 22)], A(INK_SOFT, 0.5), 1.6)
    # wainscot plinth
    c.rect(72, 1630, 1008, 1664, fill=BOARD, w=4)
    # --- door
    dx0, dx1 = 340, 740
    dcx = (dx0 + dx1) / 2
    c.rect(dx0 - 30, 1160, dx1 + 30, 1704, fill=BOARD, w=6, r=4)  # frame
    c.poly([(dx0 - 50, 1162), (dx1 + 50, 1162), (dx1 + 30, 1140), (dx0 - 30, 1140)], fill=PAPER_DEEP, w=5)
    # transom fan light
    ty0, ty1 = 1180, 1240
    c.rect(dx0, ty0, dx1, ty1, fill=PAPER_DEEP, w=5)
    tg = c.mask()
    tg.rect(dx0 + 3, ty0 + 3, dx1 - 3, ty1 - 3, fill=255, ol=None)
    c.radial_light(dcx, ty1, 240, CREAM, 0.95, tg)
    for k in range(9):
        x = dx0 + 20 + (dx1 - dx0 - 40) * k / 8
        c.line([(dcx, ty1 - 2), (x, ty0 + 3)], INK, 3, cap=False)
    c.poly(ell_pts(dcx, ty1, 38, 34, 180, 360, 24), fill=PAPER_DEEP, w=3)
    c.rect(dx0 - 4, ty1 - 2, dx1 + 4, ty1 + 14, fill=BOARD, w=4)
    # door leaf
    ly0 = ty1 + 14
    c.rect(dx0, ly0, dx1, 1700, fill=BOARD, w=5)
    for x in range(dx0 + 40, dx1, 52):
        c.line([(x, ly0 + 14), (x, 1690)], A(INK, 0.28), 2.2, cap=False)
    # the plate area (the Order Books plate text is drawn here in code)
    px0, py0, px1, py1 = dx0 + 26, ly0 + 26, dx1 - 26, ly0 + 266
    m = c.mask()
    m.rect(px0 + 8, py0 + 10, px1 + 8, py1 + 10, fill=255, ol=None)
    c.halftone(m, alpha=0.55, clip=True)
    c.rect(px0, py0, px1, py1, fill=PAPER_DEEP, w=4)
    c.rect(px0 + 12, py0 + 12, px1 - 12, py1 - 12, ol=INK, w=1.8)
    c.dotted([(px0 + 22, py1 - 56), (px1 - 22, py1 - 56)], A(INK_SOFT, 0.7), 2, 10)
    for x, y, sx, sy in ((px0, py0, 1, 1), (px1, py0, -1, 1), (px0, py1, 1, -1), (px1, py1, -1, -1)):
        c.line([(x - sx * 10, y), (x - sx * 22, y)], INK, 2, cap=False)
        c.line([(x, y - sy * 10), (x, y - sy * 22)], INK, 2, cap=False)
    # lower panel
    c.rect(dx0 + 36, 1566, dx1 - 36, 1680, fill=BOARD, w=4, r=4)
    c.rect(dx0 + 50, 1580, dx1 - 50, 1666, ol=A(INK, 0.55), w=2.2, r=3)
    # handle
    c.ell(dx1 - 40, 1544, 12, 12, fill=PAPER_DEEP, w=4)
    c.ell(dx1 - 40, 1544, 4, 4, fill=INK, w=0)
    # door shadow (recess, left side)
    m = c.mask()
    m.rect(dx0, ly0, dx0 + 26, 1700, fill=255, ol=None)
    c.halftone(m, alpha=0.55)
    # step
    c.rect(dx0 - 46, 1690, dx1 + 46, 1712, fill=PAPER_DEEP, w=4, r=3)
    # --- counter strip
    cy0 = 1712
    c.rect(-10, cy0, W + 10, cy0 + 40, fill=PAPER_DEEP, w=6)
    c.rect(-10, cy0 + 40, W + 10, H + 10, fill=BOARD, w=6)
    for x in range(0, W, 90):
        c.line([(x, cy0 + 70), (x, H)], A(INK, 0.45), 2.4, cap=False)
        c.line([(x + 46, cy0 + 120), (x + 46, cy0 + 150)], A(INK, 0.25), 2, cap=False)
    # doily scallops along the counter edge
    for x in range(-20, W + 40, 40):
        c.poly(ell_pts(x, cy0 + 40, 20, 18, 0, 180, 20), fill=CREAM, w=3)
        c.dot(x, cy0 + 50, 3.2, PAPER_DEEP)
    c.line([(-10, cy0 + 40), (W + 10, cy0 + 40)], INK, 4, cap=False)
    m = c.mask()
    m.rect(0, cy0 + 58, W, cy0 + 110, fill=255, ol=None)
    c.halftone(m, alpha=0.5)
    # registration marks near the top corners (manual plate)
    for x in (40, W - 40):
        reg_mark(c, x, 30, 9, PAPER_DEEP, 2)
    return grain(c.out(), 0.7, 6)


# ============================================================================
# Awnings
# ============================================================================
def awning(kind):
    W, H = 1080, 300
    c = Cv(W, H)
    specs = {
        'pink': (PINK, CREAM, PINK_DEEP),
        'mint': (MINT, CREAM, MINT_DEEP),
        'cocoa': (BOARD, PAPER_DEEP, INK),
        'lemon': (GOLD, CREAM, BOARD),
    }
    a, b, deep = specs[kind]
    sw = 90
    top, val_top, val_bot, sc_ry = 22, 186, 228, 52
    sil = [(0, top), (W, top), (W, val_bot)]
    for k in range(11, -1, -1):
        cx = sw / 2 + k * sw
        sil += ell_pts(cx, val_bot, sw / 2, sc_ry, 0, 180, 24)
    sil += [(0, val_bot)]
    m = c.mask()
    m.poly(sil, fill=255, ol=None)
    lay = c.layer()
    for k in range(12):
        col = a if k % 2 == 0 else b
        lay.rect(k * sw, 0, (k + 1) * sw, H, fill=col, ol=None, w=0)
        if k % 2 == 0:
            if kind == 'pink':
                for t in range(-H, sw + H, 18):
                    lay.line([(k * sw + t, 0), (k * sw + t + H, H)], deep, 4, cap=False)
            elif kind == 'mint':
                for yy in range(0, H, 22):
                    for xx in range(9, sw, 22):
                        lay.dot(k * sw + xx + (11 if (yy // 22) % 2 else 0) - 5, yy + 8, 4.2, deep)
            elif kind == 'lemon':
                for yy in range(16, H, 40):
                    lay.line([(k * sw + 20, yy), (k * sw + 45, yy + 12), (k * sw + 70, yy)], BOARD, 3)
            else:
                lay.line([(k * sw + sw / 2, 0), (k * sw + sw / 2, H)], A(INK, 0.35), 3, cap=False)
    c.comp(lay, m)
    # folds on the canvas
    for k in range(1, 12):
        c.line([(k * sw, top), (k * sw, val_top)], A(INK, 0.55), 2.2, cap=False)
    # shade under the rod and under the valance fold
    sm = c.mask()
    sm.rect(0, top, W, top + 34, fill=255, ol=None)
    sm.rect(0, val_top, W, val_top + 22, fill=255, ol=None)
    c.halftone(sm, alpha=0.55)
    # valance line + scallop seams
    c.line([(0, val_top), (W, val_top)], INK, 5, cap=False)
    for k in range(1, 12):
        c.line([(k * sw, val_top), (k * sw, val_bot)], INK, 3, cap=False)
    c.poly(sil, None, INK, 6)
    # piped bead trim along the valance
    for x in range(15, W, 30):
        c.ell(x, val_top, 7.5, 7.5, fill=CREAM, w=3)
    # rod with finials
    c.rect(-6, 6, W + 6, 26, fill=BOARD, w=5, r=10)
    for x in (16, W - 16):
        c.ell(x, 16, 15, 15, fill=BOARD, w=5)
        c.ell(x - 4, 12, 4, 4, fill=PAPER_DEEP, w=0)
    return c.out()


# ============================================================================
# Shop props
# ============================================================================
def chalkboard():
    W, H = 360, 420
    c = Cv(W, H)
    # A-frame legs behind
    c.line([(70, 300), (34, 412)], INK, 26)
    c.line([(70, 300), (34, 412)], BOARD, 14)
    c.line([(290, 300), (326, 412)], INK, 26)
    c.line([(290, 300), (326, 412)], BOARD, 14)
    c.line([(50, 372), (310, 372)], INK, 16)
    c.line([(50, 372), (310, 372)], BOARD, 6)
    # frame
    c.rect(18, 10, 342, 330, fill=BOARD, w=6, r=14)
    for x0, y0, x1, y1 in ((30, 20, 330, 20), (30, 320, 330, 320)):
        c.line([(x0, y0), (x1, y1)], A(INK, 0.3), 2, cap=False)
    # board
    c.rect(42, 34, 318, 296, fill=INK, w=4, r=4)
    rnd = random.Random(2)
    for _ in range(12):
        x, y = rnd.uniform(70, 290), rnd.uniform(60, 270)
        c.ell(x, y, rnd.uniform(20, 60), rnd.uniform(8, 20), fill=A(CREAM, 0.04), w=0)
    # chalk border + corner swirls
    c.dashed([(56, 48), (304, 48), (304, 282), (56, 282)], A(CREAM, 0.6), 2.2, 9, 7, closed=True)
    for x, y, s in ((70, 64, 1), (290, 64, -1)):
        c.line([(x, y + 12), (x + s * 6, y), (x + s * 14, y + 8), (x + s * 8, y + 14)], A(CREAM, 0.55), 2.2)
    for x in (74, 286):
        c.line([(x - 7, 266), (x + 7, 266)], A(CREAM, 0.5), 2.2)
        c.line([(x, 259), (x, 273)], A(CREAM, 0.5), 2.2)
    # ledge + chalk
    c.rect(36, 300, 324, 318, fill=BOARD, w=5, r=4)
    c.rect(220, 290, 262, 302, fill=CREAM, w=3, r=5)
    c.rect(96, 293, 120, 302, fill=PINK, w=3, r=4)
    m = c.mask()
    m.rect(18, 316, 342, 330, fill=255, ol=None)
    m.rect(318, 10, 342, 330, fill=255, ol=None)
    c.halftone(m, alpha=0.5)
    return c.out()


def service_bell():
    W, H = 300, 360
    c = Cv(W, H)
    # stand: base, column, top slab
    c.ell(150, 336, 104, 18, fill=BOARD, w=5)
    c.rect(46, 316, 254, 336, fill=BOARD, w=0)
    c.line([(46, 316), (46, 336)], INK, 5)
    c.line([(254, 316), (254, 336)], INK, 5)
    c.ell(150, 316, 104, 18, fill=BOARD, w=5)
    c.poly([(116, 316), (184, 316), (172, 196), (128, 196)], fill=BOARD, w=5)
    for x in (140, 160):
        c.line([(x, 206), (x - 2 if x < 150 else x + 2, 306)], A(INK, 0.4), 2.2, cap=False)
    c.rect(36, 178, 264, 206, fill=BOARD, w=5, r=6)
    c.line([(44, 190), (256, 190)], A(INK, 0.3), 2, cap=False)
    # bell base plate
    c.ell(150, 166, 104, 16, fill=PAPER_DEEP, w=5)
    c.rect(46, 162, 254, 172, fill=PAPER_DEEP, w=0)
    c.ell(150, 160, 104, 16, fill=PAPER_DEEP, w=5)
    # dome
    dome = ell_pts(150, 158, 88, 96, 180, 360, 60)
    c.poly(dome, fill=GOLD, w=6)
    c.line([(150 - 90, 158), (150 + 90, 158)], INK, 6)
    # shading + highlight
    m = c.mask()
    m.poly(ell_pts(166, 158, 72, 92, 250, 360, 40) + [(166, 158)], fill=255, ol=None)
    c.halftone(m, alpha=0.55)
    c.arc(150, 158, 66, 74, 200, 245, CREAM, 9)
    c.dot(116, 104, 5, CREAM)
    c.line([(80, 146), (220, 146)], A(INK, 0.35), 2.2, cap=False)
    # plunger
    c.rect(144, 40, 156, 66, fill=PAPER_DEEP, w=4)
    c.ell(150, 36, 20, 12, fill=GOLD, w=5)
    c.arc(150, 34, 12, 6, 200, 300, CREAM, 3)
    # little motion ticks (rings when tapped)
    for a in (-1, 1):
        c.line([(150 + a * 44, 22), (150 + a * 58, 12)], INK, 4)
        c.line([(150 + a * 52, 40), (150 + a * 70, 36)], INK, 4)
    return c.out()


def tip_jar():
    W, H = 220, 280
    c = Cv(W, H)
    body = [(52, 60), (168, 60)] + bez((168, 60), (176, 72), (198, 80), (198, 110), 10)[1:] + \
           [(198, 236)] + bez((198, 236), (198, 262), (184, 272), (160, 272), 10)[1:] + \
           [(60, 272)] + bez((60, 272), (36, 272), (22, 262), (22, 236), 10)[1:] + [(22, 110)] + \
           bez((22, 110), (22, 80), (44, 72), (52, 60), 10)[1:]
    c.poly(body, fill=A(CREAM, 0.72), ol=None)
    gm = c.mask()
    gm.poly(body, fill=255, ol=None)
    c.radial_light(80, 150, 120, CREAM, 0.7, gm)
    # folded tip slips inside (no coins)
    for (x, y, t, col) in ((66, 246, -14, PAPER_DEEP), (114, 252, 8, CREAM), (158, 244, 18, PAPER_DEEP),
                           (92, 222, 24, CREAM), (138, 218, -20, PAPER_DEEP), (112, 196, -4, CREAM)):
        slip = rot_pts([(x - 26, y - 11), (x + 26, y - 11), (x + 26, y + 11), (x - 26, y + 11)], t, x, y)
        c.poly(slip, fill=col, w=3)
        fold = rot_pts([(x, y - 11), (x, y + 11)], t, x, y)
        c.line(fold, A(INK, 0.45), 2)
        c.ell(*rot_pts([(x + 12, y)], t, x, y)[0], 4, 4, fill=PINK, w=0)
    # glass sheen
    c.line([(40, 120), (40, 230)], CREAM, 10)
    c.line([(56, 110), (56, 140)], CREAM, 6)
    c.poly(body, None, INK, 5)
    # rim and twine
    c.rect(44, 40, 176, 62, fill=PAPER_DEEP, w=5, r=6)
    c.rect(40, 18, 180, 42, fill=BOARD, w=5, r=8)
    for x in range(52, 176, 12):
        c.line([(x, 22), (x + 8, 38)], A(INK, 0.45), 2, cap=False)
    # label
    c.rect(56, 112, 164, 170, fill=PAPER_DEEP, w=4, r=4)
    c.dashed([(64, 120), (156, 120), (156, 162), (64, 162)], INK_SOFT, 1.6, 6, 5, closed=True)
    c.text(110, 142, 'TIPS', 30, INK)
    m = c.mask()
    m.rect(170, 70, 200, 270, fill=255, ol=None)
    c.halftone(m, alpha=0.45)
    return c.out()


def mini_rosette(c, x, y, r, col, deep, tails=True):
    if tails:
        for dx, ang in ((-0.35, 1), (0.35, -1)):
            tx = x + dx * r
            pts = [(tx - r * 0.28, y + r * 0.3), (tx + r * 0.28, y + r * 0.3),
                   (tx + r * 0.28 - ang * r * 0.35, y + r * 1.9), (tx - ang * r * 0.35, y + r * 1.6),
                   (tx - r * 0.28 - ang * r * 0.35, y + r * 1.9)]
            c.poly(pts, fill=col, w=3)
    n = 16
    star = []
    for i in range(n * 2):
        a = math.pi * i / n
        rr = r if i % 2 == 0 else r * 0.8
        star.append((x + math.cos(a) * rr, y + math.sin(a) * rr))
    c.poly(star, fill=col, w=3)
    c.ell(x, y, r * 0.5, r * 0.5, fill=CREAM, w=3)
    c.ell(x, y, r * 0.22, r * 0.22, fill=deep, w=0)


def ribbon_board():
    W, H = 300, 260
    c = Cv(W, H)
    c.rect(10, 12, 290, 250, fill=BOARD, w=6, r=12)
    c.rect(32, 34, 268, 228, fill=SPONGE, w=4, r=4)
    rnd = random.Random(5)
    for _ in range(260):
        c.dot(rnd.uniform(38, 262), rnd.uniform(40, 222), rnd.uniform(0.9, 2.1), A(BOARD, rnd.uniform(0.35, 0.7)))
    m = c.mask()
    m.rect(32, 34, 268, 52, fill=255, ol=None)
    m.rect(32, 34, 50, 228, fill=255, ol=None)
    c.halftone(m, alpha=0.55)
    # pinned rosettes
    mini_rosette(c, 88, 92, 34, PINK, PINK_DEEP)
    mini_rosette(c, 212, 92, 34, MINT, MINT_DEEP)
    for x in (88, 212):
        c.ell(x, 92, 6, 6, fill=CHERRY, w=2.5)
    # pinned card (the count is drawn here in code)
    card = rot_pts([(96, 168), (204, 168), (204, 218), (96, 218)], -2, 150, 193)
    c.poly([(x + 4, y + 5) for x, y in card], fill=A(INK_SOFT, 0.35), ol=None)
    c.poly(card, fill=PAPER, w=3.5)
    c.ell(150, 172, 6, 6, fill=GOLD, w=2.5)
    # frame grain
    for y in (22, 240):
        c.line([(30, y), (270, y)], A(INK, 0.3), 2, cap=False)
    return c.out()


def apron_hook():
    W, H = 200, 300
    c = Cv(W, H)
    # peg rail
    c.rect(44, 8, 156, 44, fill=BOARD, w=5, r=8)
    c.ell(60, 26, 4, 4, fill=INK, w=0)
    c.ell(140, 26, 4, 4, fill=INK, w=0)
    # neck strap loop over the peg
    c.line(bez((100, 34), (64, 40), (64, 70), (70, 96), 20), INK, 10)
    c.line(bez((100, 34), (64, 40), (64, 70), (70, 96), 20), PINK, 4)
    c.line(bez((100, 34), (136, 40), (136, 70), (130, 96), 20), INK, 10)
    c.line(bez((100, 34), (136, 40), (136, 70), (130, 96), 20), PINK, 4)
    # apron body
    hem = bez((26, 270), (60, 292), (140, 292), (174, 270), 24)
    body = [(66, 92), (134, 92), (138, 150), (150, 152)] + \
           bez((150, 152), (170, 190), (176, 240), (174, 270), 12)[1:] + list(reversed(hem))[1:] + \
           bez((26, 270), (24, 240), (30, 190), (50, 152), 12)[1:] + [(62, 150)]
    c.poly(body, fill=CREAM, w=5)
    # pink piping trim along the hem
    c.line([(x, y - 9) for x, y in hem], PINK, 6)
    # waist band + ties
    c.rect(44, 146, 156, 162, fill=PINK, w=4, r=3)
    c.line(bez((48, 158), (30, 176), (22, 200), (30, 226), 16), INK, 10)
    c.line(bez((48, 158), (30, 176), (22, 200), (30, 226), 16), PINK, 4)
    c.line(bez((152, 158), (172, 180), (178, 204), (168, 228), 16), INK, 10)
    c.line(bez((152, 158), (172, 180), (178, 204), (168, 228), 16), PINK, 4)
    # pocket with pink stripes
    pk = c.mask()
    pk.rect(72, 194, 128, 240, fill=255, ol=None, r=6)
    lay = c.layer()
    lay.rect(60, 180, 140, 250, fill=PINK, ol=None, w=0)
    for t in range(-80, 120, 12):
        lay.line([(60 + t, 250), (60 + t + 70, 180)], PINK_DEEP, 3, cap=False)
    c.comp(lay, pk)
    c.rect(72, 194, 128, 240, ol=INK, w=4, r=6)
    c.dashed([(78, 202), (122, 202)], INK, 1.6, 5, 4)
    # folds + shade
    c.line(bez((88, 168), (84, 200), (80, 240), (76, 280), 12), A(INK, 0.4), 2.2)
    c.line(bez((140, 170), (146, 210), (150, 250), (150, 282), 12), A(INK, 0.4), 2.2)
    m = c.mask()
    m.poly([(142, 150), (180, 150), (180, 296), (146, 296)], fill=255, ol=None)
    c.halftone(m, alpha=0.5)
    # peg on top
    c.ell(100, 30, 14, 14, fill=BOARD, w=5)
    c.ell(96, 26, 4, 4, fill=PAPER_DEEP, w=0)
    return c.out()


def teapot():
    W, H = 220, 180
    c = Cv(W, H)
    # handle (behind)
    c.arc(170, 104, 34, 38, -80, 90, INK, 18)
    c.arc(170, 104, 34, 38, -80, 90, MINT, 8)
    # spout
    sp = bez((70, 118), (40, 120), (30, 96), (12, 74), 16) + bez((22, 68), (40, 86), (52, 92), (76, 92), 16)
    c.poly(sp, fill=MINT, w=5)
    # body
    c.ell(110, 112, 72, 56, fill=MINT, w=6)
    lay = c.layer()
    for yy in range(60, 170, 16):
        for xx in range(40, 184, 16):
            lay.dot(xx + (8 if (yy // 16) % 2 else 0), yy, 3.2, MINT_DEEP)
    bm = c.mask()
    bm.ell(110, 112, 66, 50, fill=255, ol=None)
    c.comp(lay, bm)
    # cream band
    c.line(ell_pts(110, 112, 70, 14, 0, 180, 40), INK, 14, cap=False)
    c.line(ell_pts(110, 112, 70, 14, 0, 180, 40), CREAM, 7, cap=False)
    # lid + knob
    c.ell(110, 62, 42, 10, fill=MINT, w=5)
    c.ell(110, 50, 12, 9, fill=CREAM, w=4)
    # base
    c.rect(68, 160, 152, 172, fill=MINT_DEEP, w=4, r=4)
    # shade + highlight
    m = c.mask()
    m.poly(ell_pts(124, 112, 58, 52, -70, 90, 30) + [(124, 112)], fill=255, ol=None)
    c.halftone(m, alpha=0.5)
    c.arc(110, 112, 54, 40, 200, 250, CREAM, 6)
    return c.out()


def shelf():
    W, H = 1000, 80
    c = Cv(W, H)
    for x in (90, 910):
        c.poly([(x - 14, 46), (x + 14, 46), (x + 14, 76), (x, 76)], fill=BOARD, w=4)
    c.rect(6, 12, 994, 28, fill=PAPER_DEEP, w=4, r=3)
    c.rect(6, 28, 994, 50, fill=BOARD, w=4, r=3)
    for x in range(40, 990, 140):
        c.line([(x, 34), (x + 60, 34)], A(INK, 0.35), 2, cap=False)
    # doily scallops along the front
    for x in range(22, 990, 28):
        c.poly(ell_pts(x, 50, 14, 10, 0, 180, 14), fill=CREAM, w=2.5)
    c.line([(6, 50), (994, 50)], INK, 3, cap=False)
    m = c.mask()
    m.rect(0, 12, 1000, 18, fill=255, ol=None)
    c.halftone(m, alpha=0.4)
    return c.out()


# ============================================================================
# Cake + turntable
# ============================================================================
def sponge_tile():
    S = 512
    c = Cv(S, S, SPONGE)
    rnd = random.Random(17)

    def wrap(fn, x, y, pad=40):
        for dx in (-S, 0, S):
            for dy in (-S, 0, S):
                if -pad < x + dx < S + pad and -pad < y + dy < S + pad:
                    fn(x + dx, y + dy)

    # soft crumb streaks
    for _ in range(36):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        L = rnd.uniform(30, 80)
        wrap(lambda X, Y: c.line([(X, Y), (X + L, Y + rnd.uniform(-3, 3))], A(PAPER_DEEP, 0.7), 3), x, y, 90)
    # air holes
    for _ in range(330):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        r = rnd.choice([1.6, 2.2, 2.8, 3.4, 4.5, 6.0]) * rnd.uniform(0.8, 1.2)
        ry = r * rnd.uniform(0.55, 0.9)

        def hole(X, Y, r=r, ry=ry):
            c.ell(X, Y + 1.2, r, ry, fill=A(PAPER_DEEP, 0.9), w=0)
            c.ell(X, Y, r, ry, fill=A(BOARD, 0.42), w=0)

        wrap(hole, x, y)
    # tiny highlights
    for _ in range(120):
        x, y = rnd.uniform(0, S), rnd.uniform(0, S)
        wrap(lambda X, Y: c.dot(X, Y, 1.4, A(PAPER, 0.8)), x, y)
    img = c.out()
    # halftone shading, sampled on a 512-periodic grid (pitch 8 divides 512)
    arr = np.asarray(img, np.float32)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    du = np.mod(xx, 8) - 4
    dv = np.mod(yy + (np.floor(xx / 8) % 2) * 4, 8) - 4
    d = np.sqrt(du * du + dv * dv)
    dots = np.clip(1.4 - d + 0.5, 0, 1)
    shade = 0.5 + 0.5 * np.sin(2 * math.pi * (xx / S * 2 + yy / S))  # periodic
    a = dots * shade * 0.18
    soft = np.array(INK_SOFT[:3], np.float32)
    arr[..., :3] = arr[..., :3] * (1 - a[..., None]) + soft * a[..., None]
    return Image.fromarray(arr.astype(np.uint8), 'RGBA')


def turntable():
    W, H = 900, 180
    c = Cv(W, H)
    # base
    c.ell(450, 160, 210, 16, fill=BOARD, w=5)
    c.rect(240, 146, 660, 160, fill=BOARD, w=0)
    c.line([(240, 146), (240, 160)], INK, 5)
    c.line([(660, 146), (660, 160)], INK, 5)
    c.ell(450, 146, 210, 16, fill=PAPER_DEEP, w=5)
    # column
    c.poly([(410, 146), (490, 146), (474, 86), (426, 86)], fill=BOARD, w=5)
    c.line([(440, 96), (436, 140)], A(CREAM, 0.6), 4)
    # disc side
    c.ell(450, 72, 438, 22, fill=BOARD, w=6)
    c.rect(12, 46, 888, 72, fill=BOARD, w=0)
    c.line([(12, 46), (12, 72)], INK, 6)
    c.line([(888, 46), (888, 72)], INK, 6)
    # rotation ticks on the rim
    for i in range(-20, 21):
        x = 450 + 438 * math.sin(i / 20 * 1.45)
        c.line([(x, 54), (x, 66)], PAPER_DEEP, 3)
    # disc top
    c.ell(450, 46, 438, 22, fill=PAPER_DEEP, w=6)
    c.ring(450, 46, 380, 16, A(INK_SOFT, 0.7), 2.2)
    m = c.mask()
    m.rect(450, 46, 900, 90, fill=255, ol=None)
    m.rect(450, 86, 900, 180, fill=255, ol=None)
    c.halftone(m, alpha=0.5)
    return c.out()


# ============================================================================
# Piping bags + nozzles
# ============================================================================
BAG_WINDOW = (62, 112, 198, 262)


def bag_edge(t, side):
    """Body silhouette x at height t (0 top .. 1 tip) for side -1/1."""
    pass


def bag(right=False):
    W, H = 260, 420
    c = Cv(W, H)
    left_edge = bez((104, 60), (30, 96), (16, 180), (112, 352), 40)
    right_edge = bez((156, 60), (230, 96), (244, 180), (148, 352), 40)
    body = left_edge + list(reversed(right_edge))
    c.poly(body, fill=CREAM, w=0, ol=None)
    # canvas weave texture (very light)
    lay = c.layer()
    for y in range(60, 352, 7):
        lay.line([(0, y), (W, y + 3)], A(PAPER_DEEP, 0.9), 1.4, cap=False)
    bm = c.mask()
    bm.poly(body, fill=255, ol=None)
    c.comp(lay, bm)
    # shading on the far side
    m = c.mask()
    m.poly(bez((156, 60), (230, 96), (244, 180), (148, 352), 40) +
           list(reversed(bez((140, 66), (196, 110), (206, 190), (136, 352), 40))), fill=255, ol=None)
    c.halftone(m, alpha=0.6)
    # creases
    c.line(bez((118, 70), (90, 140), (100, 260), (124, 346), 20), A(INK, 0.45), 2.4)
    c.line(bez((146, 72), (176, 110), (180, 200), (140, 340), 20), A(INK, 0.35), 2.2)
    # window hole (frosting is drawn behind it in code)
    x0, y0, x1, y1 = BAG_WINDOW
    win = bez((x0 + 30, y0), (x0 - 6, y0 + 30), (x0 + 6, y1 - 50), (126, y1 + 14), 24)
    win = win + list(reversed(mirror_pts(win, 260)))
    wm = c.mask()
    wm.poly(win, fill=255, ol=None)
    # stitching around the window
    c.dashed(win, INK_SOFT, 2.0, 7, 6, closed=True) if False else None
    c.punch(wm)
    grown = [(130 + (x - 130) * 1.12, 187 + (y - 187) * 1.10) for x, y in win]
    c.dashed(grown, INK_SOFT, 2.0, 7, 6, closed=True)
    c.poly(win, None, INK, 4)
    # outline
    c.poly(body, None, INK, 6)
    # gathered, twisted top + twine tie
    top = [(104, 62), (108, 34), (96, 8), (118, 16), (130, 4), (142, 16), (164, 8), (152, 34), (156, 62)]
    c.poly(top, fill=CREAM, w=5)
    for x in (116, 130, 144):
        c.line([(x, 20), (x + 2, 48)], A(INK, 0.45), 2)
    c.rect(98, 44, 162, 60, fill=BOARD, w=4, r=5)
    c.line(bez((100, 52), (82, 60), (78, 80), (88, 92), 12), INK, 7)
    c.line(bez((100, 52), (82, 60), (78, 80), (88, 92), 12), BOARD, 3)
    # coupler ring + tip, pointing straight down
    c.rect(104, 344, 156, 364, fill=PAPER_DEEP, w=5, r=4)
    c.line([(110, 354), (150, 354)], A(INK, 0.4), 2, cap=False)
    tip = [(110, 364), (150, 364), (136, 412), (124, 412)]
    c.poly(tip, fill=CREAM, w=5)
    c.line([(118, 370), (126, 404)], PAPER_DEEP, 3)
    c.ell(130, 413, 7, 3, fill=INK, w=0)
    img = c.out()
    if right:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
    return img


def nozzle(kind):
    """Drawn at 4x, then cropped to its content and fitted to 96x96."""
    W, H = 96, 96
    c = Cv(W, H, ss=6)
    # collar
    c.rect(22, 6, 74, 20, fill=PAPER_DEEP, w=4, r=3)
    c.line([(28, 13), (68, 13)], A(INK, 0.4), 1.6, cap=False)
    if kind == 'round':
        body = [(26, 20), (70, 20), (56, 76), (40, 76)]
        c.poly(body, fill=CREAM, w=4)
        c.ell(48, 78, 9, 5, fill=PAPER_DEEP, w=3.5)
        c.ell(48, 78, 4.5, 2.4, fill=INK, w=0)
        c.ell(48, 90, 5, 5, fill=INK, w=0)  # bead of frosting style: round
    elif kind == 'star':
        body = [(26, 20), (70, 20), (60, 70), (36, 70)]
        c.poly(body, fill=CREAM, w=4)
        teeth = []
        for i in range(7):
            x = 34 + i * 4.67
            teeth.append((x, 70 if i % 2 == 0 else 70))
            teeth.append((x + 2.3, 86 if i % 2 == 0 else 78))
        pts = [(34, 68)] + [(34 + i * 28 / 10, 88 if i % 2 else 72) for i in range(11)] + [(62, 68)]
        c.poly(pts, fill=CREAM, w=3.5)
        for x in (38, 44, 50, 56):
            c.line([(x - (48 - x) * 0.25, 26), (x, 66)], A(INK, 0.45), 1.8)
    elif kind == 'petal':
        body = [(26, 20), (70, 20), (58, 66), (38, 76)]
        c.poly(body, fill=CREAM, w=4)
        # slanted teardrop opening
        tear = rot_pts(ell_pts(48, 78, 18, 6, n=30), -22, 48, 78)
        c.poly(tear, fill=PAPER_DEEP, w=3.5)
        c.line(rot_pts([(36, 78), (60, 78)], -22, 48, 78), INK, 3)
    elif kind == 'ruffle':
        body = [(30, 20), (66, 20), (58, 56), (38, 56)]
        c.poly(body, fill=CREAM, w=4)
        fan = [(38, 54), (58, 54), (84, 78)] + \
              [(84 - i * 72 / 12, 82 + (5 if i % 2 else 0)) for i in range(13)] + [(12, 78)]
        c.poly(fan, fill=CREAM, w=3.5)
        c.line([(18, 76), (78, 76)], A(INK, 0.4), 1.6)
    elif kind == 'basket':
        body = [(26, 20), (70, 20), (60, 62), (36, 62)]
        c.poly(body, fill=CREAM, w=4)
        plate = [(32, 60), (64, 60), (70, 84), (26, 84)]
        c.poly(plate, fill=CREAM, w=3.5)
        teeth = [(26, 84)] + [(26 + i * 44 / 10, 90 if i % 2 else 84) for i in range(11)]
        c.line(teeth, INK, 3)
        for x in (34, 42, 50, 58):
            c.line([(x - 2, 64), (x, 82)], A(INK, 0.5), 1.8)
    elif kind == 'leaf':
        body = [(26, 20), (70, 20), (58, 70), (38, 70)]
        c.poly(body, fill=CREAM, w=4)
        beak = [(36, 68), (60, 68), (58, 92), (48, 80), (38, 92)]
        c.poly(beak, fill=CREAM, w=3.5)
        c.line([(48, 70), (48, 80)], INK, 2.5)
    # shading + highlight
    m = c.mask()
    m.poly([(52, 20), (80, 20), (80, 96), (50, 96)], fill=255, ol=None)
    c.halftone(m, alpha=0.6, pitch=6, rad=1.5)
    c.line([(33, 26), (39, 52)], CREAM, 4)
    big = c.im
    bb = big.getchannel('A').getbbox()
    big = big.crop(bb)
    sc = 90 / max(big.width, big.height)
    sm = big.resize((max(1, round(big.width * sc)), max(1, round(big.height * sc))), Image.LANCZOS)
    out = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    out.alpha_composite(sm, ((W - sm.width) // 2, (H - sm.height) // 2))
    return out


# ============================================================================
# Cake stands
# ============================================================================
def _disc(c, cx, top, rx, ry, thick, fill, side=None, w=5):
    side = side or fill
    c.ell(cx, top + thick, rx, ry, fill=side, w=w)
    c.rect(cx - rx, top, cx + rx, top + thick, fill=side, w=0)
    c.line([(cx - rx, top), (cx - rx, top + thick)], INK, w)
    c.line([(cx + rx, top), (cx + rx, top + thick)], INK, w)
    c.ell(cx, top, rx, ry, fill=fill, w=w)


def stand_plate():
    W, H = 600, 300
    c = Cv(W, H)
    _disc(c, 300, 270, 140, 16, 14, PAPER_DEEP)
    c.poly([(250, 270), (350, 270), (322, 96), (278, 96)], fill=CREAM, w=5)
    c.ell(300, 100, 60, 10, fill=CREAM, w=5)
    _disc(c, 300, 52, 268, 26, 18, CREAM, PAPER_DEEP)
    c.ring(300, 52, 236, 20, A(INK_SOFT, 0.6), 2)
    m = c.mask()
    m.poly([(300, 96), (340, 96), (360, 280), (300, 280)], fill=255, ol=None)
    m.rect(300, 52, 570, 100, fill=255, ol=None)
    c.halftone(m, alpha=0.5)
    c.line([(274, 120), (264, 250)], CREAM, 6)
    return c.out()


def stand_glass():
    W, H = 600, 300
    c = Cv(W, H)
    glass = A(CREAM, 0.78)
    lay = c.layer()
    _disc(lay, 300, 270, 150, 18, 12, glass)
    # faceted stem
    stem = [(262, 266), (338, 266), (318, 200), (340, 160), (318, 112), (282, 112), (260, 160), (282, 200)]
    lay.poly(stem, fill=glass, w=5)
    lay.line([(282, 200), (318, 200)], INK, 3)
    lay.line([(260, 160), (340, 160)], INK, 3)
    lay.line([(300, 112), (300, 266)], A(INK, 0.4), 2)
    _disc(lay, 300, 54, 272, 28, 16, glass)
    c.comp(lay)
    gm = c.mask()
    gm.im = c.im.getchannel('A').copy()
    gm.d = ImageDraw.Draw(gm.im)  # noqa
    c.radial_light(220, 60, 220, CREAM, 0.9, gm)
    # dome rim groove + cut-glass dots along the edge
    c.ring(300, 54, 250, 22, A(INK, 0.6), 2.4)
    for i in range(24):
        a = math.pi * (i + 0.5) / 24
        c.dot(300 - math.cos(a) * 272 * 0.97, 54 + 16 + math.sin(a) * 28 * 0.9, 2.6, A(INK_SOFT, 0.7))
    # sparkle highlights
    for x, y in ((150, 46), (282, 140)):
        c.line([(x - 10, y), (x + 10, y)], CREAM, 4)
        c.line([(x, y - 10), (x, y + 10)], CREAM, 4)
    c.line([(274, 214), (270, 256)], CREAM, 5)
    m = c.mask()
    m.rect(318, 112, 360, 280, fill=255, ol=None)
    c.halftone(m, alpha=0.45)
    return c.out()


def spiral(cx, cy, r0, r1, turns, a0=0, n=60, sx=1):
    pts = []
    for i in range(n + 1):
        t = i / n
        a = a0 + t * turns * 2 * math.pi
        r = r0 + (r1 - r0) * t
        pts.append((cx + sx * math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def stand_tiered():
    W, H = 600, 300
    c = Cv(W, H)
    wire = BOARD
    # feet
    for x in (150, 450):
        c.line([(300, 250), (x, 290)], INK, 12)
        c.line([(300, 250), (x, 290)], wire, 5)
        c.ell(x, 290, 10, 6, fill=wire, w=4)
    # central rod
    c.line([(300, 60), (300, 270)], INK, 14)
    c.line([(300, 60), (300, 270)], wire, 6)
    # curly wire scrolls on both sides
    for sx in (-1, 1):
        sp = spiral(300 + sx * 120, 210, 2, 34, 1.6, a0=math.pi, sx=sx)
        sp2 = [(300 + sx * 4, 250)] + bez((300 + sx * 4, 250), (300 + sx * 60, 252), (300 + sx * 150, 250),
                                          (300 + sx * 154, 210), 16)
        c.line(sp2, INK, 10)
        c.line(sp2, wire, 4)
        c.line(sp, INK, 10)
        c.line(sp, wire, 4)
        sp3 = spiral(300 + sx * 210, 116, 2, 26, 1.4, a0=0, sx=sx)
        arm = bez((300 + sx * 6, 140), (300 + sx * 90, 150), (300 + sx * 200, 150), (300 + sx * 236, 116), 16)
        c.line(arm, INK, 10)
        c.line(arm, wire, 4)
        c.line(sp3, INK, 10)
        c.line(sp3, wire, 4)
    # lower tier plate (small mint-rimmed) and top plate
    _disc(c, 300, 180, 120, 14, 10, CREAM, MINT)
    c.ring(300, 180, 100, 10, A(INK_SOFT, 0.6), 2)
    _disc(c, 300, 54, 262, 24, 14, CREAM, MINT)
    c.ring(300, 54, 232, 19, A(INK_SOFT, 0.6), 2)
    # beads of wire at top
    for x in range(56, 548, 28):
        pass
    m = c.mask()
    m.rect(300, 54, 570, 92, fill=255, ol=None)
    m.rect(300, 180, 430, 210, fill=255, ol=None)
    c.halftone(m, alpha=0.5)
    return c.out()


def stand_gilded():
    W, H = 600, 300
    c = Cv(W, H)
    # build the silhouette in gold, then add shine gradient (metal) + shade
    lay = c.layer()
    _disc(lay, 300, 266, 150, 18, 14, GOLD)
    # scroll feet
    for sx in (-1, 1):
        sp = spiral(300 + sx * 148, 262, 2, 20, 1.3, a0=math.pi * 0.5, sx=sx)
        lay.line(sp, INK, 12)
        lay.line(sp, GOLD, 5)
    stem = [(258, 262), (342, 262), (318, 230)] + \
           [(300 + 34 * math.cos(a), 200 + 26 * math.sin(a)) for a in np.linspace(math.pi / 2, -math.pi / 2, 14)] + \
           [(316, 170), (324, 140), (310, 104), (290, 104), (276, 140), (284, 170)] + \
           [(300 - 34 * math.cos(a), 200 + 26 * math.sin(a)) for a in np.linspace(-math.pi / 2, math.pi / 2, 14)] + \
           [(282, 230)]
    lay.poly(stem, fill=GOLD, w=5)
    lay.line([(268, 200), (332, 200)], A(INK, 0.5), 2)
    _disc(lay, 300, 54, 272, 26, 18, GOLD)
    c.comp(lay)
    # gold shine: soft vertical bands of light across the metal (allowed: metal)
    W2, H2 = c.im.size
    xx = np.arange(W2, dtype=np.float32)[None, :] / c.s
    band = np.clip(1 - np.abs(xx - 210) / 70, 0, 1) ** 1.5 * 0.75 + np.clip(1 - np.abs(xx - 380) / 26, 0, 1) * 0.4
    band = np.repeat(band, H2, axis=0)
    arr = np.asarray(c.im, np.float32)
    dist = np.abs(arr[..., 0] - GOLD[0]) + np.abs(arr[..., 1] - GOLD[1]) + np.abs(arr[..., 2] - GOLD[2])
    isgold = np.clip(1 - dist / 60, 0, 1) * (arr[..., 3] / 255)
    a = band * isgold
    cr = np.array(CREAM[:3], np.float32)
    arr[..., :3] = arr[..., :3] * (1 - a[..., None]) + cr * a[..., None]
    c.im = Image.fromarray(arr.astype(np.uint8), 'RGBA')
    c.d = BlendDraw(c.im)
    # beaded rim
    for i in range(40):
        a = math.pi * (i + 0.5) / 40
        x = 300 - math.cos(a) * 270
        y = 54 + 18 + math.sin(a) * 26
        c.ell(x, y + 1, 5.5, 5.5, fill=GOLD, w=2.4)
    c.ring(300, 54, 236, 20, A(BOARD, 0.8), 2.4)
    m = c.mask()
    m.rect(430, 54, 600, 96, fill=255, ol=None)
    m.rect(316, 100, 360, 300, fill=255, ol=None)
    c.halftone(m, alpha=0.5)
    return c.out()


# ============================================================================
# Customers (Order Book portraits)
# ============================================================================
def medallion(c):
    c.ell(200, 200, 188, 188, fill=PAPER_DEEP, w=6)
    c.dotted(ell_pts(200, 200, 172, 172, n=200), A(INK_SOFT, 0.8), 2, 11, closed=True)
    m = c.mask()
    m.poly(ell_pts(200, 200, 186, 186, 20, 160, 40) + [(200, 260)], fill=255, ol=None)
    c.halftone(m, alpha=0.3)


def eye(c, x, y, r=13, look=(2, 1)):
    c.ell(x, y, r, r * 1.08, fill=INK, w=0)
    c.dot(x - r * 0.35 + look[0] * 0.3, y - r * 0.4, r * 0.32, CREAM)
    c.dot(x + r * 0.35, y + r * 0.35, r * 0.13, CREAM)


def clip_circle(c):
    m = c.mask()
    m.ell(200, 200, 191, 191, fill=255, ol=None)
    c.clip_to(m)


def customer_pip():
    c = Cv(400, 400)
    medallion(c)
    # tail (cocked up, barred)
    tail = [(132, 230), (78, 120), (98, 104), (120, 116), (168, 214)]
    c.poly(tail, fill=BOARD, w=6)
    for t in (0.3, 0.5, 0.7):
        x0, y0 = 132 + (78 - 132) * t, 230 + (120 - 230) * t
        x1, y1 = 168 + (120 - 168) * t, 214 + (116 - 214) * t
        c.line([(x0 + 4, y0), (x1 - 2, y1)], INK, 3)
    # legs
    for x in (182, 222):
        c.line([(x, 312), (x - 4, 350)], INK, 6)
        c.line([(x - 4, 350), (x - 20, 356)], INK, 5)
        c.line([(x - 4, 350), (x + 10, 358)], INK, 5)
    # body
    c.ell(206, 236, 108, 92, fill=BOARD, w=6)
    c.ell(228, 268, 70, 52, fill=PAPER, w=0)
    c.arc(228, 268, 70, 52, -10, 190, INK, 3)
    for k in range(4):
        c.arc(228, 262 + k * 9, 30 - k * 4, 6, 20, 160, A(INK_SOFT, 0.6), 2)
    # wing with bars
    wing = rot_pts(ell_pts(160, 248, 60, 36, n=40), 18, 160, 248)
    c.poly(wing, fill=BOARD, w=5)
    for k in range(4):
        x = 128 + k * 18
        c.line([(x, 226 + k * 6), (x + 8, 262 + k * 6)], INK, 3)
    # eyebrow stripe, eye, cheek
    c.line(bez((222, 176), (240, 162), (270, 162), (290, 178), 16), CREAM, 8)
    eye(c, 256, 200, 14)
    c.ell(270, 236, 15, 9, fill=PINK, w=0)
    # beak
    c.poly([(296, 196), (340, 208), (296, 222)], fill=GOLD, w=5)
    c.line([(298, 209), (330, 208)], INK, 2.5)
    # shade on the belly side
    m = c.mask()
    m.poly(ell_pts(206, 236, 108, 92, 20, 120, 30) + [(206, 236)], fill=255, ol=None)
    c.halftone(m, alpha=0.45)
    # party hat
    hat = [(186, 150), (250, 140), (236, 58)]
    hm = c.mask()
    hm.poly(hat, fill=255, ol=None)
    lay = c.layer()
    lay.poly(hat, fill=PINK, ol=None)
    for t in range(0, 200, 14):
        lay.line([(160 + t, 160), (160 + t + 80, 40)], PINK_DEEP, 4, cap=False)
    c.comp(lay, hm)
    c.poly(hat, None, INK, 5)
    c.ell(236, 54, 13, 13, fill=CREAM, w=4)
    c.line([(196, 150), (190, 170)], INK, 2)
    # confetti dots
    for (x, y, col) in ((96, 300, MINT), (316, 120, PINK), (320, 300, GOLD), (110, 80, GOLD), (300, 330, PINK)):
        c.ell(x, y, 6, 6, fill=col, w=2.5)
    clip_circle(c)
    return c.out()


def swan_layer(c):
    lay = c.layer()
    neck = bez((182, 276), (104, 246), (104, 138), (172, 112), 40)
    lay.line(neck, INK, 34)
    lay.line(neck, CREAM, 22)
    lay.ell(176, 114, 24, 21, fill=CREAM, w=5)
    lay.line(neck[-8:], CREAM, 20, cap=False)
    # beak pointing in and down towards its partner
    lay.poly([(194, 108), (206, 136), (190, 128)], fill=GOLD, w=4)
    lay.ell(193, 112, 6, 7, fill=INK, w=0)
    lay.dot(178, 106, 5, INK)
    lay.dot(176.5, 104, 1.8, CREAM)
    # body: tail to the outside, chest to the middle
    body = bez((212, 296), (196, 338), (84, 340), (50, 258), 20) +         bez((50, 258), (92, 282), (132, 262), (172, 262), 14)[1:] +         bez((172, 262), (204, 262), (218, 278), (212, 296), 10)[1:]
    lay.poly(body, fill=CREAM, w=6)
    for k in range(3):
        lay.arc(108 + k * 22, 290, 24, 14, 200, 330, INK, 3)
    lay.line(bez((140, 236), (122, 210), (124, 170), (140, 146), 10), A(INK_SOFT, 0.45), 2)
    return lay


def customer_swans():
    c = Cv(400, 400)
    medallion(c)
    for y, x0, x1 in ((334, 56, 344), (354, 90, 310), (316, 30, 62), (316, 338, 370)):
        c.line(bez((x0, y), ((x0 + x1) / 2 - 40, y - 8), ((x0 + x1) / 2 + 40, y + 8), (x1, y), 16), MINT_DEEP, 4)
    left = swan_layer(c)
    right = Cv(400, 400)
    right.im = left.im.transpose(Image.FLIP_LEFT_RIGHT)
    c.comp(right)
    c.comp(left)
    m = c.mask()
    m.rect(40, 300, 360, 340, fill=255, ol=None)
    c.halftone(m, alpha=0.45)
    # heart framed by the two necks
    hx_, hy_ = 200, 214
    heart = bez((hx_, hy_ + 30), (hx_ - 46, hy_ - 4), (hx_ - 22, hy_ - 40), (hx_, hy_ - 16), 16) +         bez((hx_, hy_ - 16), (hx_ + 22, hy_ - 40), (hx_ + 46, hy_ - 4), (hx_, hy_ + 30), 16)[1:]
    c.poly(heart, fill=PINK, w=4)
    c.arc(hx_ - 14, hy_ - 10, 8, 8, 200, 280, CREAM, 3)
    # wedding touches: a pink bow (bride) and a tiny ink top hat (groom)
    for sx in (-1, 1):
        c.poly([(160 + sx * 14, 82), (160, 90), (160 + sx * 14, 98)], fill=PINK, w=3)
    c.ell(160, 90, 5, 5, fill=PINK_DEEP, w=2.5)
    c.ell(226, 94, 22, 6, fill=INK, w=2)
    c.rect(214, 62, 238, 94, fill=INK, w=2, r=3)
    c.rect(214, 82, 238, 88, fill=PINK, w=0)
    clip_circle(c)
    return c.out()


def customer_coco():
    c = Cv(400, 400)
    medallion(c)
    # perch
    c.rect(60, 330, 340, 350, fill=BOARD, w=5, r=8)
    # tail feathers
    for dx, col in ((-24, GOLD), (0, MINT), (22, CHERRY)):
        c.poly([(186 + dx, 300), (214 + dx, 300), (210 + dx * 1.6, 396), (190 + dx * 1.6, 396)], fill=col, w=5)
    # body
    c.ell(196, 252, 80, 98, fill=CHERRY, w=6)
    # feet gripping the perch
    for x in (176, 216):
        c.line([(x - 8, 336), (x, 322), (x + 8, 336)], INK, 6)
    # wing (mint with deep tips)
    wing = [(150, 210)] + bez((150, 210), (110, 250), (120, 320), (160, 344), 18)[1:] + \
        bez((160, 344), (190, 320), (196, 260), (150, 210), 18)[1:]
    c.poly(wing, fill=MINT, w=5)
    for k in range(3):
        c.arc(150 + k * 4, 300 + k * 14, 22, 10, 10, 170, MINT_DEEP, 4)
    # head
    c.ell(210, 146, 70, 66, fill=CHERRY, w=6)
    c.ell(242, 146, 40, 36, fill=CREAM, w=4)
    for k in range(3):
        c.line([(226 + k * 10, 166), (232 + k * 10, 174)], A(INK_SOFT, 0.6), 2)
    eye(c, 240, 138, 12)
    # hooked beak
    beak = [(270, 128)] + bez((270, 128), (316, 120), (330, 160), (306, 192), 18)[1:] + \
        bez((306, 192), (304, 172), (290, 164), (272, 166), 12)[1:]
    c.poly(beak, fill=GOLD, w=5)
    c.poly([(272, 166), (296, 168), (290, 184), (274, 180)], fill=BOARD, w=4)
    # carnival boater hat
    c.ell(200, 88, 60, 12, fill=SPONGE, w=5)
    c.rect(170, 52, 230, 86, fill=SPONGE, w=5, r=6)
    c.rect(170, 70, 230, 84, fill=PINK, w=3)
    for x in range(176, 228, 10):
        c.line([(x, 58), (x, 68)], A(BOARD, 0.6), 2)
    m = c.mask()
    m.poly(ell_pts(196, 252, 80, 98, -70, 70, 30) + [(196, 252)], fill=255, ol=None)
    c.halftone(m, alpha=0.5)
    # bunting dots
    for (x, y, col) in ((84, 110, PINK), (318, 96, MINT), (96, 230, GOLD), (320, 262, PINK)):
        c.poly([(x - 9, y - 6), (x + 9, y - 6), (x, y + 10)], fill=col, w=3)
    clip_circle(c)
    return c.out()


def customer_toby():
    c = Cv(400, 400)
    medallion(c)
    # shell dome behind
    shell = ell_pts(200, 330, 168, 150, 180, 360, 60)
    c.poly(shell, fill=BOARD, w=6)
    for (x, y) in ((110, 290), (200, 250), (290, 290), (160, 220), (240, 220), (60, 320), (340, 320)):
        hexp = [(x + 26 * math.cos(math.pi / 3 * i), y + 22 * math.sin(math.pi / 3 * i)) for i in range(6)]
        c.poly(hexp, fill=SPONGE, w=4)
    c.rect(20, 324, 380, 344, fill=PAPER_DEEP, w=5, r=6)
    # neck + head
    c.rect(168, 220, 232, 330, fill=MINT, w=6, r=24)
    for y in (250, 270):
        c.arc(200, y, 24, 6, 20, 160, MINT_DEEP, 3)
    c.ell(200, 168, 76, 66, fill=MINT, w=6)
    for (x, y, r) in ((152, 136, 6), (250, 140, 5), (172, 116, 4)):
        c.ell(x, y, r, r, fill=MINT_DEEP, w=0)
    # bushy cream eyebrows
    for sx in (-1, 1):
        c.line([(200 + sx * 14, 140), (200 + sx * 36, 132), (200 + sx * 54, 140)], CREAM, 9)
        c.line([(200 + sx * 14, 140), (200 + sx * 36, 132), (200 + sx * 54, 140)], INK, 2.4)
    # eyes with sleepy lids
    for sx in (-1, 1):
        ex = 200 + sx * 32
        eye(c, ex, 164, 11)
        c.poly(ell_pts(ex, 164, 14, 14, 180, 360, 16), fill=MINT, w=0)
        c.line([(ex - 14, 164), (ex + 14, 164)], INK, 3)
    # monocle (gold ring + chain)
    c.ring(232, 166, 20, 20, INK, 9)
    c.ring(232, 166, 20, 20, GOLD, 4)
    c.line(bez((250, 176), (270, 200), (262, 232), (240, 246), 14), GOLD, 3)
    # smile + nostrils
    c.arc(200, 194, 26, 16, 20, 160, INK, 4)
    c.dot(192, 184, 2.4, INK)
    c.dot(208, 184, 2.4, INK)
    # judge's bow tie (ink with cream polka dots)
    bt_l = [(200, 250), (152, 228), (146, 254), (152, 278)]
    bt_r = [(200, 250), (248, 228), (254, 254), (248, 278)]
    c.poly(bt_l, fill=INK, w=4)
    c.poly(bt_r, fill=INK, w=4)
    for (x, y) in ((166, 244), (172, 264), (232, 244), (228, 264), (158, 256), (242, 256)):
        c.dot(x, y, 3.2, CREAM)
    c.rect(188, 238, 212, 262, fill=INK, w=3, r=6)
    c.dot(196, 246, 2.6, CREAM)
    m = c.mask()
    m.poly(ell_pts(200, 168, 76, 66, -60, 80, 30) + [(200, 168)], fill=255, ol=None)
    m.rect(210, 220, 232, 330, fill=255, ol=None)
    c.halftone(m, alpha=0.45)
    clip_circle(c)
    return c.out()


# ============================================================================
# Ribbons, signs, flag
# ============================================================================
def ribbon(kind):
    W, H = 200, 280
    c = Cv(W, H)
    specs = {'pink': (PINK, PINK_DEEP, CREAM), 'mint': (MINT, MINT_DEEP, CREAM),
             'gold': (GOLD, BOARD, CREAM), 'cocoa': (BOARD, INK, SPONGE)}
    col, deep, centre = specs[kind]
    # tails
    for sx in (-1, 1):
        x = 100 + sx * 30
        tail = [(x - 22, 140), (x + 22, 140), (x + 22 + sx * 26, 272), (x + sx * 26, 252), (x - 22 + sx * 26, 272)]
        c.poly(tail, fill=col, w=5)
        c.line([(x + sx * 4, 150), (x + sx * 24, 254)], deep, 3)
    m = c.mask()
    m.rect(70, 140, 200, 280, fill=255, ol=None)
    c.halftone(m, alpha=0.4)
    # pleated rosette ring
    n = 22
    pts = []
    for i in range(n * 2):
        a = math.pi * i / n
        r = 92 if i % 2 == 0 else 76
        pts.append((100 + math.cos(a) * r, 98 + math.sin(a) * r))
    c.poly(pts, fill=col, w=5)
    for i in range(n):
        a = math.pi * 2 * i / n
        c.line([(100 + math.cos(a) * 58, 98 + math.sin(a) * 58), (100 + math.cos(a) * 82, 98 + math.sin(a) * 82)],
               deep, 2.6)
    # inner ring
    pts2 = []
    for i in range(32):
        a = math.pi * i / 16
        r = 62 if i % 2 == 0 else 54
        pts2.append((100 + math.cos(a) * r, 98 + math.sin(a) * r))
    c.poly(pts2, fill=deep, w=4)
    # centre button with a piped swirl
    c.ell(100, 98, 42, 42, fill=centre, w=5)
    c.dotted(ell_pts(100, 98, 34, 34, n=80), deep, 1.8, 7, closed=True)
    c.line(spiral(100, 98, 2, 20, 1.6, n=50), deep, 4)
    m = c.mask()
    m.poly(ell_pts(100, 98, 92, 92, -40, 100, 30) + [(100, 98)], fill=255, ol=None)
    c.halftone(m, alpha=0.4)
    return c.out()


def closed_sign():
    W, H = 500, 300
    c = Cv(W, H)
    # string from the nail
    c.line([(250, 18), (70, 96)], INK, 4)
    c.line([(250, 18), (430, 96)], INK, 4)
    c.ell(250, 16, 10, 10, fill=BOARD, w=4)
    # board
    c.rect(34, 84, 466, 286, fill=BOARD, w=6, r=18)
    c.rect(54, 104, 446, 266, fill=CREAM, w=4, r=10)
    for x in (70, 430):
        c.ell(x, 96, 7, 7, fill=PAPER_DEEP, w=3)
    # piped bead border
    pts = resample([(70, 120), (430, 120), (430, 250), (70, 250)], 20, closed=True)
    for x, y in pts:
        c.ell(x, y, 6, 6, fill=PINK, w=2.5)
    c.text(250, 190, 'CLOSED', 92, INK)
    c.dotted([(130, 232), (370, 232)], INK_SOFT, 2, 10)
    m = c.mask()
    m.rect(34, 264, 466, 286, fill=255, ol=None)
    c.halftone(m, alpha=0.5)
    return c.out()


def slump_flag():
    W, H = 120, 160
    c = Cv(W, H)
    c.line([(30, 24), (30, 152)], INK, 9)
    c.line([(30, 24), (30, 152)], SPONGE, 4)
    flag = [(32, 30)] + bez((32, 30), (64, 30), (98, 40), (104, 62), 16)[1:] + \
        bez((104, 62), (96, 82), (84, 96), (86, 112), 16)[1:] + \
        bez((86, 112), (62, 92), (48, 86), (32, 84), 16)[1:]
    c.poly(flag, fill=CARAMEL, w=4.5)
    c.line(bez((40, 56), (56, 48), (68, 66), (84, 60), 12), CREAM, 4)
    c.ell(30, 20, 8, 8, fill=CREAM, w=3.5)
    m = c.mask()
    m.poly([(70, 30), (110, 30), (110, 120), (70, 120)], fill=255, ol=None)
    c.halftone(m, alpha=0.45)
    return c.out()


# ============================================================================
# Logo: "Swirl Hour" piped lettering with a beaded pink edge
# ============================================================================
def glyph_contours(text, font_path=FONT):
    from fontTools.pens.basePen import BasePen
    from fontTools.ttLib import TTFont

    class Flat(BasePen):
        def __init__(self, gs):
            super().__init__(gs)
            self.contours, self.cur = [], []

        def _moveTo(self, p):
            self.cur = [p]

        def _lineTo(self, p):
            self.cur.append(p)

        def _curveToOne(self, p1, p2, p3):
            p0 = self.cur[-1]
            self.cur += bez(p0, p1, p2, p3, 10)[1:]

        def _qCurveToOne(self, p1, p2):
            p0 = self.cur[-1]
            for i in range(1, 9):
                t = i / 8
                u = 1 - t
                self.cur.append((u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0],
                                 u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1]))

        def _closePath(self):
            if self.cur:
                self.contours.append(self.cur)
            self.cur = []

        _endPath = _closePath

    f = TTFont(font_path)
    gs = f.getGlyphSet()
    cmap = f.getBestCmap()
    letters = []
    x = 0
    for ch in text:
        g = gs[cmap[ord(ch)]]
        pen = Flat(gs)
        g.draw(pen)
        letters.append((ch, x, g.width, [[(px + x, -py) for px, py in cn] for cn in pen.contours]))
        x += g.width
    return letters


def _grow(mask_img, px):
    """Dilate (px > 0) or erode (px < 0) an L mask by |px| pixels."""
    from PIL import ImageFilter
    m = mask_img
    if px < 0:
        m = ImageChops.invert(m)
    for _ in range(int(abs(px))):
        m = m.filter(ImageFilter.MaxFilter(3))
    if px < 0:
        m = ImageChops.invert(m)
    return m


def _near(arr, x, y, r):
    return arr[max(0, y - r):y + r + 1, max(0, x - r):x + r + 1] > 0


def logo_image(W=1000, H=420, lines=('Swirl', 'Hour'), margin=26):
    """The wordmark: cream letters, a pink piped band with beads, ink outline."""
    bounce = [(-5, 0), (4, -24), (-3, 8), (5, -18), (-4, 6), (0, 0), (-5, -20), (4, 6), (-3, -16), (5, 4)]
    conts = []
    k = 0
    for li, text in enumerate(lines):
        letters = glyph_contours(text)
        width = letters[-1][1] + letters[-1][2]
        shift = -110 if li == 0 else 190  # stagger the two lines
        for (ch, x, w, cs) in letters:
            ang, dy = bounce[k % len(bounce)]
            k += 1
            cx, cy = x + w / 2 - width / 2 + shift, -300 + li * 700
            for cn in cs:
                pts = [(px - width / 2 + shift, py + dy + li * 700) for px, py in cn]
                conts.append(rot_pts(pts, ang, cx, cy))
    xs = [p[0] for cn in conts for p in cn]
    ys = [p[1] for cn in conts for p in cn]
    bx0, bx1, by0, by1 = min(xs), max(xs), min(ys), max(ys)
    pad = margin + 22
    sc = min((W - 2 * pad) / (bx1 - bx0), (H - 2 * pad) / (by1 - by0))
    ox = (W - (bx1 - bx0) * sc) / 2 - bx0 * sc
    oy = (H - (by1 - by0) * sc) / 2 - by0 * sc
    conts = [[(px * sc + ox, py * sc + oy) for px, py in cn] for cn in conts]

    c = Cv(W, H)
    s = c.s
    def area(cn):
        return sum(x0 * y1 - x1 * y0 for (x0, y0), (x1, y1) in zip(cn, cn[1:] + cn[:1])) / 2

    outer_sign = 1 if sum(area(cn) for cn in conts) > 0 else -1
    gm = Image.new('L', c.im.size, 0)
    holes = Image.new('L', c.im.size, 0)
    for cn in conts:
        tgt = gm if area(cn) * outer_sign > 0 else holes
        ImageDraw.Draw(tgt).polygon(c.p(cn), fill=255)
    gm = ImageChops.subtract(gm, holes)
    band = 9  # pink band width (final px)
    R = 6.0   # bead radius
    pink_m = _grow(gm, band * s)
    # beads sit on the outer edge of the pink band
    beads = []
    garr = np.asarray(gm)
    for cn in conts:
        pts = resample(cn, R * 1.55, closed=True)[:-1]
        n = len(pts)
        for i, (x, y) in enumerate(pts):
            x0, y0 = pts[i - 1]
            x1, y1 = pts[(i + 1) % n]
            tx, ty = x1 - x0, y1 - y0
            L = math.hypot(tx, ty) or 1
            nx, ny = ty / L, -tx / L
            bx, by = x + nx * (band - 1), y + ny * (band - 1)
            ix, iy = int(bx * s), int(by * s)
            if not (0 <= iy < garr.shape[0] and 0 <= ix < garr.shape[1]):
                continue
            if garr[iy, ix] > 0:
                bx, by = x - nx * (band - 1), y - ny * (band - 1)
                ix, iy = int(bx * s), int(by * s)
                if not (0 <= iy < garr.shape[0] and 0 <= ix < garr.shape[1]) or garr[iy, ix] > 0:
                    continue  # an inner seam between overlapping contours
            # skip beads that would sit on top of another letter's body
            if np.asarray(_near(garr, ix, iy, int(4 * s))).any():
                continue
            beads.append((bx, by))
    bead_m = c.mask()
    for x, y in beads:
        bead_m.ell(x, y, R + 3.5, R + 3.5, fill=255, ol=None)
    sil = ImageChops.lighter(_grow(pink_m, 5 * s), bead_m.im)
    # halftone drop shadow
    shadow = Image.new('L', c.im.size, 0)
    shadow.paste(sil, (int(8 * s), int(10 * s)))
    lay = Cv(W, H)
    lay.halftone(shadow, alpha=0.8, pitch=7, rad=2.3, col=INK_SOFT, clip=False)
    c.comp(lay)
    for m, col in ((sil, INK), (pink_m, PINK)):
        L_ = Cv(W, H)
        L_.im.paste(col, mask=m)
        c.comp(L_)
    # pinkDeep diagonal stripes in the pink band (pink frosting always has stripes)
    st = Cv(W, H)
    for t in range(-H, W + H, 14):
        st.line([(t, H), (t + H, 0)], PINK_DEEP, 3.2, cap=False)
    c.comp(st, ImageChops.subtract(pink_m, gm))
    for x, y in beads:
        c.ell(x, y, R + 1.6, R + 1.6, fill=INK, ol=None, w=0)
        c.ell(x, y, R - 1.4, R - 1.4, fill=PINK, ol=None, w=0)
        c.dot(x - R * 0.3, y - R * 0.32, R * 0.28, CREAM)
    # ink rule between band and the cream letter, then the cream filling
    inner_line = _grow(gm, 2 * s)
    L_ = Cv(W, H)
    L_.im.paste(INK, mask=inner_line)
    c.comp(L_)
    L_ = Cv(W, H)
    L_.im.paste(CREAM, mask=gm)
    c.comp(L_)
    # a soft piped highlight inside each letter (dotted guide feel)
    hl = Cv(W, H)
    hl.im.paste(PAPER_DEEP, mask=ImageChops.subtract(gm, _grow(gm, -5 * s)))
    c.comp(hl)
    return c.out()


def draw_emblem(c, cx, cy, R, ink_w=None):
    """The Swirl Hour emblem: a pink scalloped doily holding a cream clock face
    (the "hour"), with a piped cupcake (the "swirl") standing in front of it,
    topped by a golden-stemmed cherry. Design units: badge radius 400."""
    k = R / 400.0
    w = ink_w if ink_w is not None else 14 * k

    def P(x, y):
        return (cx + x * k, cy + y * k)

    # --- doily: 24 rounded scallops, pinkDeep stripes, a ring of piped dots
    sc = []
    for i in range(721):
        a = math.radians(i / 2)
        r = 352 + 48 * abs(math.sin(a * 12))
        sc.append(P(math.cos(a) * r, math.sin(a) * r))
    c.poly(sc, fill=PINK, w=0, ol=None)
    st = c.layer()
    for t in range(-460, 460, 26):
        st.line([P(t - 420, 420), P(t + 420, -420)], A(PINK_DEEP, 0.45), 6 * k, cap=False)
    m = c.mask()
    m.poly(sc, fill=255, ol=None)
    c.comp(st, m)
    c.poly(sc, None, INK, w)
    for i in range(24):
        a = math.radians(i * 15 + 7.5)
        c.dot(*P(math.cos(a) * 366, math.sin(a) * 366), 9 * k, CREAM)
    # --- clock face
    c.ell(*P(0, 0), 318 * k, 318 * k, fill=CREAM, w=w)
    c.ring(*P(0, 0), 292 * k, 292 * k, A(PAPER_DEEP, 1), 8 * k)
    for i in range(12):
        a = math.radians(i * 30 - 90)
        big = i % 3 == 0
        r0 = 236 if big else 252
        c.line([P(math.cos(a) * r0, math.sin(a) * r0), P(math.cos(a) * 276, math.sin(a) * 276)],
               GOLD if big else INK_SOFT, (16 if big else 9) * k)
    # clock hands peeking out from behind the cupcake (ten to two)
    for ang, L in ((-150, 205), (-30, 225)):
        a = math.radians(ang)
        c.line([P(0, -30), P(math.cos(a) * L, -30 + math.sin(a) * L)], INK, 26 * k)
        c.line([P(0, -30), P(math.cos(a) * (L - 8), -30 + math.sin(a) * (L - 8))], CARAMEL, 10 * k)
    sh = c.mask()
    sh.poly([P(x, y) for x, y in ell_pts(0, 0, 318, 318, -30, 120, 40)] + [P(60, 40)], fill=255, ol=None)
    c.halftone(sh, alpha=0.22, pitch=max(5, int(14 * k)), rad=max(1.2, 3.4 * k))

    # --- cupcake wrapper (pink pleats)
    wrap = [P(-178, 70), P(178, 70), P(132, 300), P(-132, 300)]
    c.poly(wrap, fill=PINK, w=0, ol=None)
    pl = c.layer()
    for i in range(-6, 7):
        x = i * 27
        pl.line([P(x, 70), P(x * 0.74, 300)], PINK_DEEP, 7 * k)
    wm = c.mask()
    wm.poly(wrap, fill=255, ol=None)
    c.comp(pl, wm)
    shw = c.mask()
    shw.poly([P(40, 70), P(178, 70), P(132, 300), P(30, 300)], fill=255, ol=None)
    c.halftone(shw, alpha=0.4, pitch=max(5, int(14 * k)), rad=max(1.2, 3.6 * k))
    c.poly(wrap, None, INK, w)

    # --- the piped swirl: three stacked cream tiers + a curling peak
    tiers = ((40, 222, 74), (-58, 172, 66), (-140, 118, 56))
    for ty, rx, ry in tiers:
        c.ell(*P(0, ty), rx * k, ry * k, fill=CREAM, w=w)
        # the piped groove that spirals round each tier
        g = [P(x, y) for x, y in ell_pts(0, ty + 6, rx * 0.72, ry * 0.42, 15, 165, 30)]
        c.line(g, PAPER_DEEP, 13 * k)
        c.line([P(-rx * 0.55, ty - ry * 0.45), P(-rx * 0.15, ty - ry * 0.68)], PAPER, 10 * k)
    shf = c.mask()
    for ty, rx, ry in tiers:
        shf.poly([P(x, y) for x, y in ell_pts(0, ty, rx, ry, -40, 80, 24)] + [P(rx * 0.3, ty)], fill=255, ol=None)
    c.halftone(shf, alpha=0.32, pitch=max(5, int(14 * k)), rad=max(1.2, 3.4 * k))
    # the peak: a small top tier with a curl rising off it
    c.ell(*P(0, -204), 70 * k, 44 * k, fill=CREAM, w=w)
    c.line([P(x, y) for x, y in ell_pts(0, -200, 46, 20, 20, 160, 16)], PAPER_DEEP, 11 * k)
    curl = [P(x, y) for x, y in bez((-22, -236), (-26, -262), (4, -276), (20, -262), 16)]
    c.tube(curl, INK, 46 * k)
    c.tube(curl, CREAM, 46 * k - 2 * w)
    # sprinkles (mint + gold) on the frosting
    for x, y, ang, col in ((-120, 30, 30, MINT), (90, 52, -40, GOLD), (-30, 78, 70, MINT_DEEP),
                           (140, -10, 20, MINT), (-90, -70, -30, GOLD), (70, -100, 50, MINT),
                           (-150, 60, -60, GOLD), (10, -60, -10, MINT_DEEP)):
        a = math.radians(ang)
        dx, dy = math.cos(a) * 16, math.sin(a) * 16
        c.line([P(x - dx, y - dy), P(x + dx, y + dy)], INK, 17 * k)
        c.line([P(x - dx, y - dy), P(x + dx, y + dy)], col, 9 * k)

    # --- cherry on the very top
    c.line([P(x, y) for x, y in bez((44, -290), (50, -326), (76, -350), (110, -356), 16)], INK, 12 * k)
    c.ell(*P(40, -268), 42 * k, 40 * k, fill=CHERRY, w=w)
    c.dot(*P(25, -283), 11 * k, CREAM)

    # --- two Sugar Rush stars
    for sx, sy, sr in ((-262, -236, 40), (286, 150, 32)):
        pts = []
        for i in range(10):
            a = -math.pi / 2 + math.pi * i / 5
            rr = sr if i % 2 == 0 else sr * 0.45
            pts.append(P(sx + math.cos(a) * rr, sy + math.sin(a) * rr))
        c.poly(pts, fill=GOLD, w=w * 0.8)


def emblem_image(size, ss=SS):
    """The emblem alone on a transparent square (badge fills the square)."""
    c = Cv(size, size, ss=ss)
    draw_emblem(c, size / 2, size / 2, size / 2 - size * 0.02)
    return c.out()


_WORDMARK = {}


def wordmark_line(W, H):
    """'Swirl Hour' on one line in the beaded piped style (cached per size)."""
    if (W, H) not in _WORDMARK:
        _WORDMARK[(W, H)] = logo_image(W, H, lines=('Swirl Hour',), margin=10)
    return _WORDMARK[(W, H)]


LOGO_SIZE = (1000, 860)


def logo():
    """The full logo: the emblem with the name piped underneath it."""
    W, H = LOGO_SIZE
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    em = emblem_image(620)
    img.alpha_composite(em, ((W - em.width) // 2, 8))
    wm = wordmark_line(1000, 300)
    img.alpha_composite(wm, (0, H - 300))
    return img


# ============================================================================
# Icons (144x144, ink line art, stroke 6, round caps, transparent)
# ============================================================================
SW = 6


def icon_whisk(c):
    c.stroke([(28, 118), (60, 86)], INK, SW + 4)
    ax, ay = 60, 86
    for b in (22, 13, 4):
        pts = ell_pts(0, 0, 40, b, n=40)
        pts = [(ax + 40 + x, ay + y) for x, y in pts]
        pts = rot_pts(pts, -45, ax, ay)
        c.line(pts, INK, SW - 1, cap=False)
    c.ring(ax, ay, 5, 5, INK, SW - 2)


def icon_bell(c):
    c.line(ell_pts(72, 100, 42, 50, 180, 360, 40), INK, SW)
    c.stroke([(22, 100), (122, 100)], INK, SW)
    c.stroke([(28, 116), (116, 116)], INK, SW)
    c.stroke([(72, 50), (72, 36)], INK, SW)
    c.stroke([(60, 32), (84, 32)], INK, SW)
    c.arc(72, 100, 28, 34, 205, 240, INK, SW - 2)


def icon_padlock(c):
    c.line(ell_pts(72, 66, 26, 30, 180, 360, 30) + [(98, 66)], INK, SW)
    c.line([(46, 66), (46, 60)], INK, SW)
    c.rect(32, 64, 112, 124, ol=INK, w=SW, r=12)
    c.dot(72, 88, 8, INK)
    c.stroke([(72, 90), (72, 106)], INK, SW)


def icon_candle(c):
    c.rect(52, 62, 92, 126, ol=INK, w=SW, r=4)
    c.stroke([(52, 76), (66, 76), (66, 90)], INK, SW - 1)
    c.stroke([(72, 62), (72, 50)], INK, SW - 1)
    flame = bez((72, 16), (58, 32), (58, 46), (72, 48), 14) + bez((72, 48), (86, 46), (86, 32), (72, 16), 14)[1:]
    c.line(flame, INK, SW - 1)
    c.stroke([(40, 126), (104, 126)], INK, SW)


def icon_cherry(c):
    c.ring(48, 100, 22, 22, INK, SW)
    c.ring(98, 94, 22, 22, INK, SW)
    c.line(bez((48, 78), (52, 54), (70, 32), (86, 24), 16), INK, SW)
    c.line(bez((98, 72), (96, 54), (92, 36), (86, 24), 16), INK, SW)
    leaf = bez((86, 24), (100, 10), (122, 14), (126, 26), 12) + bez((126, 26), (112, 34), (96, 32), (86, 24), 12)[1:]
    c.line(leaf, INK, SW - 1)
    c.arc(42, 94, 10, 10, 200, 260, INK, SW - 2)


def icon_tipjar(c):
    c.line([(44, 40), (44, 50)] + bez((44, 50), (28, 58), (26, 70), (26, 80), 8)[1:] + [(26, 112)] +
           bez((26, 112), (26, 124), (34, 128), (46, 128), 8)[1:] + [(98, 128)] +
           bez((98, 128), (110, 128), (118, 124), (118, 112), 8)[1:] + [(118, 80)] +
           bez((118, 80), (118, 70), (116, 58), (100, 50), 8)[1:] + [(100, 40)], INK, SW)
    c.rect(38, 26, 106, 40, ol=INK, w=SW, r=5)
    heart = bez((72, 112), (48, 96), (54, 74), (72, 86), 12) + bez((72, 86), (90, 74), (96, 96), (72, 112), 12)[1:]
    c.line(heart, INK, SW - 1)


def icon_back(c):
    c.stroke([(116, 72), (34, 72)], INK, SW + 1)
    c.stroke([(64, 40), (32, 72), (64, 104)], INK, SW + 1)


def icon_sound(c):
    c.stroke([(26, 58), (46, 58), (74, 34), (74, 110), (46, 86), (26, 86), (26, 58)], INK, SW)
    c.arc(80, 72, 18, 22, -50, 50, INK, SW)
    c.arc(80, 72, 38, 44, -50, 50, INK, SW)


def icon_music(c):
    c.ell(42, 108, 16, 12, fill=INK, w=0)
    c.ell(104, 96, 16, 12, fill=INK, w=0)
    c.stroke([(56, 106), (56, 38)], INK, SW)
    c.stroke([(118, 94), (118, 26)], INK, SW)
    c.stroke([(56, 38), (118, 26)], INK, SW + 4)
    c.stroke([(56, 56), (118, 44)], INK, SW - 1)


def icon_vibration(c):
    c.rect(50, 22, 94, 122, ol=INK, w=SW, r=10)
    c.stroke([(66, 108), (78, 108)], INK, SW - 1)
    for sx in (-1, 1):
        x = 72 + sx * 40
        c.stroke([(x, 46), (x + sx * 8, 58), (x, 72), (x + sx * 8, 86), (x, 98)], INK, SW - 1)


def icon_calm(c):
    moon = ell_pts(66, 74, 44, 44, 60, 300, 40)
    inner = ell_pts(84, 62, 34, 34, 250, 110, 40)
    c.line(moon + inner, INK, SW)
    c.dot(110, 34, 5, INK)
    c.dot(122, 62, 4, INK)
    c.stroke([(96, 106), (126, 106)], INK, SW - 1)
    c.stroke([(84, 124), (118, 124)], INK, SW - 1)


def icon_lessons(c):
    c.line(bez((72, 44), (54, 32), (34, 32), (18, 38), 10) + [(18, 112)] +
           bez((18, 112), (36, 106), (54, 106), (72, 118), 10)[1:], INK, SW)
    c.line(bez((72, 44), (90, 32), (110, 32), (126, 38), 10) + [(126, 112)] +
           bez((126, 112), (108, 106), (90, 106), (72, 118), 10)[1:], INK, SW)
    c.stroke([(72, 44), (72, 118)], INK, SW)
    for y in (58, 74, 90):
        c.stroke([(34, y), (56, y - 2)], INK, SW - 2)
    c.dotted([(88, 58), (110, 56)], INK, 2.4, 8)


def icon_privacy(c):
    shield = [(72, 18)] + bez((72, 18), (92, 30), (110, 32), (120, 32), 8)[1:] + \
        bez((120, 32), (122, 84), (100, 112), (72, 128), 16)[1:] + \
        bez((72, 128), (44, 112), (22, 84), (24, 32), 16)[1:] + bez((24, 32), (34, 32), (52, 30), (72, 18), 8)[1:]
    c.line(shield, INK, SW)
    c.stroke([(52, 72), (66, 88), (94, 58)], INK, SW)


def icon_wipe(c):
    # bench scraper wiping a swoosh
    c.rect(30, 30, 96, 66, ol=INK, w=SW, r=8)
    c.stroke([(42, 48), (84, 48)], INK, SW - 2)
    c.rect(26, 66, 100, 96, ol=INK, w=SW, r=2)
    c.line(bez((24, 116), (54, 106), (90, 128), (124, 110), 20), INK, SW)
    c.dotted([(108, 72), (126, 66)], INK, 3, 9)
    c.dotted([(110, 90), (128, 90)], INK, 3, 9)


def icon_ribbon(c):
    for sx in (-1, 1):
        c.stroke([(72 + sx * 10, 80), (72 + sx * 30, 128), (72 + sx * 16, 120), (72 + sx * 4, 128),
                  (72 + sx * 8, 84)], INK, SW - 1)
    n = 12
    pts = []
    for i in range(n * 2 + 1):
        a = math.pi * i / n
        r = 44 if i % 2 == 0 else 36
        pts.append((72 + math.cos(a) * r, 58 + math.sin(a) * r))
    c.line(pts, INK, SW - 1)
    c.ring(72, 58, 18, 18, INK, SW - 1)


def icon_window(c):
    c.line([(26, 124), (26, 60)] + ell_pts(72, 60, 46, 40, 180, 360, 30) + [(118, 124), (26, 124)], INK, SW)
    c.stroke([(72, 20), (72, 124)], INK, SW - 1)
    c.stroke([(26, 78), (118, 78)], INK, SW - 1)
    c.stroke([(18, 126), (126, 126)], INK, SW)


def icon_clock(c):
    c.ring(72, 76, 50, 50, INK, SW)
    c.stroke([(72, 76), (72, 46)], INK, SW)
    c.stroke([(72, 76), (94, 88)], INK, SW)
    for i in range(12):
        a = math.pi * 2 * i / 12
        r0 = 40 if i % 3 else 36
        c.stroke([(72 + math.cos(a) * r0, 76 + math.sin(a) * r0), (72 + math.cos(a) * 43, 76 + math.sin(a) * 43)],
                 INK, 3)
    c.stroke([(62, 20), (82, 20)], INK, SW)
    c.stroke([(72, 20), (72, 26)], INK, SW)


def icon_thumb(c):
    c.ring(72, 74, 40, 54, INK, SW)
    for k, (rx, ry, a0, a1) in enumerate(((28, 40, 200, 340), (18, 28, 190, 350), (8, 14, 180, 360))):
        c.arc(72, 82, rx, ry, a0, a1, INK, SW - 2)
    c.arc(72, 82, 30, 40, 20, 70, INK, SW - 2)
    c.arc(72, 82, 30, 40, 110, 160, INK, SW - 2)


def icon_check(c):
    c.stroke([(26, 76), (58, 108), (120, 38)], INK, SW + 4)


def _slice_pts():
    return [(24, 70), (104, 40), (122, 58), (122, 112), (24, 112)]


def icon_slice_whole(c):
    """Slump meter: an intact cake slice (sponge, cream layer, pink top)."""
    body = [(24, 66), (120, 40), (120, 118), (24, 118)]
    c.poly(body, fill=SPONGE, w=0, ol=None)
    c.poly([(24, 84), (120, 72), (120, 82), (24, 94)], fill=CREAM, w=0, ol=None)
    c.poly([(24, 66), (120, 40), (120, 54), (24, 78)], fill=PINK, w=0, ol=None)
    c.line([(24, 84), (120, 72)], INK, 3)
    c.line([(24, 94), (120, 82)], INK, 3)
    c.line([(24, 78), (120, 54)], INK, 3)
    c.poly(body, None, INK, SW)
    c.ell(104, 32, 10, 10, fill=CHERRY, w=4)
    c.line([(104, 22), (112, 10)], INK, 4)


def icon_slice_crumbled(c):
    """Slump meter: the same slice, slumped and crumbled."""
    body = [(18, 96)] + bez((18, 96), (40, 76), (90, 70), (112, 84), 12)[1:] + [(126, 120), (14, 120)]
    c.poly(body, fill=SPONGE, w=0, ol=None)
    c.line(bez((18, 104), (50, 92), (90, 90), (118, 102), 12), CREAM, 7)
    c.line(bez((18, 98), (48, 82), (88, 78), (112, 88), 12), PINK, 7)
    c.poly(body, None, INK, SW)
    for (x, y, r) in ((132, 112, 6), (8, 112, 5), (120, 98, 4), (28, 82, 4)):
        c.ell(x, y, r, r, fill=SPONGE, w=3)
    c.ell(86, 66, 9, 9, fill=CHERRY, w=4)
    c.line([(92, 58), (104, 54)], INK, 4)


def slumped_cake():
    """Still of a slumped cake on the turntable (calm-motion fallback)."""
    W, H = 600, 600
    c = Cv(W, H)
    # turntable
    c.ell(300, 566, 140, 14, fill=BOARD, w=5)
    c.poly([(270, 560), (330, 560), (322, 516), (278, 516)], fill=BOARD, w=5)
    c.ell(300, 516, 280, 22, fill=PAPER_DEEP, w=5)
    # slumped sponge: wide, leaning, sagging top
    body = [(78, 512)] + bez((78, 512), (70, 440), (100, 360), (170, 316), 20)[1:] +         bez((170, 316), (240, 290), (330, 330), (380, 300), 20)[1:] +         bez((380, 300), (450, 270), (510, 380), (522, 512), 20)[1:]
    m = c.mask()
    m.poly(body, fill=255, ol=None)
    lay = c.layer()
    lay.rect(0, 0, W, H, fill=SPONGE, ol=None, w=0)
    tile = sponge_tile()
    big = tile.resize((256, 256), Image.LANCZOS).resize((512, 512), Image.NEAREST)
    lay.im.alpha_composite(tile.resize((W * c.s // 2, W * c.s // 2)), (0, 0))
    c.comp(lay, m)
    # sagging frosting bands (pink stripes, cream, mint dots)
    for k, (y0, col) in enumerate(((400, CREAM), (450, PINK), (480, MINT))):
        band = bez((84, y0 + 20), (200, y0 - 10 + k * 6), (380, y0 + 30), (516, y0 + 4), 30)
        c.line(band, INK, 22)
        c.line(band, col, 14)
    # top drip of cream
    drip = bez((170, 318), (240, 292), (330, 332), (380, 302), 20)
    c.line(drip, INK, 28)
    c.line(drip, CREAM, 18)
    for x, L in ((210, 40), (300, 60), (356, 30)):
        y = 316 if x < 260 else 322
        c.line([(x, y), (x + 4, y + L)], INK, 18)
        c.line([(x, y), (x + 4, y + L)], CREAM, 10)
    c.poly(body, None, INK, 7)
    # crumbs on the turntable
    for (x, y, r) in ((60, 520, 9), (540, 518, 8), (520, 530, 5), (96, 532, 6), (470, 532, 6)):
        c.ell(x, y, r, r * 0.8, fill=SPONGE, w=3)
    # shade on the right side
    sm = c.mask()
    sm.poly([(380, 280), (560, 280), (560, 520), (420, 520)], fill=255, ol=None)
    c.halftone(sm, alpha=0.5)
    # the little sad flag stuck in the top
    flag = slump_flag()
    c.im.alpha_composite(flag.resize((120 * c.s, 160 * c.s), Image.LANCZOS), (330 * c.s, 168 * c.s))
    return c.out()


ICONS = ['whisk', 'bell', 'padlock', 'candle', 'cherry', 'tipjar', 'back', 'sound', 'music', 'vibration', 'calm',
         'lessons', 'privacy', 'wipe', 'ribbon', 'window', 'clock', 'thumb', 'check',
         'slice_whole', 'slice_crumbled']


def icon(name):
    c = Cv(144, 144)
    globals()['icon_' + name](c)
    return c.out()


# ============================================================================
# Contact sheet
# ============================================================================
def contact_sheet(files):
    cell, lab, cols = 260, 26, 7
    rows = (len(files) + cols - 1) // cols
    W, H = cols * cell + 20, rows * (cell + lab) + 20
    sheet = Image.new('RGBA', (W, H), PAPER_DEEP)
    d = ImageDraw.Draw(sheet)
    f = ImageFont.truetype(FONT, 15)
    for i, path in enumerate(files):
        im = Image.open(path).convert('RGBA')
        x0 = 10 + (i % cols) * cell
        y0 = 10 + (i // cols) * (cell + lab)
        # light checker so transparency shows
        for yy in range(0, cell - 8, 16):
            for xx in range(0, cell - 8, 16):
                col = PAPER if ((xx + yy) // 16) % 2 == 0 else CREAM
                d.rectangle((x0 + 4 + xx, y0 + 4 + yy, x0 + 4 + min(xx + 15, cell - 9), y0 + 4 + min(yy + 15, cell - 9)),
                            fill=col)
        sc = min((cell - 12) / im.width, (cell - 12) / im.height, 1.0)
        th = im.resize((max(1, int(im.width * sc)), max(1, int(im.height * sc))), Image.LANCZOS)
        sheet.alpha_composite(th, (x0 + (cell - th.width) // 2, y0 + (cell - th.height) // 2))
        name = os.path.basename(path)
        d.text((x0 + cell / 2, y0 + cell + 10), f'{name} {im.width}x{im.height}', font=f, fill=INK, anchor='mm')
    os.makedirs(OUT, exist_ok=True)
    sheet.convert('RGB').save(os.path.join(OUT, 'contact_sheet.png'), optimize=True)


# ============================================================================
def build():
    jobs = [
        ('paper_bg.png', paper_bg, (1080, 1920)),
        ('shop_facade.png', shop_facade, (1080, 1920)),
    ]
    for k in ('pink', 'mint', 'cocoa', 'lemon'):
        jobs.append((f'awning_{k}.png', lambda k=k: awning(k), (1080, 300)))
    jobs += [
        ('chalkboard.png', chalkboard, (360, 420)),
        ('service_bell.png', service_bell, (300, 360)),
        ('tip_jar.png', tip_jar, (220, 280)),
        ('ribbon_board.png', ribbon_board, (300, 260)),
        ('apron_hook.png', apron_hook, (200, 300)),
        ('teapot.png', teapot, (220, 180)),
        ('shelf.png', shelf, (1000, 80)),
        ('sponge_tile.png', sponge_tile, (512, 512)),
        ('turntable.png', turntable, (900, 180)),
        ('bag_left.png', lambda: bag(False), (260, 420)),
        ('bag_right.png', lambda: bag(True), (260, 420)),
    ]
    for k in ('round', 'star', 'petal', 'ruffle', 'basket', 'leaf'):
        jobs.append((f'nozzle_{k}.png', lambda k=k: nozzle(k), (96, 96)))
    jobs += [
        ('stand_plate.png', stand_plate, (600, 300)),
        ('stand_glass.png', stand_glass, (600, 300)),
        ('stand_tiered.png', stand_tiered, (600, 300)),
        ('stand_gilded.png', stand_gilded, (600, 300)),
        ('customer_book1.png', customer_pip, (400, 400)),
        ('customer_book2.png', customer_swans, (400, 400)),
        ('customer_book3.png', customer_coco, (400, 400)),
        ('customer_book4.png', customer_toby, (400, 400)),
    ]
    for k in ('pink', 'mint', 'gold', 'cocoa'):
        jobs.append((f'ribbon_{k}.png', lambda k=k: ribbon(k), (200, 280)))
    jobs += [
        ('closed_sign.png', closed_sign, (500, 300)),
        ('slump_flag.png', slump_flag, (120, 160)),
        ('slumped_cake.png', slumped_cake, (600, 600)),
        ('logo.png', logo, LOGO_SIZE),
    ]
    for n in ICONS:
        jobs.append((f'icon_{n}.png', lambda n=n: icon(n), (144, 144)))

    import sys
    only = set(sys.argv[1:])
    files = []
    for name, fn, size in jobs:
        path = os.path.join(ART, name)
        if not only or any(o in name for o in only):
            img = fn()
            assert img.size == size, (name, img.size, size)
            save(img, name)
            print(f'{name:24s} {size[0]}x{size[1]}  {os.path.getsize(path) // 1024} KB')
        files.append(path)
    contact_sheet(files)
    print('bag window (x0, y0, x1, y1):', BAG_WINDOW)
    print('contact sheet ->', os.path.join(OUT, 'contact_sheet.png'))


if __name__ == '__main__':
    build()
