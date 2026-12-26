"""Renders the scenic backdrops (Nile valley, Delta, desert; day and night) with Blender Cycles.

    pip install bpy numpy scipy pillow      (Python 3.13)
    python vistas.py <out_dir> <valley|delta|desert> <day|night> <portrait|landscape> [scale] [samples]
"""
import sys, math, os
import numpy as np
import bpy
from mathutils import Matrix, Vector
from common import fbm, smooth, new_scene, mesh_from_grid, mesh_obj, render, principled, set_color_attr

out, kind, tod, orient = sys.argv[1:5]
scale = float(sys.argv[5]) if len(sys.argv) > 5 else 1.0
spp = int(sys.argv[6]) if len(sys.argv) > 6 else 48
night = tod == "night"
rng = np.random.default_rng({"valley": 7, "delta": 21, "desert": 33}[kind])
W, H = (1080, 2160) if orient == "portrait" else (1920, 1080)
sc = new_scene(int(W * scale), int(H * scale), spp)

HAZE = {"day": (1.75, 0.98, 0.46), "night": (0.050, 0.085, 0.17)}[tod]
HAZE_D = {"valley": 6800.0, "delta": 6500.0, "desert": 5200.0}[kind] * (1.0 if not night else 1.2)
CAM_H = {"valley": 46.0, "delta": 85.0, "desert": 30.0}[kind]


def hazed(mat):
    """Aerial perspective: blend each surface to the horizon colour with distance."""
    nt = mat.node_tree
    outn = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    src = outn.inputs[0].links[0].from_socket
    cam = nt.nodes.new("ShaderNodeCameraData")
    div = nt.nodes.new("ShaderNodeMath"); div.operation = "DIVIDE"; div.inputs[1].default_value = -HAZE_D
    ex = nt.nodes.new("ShaderNodeMath"); ex.operation = "EXPONENT"
    inv = nt.nodes.new("ShaderNodeMath"); inv.operation = "SUBTRACT"; inv.inputs[0].default_value = 1.0
    em = nt.nodes.new("ShaderNodeEmission"); em.inputs[0].default_value = (*HAZE, 1)
    mix = nt.nodes.new("ShaderNodeMixShader")
    L = nt.links
    L.new(cam.outputs["View Distance"], div.inputs[0]); L.new(div.outputs[0], ex.inputs[0])
    L.new(ex.outputs[0], inv.inputs[1]); L.new(inv.outputs[0], mix.inputs[0])
    L.new(src, mix.inputs[1]); L.new(em.outputs[0], mix.inputs[2]); L.new(mix.outputs[0], outn.inputs[0])
    return mat


# ---------------------------------------------------------------- terrain
def river_x(y):
    if kind == "valley":
        return -26 + 95 * np.sin(y / 620.0 + 0.35) * smooth(y, 60, 900) - 0.05 * y + 420 * np.sin(y / 2600.0) * smooth(y, 1200, 4200)
    return 30 * np.sin(y / 300.0)


def channels(x, y):
    """Distance to nearest water edge (negative = in water)."""
    if kind == "valley":
        half = 17 + 26 * smooth(y, 70, 420) + 0.010 * y + 7 * np.sin(y / 170.0)
        d = np.abs(x - river_x(y)) - half
        isl = np.hypot((x - river_x(y) - 8) / 0.34, y - 520) - 95
        return np.maximum(d, -isl)
    if kind == "delta":
        d = np.full(x.shape, 1e9)
        for slope, amp, wl, w, ph in [(-0.62, 60, 420, 15, 0.4), (-0.16, 75, 520, 24, 1.3), (0.24, 70, 460, 20, 2.9), (0.74, 60, 380, 14, 0.2)]:
            cx = slope * (y - 120) * smooth(y, 60, 700) + amp * np.sin(y / wl + ph) * smooth(y, 40, 500)
            d = np.minimum(d, np.abs(x - cx) - w - 0.01 * y - 6 * np.sin(y / 90.0 + ph * 5))
        lag = fbm(x / 260, y / 420, 3, 4) - 0.20
        return np.minimum(d, -lag * 170)
    return np.full(x.shape, 1e9)


