"""Bäume und Gras für Tagstrecken. Blender -b --factory-startup --python tools/build_forest.py
Zweige mit einzelnen Nadeln und Blättern werden als Textur gerendert, daraus entstehen Fichte und Laubbaum in zwei Stufen, ein Fernbild und Grashalme."""
import math, os
import bpy
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = os.path.join(ROOT, "assets/generated"); TMP = os.path.join(ROOT, ".tools"); N = 1024
bpy.ops.wm.read_factory_settings(use_empty=True); g = np.random.default_rng(7)


def flat(img=None):
    """Material ohne Licht: Eckfarbe, wahlweise mal Textur mit Alpha"""
    m = bpy.data.materials.new("leaf"); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); o = t.nodes.new('ShaderNodeOutputMaterial'); e = t.nodes.new('ShaderNodeEmission'); v = t.nodes.new('ShaderNodeVertexColor'); v.layer_name = "Col"; col, out = v.outputs[0], e.outputs[0]
    if img:
        i = t.nodes.new('ShaderNodeTexImage'); i.image = img; x = t.nodes.new('ShaderNodeVectorMath'); x.operation = 'MULTIPLY'; t.links.new(i.outputs[0], x.inputs[0]); t.links.new(col, x.inputs[1]); col = x.outputs[0]
        tr = t.nodes.new('ShaderNodeBsdfTransparent'); mx = t.nodes.new('ShaderNodeMixShader'); t.links.new(i.outputs[1], mx.inputs[0]); t.links.new(tr.outputs[0], mx.inputs[1]); t.links.new(out, mx.inputs[2]); out = mx.outputs[0]
    t.links.new(col, e.inputs[0]); t.links.new(out, o.inputs[0]); return m


class M:
    def __init__(s): s.v, s.f, s.uv, s.c, s.n = [], [], [], [], []
    def add(s, v, f, uv, c, n):
        k = len(s.v); v = np.asarray(v, float); s.v += v.tolist(); s.f += [[a + k for a in q] for q in f]; s.uv += np.broadcast_to(np.asarray(uv, float), (len(v), 2)).tolist(); s.c += np.broadcast_to(np.asarray(c, float), (len(v), 3)).tolist(); s.n += np.broadcast_to(np.asarray(n, float), (len(v), 3)).tolist()
    def obj(s, name, mat):
        me = bpy.data.meshes.new(name); me.from_pydata(s.v, [], s.f); me.materials.append(mat); li = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", li); me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array(s.uv)[li].astype('f').ravel())
        a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.c_[np.array(s.c), np.ones(len(s.c))].astype('f').ravel()); me.color_attributes.active_color = a
        me.shade_smooth(); me.normals_split_custom_set_from_vertices(s.n); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o


def shoot(cx, cz, size, px, samples=16):
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = samples; sc.cycles.transparent_max_bounces = 64; sc.render.film_transparent = True; sc.view_settings.view_transform = 'Raw'; cd = bpy.data.cameras.new("c"); cd.type = 'ORTHO'; cd.ortho_scale = size; cd.clip_end = 500; c = bpy.data.objects.new("c", cd)
    c.location = (cx, -100, cz); c.rotation_euler = (math.pi / 2, 0, 0); sc.collection.objects.link(c); sc.camera = c; p = os.path.join(TMP, "leaf_shot.exr"); sc.render.resolution_x = sc.render.resolution_y = px; sc.render.resolution_percentage = 100; sc.render.image_settings.file_format = 'OPEN_EXR'; sc.render.image_settings.color_mode = 'RGBA'; sc.render.filepath = p
    bpy.ops.render.render(write_still=True); i = bpy.data.images.load(p); i.alpha_mode = 'CHANNEL_PACKED'; a = np.array(i.pixels[:]).reshape(px, px, 4); bpy.data.images.remove(i); bpy.data.objects.remove(c); a[..., :3] /= np.maximum(a[..., 3:], 1e-3); return grow(a)


