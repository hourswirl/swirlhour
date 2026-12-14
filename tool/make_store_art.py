"""Swirl Hour - launcher icon (and, later, store icon + feature graphic).

The icon is the logo lockup: the emblem (cupcake on a clock face inside a
pink scalloped doily) with the "Swirl Hour" name piped underneath it.

Run:
  python tool/make_store_art.py            -> assets/icon/app_icon.png (1024, full icon)
                                              assets/icon/app_icon_foreground.png (1024, motif only)
  python tool/make_store_art.py --store    -> also store/icon-512.png and
                                              store/feature-graphic.png (1024x500; store/ is gitignored)
"""
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_art import (CREAM, GOLD, INK, INK_SOFT, MINT, MINT_DEEP, PAPER, PAPER_DEEP, PINK, PINK_DEEP,  # noqa: E402
                      A, Cv, LOGO_SIZE, OUT, ROOT, bez, emblem_image, logo, reg_mark,
                      wordmark_line)

ICON_DIR = os.path.join(ROOT, 'assets', 'icon')


def draw_logo_lockup(img, size, scale=1.0):
    """Paste the emblem with the name under it onto `img` (square, `size` px).
    At scale 1.0 everything sits inside the adaptive icon's safe circle
    (90% of the canvas once flutter_launcher_icons adds its 16% inset)."""
    u = size / 1024.0 * scale
    cx = size / 2
    R = 250 * u
    em = emblem_image(int(round(2 * R / 0.98)))
    ey = size / 2 - 90 * u
    img.alpha_composite(em, (int(cx - em.width / 2), int(ey - em.height / 2)))
    ww, wh = int(round(640 * u)), int(round(192 * u))
    wm = wordmark_line(1000, 300).resize((ww, wh), Image.LANCZOS)
    img.alpha_composite(wm, (int(cx - ww / 2), int(size / 2 + 230 * u - wh / 2)))
    return img


def make_icon(size=1024, bg=PINK, scale=1.1):
    """Full square icon: striped pink background, the emblem, the name below."""
    c = Cv(size, size, bg)
    # faint pinkDeep diagonal stripes, like pink frosting
    for t in range(-size, size * 2, int(size / 14)):
        c.line([(t, size), (t + size, 0)], PINK_DEEP[:3] + (40,), size / 90, cap=False)
    c.radial_light(size / 2, size / 2 - size * 0.08, size * 0.46, CREAM, 0.5)
    return draw_logo_lockup(c.out(), size, scale)


def make_foreground(size=1024):
    """Adaptive-icon foreground: transparent, with a soft glow behind the
    lockup. flutter_launcher_icons adds its own 16% inset, so no padding."""
    c = Cv(size, size)
    c.radial_light(size / 2, size / 2 - size * 0.08, size * 0.5, CREAM, 0.5)
    return draw_logo_lockup(c.out(), size, 1.0)


def _star(c, x, y, r, col=GOLD):
    pts = []
    for i in range(10):
        a = -math.pi / 2 + math.pi * i / 5
        rr = r if i % 2 == 0 else r * 0.45
        pts.append((x + math.cos(a) * rr, y + math.sin(a) * rr))
    c.poly(pts, fill=col, w=2.2)


def _swirl_rosette(c, x, y, r):
    """The swirl rating mark: a piped pink rosette (eight petals)."""
    for i in range(8):
        a = math.pi * 2 * i / 8
        c.ell(x + math.cos(a) * r * 0.55, y + math.sin(a) * r * 0.55, r * 0.42, r * 0.42, fill=PINK, w=3)
    c.ell(x, y, r * 0.42, r * 0.42, fill=PINK, w=3)
    c.ring(x, y, r * 0.2, r * 0.2, PINK_DEEP, 3)
    c.dot(x, y, r * 0.07, PINK_DEEP)


def _band(c, x0, x1, y0, y1, kind, guide=False):
    """A frosting mark on the cake. guide=True draws the dotted guide (not yet
    piped); otherwise a piped band. Pink = stripes, mint = dots, cream = lines."""
    fill = {'pink': PINK, 'mint': MINT, 'cream': CREAM}[kind]
    deep = {'pink': PINK_DEEP, 'mint': MINT_DEEP, 'cream': INK_SOFT}[kind]
    m = c.mask()
    m.rect(x0, y0, x1, y1, fill=255, ol=None, r=6)
    lay = c.layer()
    if guide:
        lay.rect(x0, y0, x1, y1, fill=A(fill, 0.38), ol=None, r=6)
    else:
        lay.rect(x0, y0, x1, y1, fill=fill, ol=None, r=6)
    if kind == 'pink':
        for t in range(int(x0) - 80, int(x1) + 80, 9):
            lay.line([(t, y1), (t + (y1 - y0), y0)], A(deep, 0.35 if guide else 0.6), 2.2, cap=False)
    elif kind == 'mint':
        for row, yy in enumerate(range(int(y0) + 6, int(y1), 10)):
            for xx in range(int(x0) + 6 + (5 if row % 2 else 0), int(x1), 10):
                lay.dot(xx, yy, 1.8, A(deep, 0.45 if guide else 0.8))
    else:
        if not guide:
            for yy in range(int(y0) + 10, int(y1) - 4, 11):
                lay.line([(x0 + 4, yy), (x1 - 4, yy)], A(INK_SOFT, 0.7), 1.6, cap=False)
    c.comp(lay, m)
    if guide:
        pts = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        c.dotted(pts, deep, 1.6, 7, closed=True)
    else:
        c.rect(x0, y0, x1, y1, None, deep if kind != 'cream' else INK, 3, r=6)
        c.line([(x0 + 18, y0 + 6), (x1 - 40, y0 + 6)], A(CREAM, 0.75), 4)