def dunes(x, y, L, A, ang, seed):
    ca, sa = math.cos(ang), math.sin(ang)
    u, v = x * ca + y * sa, -x * sa + y * ca
    ph = u / L + 0.75 * fbm(u / (L * 2.4), v / (L * 3.2), 3, seed) * 1.6
    f = ph - np.floor(ph)
    crest = 0.72
    prof = np.where(f < crest, (f / crest) ** 1.5, 1 - ((f - crest) / (1 - crest)) ** 0.85)
    amp = np.clip(0.55 + 0.9 * fbm(x / (L * 3), y / (L * 3), 2, seed + 9), 0.12, 1.4)
    return A * prof * amp


NX, NY = 1100, 1500
t = np.linspace(0, 1, NY)
ys = 9.0 * (15000 / 9.0) ** t - 4
us = np.linspace(-1, 1, NX)
Y = np.repeat(ys[:, None], NX, 1)
X = us[None, :] * (Y * (0.95 if orient == "landscape" else 0.62) + 45)
d = channels(X, Y)
if kind == "desert":
    Z = dunes(X, Y, 210, 26, 0.55, 5) * smooth(Y, 20, 120) + dunes(X, Y, 62, 4.5, 0.95, 8) + 5 * fbm(X / 300, Y / 300, 3, 2)
    Z *= 1 - 0.75 * smooth(Y, 900, 1700)
    Z += 90 * smooth(fbm(X / 1700 + 3, Y / 2600, 4, 11), 0.05, 0.5) * smooth(Y, 4200, 7000)
    green = np.zeros_like(X)
else:
    bank = smooth(d, 0, 16)
    Z = -2.2 + bank * 4.2 + 0.7 * fbm(X / 40, Y / 40, 3, 2) * bank
    if kind == "valley":
        edge = 135 + 70 * fbm(X / 260, Y / 320, 3, 6) + 0.05 * Y
        green = 1 - smooth(d, edge - 10, edge + 16)
        des = smooth(d, edge, edge + 170)
        Z += des * (9 + dunes(X, Y, 150, 13, 0.5, 5) + 9 * fbm(X / 200, Y / 200, 4, 3))
        # Theban cliffs west (left) and a low scarp east
        cl = smooth(-(X - river_x(Y)), 520 + 0.10 * Y, 900 + 0.16 * Y) * smooth(Y, 900, 2000)
        cl2 = smooth(X - river_x(Y), 1700, 2600) * smooth(Y, 2600, 4200) * 0.55
        n = fbm(X / 420, Y / 420, 5, 13)
        h = (cl + cl2) * (210 + 170 * n)
        step = 34.0
        h = np.floor(h / step) * step + step * smooth(h / step - np.floor(h / step), 0.55, 1.0)
        Z += np.maximum(h, 0)
    else:
        green = np.ones_like(X)