def grow(a):
    """Farbe über die Ränder hinaus fortsetzen, sonst gibt es dunkle Säume"""
    c, w = a[..., :3] * (a[..., 3:] > .5), (a[..., 3:] > .5).astype(float); full = c.copy(); have = w[..., 0] > 0
    for k in (1, 2, 4, 8, 16, 32, 64):
        for ax in (0, 1):
            for s in (-k, k): c = c + np.roll(c, s, ax); w = w + np.roll(w, s, ax)
        m = ~have & (w[..., 0] > 0); full[m] = (c / np.maximum(w, 1e-9))[m]; have |= m; c, w = full * have[..., None], have[..., None].astype(float)
    a = a.copy(); a[..., :3] = np.where(a[..., 3:] > .5, a[..., :3], full); return a


def save(name, a):
    a = a.copy(); c = np.clip(a[..., :3], 0, 1); a[..., :3] = np.where(c < .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055); h, w = a.shape[:2]; i = bpy.data.images.new(name, w, h, alpha=True); i.alpha_mode = 'CHANNEL_PACKED'; i.pixels.foreach_set(a.astype('f').ravel()); i.filepath_raw = os.path.join(OUT, name + ".png"); i.file_format = 'PNG'; i.save(); return i


def clear():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)


# ------------------------------------------------------------------ Zweige
def strip(m, p, q, w0, w1, c0, c1, y=0.0):
    p, q = np.array(p), np.array(q); d = q - p; s = np.array([-d[1], d[0]]) / (np.linalg.norm(d) + 1e-9); P = [p - s * w0, p + s * w0, q + s * w1, q - s * w1]; m.add([(a[0], y, a[1]) for a in P], [[0, 1, 2, 3]], (0, 0), [c0, c0, c1, c1], (0, -1, 0))


def spruce(seed):
    r = np.random.default_rng(seed); m = M(); WOOD = np.array((.10, .062, .038))
    def needles(p, q, ln, y, tip):
        p, q = np.array(p), np.array(q); L = np.linalg.norm(q - p); d = (q - p) / L; s = np.array([-d[1], d[0]])
        for t in np.arange(0, 1, .0042 / L):
            for e in (-1, 1, r.choice([-.3, .3])):
                a = p + (q - p) * t; v = d * r.uniform(.55, .9) + s * e * r.uniform(.6, 1.0); l = ln * r.uniform(.7, 1.15) * (1 - .35 * t); k = r.uniform(.55, 1.25) * (.62 + .5 * t); c = np.array((.030, .078, .026)) * k + np.array((.020, .030, .002)) * tip * t; strip(m, a, a + v * l, .0021, .0007, c * .7, c * 1.15, y - r.uniform(0, .01))
    strip(m, (0, 0), (0, .97), .009, .002, WOOD, WOOD, .02); needles((0, .12), (0, .97), .036, -.01, .6)
    for k in range(30):
        y0 = .05 + .88 * (k + r.uniform(-.3, .3)) / 30; e = 1 if k % 2 else -1; ln = (.47 * (1 - y0) ** .75 + .05) * r.uniform(.82, 1.08) * min(1, .35 + y0 * 3.2); a = math.radians(r.uniform(38, 56)); q = (e * math.sin(a) * ln, y0 + math.cos(a) * ln); lay = r.uniform(-.05, .05)
        strip(m, (0, y0), q, .0045, .0015, WOOD, WOOD, lay + .01); needles((0, y0), q, .031, lay, 1)
        for j in range(int(ln / .055)):
            t = (j + .8) / (ln / .055 + .6); b = np.array((0, y0)) * (1 - t) + np.array(q) * t; f = 1 if j % 2 else -1; l2 = ln * .34 * (1 - t) + .03; a2 = math.atan2(q[0], q[1] - y0) + f * math.radians(r.uniform(35, 55)); q2 = b + l2 * np.array((math.sin(a2), math.cos(a2))); strip(m, b, q2, .0025, .001, WOOD, WOOD, lay + .01); needles(b, q2, .026, lay, 1)
    return m


