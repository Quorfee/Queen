"""Grades a render (contrast, saturation, vignette) and saves it as WebP.   python finish.py in.png out.webp [sat] [contrast] [quality]"""
import sys
import numpy as np
from PIL import Image
src, dst = sys.argv[1:3]
sat, con, q = [float(v) for v in (sys.argv[3:6] + ["1.2", "1.15", "86"][len(sys.argv[3:6]):])]
a = np.asarray(Image.open(src).convert("RGB")).astype(np.float32) / 255
lum = (a @ np.array([.2126, .7152, .0722], np.float32))[..., None]
a = np.clip(lum + (a - lum) * sat, 0, 1)
a = a + (con - 1) * 4 * a * (1 - a) * (a - 0.42)
h, w = a.shape[:2]
y, x = np.mgrid[0:h, 0:w].astype(np.float32)
a *= (1 - 0.20 * np.clip(((x / w - .5) ** 2 + (y / h - .5) ** 2) * 2, 0, 1) ** 1.5)[..., None]
Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(dst, quality=int(q), method=6)