# colour
def lerp(a, b, k): return a + (b - a) * k[..., None]
sand = np.array([0.72, 0.44, 0.205]); sand2 = np.array([0.80, 0.55, 0.30]); rock = np.array([0.50, 0.29, 0.15])
C = lerp(sand, sand2, np.clip(0.5 + fbm(X / 90, Y / 90, 4, 21), 0, 1))
gy = np.gradient(Z, axis=0) / np.maximum(np.gradient(Y, axis=0), 1e-6)
gx = np.gradient(Z, axis=1) / np.maximum(np.gradient(X, axis=1), 1e-6)
slope = np.hypot(gx, gy)
if kind != "desert":
    C = lerp(C, rock, 0.75 * smooth(slope, 0.55, 1.2))
    ang = 0.35
    fx, fy = X * math.cos(ang) + Y * math.sin(ang), -X * math.sin(ang) + Y * math.cos(ang)
    warp = 6 * fbm(X / 120, Y / 120, 2, 31)
    cw, ch = (58, 34) if kind == "valley" else (90, 52)
    iy = np.floor((fy + warp) / ch); ix = np.floor((fx + warp + (iy % 2) * cw * 0.4) / cw)
    hsh = np.modf(np.abs(np.sin(ix * 127.1 + iy * 311.7) * 43758.5453))[0]
    pal = np.array([[0.085, 0.19, 0.030], [0.13, 0.25, 0.040], [0.060, 0.145, 0.028], [0.19, 0.27, 0.055], [0.42, 0.33, 0.085], [0.105, 0.215, 0.05], [0.17, 0.115, 0.055], [0.15, 0.29, 0.045]])
    F = pal[(hsh * len(pal)).astype(int)]
    furrow = 0.86 + 0.14 * np.sin((fy if kind == "valley" else fx) * 2 * math.pi / 3.2) * (1 - smooth(Y, 120, 420))
    F = F * furrow[..., None] * (0.8 + 0.5 * np.clip(0.5 + fbm(X / 25, Y / 25, 3, 41), 0, 1))[..., None]
    fe = np.minimum(np.abs((fy + warp) / ch - np.round((fy + warp) / ch)) * ch, np.abs((fx + warp + (iy % 2) * cw * 0.4) / cw - np.round((fx + warp + (iy % 2) * cw * 0.4) / cw)) * cw)
    F = lerp(np.array([0.13, 0.12, 0.05]), F, smooth(fe, 0.6, 2.2))
    if kind == "delta":
        wild = smooth(fbm(X / 330, Y / 330, 3, 51), -0.05, 0.12)
        F = lerp(F, np.array([0.075, 0.165, 0.035]) * (0.7 + 0.8 * np.clip(0.5 + fbm(X / 18, Y / 18, 3, 43), 0, 1))[..., None], wild)
    C = lerp(C, F, green)
    reed = np.exp(-((d - 7) / 9.0) ** 2) * green
    C = lerp(C, np.array([0.055, 0.12, 0.022]), 0.9 * reed)
    mud = np.exp(-((d - 1) / 3.0) ** 2)
    C = lerp(C, np.array([0.17, 0.11, 0.06]), 0.8 * mud)
terr = mesh_from_grid("terrain", X, Y, Z)
set_color_attr(terr, "Col", C.reshape(-1, 3))
m, nt, bsdf = principled("terrain", rough=0.95, spec=0.12)
at = nt.nodes.new("ShaderNodeVertexColor"); at.layer_name = "Col"
geo = nt.nodes.new("ShaderNodeNewGeometry")
n1 = nt.nodes.new("ShaderNodeTexNoise"); n1.inputs["Scale"].default_value = 0.9; n1.inputs["Detail"].default_value = 8
nt.links.new(geo.outputs["Position"], n1.inputs["Vector"])
mr = nt.nodes.new("ShaderNodeMapRange"); mr.inputs[1].default_value = .25; mr.inputs[2].default_value = .75; mr.inputs[3].default_value = .72; mr.inputs[4].default_value = 1.25
nt.links.new(n1.outputs[0], mr.inputs[0])
mul = nt.nodes.new("ShaderNodeVectorMath"); mul.operation = "SCALE"
nt.links.new(at.outputs[0], mul.inputs[0]); nt.links.new(mr.outputs[0], mul.inputs["Scale"]); nt.links.new(mul.outputs[0], bsdf.inputs["Base Color"])
bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = 0.5; bp.inputs["Distance"].default_value = 0.35
if kind == "desert":     # wind ripples
    wv = nt.nodes.new("ShaderNodeTexWave"); wv.inputs["Scale"].default_value = 1.15; wv.inputs["Distortion"].default_value = 5; wv.inputs["Detail"].default_value = 3; wv.inputs["Detail Scale"].default_value = 0.35
    mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Rotation"].default_value = (0, 0, 1.05)
    nt.links.new(geo.outputs["Position"], mp.inputs[0]); nt.links.new(mp.outputs[0], wv.inputs[0]); nt.links.new(wv.outputs[1], bp.inputs["Height"])
    bp.inputs["Distance"].default_value = 0.07
else:
    nt.links.new(n1.outputs[0], bp.inputs["Height"])
nt.links.new(bp.outputs[0], bsdf.inputs["Normal"])
terr.data.materials.append(hazed(m))


def ground(x, y):
    """Bilinear height lookup on the fan grid."""
    ty = np.log((y + 4) / 9.0) / math.log(15000 / 9.0) * (NY - 1)
    wx = (x / (y * (0.95 if orient == "landscape" else 0.62) + 45) + 1) / 2 * (NX - 1)
    j, i = int(np.clip(ty, 0, NY - 2)), int(np.clip(wx, 0, NX - 2))
    return float(Z[j, i])