def leaves(seed):
    r = np.random.default_rng(seed); m = M(); WOOD = np.array((.085, .06, .04)); tips = []
    def twig(p, a, ln, w, deep):
        q = p + ln * np.array((math.sin(a), math.cos(a))); strip(m, p, q, w, w * .5, WOOD, WOOD, .06); n = int(ln / .040) + 2
        for k in range(n):
            t = (k + .7) / n; tips.append((p + (q - p) * t, a + (1 if k % 2 else -1) * r.uniform(.5, 1.25)))
        tips.append((q, a + r.normal(0, .3)))
        if deep:
            for k in range(6): t = .22 + .75 * k / 6; twig(p + (q - p) * t, a + (1 if k % 2 else -1) * r.uniform(.55, .95), ln * r.uniform(.40, .62) * (1.1 - .5 * t), w * .5, deep - 1)
    twig(np.array((0., 0.)), 0, .74, .009, 2)
    for p, a in tips:
        if abs(p[0]) > .44 or p[1] > .93 or p[1] < .06: continue
        l = r.uniform(.050, .085); w = l * r.uniform(.27, .36); d = np.array((math.sin(a), math.cos(a))); s = np.array((d[1], -d[0])); y = r.uniform(-.05, .05); k = r.uniform(.55, 1.2) * (1.0 - 3.0 * max(y, 0)); c = np.array((.075, .125, .026)) * k + np.array((.05, .025, 0)) * r.random() ** 3; pr = [(0, 0), (.18, .62), (.42, 1), (.7, .72), (1, 0)]
        for e in (-1, 1):
            P = [p + d * l * t + s * e * w * f for t, f in pr]; m.add([(q[0], y, q[1]) for q in P], [[0, 1, 2, 3, 4]], (0, 0), c * (1.12 if e > 0 else .84), (0, -1, 0))
        strip(m, p, p + d * l * .95, .0012, .0004, c * 1.5, c * 1.5, y - .001)
    return m


def bark():
    y, x = np.mgrid[0:N, 0:N] / N; h = np.zeros((N, N))
    for k in range(1, 7):
        q = 2 ** k; b = g.random((q * 2, q * 3)); u, v = x * q * 3, y * q * 2 / 2; i, j = u.astype(int), v.astype(int); fu, fv = u - i, v - j; fu, fv = fu * fu * (3 - 2 * fu), fv * fv * (3 - 2 * fv); B = lambda s, t: b[(j + s) % (q * 2), (i + t) % (q * 3)]; n = (B(0, 0) * (1 - fu) + B(0, 1) * fu) * (1 - fv) + (B(1, 0) * (1 - fu) + B(1, 1) * fu) * fv; h += np.abs(n - .5) * 2 / 1.6 ** k
    h = (h - h.min()) / (h.max() - h.min()); return np.dstack([(.035 + .13 * h) * 1.0, (.028 + .10 * h), (.022 + .075 * h), np.ones((N, N))])


mat = flat(); tiles = {}
for name, m in (("a", spruce(1)), ("b", spruce(2)), ("c", leaves(3))): o = m.obj(name, mat); tiles[name] = shoot(0, .5, 1.0, N); clear()
atlas = np.vstack([np.hstack([tiles["a"], tiles["b"]]), np.hstack([tiles["c"], bark()])]); img = save("leaves", atlas); print("DECKUNG", [round(float((tiles[k][..., 3] > .5).mean()), 2) for k in "abc"])