def make_feature_graphic(w=1024, h=500):
    """Play feature graphic: a tall cake on the turntable being piped by the two
    bags (guides above the piping line, frosting below it, golden cherry and
    Sugar Rush stars), with the logo on the right.
    No text other than the logo."""
    art = os.path.join(ROOT, 'assets', 'art')
    c = Cv(w, h, PAPER)
    for x, y in ((26, 26), (w - 26, 26), (26, h - 26), (w - 26, h - 26)):
        reg_mark(c, x, y, 9)
    c.radial_light(265, 250, 300, CREAM, 0.9)
    # counter strip behind the turntable
    c.rect(-10, 452, w + 10, h + 10, fill=PAPER_DEEP, w=4)
    # the cake body (sponge texture clipped to a rounded slab)
    X0, X1, Y0, Y1 = 105, 425, 40, 440
    body = c.mask()
    body.rect(X0, Y0, X1, Y1, fill=255, ol=None, r=18)
    sponge = Image.open(os.path.join(art, 'sponge_tile.png')).convert('RGBA')
    tile = sponge.resize((256 * c.s, 256 * c.s), Image.LANCZOS)
    lay = c.layer()
    for tx in range(0, w * c.s, tile.width):
        for ty in range(0, h * c.s, tile.height):
            lay.im.alpha_composite(tile, (tx, ty))
    c.comp(lay, body)
    LINE = 300
    bx0, bx1 = X0 + 14, X1 - 14
    # guides still to pipe (above the line)
    _band(c, bx0, bx1, 58, 92, 'pink', guide=True)
    _band(c, bx0, bx1, 112, 160, 'mint', guide=True)
    _band(c, bx0, bx1, 182, 222, 'cream', guide=True)
    _band(c, bx0, bx1, 244, LINE, 'pink', guide=True)
    # piped frosting (below the line)
    _band(c, bx0, bx1, LINE, 322, 'pink')
    _band(c, bx0, bx1, 336, 368, 'mint')
    _band(c, bx0, bx1, 382, 426, 'cream')
    c.rect(X0, Y0, X1, Y1, None, INK, 5, r=18)
    # golden cherry on the next pink guide
    c.line(bez((352, 66), (356, 54), (362, 48), (372, 46), 10), INK, 3)
    c.ell(350, 76, 11, 11, fill=GOLD, w=3)
    c.dot(346, 72, 3, CREAM)
    # turntable under the cake
    tt = Image.open(os.path.join(art, 'turntable.png')).convert('RGBA')
    tt = tt.resize((int(900 * 0.5), int(180 * 0.5)), Image.LANCZOS)
    img_tt = (265 - tt.width // 2, Y1 - 18)
    # the piping line across the cake and beyond
    c.dotted([(70, LINE), (460, LINE)], INK, 2.0, 9)
    # Sugar Rush stars around the cake
    for x, y, r in ((70, 120, 9), (455, 90, 11), (62, 330, 7), (470, 220, 8), (78, 230, 6), (452, 380, 7), (300, 22, 7)):
        _star(c, x, y, r)
    img = c.out()
    img.alpha_composite(tt, img_tt)
    # the two bags, tips touching the line; the left bag squeezes pink
    bl = Image.open(os.path.join(art, 'bag_left.png')).convert('RGBA')
    br = Image.open(os.path.join(art, 'bag_right.png')).convert('RGBA')
    k = 0.42
    bl = bl.resize((int(260 * k), int(420 * k)), Image.LANCZOS)
    br = br.resize((int(260 * k), int(420 * k)), Image.LANCZOS)
    tipx, tipy = 130 * k, 413 * k
    over = Cv(w, h)
    # frosting showing through the bag windows
    for cx, col, deep in ((190, PINK, PINK_DEEP), (340, MINT, MINT_DEEP)):
        x0 = cx - tipx
        y0 = LINE - tipy
        over.ell(x0 + 130 * k, y0 + 205 * k, 52 * k, 62 * k, fill=col, w=0)
    # pink dollop flowing from the left tip
    over.ell(190, LINE + 4, 11, 8, fill=PINK, w=3)
    ov = over.out()
    img.alpha_composite(ov)
    img.alpha_composite(bl, (int(190 - tipx), int(LINE - tipy)))
    img.alpha_composite(br, (int(340 - tipx), int(LINE - tipy)))
    # the logo (emblem with the name underneath) on the right
    lw, lh = LOGO_SIZE
    th = 420
    lg = logo().resize((int(lw * th / lh), th), Image.LANCZOS)
    img.alpha_composite(lg, (int(745 - lg.width / 2), 22))
    return img


def main():
    os.makedirs(ICON_DIR, exist_ok=True)
    icon = make_icon(1024)
    icon.convert('RGB').save(os.path.join(ICON_DIR, 'app_icon.png'), optimize=True)
    make_foreground(1024).save(os.path.join(ICON_DIR, 'app_icon_foreground.png'), optimize=True)
    os.makedirs(OUT, exist_ok=True)
    # 48 px legibility preview (not shipped)
    icon.resize((48, 48), Image.LANCZOS).resize((192, 192), Image.NEAREST).save(os.path.join(OUT, 'icon_48_preview.png'))
    if '--store' in sys.argv:
        store = os.path.join(ROOT, 'store')
        os.makedirs(store, exist_ok=True)
        make_icon(512).convert('RGB').save(os.path.join(store, 'icon-512.png'), optimize=True)
        make_feature_graphic().convert('RGB').save(os.path.join(store, 'feature-graphic.png'), optimize=True)
    print('icons written to', ICON_DIR)


if __name__ == '__main__':
    main()
