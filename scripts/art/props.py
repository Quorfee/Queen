"""Palms, papyrus, monuments and boats used by the vistas and the hex tiles."""
import math
import numpy as np
import bpy
from common import mesh_obj


def _join(name, parts, mats):
    V, F, MI = [], [], []
    for v, f, mi in parts:
        o = len(V); V += [tuple(map(float, p)) for p in v]; F += [tuple(i + o for i in q) for q in f]; MI += [mi] * len(f)
    me = bpy.data.meshes.new(name); me.from_pydata(V, [], F)
    for m in mats: me.materials.append(m)
    me.polygons.foreach_set("material_index", np.array(MI, dtype=np.int32)); me.update()
    return me


def palm_meshes(rng, leaf, bark, count, fronds=26, leaflets=26, height=(10, 14)):
    out = []
    for k in range(count):
        h = rng.uniform(*height); lean = rng.uniform(-0.16, 0.16, 2); parts = []
        n, seg = 7, 14; V, F = [], []
        for i in range(seg + 1):
            t = i / seg; r = 0.42 * (1 - 0.45 * t) * (1 + 0.10 * (i % 2)) + 0.25 * max(0, 0.12 - t) / 0.12
            c = np.array([lean[0] * h * t * t, lean[1] * h * t * t, h * t])
            for j in range(n):
                a = 2 * math.pi * j / n; V.append(c + [r * math.cos(a), r * math.sin(a), 0])
        for i in range(seg):
            for j in range(n):
                F.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))
        parts.append((V, F, 1)); top = np.array([lean[0] * h, lean[1] * h, h])
        for f in range(fronds):
            az = f * 2.399 + rng.uniform(-.2, .2); el = math.radians(78 - 105 * (f / fronds) + rng.uniform(-8, 8)); L = rng.uniform(4.0, 5.2)
            dirh = np.array([math.cos(az), math.sin(az), 0]); side = np.array([-math.sin(az), math.cos(az), 0]); p = top.copy(); ang = el; pts = []
            m = leaflets
            for i in range(m + 1):
                pts.append((p.copy(), ang)); ang -= math.radians(82) / m * (0.5 + i / m); p = p + (dirh * math.cos(ang) + np.array([0, 0, math.sin(ang)])) * (L / m)
            V, F = [], []
            for i in range(1, m):
                q, a = pts[i]; t = i / m; ll = 1.15 * math.sin(math.pi * min(1, 0.16 + 0.86 * t)) ** 0.7
                fw = dirh * math.cos(a) + np.array([0, 0, math.sin(a)])
                for s in (-1, 1):
                    tip = q + side * s * ll * 0.80 + fw * ll * 0.55 + np.array([0, 0, -0.34 * ll]); b = len(V)
                    V += [q - fw * 0.075, q + fw * 0.075, tip]; F.append((b, b + 1, b + 2))
            for i in range(m):
                q, _ = pts[i]; q2, _ = pts[i + 1]; b = len(V); V += [q - side * .035, q + side * .035, q2 + side * .03, q2 - side * .03]; F.append((b, b + 1, b + 2, b + 3))
            parts.append((V, F, 0))
        out.append(_join("palm%d" % k, parts, [leaf, bark]))
    return out


def papyrus_mesh(rng, leaf, stems=9, h0=2.6):
    parts = []
    for _ in range(stems):
        x, y = rng.normal(0, 0.55, 2); h = h0 * rng.uniform(.7, 1.15); lx, ly = rng.normal(0, .25, 2); top = np.array([x + lx, y + ly, h]); w = 0.035
        V = [(x - w, y, 0), (x + w, y, 0), tuple(top + [w * .6, 0, 0]), tuple(top - [w * .6, 0, 0])]; F = [(0, 1, 2, 3)]
        for i in range(26):
            a = rng.uniform(0, 6.28); e = rng.uniform(-.25, 1.3); L = rng.uniform(.4, .62); d = np.array([math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)]); s = np.array([-math.sin(a), math.cos(a), 0]) * .016; b = len(V)
            V += [tuple(top - s), tuple(top + s), tuple(top + d * L - [0, 0, .08])]; F.append((b, b + 1, b + 2))
        parts.append((V, F, 0))
    return _join("papyrus", parts, [leaf])


def _box(cx, cy, z0, sx, sy, sz, taper=0.0, rot=0.0):
    V = []
    for z, k in ((z0, 1.0), (z0 + sz, 1.0 - taper)):
        for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            x, y = a * sx / 2 * k, b * sy / 2 * k
            V.append((cx + x * math.cos(rot) - y * math.sin(rot), cy + x * math.sin(rot) + y * math.cos(rot), z))
    return V, [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]