# ------------------------------------------------------------------- Bäume
UP = np.array((0, 0, 1.0)); unit = lambda v: v / (np.linalg.norm(v) + 1e-9)
def uvs(tile, P): e = .006; return [((tile[0] + e + (1 - 2 * e) * u) / 2, (tile[1] + e + (1 - 2 * e) * v) / 2) for u, v in P]
def trunk(m, pts, rad, sides, shade=1.0):
    V, nn, uv, L = [], [], [], 0
    for k, (p, r) in enumerate(zip(pts, rad)):
        p = np.array(p, float); L += np.linalg.norm(p - np.array(pts[k - 1])) if k else 0
        for a in range(sides + 1): t = a / sides * 2 * math.pi; n = np.array((math.cos(t), math.sin(t), 0)); V.append(p + n * r); nn.append(n); uv.append((.505 + .49 * a / sides, .505 + .49 * ((L * .22) % 1.0 if k < len(pts) - 1 else min(L * .22, 1))))
    m.add(V, [[k * (sides + 1) + a, k * (sides + 1) + a + 1, (k + 1) * (sides + 1) + a + 1, (k + 1) * (sides + 1) + a] for k in range(len(pts) - 1) for a in range(sides)], uv, (shade,) * 3, nn)


def branch(m, base, out, ln, w, droop, tile, seg, fold, shade, axis_z):
    """Ast als gewölbte, in der Mitte geknickte Fläche"""
    side = unit(np.cross(out, UP)); V, n, u, c = [], [], [], []
    for k in range(seg + 1):
        t = k / seg; p = base + out * ln * t - UP * droop * ln * t * t + UP * .10 * ln * max(t - .72, 0) * 3
        for e in ((-1, 0, 1) if fold else (-1, 1)):
            q = p + side * e * w - UP * abs(e) * w * fold; V.append(q); u.append((.5 + .5 * e, t)); rad = unit(np.array((q[0], q[1], 0)) + 1e-6); n.append(unit(rad * (.45 + .5 * t) + UP * .75 + side * e * .3)); s = shade * (.38 + .72 * t); c.append((s, s, s))
    r = 3 if fold else 2; m.add(V, [[k * r + j, k * r + j + 1, (k + 1) * r + j + 1, (k + 1) * r + j] for k in range(seg) for j in range(r - 1)], uvs(tile, u), c, n)


def pine(whorls, per, seg, fold, seed, sides):
    r = np.random.default_rng(seed); m = M(); H = 14.0; trunk(m, [(0, 0, -.8), (0, 0, 4), (0, 0, 9), (0, 0, H - .3)], (.24, .18, .10, .02), sides, .9)
    for k in range(whorls):
        t = (k / whorls) ** .92; z = 1.5 + t * (H - 2.0); rr = (3.0 * (1 - t) ** .80 + .28) * (1.0 if t > .06 else .8); q = max(4, round(per * (1 - .35 * t))); a0 = k * 2.4
        for j in range(q):
            a = a0 + (j + r.normal(0, .16)) / q * 2 * math.pi; ln = rr * r.uniform(.82, 1.14); up = -.24 + .75 * t ** 1.5 + r.normal(0, .05); out = unit(np.array((math.cos(a), math.sin(a), up))); branch(m, np.array((0, 0, z + r.normal(0, .12))), out, ln, ln * .5 * (7.5 / per) ** .7, .22 * (1 - t), (0, 0) if r.random() < .5 else (1, 0), seg, fold, (.62 + .5 * t) * r.uniform(.88, 1.1), t)
    for a in (0, 1.05, 2.1): d = np.array((math.cos(a), math.sin(a), 0)) * .30; m.add([(0, 0, H - 1.5) - d, (0, 0, H - 1.5) + d, (0, 0, H) + d, (0, 0, H) - d], [[0, 1, 2, 3]], uvs((0, 0), ((0, 0), (1, 0), (1, 1), (0, 1))), (1.1,) * 3, UP)
    return m


