"""Renders the hex terrain tiles, faction rims and troop medallions, and packs them into atlases.
Geometry is sheared so that tall things rise up the picture while the hex itself stays regular.
    python hex_tiles.py <out_dir> [size] [samples] [only]
"""
import sys, os, math
import numpy as np
import bpy
from common import fbm, smooth, new_scene, mesh_obj, mesh_from_grid, set_color_attr, principled, render
from props import palm_meshes, papyrus_mesh, pyramid, temple, felucca, house

out = sys.argv[1]; size = int(sys.argv[2]) if len(sys.argv) > 2 else 512; spp = int(sys.argv[3]) if len(sys.argv) > 3 else 48
only = sys.argv[4].split(",") if len(sys.argv) > 4 else None
HALF = 1.15; SHEAR = 0.62
TILES = ["fertile", "marsh", "coast", "arid", "oasis", "dunes", "swamp", "pyramids", "temple", "temple_marsh"]
FACTIONS = {"p0": (0.020, 0.085, 0.42), "p1": (0.50, 0.035, 0.018), "p2": (0.008, 0.26, 0.115), "p3": (0.24, 0.035, 0.36), "none": (0.62, 0.47, 0.30)}


def hexpts(r): return [(r * math.cos(math.radians(60 * i - 30)), r * math.sin(math.radians(60 * i - 30))) for i in range(6)]
def hexd(x, y):                      # signed distance to a unit pointy-top hexagon, in apothem units
    return np.maximum(np.abs(x), np.abs(x) * .5 + np.abs(y) * 3 ** .5 / 2)


def setup():
    sc = new_scene(size, size, spp, True)
    sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Punchy"; sc.view_settings.exposure = .45
    l = bpy.data.lights.new("s", "SUN"); o = bpy.data.objects.new("s", l); sc.collection.objects.link(o); o.rotation_euler = (math.radians(48), 0, math.radians(48)); l.energy = 5.0; l.angle = .05; l.color = (1, .88, .70)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; nt = w.node_tree; bg = nt.nodes["Background"]; bg.inputs[1].default_value = .8
    tc = nt.nodes.new("ShaderNodeTexCoord"); sp = nt.nodes.new("ShaderNodeSeparateXYZ"); cr = nt.nodes.new("ShaderNodeValToRGB"); mr = nt.nodes.new("ShaderNodeMapRange"); mr.inputs[1].default_value = -1
    nt.links.new(tc.outputs["Generated"], sp.inputs[0]); nt.links.new(sp.outputs[1], mr.inputs[0]); nt.links.new(mr.outputs[0], cr.inputs[0]); nt.links.new(cr.outputs[0], bg.inputs[0])
    cr.color_ramp.elements[0].color = (.20, .13, .09, 1); cr.color_ramp.elements[1].color = (.75, .88, 1.15, 1)
    c = bpy.data.cameras.new("c"); c.type = "ORTHO"; c.ortho_scale = HALF * 2; c.shift_y = .02; co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); co.location = (0, 0, 20); sc.camera = co
    return sc


def ring(prof, mat, n=6, name="ring"):
    """Sweeps a (radius, height) profile around the hexagon (n=6) or a circle."""
    V, F = [], []
    for r, z in prof:
        V += [(x, y, z) for x, y in hexpts(r)] if n == 6 else [(r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n), z) for i in range(n)]
    for k in range(len(prof) - 1):
        for i in range(n): F.append((k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i))
    return mesh_obj(name, V, F, [mat], n != 6)


def gold(): return principled("gold", (1.0, .60, .19), rough=.24, metal=1.0)[0]


def enamel(c, rough=.22):
    m, nt, b = principled("enamel", c, rough=rough, spec=.6); b.inputs["Coat Weight"].default_value = .8; b.inputs["Coat Roughness"].default_value = .08; return m


