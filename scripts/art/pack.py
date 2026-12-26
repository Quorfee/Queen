"""Packs the rendered tiles, rims and medallions into the atlases used by BoardView.   python pack.py <render_dir> <out_dir>"""
import sys, os
from PIL import Image, ImageEnhance
src, out = sys.argv[1:3]
TILES = ["fertile", "marsh", "coast", "arid", "oasis", "dunes", "swamp", "pyramids", "temple", "temple_marsh"]
F = ["p0", "p1", "p2", "p3", "none"]


def atlas(name, files, cols, cell):
    ims = [Image.open(os.path.join(src, f + ".png")).convert("RGBA").resize((cell, cell), Image.LANCZOS) for f in files]
    a = Image.new("RGBA", (cols * cell, -(-len(ims) // cols) * cell))
    for i, im in enumerate(ims): a.paste(im, (i % cols * cell, i // cols * cell))
    if name != "medallions":
        al = a.getchannel("A"); a = ImageEnhance.Contrast(ImageEnhance.Color(a.convert("RGB")).enhance(1.32)).enhance(1.14); a.putalpha(al)
    a.save(os.path.join(out, name + ".webp"), quality=90, method=6)


atlas("hex_tiles", ["tile_" + t for t in TILES], 5, 512)
atlas("hex_rims", ["rim_" + f for f in F], 5, 512)
atlas("medallions", ["med_" + f for f in F], 5, 256)