def near_d(x, y): return float(channels(np.array([[float(x)]]), np.array([[float(y)]]))[0, 0])


# water
if kind != "desert":
    s = 16000
    wo = mesh_obj("water", [(-s, -50, 0), (s, -50, 0), (s, s, 0), (-s, s, 0)], [(0, 1, 2, 3)])
    m, nt, b = principled("water", (0.018, 0.075, 0.080) if not night else (0.01, 0.03, 0.05), rough=0.06, spec=0.6)
    geo = nt.nodes.new("ShaderNodeNewGeometry"); mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (0.10, 0.34, 1)
    n = nt.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = 1.6; n.inputs["Detail"].default_value = 5
    bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = 0.35; bp.inputs["Distance"].default_value = 0.5
    nt.links.new(geo.outputs["Position"], mp.inputs[0]); nt.links.new(mp.outputs[0], n.inputs[0]); nt.links.new(n.outputs[0], bp.inputs["Height"]); nt.links.new(bp.outputs[0], b.inputs["Normal"])
    wo.data.materials.append(hazed(m))

# ---------------------------------------------------------------- props
from props import palm_meshes, papyrus_mesh, pyramid, temple, felucca, house
M_leaf, _, b = principled("leaf", (0.085, 0.17, 0.035), rough=0.55, spec=0.3); hazed(M_leaf)
M_bark, _, b = principled("bark", (0.20, 0.125, 0.07), rough=0.9); hazed(M_bark)
M_stone, nt, b = principled("stone", (0.66, 0.47, 0.28), rough=0.9)
geo = nt.nodes.new("ShaderNodeNewGeometry"); sep = nt.nodes.new("ShaderNodeSeparateXYZ"); w = nt.nodes.new("ShaderNodeTexNoise"); w.inputs["Scale"].default_value = 0.35; w.inputs["Detail"].default_value = 8
mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (.35, .35, 3.0)
nt.links.new(geo.outputs["Position"], mp.inputs[0]); nt.links.new(mp.outputs[0], w.inputs[0])
rmp = nt.nodes.new("ShaderNodeValToRGB"); rmp.color_ramp.elements[0].position = .3; rmp.color_ramp.elements[0].color = (0.42, 0.27, 0.14, 1); rmp.color_ramp.elements[1].position = .7; rmp.color_ramp.elements[1].color = (0.80, 0.58, 0.35, 1)
nt.links.new(w.outputs[0], rmp.inputs[0]); nt.links.new(rmp.outputs[0], b.inputs["Base Color"])
bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = 0.8; bp.inputs["Distance"].default_value = 1.0
nt.links.new(w.outputs[0], bp.inputs["Height"]); nt.links.new(bp.outputs[0], b.inputs["Normal"]); hazed(M_stone)
M_sail, _, b = principled("sail", (0.86, 0.78, 0.62), rough=0.8); hazed(M_sail)
M_wood, _, b = principled("wood", (0.16, 0.08, 0.04), rough=0.6); hazed(M_wood)
M_gold, _, b = principled("gold", (1.0, 0.72, 0.28), rough=0.25, metal=1.0); hazed(M_gold)
M_mud, _, b = principled("mudbrick", (0.52, 0.34, 0.19), rough=0.95); hazed(M_mud)
M_lamp, nt, b = principled("lamp", (1, .6, .2)); b.inputs["Emission Color"].default_value = (1, .48, .14, 1); b.inputs["Emission Strength"].default_value = 14 if night else 0

palms = palm_meshes(rng, M_leaf, M_bark, 5)


def place(mesh, x, y, s=1.0, rot=None, z=None):
    o = bpy.data.objects.new(mesh.name, mesh); sc.collection.objects.link(o)
    o.location = (x, y, ground(x, y) - 0.2 if z is None else z); o.scale = (s, s, s); o.rotation_euler = (0, 0, rng.uniform(0, 6.28) if rot is None else rot)
    return o


