"""Renders the relief map of Egypt that lies under the hexes, aligned to the board's axial coordinates.
Hex (q, r) sits at x = sqrt3 * (q + r / 2), y = 1.5 * r in hex radii. The map covers MAP_RECT in those units.
    python board_map.py <out.png> [pixels] [samples]
"""
import sys
import numpy as np
import bpy
from scipy.ndimage import distance_transform_edt, gaussian_filter
from common import fbm, smooth, new_scene, mesh_from_grid, set_color_attr, principled, render, mesh_obj

out = sys.argv[1]; px = int(sys.argv[2]) if len(sys.argv) > 2 else 2048; spp = int(sys.argv[3]) if len(sys.argv) > 3 else 32
S = 30.0; CX, CY = 0.0, 8.25                       # MAP_RECT = (-15, -6.75, 30, 30): keep in step with BoardView.MAP_RECT
hx = lambda q, r: (3 ** .5 * (q + r * .5), 1.5 * r)
spine = [(-5.4, 17), (-4.6, 14.5), (-4.1, 12.6), (-4, 11), (-4, 10), (-4, 9), (-5, 8), (-3, 7), (-3, 6), (-2, 5), (-2, 4), (-1, 3), (-1, 2)]
west = [(-1, 2), (-2, 1), (-1, 0), (-2, 0), (-1.9, -1.4)]; mid = [(-1, 2), (0, 1), (0, 0), (0.7, -1.5)]; east = [(-1, 2), (1, 2), (1, 1), (1, 0), (1.8, -1.5)]
N = 2000
ax = (np.arange(N) + .5) / N * S - S / 2
X, Y = np.meshgrid(ax + CX, ax + CY)


def curve(ids, k=3):
    p = np.array([hx(*c) for c in ids], float)
    for _ in range(k):
        a, b = p[:-1], p[1:]; p = np.concatenate([p[:1], np.stack([a * .75 + b * .25, a * .25 + b * .75], 1).reshape(-1, 2), p[-1:]])
    return p


def dist(p):
    m = np.ones((N, N), bool)
    for a, b in zip(p[:-1], p[1:]):
        t = np.linspace(0, 1, 200)[:, None]; q = a + (b - a) * t
        q = q + 0.10 * np.stack([fbm(q[:, 1] * 1.3, q[:, 0] * .8, 3, 5), fbm(q[:, 0] * 1.3, q[:, 1] * .8, 3, 6)], 1)
        i = ((q[:, 0] - CX + S / 2) / S * N).astype(int); j = ((q[:, 1] - CY + S / 2) / S * N).astype(int); ok = (i >= 0) & (i < N) & (j >= 0) & (j < N); m[j[ok], i[ok]] = False
    return distance_transform_edt(m) * S / N


ds = dist(curve(spine)); dd = np.minimum.reduce([dist(curve(c)) for c in (west, mid, east)])
river = np.minimum(ds - 0.13, dd - 0.085)
n1 = fbm(X * .55, Y * .55, 6, 1); n2 = fbm(X * 1.7, Y * 1.7, 5, 2)
coast = -1.05 + 0.35 * np.cos(X * .42 + .3) + .45 * n1                        # Mediterranean to the north
sea_n = coast - Y
# Red Sea to the east, with the Gulf of Suez reaching towards Sinai
red_x = 7.2 + 0.10 * (Y - 5) + .55 * n1 + 1.1 * smooth(Y, 11, 17) - 0.9 * np.exp(-((Y - 3.7) / 1.6) ** 2)
red = np.minimum(X - red_x, red_x + 2.7 + .10 * Y + .5 * n2 - X); red = np.where(Y < 3.2, red - (3.2 - Y) * 1.3, red)
lake = 0.34 - np.hypot((X - hx(-3, 4)[0] + .10), (Y - 6.0) * 1.5 + .1) + .10 * n2   # Fayum
sea = np.maximum(np.maximum(sea_n, red), lake)
fp = 0.62 + .22 * n1 + .15 * n2                                             # flood plain half-width
tri = np.minimum.reduce([-sea_n + .12, (4.0 - Y) * .9, 3.7 - np.abs(X - .2) - .0 * Y, (4.4 - Y) * 1.05 - np.abs(X - .1) * .98 + .4])
green = np.maximum(smooth(fp - ds, -.10, .10), smooth(tri + .35 * n1, 0, .35))
for q, r, w in [(-4, 4, .75), (-5, 6, .7), (-6, 8, .75), (-5, 9, .7), (-3, 4, .95), (-3, 2, .6)]:
    ox, oy = hx(q, r); green = np.maximum(green, .92 * smooth(w - np.hypot(X - ox, Y - oy) + .35 * n2, 0, .22))
green *= 1 - smooth(sea, -.05, .02)

def ridged(x, y, o, s):
    v, a, f = 0, .55, 1.
    for k in range(o): v = v + a * (1 - np.abs(fbm(x * f, y * f, 1, s + k)) * 2.6); a *= .5; f *= 2.07
    return v