def rim(fac):
    m = enamel(FACTIONS[fac]) if fac != "none" else principled("lime", FACTIONS[fac], rough=.8)[0]
    ring([(.855, .06), (.866, .118), (.90, .130), (.936, .118), (.945, .10)] if fac != "none" else [(.885, .06), (.90, .105), (.95, .105), (.965, .02)], m)
    if fac != "none": ring([(.826, .05), (.832, .122), (.846, .136), (.862, .10)], gold()); ring([(.938, .10), (.946, .136), (.964, .130), (.975, .0)], gold())


def medallion(fac):
    ring([(0, .10), (.70, .10), (.80, .07)], enamel(FACTIONS[fac]) if fac != "none" else principled("lime", (.80, .66, .46), rough=.7)[0], 96)
    ring([(.78, .05), (.80, .17), (.85, .20), (.91, .17), (.97, .05), (1.0, 0)], gold() if fac != "none" else principled("bronze", (.42, .24, .11), rough=.35, metal=1)[0], 96)
    g = gold() if fac != "none" else principled("bz", (.42, .24, .11), rough=.35, metal=1)[0]
    for i in range(24):
        a = 2 * math.pi * i / 24; bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=.024, location=(.735 * math.cos(a), .735 * math.sin(a), .105)); bpy.context.object.data.materials.append(g)


