"""Shared Blender and noise helpers for the art scripts."""
import numpy as np
import bpy


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def _vnoise(x, y, seed):
    xi, yi = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
    xf, yf = x - xi, y - yi
    u, v = xf * xf * xf * (xf * (xf * 6 - 15) + 10), yf * yf * yf * (yf * (yf * 6 - 15) + 10)

    def g(ix, iy, fx, fy):
        h = (ix * 374761393 + iy * 668265263 + seed * 1446647) & 0xFFFFFFFF
        h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
        a = (h ^ (h >> 16)) * (2 * np.pi / 4294967296.0)
        return np.cos(a) * fx + np.sin(a) * fy
    n = (g(xi, yi, xf, yf) * (1 - u) + g(xi + 1, yi, xf - 1, yf) * u) * (1 - v) + (g(xi, yi + 1, xf, yf - 1) * (1 - u) + g(xi + 1, yi + 1, xf - 1, yf - 1) * u) * v
    return n * 1.4


def fbm(x, y, octaves=4, seed=0, gain=0.5):
    r, a, f = 0.0, 0.6, 1.0
    for o in range(octaves):
        r = r + a * _vnoise(x * f + o * 17.3, y * f - o * 9.1, seed + o)
        a *= gain; f *= 2.03
    return r


def new_scene(w, h, spp, transparent=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"; sc.cycles.samples = spp; sc.cycles.use_adaptive_sampling = True; sc.cycles.adaptive_threshold = 0.03
    sc.cycles.use_denoising = True; sc.cycles.max_bounces = 5; sc.cycles.sample_clamp_indirect = 4
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = w, h, 100
    sc.render.film_transparent = transparent
    sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGBA" if transparent else "RGB"
    return sc


def mesh_obj(name, verts, faces, mats=(), smooth_shade=False, link=True):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, v)) for v in verts], [], faces)
    for m in mats: me.materials.append(m)
    if smooth_shade: me.shade_smooth()
    o = bpy.data.objects.new(name, me)
    if link: bpy.context.scene.collection.objects.link(o)
    return o


def mesh_from_grid(name, X, Y, Z, keep=None):
    ny, nx = X.shape
    me = bpy.data.meshes.new(name)
    me.vertices.add(nx * ny); me.vertices.foreach_set("co", np.stack([X, Y, Z], -1).astype(np.float32).ravel())
    i = (np.arange(ny - 1)[:, None] * nx + np.arange(nx - 1)[None, :]).ravel()
    q = np.stack([i, i + 1, i + nx + 1, i + nx], -1).astype(np.int32)
    if keep is not None: q = q[keep.ravel()[q].all(1)]
    me.loops.add(q.size); me.loops.foreach_set("vertex_index", q.ravel())
    me.polygons.add(len(q)); me.polygons.foreach_set("loop_start", np.arange(0, q.size, 4, dtype=np.int32))
    me.update(calc_edges=True); me.shade_smooth()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    return o


def set_color_attr(o, name, C):
    a = o.data.color_attributes.new(name, "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", np.concatenate([C, np.ones((len(C), 1))], 1).astype(np.float32).ravel())


def principled(name, color=(0.8, 0.8, 0.8), rough=0.5, spec=0.5, metal=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1); b.inputs["Roughness"].default_value = rough
    b.inputs["Specular IOR Level"].default_value = spec; b.inputs["Metallic"].default_value = metal
    return m, m.node_tree, b


def render(sc, path):
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