TX, TY = (float(river_x(np.array(500.0))) + 118, 500) if orient == "portrait" else (float(river_x(np.array(420.0))) + 120, 420)
wide = 0.95 if orient == "landscape" else 0.62
if kind in ("valley", "delta"):
    want, n, tries, spots = (900 if kind == "valley" else 800), 0, 0, []
    while n < want and tries < 40000:
        tries += 1
        y = 105 * (3200 / 105) ** rng.random()
        x = rng.uniform(-1, 1) * (y * wide + 40)
        dd = near_d(x, y)
        gate = fbm(np.array([[x / 70]]), np.array([[y / 70]]), 2, 77)[0, 0]
        if kind == "valley" and math.hypot(x - TX, (y - TY + 90) / 2.2) < 62: continue
        if 7 < dd < (46 if kind == "valley" else 60) and gate > (0.02 if y > 380 else 0.10) and all((x - a) ** 2 + (y - b_) ** 2 > (81 if y < 500 else 25) for a, b_ in spots):
            spots.append((x, y))
            place(palms[rng.integers(5)], x, y, rng.uniform(0.75, 1.25)); n += 1
if kind == "delta":
    pap = papyrus_mesh(rng, M_leaf)
    for i in range(2600):
        y = 16 * (420 / 16) ** rng.random(); x = rng.uniform(-1, 1) * (y * wide + 25); dd = near_d(x, y)
        if -5 < dd < 9: place(pap, x, y, rng.uniform(0.8, 1.5), z=-0.1)
if kind == "valley":
    base = 1.0 if orient == "portrait" else 1.35
    for px, py, sz in [(250, 1650, 230), (530, 2150, 225), (150, 1420, 66), (92, 1455, 56), (800, 2650, 130)]:
        px = px * base + float(river_x(np.array(1500.0))) * .3
        pyramid(sc, px, py, ground(px, py) - 6, sz, M_stone, M_gold if sz > 200 else None)
    tx, ty = (float(river_x(np.array(560.0))) + 118, 500) if orient == "portrait" else (float(river_x(np.array(420.0))) + 120, 420)
    temple(sc, tx, ty, ground(tx, ty), 1.0, M_stone, M_gold, M_lamp, rot=0.25)
if kind == "desert":
    k = 1.0 if orient == "portrait" else 1.5
    for px, py, sz in [(-60 * k, 1150, 230), (260 * k, 1500, 225), (500 * k, 1950, 140), (-250 * k, 1000, 62), (-330 * k, 1080, 56)]:
        pyramid(sc, px, py, ground(px, py) - 10, sz, M_stone, M_gold if sz > 200 else None)
if kind != "desert":
    boats = [(0.25, 210, 1.0), (-0.45, 390, 1.1), (0.3, 780, 1.2), (-0.2, 1150, 1.3)] if kind == "valley" else []
    for off, y, s in boats:
        x = float(river_x(np.array(float(y)))) + off * 40
        felucca(sc, x, y, s, M_wood, M_sail, rng.uniform(-0.6, 0.6) + math.pi / 2, M_lamp if night else None)
    if kind == "delta":
        n = 0
        for _ in range(4000):
            y = rng.uniform(150, 1400); x = rng.uniform(-1, 1) * y * wide
            if near_d(x, y) < -11:
                felucca(sc, x, y, 1.1, M_wood, M_sail, rng.uniform(0, 3), M_lamp if night else None); n += 1
                if n == 7: break
    for cx, cy in ([(-125, 330), (120, 900), (-190, 720)] if kind == "valley" else [(-95, 300), (130, 520), (-40, 760), (260, 900)]):
        for _ in range(16):
            x, y = cx + rng.normal(0, 17), cy + rng.normal(0, 22)
            if near_d(x, y) > 9: house(sc, x, y, ground(x, y), rng, M_mud, M_lamp if night else None)
# framing palms close to the lens
for x, y, s, r in ([(-27, 50, 1.5, 0.3), (-35, 58, 1.25, 2.0), (31, 66, 1.35, 4.0)] if orient == "portrait" else [(-52, 52, 1.6, 0.3), (-64, 60, 1.35, 2.0), (-44, 74, 1.2, 1), (62, 64, 1.5, 4.0), (74, 72, 1.3, 5)]):
    if kind == "valley": place(palms[int(r) % 5], x, y, s * 1.35, r)