def terrain(kind, rng):
    N = 420; a = np.linspace(-.9, .9, N); X, Y = np.meshgrid(a, a); n1 = fbm(X * 1.6 + 7, Y * 1.6, 5, 3); n2 = fbm(X * 6, Y * 6, 4, 4)
    sand = np.array([.76, .47, .21]); C = np.broadcast_to(sand, (N, N, 3)).copy(); C = C * (.88 + .4 * np.clip(.5 + n2, 0, 1))[..., None]; Z = .02 * n1; water = None
    mix = lambda A, B, k: A + (np.asarray(B) - A) * k[..., None]
    base = "marsh" if kind == "temple_marsh" else "fertile" if kind in ("temple",) else "arid" if kind == "pyramids" else kind
    if base == "fertile":
        u = X * .9 + Y * .32 + .03 * n1; v = Y * .95 - X * .3 + .03 * n1; iy = np.floor(v / .23); ix = np.floor((u + (iy % 2) * .16) / .36); h = np.modf(np.abs(np.sin(ix * 12.9898 + iy * 78.233) * 43758.5453))[0]
        pal = np.array([[.075, .20, .025], [.13, .28, .035], [.055, .15, .020], [.20, .31, .05], [.46, .37, .08], [.10, .24, .03]]); F = pal[(h * 6).astype(int)]
        F = F * (.85 + .22 * np.sin(np.where(ix % 2 == 0, u, v) * 210))[..., None]; Z = Z + .012 * np.sin(np.where(ix % 2 == 0, u, v) * 210) * .4
        e = np.minimum(np.abs(v / .23 - np.round(v / .23)) * .23, np.abs((u + (iy % 2) * .16) / .36 - np.round((u + (iy % 2) * .16) / .36)) * .36); C = mix(F, [.24, .17, .08], 1 - smooth(e, .004, .016))
        can = np.abs(Y + .46 - .25 * X - .06 * np.sin(X * 5)); water = .045 - can
    elif base in ("marsh", "swamp"):
        f = fbm(X * 2.6 + (3 if base == "marsh" else 12), Y * 2.6, 4, 8); water = -(f + (.02 if base == "marsh" else -.03)) * .3; C = mix(C * 0 + [.075, .17, .03], [.14, .24, .045], np.clip(.5 + n2, 0, 1))
    elif base == "coast":
        water = Y - .02 - .22 * X + .09 * n1 + .03 * np.sin(X * 9); C = mix(C, [.12, .22, .04], smooth(-water, .42, .56) * np.clip(.7 + n2, 0, 1))
    elif base == "oasis":
        water = .23 - np.hypot(X * .8 + .02, (Y + .10) * 1.35) + .05 * n1; C = mix(C, [.10, .22, .035], smooth(water, -.24, -.10) * np.clip(.75 + n2 * 1.3, 0, 1)); Z = Z + .05 * smooth(-water, .25, .6) * (1 + 2 * n1)
    if base in ("arid", "dunes"):
        big = base == "dunes"; sm = fbm(X * 1.1 + 4, Y * 1.1, 2, 31); ph = X * 1.05 + Y * .75 + .45 * sm + (.15 if big else .4); ph *= 2.1 if big else 2.6; f = ph - np.floor(ph); p = np.where(f < .68, (f / .68) ** 1.5, 1 - ((f - .68) / .32) ** .85)
        Z = Z * .3 + p * (.30 if big else .10) * np.clip(.75 + 1.2 * fbm(X * 1.3, Y * 1.3, 2, 14), .2, 1.3) + .0035 * np.sin((X * .5 + Y) * 95 + 6 * n1)
        if big: C = mix(C, [.70, .36, .13], np.full(X.shape, .45))
    if water is not None:
        w = smooth(water, -.012, .012); Z = Z * (1 - w) - .05 * w + .015 * (1 - w); C = mix(C, [.20, .14, .07] if base != "coast" else [.88, .72, .46], np.exp(-((water + .015) / .02) ** 2) * .8)
        wm, nt, b = principled("water", (.020, .20, .23) if base in ("coast", "oasis") else (.018, .11, .12), rough=.10, spec=.7); t = nt.nodes.new("ShaderNodeTexNoise"); t.inputs["Scale"].default_value = 16; t.inputs["Detail"].default_value = 4; bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = .25; bp.inputs["Distance"].default_value = .02
        g = nt.nodes.new("ShaderNodeNewGeometry"); nt.links.new(g.outputs["Position"], t.inputs[0]); nt.links.new(t.outputs[0], bp.inputs["Height"]); nt.links.new(bp.outputs[0], b.inputs["Normal"])
        mesh_obj("w", [(x, y, -.012) for x, y in hexpts(.89)], [tuple(range(6))], [wm])
        if base == "coast": C = mix(C, [.92, .92, .86], np.exp(-((water + .002) / .010) ** 2) * .9)
    inside = hexd(X, Y) < .89 * 3 ** .5 / 2
    o = mesh_from_grid("t", X, Y, Z, inside); set_color_attr(o, "Col", C.reshape(-1, 3))
    m, nt, b = principled("t", rough=.92, spec=.15); v = nt.nodes.new("ShaderNodeVertexColor"); v.layer_name = "Col"; nt.links.new(v.outputs[0], b.inputs["Base Color"]); o.data.materials.append(m)
    H = lambda x, y: float(Z[int((y + .9) / 1.8 * (N - 1)), int((x + .9) / 1.8 * (N - 1))])
    W = lambda x, y: float(water[int((y + .9) / 1.8 * (N - 1)), int((x + .9) / 1.8 * (N - 1))]) if water is not None else -9.
    leaf = principled("l", (.075, .19, .025), rough=.5)[0]; bark = principled("b", (.22, .13, .07), rough=.9)[0]; stone = principled("s", (.80, .60, .37), rough=.85)[0]; mud = principled("m", (.62, .42, .24), rough=.9)[0]; wood = principled("wd", (.18, .08, .04))[0]; sail = principled("sl", (.92, .84, .68), rough=.8)[0]; lamp = principled("lp", (.05, .03, .02))[0]
    sc = bpy.context.scene; pal = palm_meshes(rng, leaf, bark, 3, 20, 14, (8, 10))
    def put(me, x, y, s, r=None): q = bpy.data.objects.new(me.name, me); sc.collection.objects.link(q); q.location = (x, y, H(x, y)); q.scale = (s,) * 3; q.rotation_euler = (0, 0, rng.uniform(0, 6.3) if r is None else r)
    ps = .042
    spots = {"fertile": [(-.55, .36), (-.42, .47), (.60, .22), (.66, -.12), (-.68, -.08)], "oasis": [(-.40, .16), (-.28, .30), (.40, .17), (.30, .32), (-.50, -.12), (.52, -.15), (.05, .42), (.36, -.44), (-.3, -.48)], "coast": [(-.62, -.25), (-.5, -.38), (.62, -.10)], "marsh": [(.55, .32)], "arid": [], "temple": [(-.66, .10), (.68, .08), (.62, -.22)], "pyramids": [(-.64, -.24), (.62, -.28), (.70, -.14)]}
    for x, y in spots.get(kind, []): put(pal[rng.integers(3)], x, y, ps * rng.uniform(.85, 1.15))
    if base in ("marsh", "swamp"):
        pap = papyrus_mesh(rng, leaf, 7); k = 0
        for _ in range(3000):
            x, y = rng.uniform(-.82, .82, 2)
            if hexd(x, y) < .70 and -.05 < W(x, y) < .03 and not (kind == "temple_marsh" and math.hypot(x, y - .45) < .3): put(pap, x, y, .085 * rng.uniform(.8, 1.2)); k += 1
            if k > (55 if base == "marsh" else 130): break
    if base == "arid":
        for i in range(16):
            x, y = rng.uniform(-.75, .75, 2)
            if hexd(x, y) < .68 and kind != "pyramids": bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=rng.uniform(.02, .055), location=(x, y, H(x, y))); q = bpy.context.object; q.scale = (1.2, .9, .8); q.rotation_euler = tuple(rng.uniform(0, 6, 3)); q.data.materials.append(principled("r", (.45, .25, .13), rough=.95)[0]); 
    g = gold()
    if kind == "pyramids": py = principled("ps", (.86, .60, .32), rough=.8)[0]
    if kind == "pyramids":
        for x, y, w, h, cap in [(.24, .20, .42, .52, 1), (-.32, .16, .34, .42, 1), (.60, -.04, .15, .17, 0)]:
            k = .84; base = [(x - w, y, 0), (x, y - w, 0), (x + w, y, 0), (x, y + w, 0)]; ring_ = [(x + (a - x) * (1 - k), y + (b - y) * (1 - k), h * k) for a, b, _ in base]
            sides = [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)]; mesh_obj("pyramid", base + ring_, sides, [py]); mesh_obj("pyramid", ring_ + [(x, y, h)], [(i, (i + 1) % 4, 4) for i in range(4)], [g if cap else py])
    if kind.startswith("temple"): temple(sc, 0, .42, .01, .0062, stone, g, lamp)
    if kind == "fertile":
        for x, y in [(.40, .42), (.50, .33), (.36, .30)]: 
            s = .055; me = mesh_obj("h", [(x + a * s, y + b * s, z) for z in (0, .075) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], [mud])
    if kind == "coast": 
        for x, y, s in [(-.30, .46, .030), (.38, .50, .024)]: felucca(sc, x, y, s, wood, sail, .3)
    # slab under everything
    ring([(.955, .02), (.965, -.10)], principled("slab", (.30, .19, .11), rough=.9)[0]); mesh_obj("bed", [(x, y, -.11) for x, y in hexpts(.95)], [tuple(range(6))], [bark])


def shear():
    for o in bpy.data.objects:
        if o.name.startswith(("temple", "pyramid")): o.scale.z = 1.35
    for o in bpy.data.objects:
        if o.type != "MESH": continue
        M = o.matrix_basis.copy()
        if o.data.users > 1: o.data = o.data.copy()
        me = o.data; me.transform(M); o.matrix_basis.identity()
        co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3); co[:, 1] += co[:, 2] * SHEAR; me.vertices.foreach_set("co", co.ravel()); me.update()


jobs = [("tile_" + k, k) for k in TILES] + [("rim_" + f, f) for f in FACTIONS] + [("med_" + f, f) for f in FACTIONS]
for name, k in jobs:
    if only and name not in only: continue
    sc = setup(); rng = np.random.default_rng(5)
    if name.startswith("tile_"): terrain(k, rng); rim("none"); shear()
    elif name.startswith("rim_"): rim(k); shear()
    else: medallion(k)
    render(sc, os.path.join(out, name + ".png"))