mt = smooth(X, 2.6, 6.2) * smooth(Y, 2.6, 6) + .9 * smooth(X, 8.8, 10.8) + .35 * smooth(-X, 7.5, 12) * smooth(Y, 9, 16)
mt = np.clip(mt, 0, 1) * (1 - smooth(red, -.7, 0)) * smooth(river, .8, 2.2)
rg = np.clip(ridged(X * .62, Y * .62, 6, 50), 0, 2) ** 2
desert = (1 - green) * smooth(river, .45, 1.3)
def dunes(ph, sharp=.7):
    f = ph - np.floor(ph); return np.where(f < sharp, (f / sharp) ** 1.4, 1 - ((f - sharp) / (1 - sharp)) ** .9)
dn = dunes(X * 1.15 + Y * .55 + 1.7 * n1 + .5 * n2) * np.clip(.5 + 1.3 * fbm(X * .3, Y * .3, 2, 9), .1, 1.2) + .35 * dunes(X * 3.1 + Y * 1.2 + 2 * n2)
Z = .06 * n1 + .05 * n2 + desert * ((1 - mt) * .21 * dn * smooth(-X, -3.5, 1) + .10 * np.clip(n2, 0, 1) + mt * .62 * rg)
Z = Z + .16 * smooth(river, .5 , .95) * (1 - green); Z = Z - .10 * (1 - smooth(river, -.05, .06)) + .012 * green * fbm(X * 14, Y * 14, 3, 12)
land = 1 - smooth(sea, -.05, .04); Z = Z * (.15 + .85 * smooth(-sea, 0, .5)) * land - .015 * (1 - land)

def mix(a, b, k): return a + (np.asarray(b) - a) * k[..., None]
C = mix(np.broadcast_to([.74, .455, .20], (N, N, 3)), [.86, .62, .36], np.clip(.5 + n1 + .6 * n2, 0, 1)); C = mix(C, [.42, .215, .11], np.clip(mt * (.35 + .55 * rg), 0, .9)); C = mix(C, [.60, .30, .12], .35 * smooth(n1, .1, .5) * (1 - mt))
ix = np.floor(X * 6.5 + Y * 2 + .6 * n2); iy = np.floor(Y * 9 - X * 2.6 + .6 * n1); h = np.modf(np.abs(np.sin(ix * 12.9898 + iy * 78.233) * 43758.5453))[0]
pal = np.array([[.070, .165, .028], [.105, .215, .036], [.055, .125, .024], [.16, .235, .048], [.28, .26, .07], [.085, .18, .036]])
C = mix(C, pal[(h * 6).astype(int)] * (.8 + .6 * np.clip(.5 + n2, 0, 1))[..., None], green)
C = mix(C, [.80, .66, .42], np.exp(-((sea + .07) / .06) ** 2) * .9)
deep = smooth(sea, 0, 2.2); W = mix(np.broadcast_to([.07, .33, .36], (N, N, 3)), [.010, .075, .17], deep ** .6)
wat = np.maximum(smooth(sea, -.03, .03), 1 - smooth(river, -.02, .025)); W = mix(W, [.030, .155, .215], (1 - smooth(river, -.02, .1)) * (1 - smooth(sea, 0, .5))); C = mix(C, W, wat)
sc = new_scene(px, px, spp); sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Punchy"; sc.view_settings.exposure = .35
o = mesh_from_grid("map", X - CX, -(Y - CY), Z * 1.15); o.data.flip_normals()
set_color_attr(o, "Col", C.reshape(-1, 3)); ra = o.data.attributes.new("wet", "FLOAT", "POINT"); ra.data.foreach_set("value", wat.astype(np.float32).ravel())
m, nt, b = principled("m", rough=.9, spec=.15); v = nt.nodes.new("ShaderNodeVertexColor"); v.layer_name = "Col"; nt.links.new(v.outputs[0], b.inputs["Base Color"])
g = nt.nodes.new("ShaderNodeNewGeometry"); t = nt.nodes.new("ShaderNodeTexNoise"); t.inputs["Scale"].default_value = 14; t.inputs["Detail"].default_value = 8; bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = .55; bp.inputs["Distance"].default_value = .035
nt.links.new(g.outputs["Position"], t.inputs[0]); nt.links.new(t.outputs[0], bp.inputs["Height"]); nt.links.new(bp.outputs[0], b.inputs["Normal"])
at = nt.nodes.new("ShaderNodeAttribute"); at.attribute_name = "wet"; mr = nt.nodes.new("ShaderNodeMapRange"); mr.inputs[3].default_value = .92; mr.inputs[4].default_value = .32; nt.links.new(at.outputs["Fac"], mr.inputs[0]); nt.links.new(mr.outputs[0], b.inputs["Roughness"])
o.data.materials.append(m)
l = bpy.data.lights.new("s", "SUN"); lo = bpy.data.objects.new("s", l); sc.collection.objects.link(lo); lo.rotation_euler = (np.radians(56), 0, np.radians(52)); l.energy = 4.6; l.angle = .03; l.color = (1, .86, .66)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.42, .55, .85, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .55
c = bpy.data.cameras.new("c"); c.type = "ORTHO"; c.ortho_scale = S; co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); co.location = (0, 0, 40); sc.camera = co
render(sc, out)