def broad(cards, size, seed, sides):
    r = np.random.default_rng(seed); m = M(); top = np.array((.15, .1, 4.2)); trunk(m, [(0, 0, -.8), (.05, 0, 1.2), (.12, .06, 2.8), top], (.34, .25, .21, .16), sides, 1.0); lobes = []
    for k in range(9):
        a = k * 2.4; e = r.uniform(.25, 1.1); d = unit(np.array((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)))); ln = r.uniform(2.4, 3.6); p = top + d * ln; lobes.append((p, r.uniform(1.35, 2.0)))
        if sides > 5: trunk(m, [top - UP * .3, top + d * ln * .5 + UP * .15, p], (.12, .07, .02), 5, .8)
    lobes.append((top + UP * 3.4, 1.8)); cc = top + UP * 1.7
    for k in range(cards):
        c, R = lobes[k % len(lobes)]; d = unit(r.normal(size=3)); p = c + d * R * r.uniform(.45, 1.0); p[2] = max(p[2], 2.7); o = unit(p - cc); f = unit(d + r.normal(size=3) * .5 + UP * .15); side = unit(np.cross(f, r.normal(size=3))); s = size * r.uniform(.8, 1.2); deep = np.linalg.norm(p - cc) / 4.6; sh = np.clip(.30 + .75 * deep + .07 * (p[2] - 5), .28, 1.2)
        n = unit(o + d * .5 + UP * .3); b = unit(np.cross(side, f)); m.add([p - f * s * .5 - side * s * .5, p - f * s * .5 + side * s * .5, p + f * s * .5 + side * s * .5 - b * s * .12, p + f * s * .5 - side * s * .5 - b * s * .12], [[0, 1, 2, 3]], uvs((0, 1), ((0, 0), (1, 0), (1, 1), (0, 1))), (sh,) * 3, [unit(n - side * .3), unit(n + side * .3), unit(n + side * .3 + f * .2), unit(n - side * .3 + f * .2)])
    return m


def tuft(seed, blades):
    r = np.random.default_rng(seed); m = M()
    for _ in range(blades):
        a, R = r.uniform(0, 6.283), .30 * r.random() ** .6; p = np.array((math.cos(a) * R, math.sin(a) * R, -.02)); b = a + r.normal(0, .9); o = np.array((math.cos(b), math.sin(b), 0)); s = np.array((-o[1], o[0], 0)); h = r.uniform(.45, 1.0); lean = r.uniform(.12, .5); w = .011 * r.uniform(.7, 1.3); n = unit(UP + o * .35); k = r.uniform(.75, 1.2); y = r.random() ** 3 * .6
        c = lambda f: np.array((1 + y * .9, 1 + y * .15, 1)) * k * f; P = [p - s * w, p + s * w, p + o * lean * h * .35 + UP * h * .6 + s * w * .75, p + o * lean * h * .35 + UP * h * .6 - s * w * .75, p + o * lean * h + UP * h * .95]; m.add(P, [[0, 1, 2, 3], [3, 2, 4]], (.75, .75), [c(.35), c(.35), c(.95), c(.95), c(1.35)], n)
    return m


mat = flat(img); hi = {"pine": pine(30, 8, 3, .32, 5, 8), "broad": broad(520, 1.05, 6, 8)}; far = []
for k, size in (("pine", 14.6), ("broad", 10.6)): hi[k].obj(k, mat); far.append(shoot(0, size / 2 - .3, size, 512, 32)); clear()
save("leaves_far", np.hstack(far))
for name, m in (("pine_hi", hi["pine"]), ("broad_hi", hi["broad"]), ("pine_lo", pine(13, 6, 1, 0, 5, 4)), ("broad_lo", broad(230, 1.5, 6, 4)), ("tuft", tuft(8, 16))): m.obj(name, mat); print(name, sum(len(f) - 2 for f in m.f), "Dreiecke")
mat.node_tree.nodes.clear(); bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "forest.glb"), use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False, export_materials='PLACEHOLDER'); print("FERTIG")
