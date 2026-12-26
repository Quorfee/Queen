"""Paints the nine-patch UI surfaces: papyrus sheets, stone and lapis buttons, inset fields.   python ui_skin.py <out_dir>
Buttons are painted at 3x and papyrus at 2x their on-screen size, see ThemePalette._skin_texture()."""
import sys, os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from common import fbm, smooth
out = sys.argv[1]; rng = np.random.default_rng(3)


def save(name, rgb, a):
    im = np.concatenate([np.clip(rgb, 0, 1), np.clip(a, 0, 1)[..., None]], -1); Image.fromarray((im * 255 + .5).astype(np.uint8)).save(os.path.join(out, name + ".webp"), lossless=False, quality=92, method=6)


def rr(X, Y, w, h, r):               # signed distance to a rounded rectangle centred on 0, negative inside
    qx, qy = np.abs(X) - w / 2 + r, np.abs(Y) - h / 2 + r
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r


def fibres(h, w, sx, sy, seed):
    return gaussian_filter(np.random.default_rng(seed).normal(size=(h, w)), (sy, sx)) * np.sqrt(sx * sy) * 3.5


def papyrus(name, S=900, dark=1.0, m=26):
    Y, X = np.mgrid[0:S, 0:S].astype(float); cx = X - S / 2 + .5; cy = Y - S / 2 + .5
    hor = fibres(S, S, 60, .8, 1) + .7 * fibres(S, S, 90, 2.2, 2); ver = fibres(S, S, .8, 60, 3) + .7 * fibres(S, S, 2.4, 90, 4)
    sv = np.repeat(rng.uniform(-1, 1, 60), 16)[:S]; sh = np.repeat(rng.uniform(-1, 1, 60), 16)[:S]     # overlapping reed strips
    strip = .5 * gaussian_filter(sv, 1)[None, :] + .5 * gaussian_filter(sh, 1)[:, None]
    seam = np.minimum(X % 16, 16 - X % 16) < .7; seam2 = np.minimum(Y % 16, 16 - Y % 16) < .7
    t = .019 * hor + .015 * ver + .013 * strip - .012 * seam - .012 * seam2 + .05 * fbm(X / 150, Y / 150, 4, 5)
    col = np.array([.890, .775, .560]) * (1 + t[..., None] * np.array([1, 1.12, 1.4]))
    blot = smooth(fbm(X / 95 + 9, Y / 95, 4, 8), .18, .55); col *= 1 - blot[..., None] * np.array([.05, .08, .13])
    edge = 5.5 * fbm(X / 22, Y / 22, 4, 11) + 1.6 * fbm(X / 4, Y / 4, 2, 12)
    d = rr(cx, cy, S - 2 * m, S - 2 * m, 7) + edge            # deckled outline
    al = smooth(-d, -.8, .8); burn = np.exp(d / 9.0) * (d < 0) + (d >= 0); col = col * (1 - .52 * burn[..., None] * np.array([.75, 1, 1.25])); col *= (1 - .13 * np.exp(np.minimum(d, 0) / 46))[..., None]
    nz = gaussian_filter(hor * .5 + ver * .5, .6); col *= (1 + .035 * np.clip(np.gradient(nz, axis=0) + np.gradient(nz, axis=1), -1.5, 1.5))[..., None]
    lip = np.exp(-((d + 2.2) / 1.2) ** 2) * smooth(-(cx + cy), -40, 200); col += .16 * lip[..., None]
    sh = gaussian_filter(np.roll(al, 6, 0), 8) * .62                                                        # soft drop shadow
    a = al + sh * (1 - al); rgb = np.where(a[..., None] > 1e-3, (col * al[..., None] + np.array([.07, .035, .01]) * (sh * (1 - al))[..., None]) / np.maximum(a, 1e-3)[..., None], .1)
    save(name, rgb * dark, a)


GOLD = [(0, (.23, .11, .02)), (.25, (.50, .29, .07)), (.5, (.80, .55, .18)), (.72, (.98, .80, .40)), (.88, (1, .95, .72)), (1, (1, .99, .90))]
def gold(l):
    p = [g[0] for g in GOLD]; return np.stack([np.interp(l, p, [g[1][i] for g in GOLD]) for i in range(3)], -1)


def button(name, face, W=200, S=60, R=10, rim=3.4, pressed=False, bright=1.0, sat=1.0, grain=.05, veins=False, plain_rim=False, shadow=.55, m=5):
    k = 3; Y, X = (np.mgrid[0:S * k, 0:W * k] + .5) / k; cx, cy = X - W / 2, Y - S / 2 + 1.5
    d = rr(cx, cy, W - 2 * m, S - 2 * m, R)
    # height field: a rounded gold bezel around a softly domed face
    u = np.clip(-d / rim, 0, 1); hgt = np.sqrt(np.clip(1 - (2 * u - 1) ** 2, 0, 1)) * rim * .5
    di = -d - rim; dome = smooth(di, 0, 6) * 2.0 * (-1 if pressed else 1); hgt = np.where(di > 0, dome, hgt)
    gy, gx = np.gradient(hgt, 1 / k); nz = 1 / np.sqrt(1 + gx ** 2 + gy ** 2); L = np.array([-.42, -.66, .62]); lam = (-gx * L[0] - gy * L[1] + L[2]) * nz
    g = gold(np.clip(.20 + .72 * lam + .05 * fbm(X / 9, Y / 2.5, 3, 4), 0, 1))
    if plain_rim: g = np.array([.52, .34, .18]) * (.45 + .75 * np.clip(lam, 0, 1.3))[..., None]
    f = np.array(face) * (.52 + .78 * np.clip(lam, 0, 1.3))[..., None] * (1.10 - .22 * Y / S)[..., None]
    f *= (1 + grain * (fbm(X / 14, Y / 5, 5, 21) + .7 * rng.normal(size=X.shape) * (0 if veins else 1)))[..., None]
    if veins:                         # lapis: pale calcite clouds
        f = f + np.array([.10, .16, .28]) * smooth(fbm(X / 60, Y / 22, 5, 33), .10, .5)[..., None] * .6
    f *= (1 - .55 * np.exp(-np.clip(di, 0, 99) / 2.2))[..., None]
    c = np.where((di > 0)[..., None], f, g); al = smooth(-d, -.4, .4); sh = gaussian_filter(np.roll(al, int(2.2 * k), 0), 1.8 * k) * shadow
    a = al + sh * (1 - al); rgb = (c * al[..., None] + np.array([.06, .03, .01]) * (sh * (1 - al))[..., None]) / np.maximum(a, 1e-3)[..., None]
    lum = rgb.mean(-1, keepdims=True); rgb = np.clip((lum + (rgb - lum) * sat) * bright, 0, 1)
    save(name, rgb, a)


papyrus("papyrus")
sand = (.90, .73, .47); lapis = (.055, .17, .50)
button("btn_stone", sand); button("btn_stone_hover", (1.0, .84, .58), bright=1.06); button("btn_stone_pressed", (.10, .30, .42), pressed=True)
button("btn_stone_disabled", (.80, .69, .50), sat=.55, bright=.97, plain_rim=True, shadow=.2)
button("btn_lapis", lapis, veins=True); button("btn_lapis_hover", (.08, .25, .66), veins=True, bright=1.1); button("btn_lapis_pressed", (.03, .10, .32), veins=True, pressed=True)
button("btn_lapis_disabled", (.36, .37, .42), sat=.45, plain_rim=True, shadow=.2)
button("field", (.97, .88, .70), rim=1.8, pressed=True, plain_rim=True, shadow=.0)