# ---------------------------------------------------------------- light, sky, camera
sun_el, sun_az = {"valley": (9.5, 9), "delta": (17, -24), "desert": (11, 64)}[kind]
if night: sun_el, sun_az = 34, {"valley": 30, "delta": -30, "desert": 55}[kind]
sd = Vector((math.sin(math.radians(sun_az)) * math.cos(math.radians(sun_el)), math.cos(math.radians(sun_az)) * math.cos(math.radians(sun_el)), math.sin(math.radians(sun_el))))
lx = Vector((-sd.x if kind == "none" else sd.x, sd.y * 0.35, sd.z)) if kind != "valley" or night else Vector((0.62, 0.62, 0.30))
sl = bpy.data.lights.new("sun", "SUN"); so = bpy.data.objects.new("sun", sl); sc.collection.objects.link(so)
so.rotation_euler = lx.to_track_quat("Z", "Y").to_euler()
sl.energy = 7.5 if not night else 0.55; sl.angle = math.radians(1.2); sl.color = (1.0, 0.72, 0.42) if not night else (0.55, 0.70, 1.0)
wld = bpy.data.worlds.new("w"); sc.world = wld; wld.use_nodes = True; nt = wld.node_tree; nt.nodes.clear()
N, L = nt.nodes.new, nt.links.new
tc = N("ShaderNodeTexCoord"); sp = N("ShaderNodeSeparateXYZ"); L(tc.outputs["Generated"], sp.inputs[0])
cr = N("ShaderNodeValToRGB"); L(sp.outputs[2], cr.inputs[0]); e = cr.color_ramp.elements
stops = [(0.0, HAZE), (0.05, (1.80, 1.02, 0.48)), (0.15, (1.35, 0.86, 0.58)), (0.36, (0.42, 0.62, 0.88)), (0.75, (0.09, 0.28, 0.66))] if not night else \
        [(0.0, HAZE), (0.08, (0.045, 0.085, 0.18)), (0.30, (0.016, 0.034, 0.095)), (0.8, (0.005, 0.011, 0.040))]
while len(e) < len(stops): e.new(0.5)
for el, (p, c) in zip(e, stops): el.position = p; el.color = (*c, 1)
# sun or moon disc with glow
dot = N("ShaderNodeVectorMath"); dot.operation = "DOT_PRODUCT"; L(tc.outputs["Generated"], dot.inputs[0]); dot.inputs[1].default_value = sd
def powr(p, s):
    mx = N("ShaderNodeMath"); mx.operation = "MAXIMUM"; mx.inputs[1].default_value = 0; L(dot.outputs["Value"], mx.inputs[0])
    a = N("ShaderNodeMath"); a.operation = "POWER"; a.inputs[1].default_value = p; L(mx.outputs[0], a.inputs[0])
    b = N("ShaderNodeMath"); b.operation = "MULTIPLY"; b.inputs[1].default_value = s; L(a.outputs[0], b.inputs[0]); return b.outputs[0]
def add_col(base, fac, col):
    v = N("ShaderNodeVectorMath"); v.operation = "SCALE"; v.inputs[0].default_value = col; L(fac, v.inputs["Scale"])
    a = N("ShaderNodeVectorMath"); a.operation = "ADD"; L(base, a.inputs[0]); L(v.outputs[0], a.inputs[1]); return a.outputs[0]