def pyramid(sc, x, y, z, side, stone, cap=None, courses=None, rot=0.0):
    """Stepped courses, fine enough to read as weathered masonry from a distance."""
    H = side * 0.637; n = courses or int(max(18, side / 3.2)); parts = []
    for i in range(n):
        s = side * (1 - i / n)
        v, f = _box(x, y, z + H * i / n, s, s, H / n, 0.012, rot); parts.append((v, f, 1 if cap and i > n * 0.93 else 0))
    me = _join("pyramid", parts, [stone] + ([cap] if cap else [])); o = bpy.data.objects.new("pyramid", me); sc.collection.objects.link(o); return o


def temple(sc, x, y, z, s, stone, gold, lamp, rot=0.0):
    P = []
    c, sn = math.cos(rot), math.sin(rot)
    def add(dx, dy, dz, sx, sy, sz, tp=0.0, mi=0):
        dx, dy, sx, sy, sz, dz = [q * s for q in (dx, dy, sx, sy, sz, dz)]
        v, f = _box(x + dx * c - dy * sn, y + dx * sn + dy * c, z + dz, sx, sy, sz, tp, rot); P.append((v, f, mi))
    add(0, 24, -2, 66, 96, 3)
    for k in (-1, 1):
        add(k * 17, -20, 0, 26, 8, 25, .12); add(k * 17, -20, 25, 25, 8.6, 1.6)
        add(k * 10, -32, 0, 2.4, 2.4, 25, .45); add(k * 10, -32, 25, 1.3, 1.3, 1.8, .95, 1)
        add(k * 29, 24, 0, 3, 80, 13)
        for i in range(9): add(k * 17, -8 + i * 8, 0, 3.2, 3.2, 13)
        add(k * 17, 24, 13, 5, 74, 2.2)
        add(k * 22, -32, 0, 3.4, 4, 9, .3)
    add(0, -20, 0, 9, 7, 14); add(0, 66, 0, 58, 18, 17, .05); add(0, -24.2, 0, 4.5, .5, 9, 0, 2)
    o = bpy.data.objects.new("temple", _join("temple", P, [stone, gold, lamp])); sc.collection.objects.link(o); return o


def felucca(sc, x, y, s, wood, sail, rot, lamp=None):
    n = 12; V, F = [], []
    for i in range(n + 1):
        t = i / n * 2 - 1; w = 1.5 * (1 - abs(t) ** 2.4); z = 0.9 + 1.0 * abs(t) ** 3
        V += [(t * 6.5, -w, z), (t * 6.0, 0, -.3), (t * 6.5, w, z)]
    for i in range(n): F += [(i * 3, i * 3 + 1, i * 3 + 4, i * 3 + 3), (i * 3 + 1, i * 3 + 2, i * 3 + 5, i * 3 + 4)]
    P = [(V, F, 0), (*_box(1, 0, 0, .22, .22, 9), 0)]
    V, F = [], []; m = 8
    A, B, C = np.array([5.8, 0, 2.2]), np.array([-1.8, 0, 16.0]), np.array([-5.4, 0, 2.6])
    for i in range(m + 1):
        for j in range(m + 1):
            u, v = i / m, j / m; p = A * (1 - u) + (B * (1 - v) + C * v) * u; V.append(p + [0, 1.5 * math.sin(math.pi * u) * math.sin(math.pi * v), 0])
    for i in range(m):
        for j in range(m): a = i * (m + 1) + j; F.append((a, a + 1, a + m + 2, a + m + 1))
    P.append((V, F, 1)); mats = [wood, sail]
    if lamp: P.append((*_box(-3, 0, 1.6, .5, .5, .6), 2)); mats.append(lamp)
    o = bpy.data.objects.new("felucca", _join("felucca", P, mats)); o.location = (x, y, 0); o.scale = (s,) * 3; o.rotation_euler = (0, 0, rot); sc.collection.objects.link(o); return o


def house(sc, x, y, z, rng, mud, lamp=None):
    r = rng.uniform(-.3, .3); w, d, h = rng.uniform(5, 10), rng.uniform(5, 10), rng.uniform(3.2, 6.5)
    P = [(*_box(x, y, z - 1, w, d, h + 1, .05, r), 0), (*_box(x, y, z + h, w * .5, d * .5, 1.6, .05, r), 0)]; mats = [mud]
    if lamp and rng.random() < .6: P.append((*_box(x + math.sin(r) * d / 2, y - math.cos(r) * d / 2, z + .8, 1.0, .5, 1.6, 0, r), 1)); mats.append(lamp)
    o = bpy.data.objects.new("house", _join("house", P, mats)); sc.collection.objects.link(o); return o