col = cr.outputs[0]
# cirrus: streaky noise projected on a high plane
dv = N("ShaderNodeVectorMath"); dv.operation = "DIVIDE"; cmb = N("ShaderNodeCombineXYZ"); zz = N("ShaderNodeMath"); zz.operation = "ADD"; zz.inputs[1].default_value = 0.09
L(sp.outputs[2], zz.inputs[0]); [L(zz.outputs[0], cmb.inputs[i]) for i in range(3)]; L(tc.outputs["Generated"], dv.inputs[0]); L(cmb.outputs[0], dv.inputs[1])
mp = N("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (0.55, 1.5, 0); mp.inputs["Rotation"].default_value = (0, 0, 0.5); mp.inputs["Location"].default_value = (3.1 if kind == "valley" else 8.7, 1.0, 0); L(dv.outputs[0], mp.inputs[0])
cn = N("ShaderNodeTexNoise"); cn.inputs["Scale"].default_value = 1.15; cn.inputs["Detail"].default_value = 9; cn.inputs["Roughness"].default_value = 0.60; cn.inputs["Distortion"].default_value = 0.5; L(mp.outputs[0], cn.inputs[0])
cm = N("ShaderNodeMapRange"); cm.inputs[1].default_value = 0.50; cm.inputs[2].default_value = 0.80; cm.inputs[4].default_value = 0.85 if not night else 0.30; cm.interpolation_type = "SMOOTHSTEP"; L(cn.outputs[0], cm.inputs[0])
fd = N("ShaderNodeMapRange"); fd.inputs[1].default_value = 0.02; fd.inputs[2].default_value = 0.2; L(sp.outputs[2], fd.inputs[0])
cf = N("ShaderNodeMath"); cf.operation = "MULTIPLY"; L(cm.outputs[0], cf.inputs[0]); L(fd.outputs[0], cf.inputs[1])
mixc = N("ShaderNodeMix"); mixc.data_type = "RGBA"; L(cf.outputs[0], mixc.inputs[0]); L(col, mixc.inputs[6]); mixc.inputs[7].default_value = (1.9, 1.35, 0.95, 1) if not night else (0.07, 0.10, 0.19, 1); col = mixc.outputs[2]
if night:
    for sc_, thr, st in [(210, 0.055, 1.6), (90, 0.040, 3.6)]:
        vo = N("ShaderNodeTexVoronoi"); vo.inputs["Scale"].default_value = sc_; L(tc.outputs["Generated"], vo.inputs[0])
        r1 = N("ShaderNodeMapRange"); r1.inputs[1].default_value = thr * 1.6; r1.inputs[2].default_value = 0; r1.inputs[4].default_value = st; L(vo.outputs["Distance"], r1.inputs[0])
        wn = N("ShaderNodeSeparateColor"); L(vo.outputs["Color"], wn.inputs[0]); q = N("ShaderNodeMath"); q.operation = "POWER"; q.inputs[1].default_value = 5; L(wn.outputs[0], q.inputs[0])
        q2 = N("ShaderNodeMath"); q2.operation = "MULTIPLY"; L(q.outputs[0], q2.inputs[0]); L(r1.outputs[0], q2.inputs[1])
        q3 = N("ShaderNodeMath"); q3.operation = "MULTIPLY"; L(q2.outputs[0], q3.inputs[0]); L(fd.outputs[0], q3.inputs[1])
        col = add_col(col, q3.outputs[0], (0.85, 0.92, 1.0))
    col = add_col(col, powr(60, 0.10), (0.5, 0.68, 1.0)); col = add_col(col, powr(900, 0.25), (0.7, 0.82, 1.0))
    st = N("ShaderNodeMapRange"); st.inputs[1].default_value = math.cos(math.radians(1.25)); st.inputs[2].default_value = math.cos(math.radians(1.15)); st.inputs[4].default_value = 2.2; L(dot.outputs["Value"], st.inputs[0]); col = add_col(col, st.outputs[0], (1, .95, .82))
else:
    col = add_col(col, powr(7, 0.30), (1.0, 0.55, 0.22)); col = add_col(col, powr(90, 1.1), (1.0, 0.68, 0.34)); col = add_col(col, powr(2600, 14.0), (1.0, 0.86, 0.6))
bg = N("ShaderNodeBackground"); L(col, bg.inputs[0]); bg.inputs[1].default_value = 0.85 if not night else 1.0
wo = N("ShaderNodeOutputWorld"); L(bg.outputs[0], wo.inputs[0])

cam = bpy.data.cameras.new("cam"); co = bpy.data.objects.new("cam", cam); sc.collection.objects.link(co); sc.camera = co
cam.clip_end = 40000; cam.clip_start = 0.5
co.location = (0, 0, CAM_H + (0 if kind != "desert" else ground(0, 5)))
cam.sensor_fit = "VERTICAL"; cam.angle = math.radians(62 if orient == "portrait" else 40)
pitch = {"portrait": {"valley": -5, "delta": -9, "desert": -4}, "landscape": {"valley": -4, "delta": -7, "desert": -2}}[orient][kind]
co.rotation_euler = (math.radians(90 + pitch), 0, 0)
sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Punchy"
sc.view_settings.exposure = 0.45 if not night else 1.15
render(sc, os.path.join(out, f"{kind}_{tod}_{orient}.png"))
