"""Erzeugt Auto, Bäume, eigene Texturen und Motorsound.
Aufruf (Projektordner):  blender -b --factory-startup --python tools/build_assets.py
"""
import bpy, math, os, wave
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = os.path.join(ROOT, "assets/generated")
rng = np.random.default_rng(11)


def save_png(name, a):
    """a: h x w x 4, Zeile 0 oben, sRGB-Werte 0..1"""
    h, w = a.shape[:2]; im = bpy.data.images.new(name, w, h, alpha=True); im.pixels.foreach_set(a[::-1].astype('f').ravel())
    im.filepath_raw = os.path.join(OUT, name + ".png"); im.file_format = 'PNG'; im.save(); return im


def splat(img, cx, cy, ang, l, w, col, tip=1.0):
    """Blattförmige Ellipse mit Mittelrippe in das Bild legen."""
    h, wd = img.shape[:2]; r = int(max(l, w)) + 2; x0, x1, y0, y1 = max(int(cx) - r, 0), min(int(cx) + r, wd), max(int(cy) - r, 0), min(int(cy) + r, h)
    if x0 >= x1 or y0 >= y1: return
    y, x = np.mgrid[y0:y1, x0:x1]; dx, dy = x - cx, y - cy; u = (dx * math.cos(ang) + dy * math.sin(ang)) / l; v = (-dx * math.sin(ang) + dy * math.cos(ang)) / w
    m = np.abs(v) < np.clip(1 - u * u, 0, 1) ** tip; s = 1 - .22 * (np.abs(v) < .12) + .12 * v
    p = img[y0:y1, x0:x1]; p[m, :3] = (np.array(col) * s[..., None])[m]; p[m, 3] = 1


def bleed(a):
    m = a[..., 3] > 0; a[~m, :3] = a[m, :3].mean(0) if m.any() else 0; return a


def textures():
    n = 512; broad = np.zeros((n, n, 4)); pine = np.zeros((n, n, 4))
    for k in range(400):        # Laub: von dunkel (hinten) nach hell (vorn)
        t = k / 400; a = rng.uniform(0, 6.283); r = 222 * rng.random() ** .62 * (1.05 - .1 * t); g = .3 + .55 * t + rng.normal(0, .05)
        splat(broad, 256 + r * math.cos(a), 256 + r * math.sin(a), rng.uniform(0, 6.28), rng.uniform(13, 23), rng.uniform(6, 10), (g * (.62 + .2 * rng.random()), g * .68, g * .25), .6)
    splat(pine, 250, 256, 0, 250, 6, (.25, .17, .1))
    for k in range(1500):
        t = k / 1500; x = rng.uniform(5, 500); s = 1 if rng.random() < .5 else -1; hw = 175 * (1 - x / 540) ** .7 * rng.random(); ang = s * rng.uniform(.5, 1.15); g = .26 + .4 * t + rng.normal(0, .04)
        splat(pine, x + hw * .55, 256 + s * hw, ang * .8, rng.uniform(20, 36), 3.1, (g * .42, g * .66, g * .30), .7)
    bark = np.ones((n, n, 4)); nz = np.repeat(rng.random((32, 64)), 16, 0); nz = np.repeat(nz, 8, 1); bark[..., :3] = np.array([.36, .27, .19]) * (.55 + .7 * nz[..., None])
    gr = np.zeros((n, n, 4))
    for k in range(260):
        x = rng.uniform(25, 487); h = rng.uniform(200, 490); ben = rng.normal(0, 70); g = rng.uniform(.4, .85); c = (g * .62, g * .74, g * .28)
        for q in np.linspace(0, 1, 40):
            xx = int(x + ben * q * q); wd = max(int(7 * (1 - q) + 1), 1); yy = int(n - 1 - q * h); gr[max(yy - 14, 0):yy + 1, max(xx - wd, 0):xx + wd] = (*[v * (.45 + .6 * q) for v in c], 1)
    save_png("foliage", np.vstack([np.hstack([bleed(broad), bleed(pine)]), np.hstack([bark, bleed(gr)])]))
    # Zuschauer
    w, h = 2048, 128; cr = np.zeros((h, w, 4)); y, x = np.mgrid[0:h, 0:w]
    for k in rng.permutation(42):
        if rng.random() < .07: continue
        cx = (k + .5) * w / 42 + rng.normal(0, 5); top = rng.uniform(20, 46); sk = np.array([.86, .66, .52]) * rng.uniform(.4, 1.1); c = rng.choice([0, 1, 2, 3, 4], p=[.3, .2, .2, .15, .15])
        cc = np.array([[.9, .9, .88], [.85, .12, .08], [.1, .2, .55], [.95, .55, .1], [.1, .11, .13]][c]) * rng.uniform(.6, 1.05)
        dx = (x - cx + w / 2) % w - w / 2
        body = (np.abs(dx) < 21 * np.clip((y - top - 20) / 12, 0, 1) ** .4) & (y > top + 20); cr[body, :3] = (cc * (1 - .25 * np.abs(dx[..., None]) / 21))[body]; cr[body, 3] = 1
        if rng.random() < .3:
            for s in (-1, 1): m = (np.abs(dx - s * (17 + (top + 34 - y) * .25)) < 4.5) & (y < top + 36) & (y > top - 14); cr[m] = (*cc * .9, 1)
        hd = (dx / 9.5) ** 2 + ((y - top - 11) / 12) ** 2 < 1; cr[hd] = (*sk, 1); hair = hd & (y < top + 7); cr[hair] = (*(cc if rng.random() < .5 else np.array([.13, .09, .06])), 1)
    save_png("crowd", bleed(cr))
    # Maschendraht
    n = 256; y, x = np.mgrid[0:n, 0:n] / n; d1 = np.abs(((x + y) * 8) % 1 - .5); d2 = np.abs(((x - y) * 8) % 1 - .5); m = (d1 < .055) | (d2 < .055) | (np.abs(y - .5) < .012)
    f = np.ones((n, n, 4)); f[..., :3] = .5; f[..., 3] = m; save_png("fence", f)


def emis(name, col=None, img=None, alpha=False, vcol=False):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); o = nt.nodes.new('ShaderNodeOutputMaterial'); e = nt.nodes.new('ShaderNodeEmission')
    if col: e.inputs[0].default_value = (*col, 1)
    s = e.outputs[0]
    if img:
        t = nt.nodes.new('ShaderNodeTexImage'); t.image = img; src = t.outputs[0]
        if vcol:
            v = nt.nodes.new('ShaderNodeVertexColor'); v.layer_name = "Col"; mx = nt.nodes.new('ShaderNodeVectorMath'); mx.operation = 'MULTIPLY'; nt.links.new(src, mx.inputs[0]); nt.links.new(v.outputs[0], mx.inputs[1]); src = mx.outputs[0]
        nt.links.new(src, e.inputs[0])
        if alpha:
            tr = nt.nodes.new('ShaderNodeBsdfTransparent'); ms = nt.nodes.new('ShaderNodeMixShader'); nt.links.new(t.outputs[1], ms.inputs[0]); nt.links.new(tr.outputs[0], ms.inputs[1]); nt.links.new(s, ms.inputs[2]); s = ms.outputs[0]
    nt.links.new(s, o.inputs[0]); return m


def shoot(path, cx, cz, size, w, h, transparent):
    """Orthografische Aufnahme in Blickrichtung +y."""
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.transparent_max_bounces = 48; sc.render.film_transparent = transparent; sc.view_settings.view_transform = 'Standard'
    cd = bpy.data.cameras.new("c"); cd.type = 'ORTHO'; cd.ortho_scale = size; cd.clip_end = 500; c = bpy.data.objects.new("c", cd); c.location = (cx, -100, cz); c.rotation_euler = (math.pi / 2, 0, 0); sc.collection.objects.link(c); sc.camera = c
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = w, h, 100; sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'; sc.render.filepath = path; bpy.ops.render.render(write_still=True)


def clear():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)


def lin(c): return tuple(v / 12.92 if v < .04045 else ((v + .055) / 1.055) ** 2.4 for v in c)


def atlas():
    """2048 x 2048, 8 Zeilen: fiktive Werbung, Bremstafeln, Fahrzeugschriften."""
    def cell(x, y, w, h, txt, bg, fg, size, shear=0.0, stripe=None):
        def q(x0, x1, y0, y1, c, dep):
            me = bpy.data.meshes.new("q"); me.from_pydata([(x0, dep, y0), (x1, dep, y0), (x1, dep, y1), (x0, dep, y1)], [], [(0, 1, 2, 3)]); me.materials.append(emis("e", lin(c))); bpy.context.scene.collection.objects.link(bpy.data.objects.new("q", me))
        q(x, x + w, y, y + h, bg, 0)
        if stripe: q(x, x + w, y, y + h * .09, stripe, -.01); q(x, x + w, y + h * .91, y + h, stripe, -.01)
        cu = bpy.data.curves.new("t", 'FONT'); cu.body = txt; cu.size = size; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'; cu.shear = shear; cu.space_character = 1.04
        cu.materials.append(emis("e", lin(fg))); o = bpy.data.objects.new("t", cu); o.location = (x + w / 2, -.05, y + h / 2); o.rotation_euler = (math.pi / 2, 0, 0); bpy.context.scene.collection.objects.link(o)
        bpy.context.view_layer.update(); mx = w * .88 / max(o.dimensions[0], 1e-3)
        if mx < 1: o.scale = (mx, mx, mx)
        for k in range(16):      # fett durch versetzte Kopien (Kurven-Offset beschädigt Buchstaben)
            d = o.copy(); a = k * math.pi / 8; d.location = (o.location[0] + .022 * size * math.cos(a), -.05 - .001 * k, o.location[2] + .022 * size * math.sin(a)); bpy.context.scene.collection.objects.link(d)
    ads = [("VOLTARQ", (.95, .3, .05), (1, 1, 1), .2, None), ("NIMBORA", (.02, .13, .35), (.4, .9, 1), 0, (.4, .9, 1)), ("KORVYX TYRES", (.98, .8, .05), (.05, .05, .05), .25, (.05, .05, .05)), ("AERYLON", (.93, .94, .95), (.75, .05, .1), .1, (.75, .05, .1)),
           ("HELIQAR", (.03, .3, .22), (.9, .95, .8), 0, None), ("PULZENT", (.35, .05, .5), (1, .75, .2), .2, None), ("ZYNTRIQ", (.05, .055, .07), (.2, 1, .7), 0, (.2, 1, .7)), ("VELOSITY", (.05, .055, .07), (1, .33, .08), .3, (1, .33, .08))]
    for k, (t, bg, fg, sh, st) in enumerate(ads): cell((k % 2) * 4, 7 - k // 2, 4, 1, t, bg, fg, .95, sh, st)
    for k, t in enumerate(("150", "100", "50", "PIT")): cell(k * 2, 3, 2, 1, t, (.95, .95, .93), (.03, .03, .03), 1.15, 0, (.85, .05, .04))
    cell(0, 2, 4, 1, "VELOSITY", CAR_A, (1, 1, 1), .95, .3); cell(4, 2, 2, 1, "07", CAR_A, (1, 1, 1), 1.2, .15); cell(6, 2, 2, 1, "07", CAR_B, (.05, .05, .06), 1.2, .15)
    cell(0, 1, 4, 1, "NIMBORA", CAR_A, (.4, .9, 1), .9); cell(4, 1, 4, 1, "KORVYX", CAR_B, (.05, .05, .06), .95, .2); cell(0, 0, 8, 1, "MONTE VELORA RING", (.05, .055, .07), (1, 1, 1), .95, .2)
    shoot(os.path.join(OUT, "atlas.png"), 4, 4, 8, 2048, 2048, False); clear()


# ---------------------------------------------------------------- Netze
class Mesh:
    def __init__(s): s.v, s.f, s.uv, s.c, s.n, s.m = [], [], [], [], [], []
    def add(s, v, f, mat, c=(1, 1, 1), uv=None, n=None):
        k = len(s.v); v = np.asarray(v, float); s.v += v.tolist(); s.f += [[a + k for a in q] for q in f]; s.m += [mat] * len(f)
        s.uv += (np.zeros((len(v), 2)) if uv is None else np.asarray(uv, float)).tolist(); s.c += np.broadcast_to(np.asarray(c, float), (len(v), 3)).tolist()
        s.n += (np.full((len(v), 3), np.nan) if n is None else np.asarray(n, float)).tolist()
    def box(s, c, half, mat, col=(1, 1, 1), rot=None, uv=None):
        rot = np.eye(3) if rot is None else rot; c = np.asarray(c, float)
        for k in range(3):
            for g in (-1, 1):
                n = np.zeros(3); n[k] = g; u = np.zeros(3); u[(k + 1) % 3] = g; w = np.cross(n, u); h = np.asarray(half)
                s.add([c + rot @ ((n + a * u + b * w) * h) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [[0, 1, 2, 3]], mat, col, None if uv is None else [uv] * 4)
    def tube(s, pts, r, mat, col=(1, 1, 1), m=8, flat=1.0):
        pts = np.asarray(pts, float); t = np.gradient(pts, axis=0); V = []
        for p, d in zip(pts, t):
            d = d / np.linalg.norm(d); a = np.cross(d, [0, 0, 1.0]) if abs(d[2]) < .95 else np.cross(d, [0, 1.0, 0]); a /= np.linalg.norm(a); b = np.cross(a, d)
            V += [p + r * (math.cos(q) * a + flat * math.sin(q) * b) for q in np.arange(m) * 2 * math.pi / m]
        n = len(pts); s.add(V, [[i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j] for i in range(n - 1) for j in range(m)] + [list(range(m))[::-1], [(n - 1) * m + j for j in range(m)]], mat, col)
    def rings(s, R, mat, col=(1, 1, 1), cap=(True, True), closed=True):
        n, m = len(R), len(R[0]); V = np.concatenate(R); c = np.concatenate([np.broadcast_to(np.asarray(q, float), (m, 3)) for q in col]) if isinstance(col, list) else col
        f = [[i * m + j, (i + 1) * m + j, (i + 1) * m + (j + 1) % m, i * m + (j + 1) % m] for i in range(n - 1) for j in range(m if closed else m - 1)]
        if cap[0]: f.append(list(range(m)))
        if cap[1]: f.append([(n - 1) * m + j for j in range(m)][::-1])
        s.add(V, f, mat, c)
    def obj(s, name, origin=(0, 0, 0), smooth=True, fix=True):
        me = bpy.data.meshes.new(name); me.from_pydata((np.array(s.v) - np.array(origin)).tolist(), [], s.f); mats = list(dict.fromkeys(s.m))
        for m in mats: me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        me.polygons.foreach_set("material_index", [mats.index(m) for m in s.m]); li = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", li)
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array(s.uv)[li].astype('f').ravel())
        a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.c_[np.array(s.c), np.ones(len(s.c))].astype('f').ravel()); me.color_attributes.active_color = a
        o = bpy.data.objects.new(name, me); o.location = origin; bpy.context.scene.collection.objects.link(o); nn = np.array(s.n)
        if fix:
            import bmesh
            b = bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-5); bmesh.ops.recalc_face_normals(b, faces=[f for f in b.faces if mats[f.material_index] != 'decal']); b.to_mesh(me); b.free()
        me.shade_smooth()
        if np.isfinite(nn).all(): me.normals_split_custom_set_from_vertices(nn.tolist())
        elif smooth: me.set_sharp_from_angle(angle=math.radians(38))
        return o


def export(name):
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name), use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False, export_cameras=False)


# ---------------------------------------------------------------- Bäume
def trees():
    BR, PI, BK, GR = (0, .5), (.5, .5), (.02, .02), (.5, 0)
    def card(M, c, u, w, tile, n, col):
        c, u, w = map(np.asarray, (c, u, w)); e = .008
        M.add([c - u - w, c + u - w, c + u + w, c - u + w], [[0, 1, 2, 3]], "foliage", col, [(tile[0] + e, tile[1] + e), (tile[0] + .5 - e, tile[1] + e), (tile[0] + .5 - e, tile[1] + .5 - e), (tile[0] + e, tile[1] + .5 - e)], n)
    def trunk(M, h, r, lean=.15):
        m = 7; V = []; nn = []; uv = []
        for q, z in enumerate((-.6, h * .4, h)):
            for a in range(m + 1): t = a / m * 2 * math.pi; V.append((math.cos(t) * r * (1 - .33 * q) + lean * z * .1, math.sin(t) * r * (1 - .33 * q), z)); nn.append((math.cos(t), math.sin(t), 0)); uv.append((.02 + .4 * a / m, .02 + .22 * q))
        M.add(V, [[q * (m + 1) + a, q * (m + 1) + a + 1, (q + 1) * (m + 1) + a + 1, (q + 1) * (m + 1) + a] for q in range(2) for a in range(m)], "foliage", (.7, .7, .7), uv, nn)
    def broad(cnt, size, seed):
        g = np.random.default_rng(seed); M = Mesh(); trunk(M, 5.5, .24); cc = np.array([0, 0, 6.1]); lobes = [(g.normal(size=3) * np.array([1.3, 1.3, .9]) + cc, g.uniform(1.7, 2.5)) for _ in range(7)]
        for k in range(cnt):
            lc, lr = lobes[k % 7]; d = g.normal(size=3); d /= np.linalg.norm(d); p = lc + d * lr * g.uniform(.6, 1.0); p[2] = max(p[2], 2.7); o = p - cc; o = o / (np.linalg.norm(o) + 1e-6)
            nr = d * .8 + g.normal(size=3) * .45; nr /= np.linalg.norm(nr); u = np.cross(nr, g.normal(size=3)); u /= np.linalg.norm(u); w = np.cross(nr, u); s = size * g.uniform(.8, 1.2)
            N_ = [q / np.linalg.norm(q) for q in (o * 1.0 + d * .6 + (a * u + b * w) * .35 + np.array([0, 0, .25]) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)))]
            sh = np.clip(.42 + .11 * (p[2] - 3) + .18 * (np.linalg.norm((p - cc)) / 3 - .5), .3, 1.12); card(M, p, u * s, w * s, BR, N_, (sh, sh, sh * .95))
        return M
    def pine(wh, per, seed):
        g = np.random.default_rng(seed); M = Mesh(); H = 13.0; trunk(M, 11.5, .2, 0)
        for k in range(wh):
            t = (k + .4) / wh; z = 1.3 + t * (H - 1.6); rr = 2.9 * (1 - t) ** .85 + .35
            for q in range(per):
                a = (q + (k % 2) * .5 + g.normal(0, .12)) / per * 2 * math.pi; out = np.array([math.cos(a), math.sin(a), -.42 + .55 * t]); out /= np.linalg.norm(out); side = np.array([-math.sin(a), math.cos(a), 0]); roll = g.choice([-1, 1]) * g.uniform(.3, .75); w = side * math.cos(roll) + np.cross(out, side) * math.sin(roll); s = rr * g.uniform(.85, 1.12)
                N_ = [np.array([math.cos(a) * f, math.sin(a) * f, .55]) / math.hypot(f, .55) for f in (.4, 1, 1, .4)]; sh = .5 + .5 * t + g.normal(0, .05); card(M, np.array([0, 0, z]) + out * s / 2, out * s / 2, w * s * .42, PI, N_, (sh, sh, sh))
        return M
    img = bpy.data.images.load(os.path.join(OUT, "foliage.png")); m = emis("foliage", img=img, alpha=True, vcol=True); m.name = "foliage"
    specs = [("broad_hi", broad(330, .95, 1), 0), ("pine_hi", pine(26, 9, 2), 16), ("broad_lo", broad(64, 1.75, 1), 40), ("pine_lo", pine(12, 5, 2), 60)]
    objs = [M.obj(n, fix=False) for n, M, _ in specs]
    for o, sc_, x in zip(objs[:2], (10.4, 14.4), (0, 100)):      # Fernbilder
        for q in objs: q.hide_render = q is not o
        shoot(os.path.join(ROOT, f".tools/{o.name}.png"), 0, sc_ / 2 - .2, sc_, 512, 512, True)
    im = []
    for n in ("broad_hi", "pine_hi"):
        i = bpy.data.images.load(os.path.join(ROOT, f".tools/{n}.png")); a = np.array(i.pixels[:]).reshape(512, 512, 4)[::-1]; a[..., :3] /= np.maximum(a[..., 3:], 1e-3) if a[..., :3].max() < 0 else 1; a = a.copy(); hole = a[..., 3] < .3; a[hole, :3] = a[~hole, :3].mean(0); im.append(a)
    save_png("impostor", np.hstack(im))
    for c in [o for o in bpy.data.objects if o.type == 'CAMERA']: bpy.data.objects.remove(c)
    for name, s, u0 in (("broad_far", 10.4, 0), ("pine_far", 14.4, .5)):
        M = Mesh()
        for a in (0, math.pi / 2):
            d = np.array([math.cos(a), math.sin(a), 0]) * s / 2; z = np.array([0, 0, s]); b = np.array([0, 0, -.2]); n = [np.r_[q[:2] * .16, h] for q, h in ((-d, .35), (d, .35), (d, .9), (-d, .9))]; n = [q / np.linalg.norm(q) for q in n]
            M.add([b - d, b + d, b + d + z, b - d + z], [[0, 1, 2, 3]], "impostor", (1, 1, 1), [(u0 + .003, .003), (u0 + .497, .003), (u0 + .497, .997), (u0 + .003, .997)], n)
        M.obj(name, fix=False)
    M = Mesh()
    for a in (0, 1.05, 2.1):
        d = np.array([math.cos(a), math.sin(a), 0]) * .34; card(M, (0, 0, .16), d, np.array([0, 0, .17]), GR, [(0, 0, 1)] * 4, (1, 1, 1))
    M.obj("tuft", fix=False); export("trees.glb"); clear()


# ---------------------------------------------------------------- Formel-Auto
CAR_A, CAR_B = (.02, .20, .24), (1.0, .36, .07)
A, O_, BLK, GREY, WHT = lin(CAR_A), lin(CAR_B), (.012, .012, .014), (.25, .26, .28), (.8, .8, .8)


def car():
    M = Mesh(); m = 32
    def sup(hw, z0, z1, e, cx=0, th=None):
        th = np.arange(m) * 2 * math.pi / m + math.pi / 2 if th is None else th; c, s = np.cos(th), np.sin(th)
        return np.c_[cx + hw * np.sign(c) * np.abs(c) ** (2 / e), np.zeros(len(th)), (z0 + z1) / 2 + (z1 - z0) / 2 * np.sign(s) * np.abs(s) ** (2 / e)]
    def loft(keys, steps, col, cap=(True, True), mat="paint", cf=None):
        k = np.array(keys, float); o = np.argsort(k[:, 0]); k = k[o]; ys = np.linspace(k[0, 0], k[-1, 0], steps); t = [np.interp(ys, k[:, 0], k[:, j]) for j in range(1, 6)]
        ker = np.array([1, 2, 3, 2, 1]) / 9; t = [np.convolve(np.pad(a, 2, mode='reflect', reflect_type='odd'), ker, 'valid') for a in t]; Rr = []
        for i, y in enumerate(ys): r = sup(t[0][i], t[1][i], t[2][i], t[3][i], t[4][i]); r[:, 1] = y; Rr.append(r)
        cc = [np.array([cf(y, *p) if cf else col for p in zip(r[:, 0], r[:, 2])]) for y, r in zip(ys, Rr)]; M.rings(Rr, mat, cc, cap)
    # y, halbe Breite, unten, oben, Exponent, Mitte x
    loft([(3.02, .10, .27, .345, 2.5, 0), (2.6, .15, .25, .42, 2.8, 0), (1.9, .21, .22, .54, 3, 0), (1.3, .27, .18, .585, 3.4, 0), (.93, .315, .14, .605, 3.6, 0)], 26, A, cf=lambda y, x, z: O_ if abs(x) < .045 + .02 * (3 - y) and z > .3 or y > 2.86 else A)
    # Cockpitwanne mit Öffnung
    hi = .245; Rr = []; cc = []
    for y in np.linspace(.93, -.62, 18):
        f = (y + .62) / 1.55; hw, zt = .315 + .05 * (1 - f), (.605 + .075 * (1 - f) ** 1.5); a0 = 1.02
        th = np.linspace(math.pi / 2 - a0 * .72, -math.pi * 1.5 + a0 * .72, 22); r = sup(hw, .12, zt, 3.6, th=th); r = r[(np.abs(r[:, 0]) >= hi) | (r[:, 2] < .4)]
        want = 20; idx = np.linspace(0, len(r) - 1, want); r = np.c_[[np.interp(idx, np.arange(len(r)), r[:, q]) for q in range(3)]].T
        ins = np.array([(-hi, 0, zt - .015), (-hi + .015, 0, zt - .1), (-hi + .02, 0, .42), (-.17, 0, .24), (.17, 0, .24), (hi - .02, 0, .42), (hi - .015, 0, zt - .1), (hi, 0, zt - .015)])
        ins = np.vstack([r[-1:], ins, r[:1]]); r[:, 1] = y; ins[:, 1] = y; Rr.append(r); cc.append(ins)
    M.rings(Rr, "paint", A, (False, False), False); M.rings(cc, "carbon", BLK, (False, False), False)
    for s in (-1, 1): M.tube([(s * .262, y, .615 + .075 * ((.93 - y) / 1.55) ** 1.5 + .02 * min(1, (.12 - y) * 5)) for y in np.linspace(.12, -.55, 10)], .032, "carbon", BLK, 8, .7)      # Kopfschutz
    M.box((0, .97, .44), (.24, .012, .19), "carbon", BLK); M.box((0, -.64, .5), (.24, .03, .3), "carbon", BLK); M.box((0, -.5, .66), (.12, .07, .1), "carbon", GREY)
    M.box((0, .84, .565), (.2, .08, .02), "carbon", BLK)
    loft([(-.58, .30, .14, .99, 2.6, 0), (-1.0, .27, .15, .95, 2.4, 0), (-1.6, .17, .18, .78, 2.3, 0), (-2.35, .08, .25, .5, 2.2, 0)], 20, A, cf=lambda y, x, z: O_ if z > .8 + .1 * y * 0 and y < -.75 else A)
    M.box((0, -.565, .86), (.085, .012, .07), "carbon", (0, 0, 0)); M.box((0, -1.55, .84), (.006, .62, .11), "paint", A)
    for s in (-1, 1):
        loft([(.42, .20, .22, .60, 4, s * .56), (0, .28, .10, .60, 4, s * .55), (-.9, .24, .10, .52, 3.4, s * .48), (-1.75, .07, .12, .34, 3, s * .25)], 18, A, cf=lambda y, x, z: O_ if z < .2 else A)
        M.box((s * .56, .43, .42), (.15, .012, .12), "carbon", (0, 0, 0))
        M.box((s * .45, -.35, .065), (.42, 1.5, .012), "carbon", BLK); M.box((s * .86, -.2, .1), (.01, 1.1, .05), "carbon", GREY)
        # Spiegel
        M.tube([(s * .30, .72, .59), (s * .50, .74, .69)], .012, "carbon", BLK, 6); M.box((s * .56, .75, .70), (.085, .03, .032), "paint", O_); M.box((s * .56, .715, .70), (.078, .004, .026), "mirror")
        # Frontflügel
        for q, (ch, z, y) in enumerate(((.2, .09, 2.98), (.16, .135, 2.83), (.14, .19, 2.71), (.12, .25, 2.61))):
            a = -.12 - .16 * q; rt = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]]); M.box((s * .53, y, z), (.44, ch / 2, .007), "carbon" if q == 0 else "paint", BLK if q == 0 else (O_ if q == 3 else A), rt)
        M.box((s * .975, 2.76, .18), (.008, .26, .12), "paint", O_); M.box((s * .07, 2.88, .2), (.008, .08, .09), "carbon", BLK)
        # Heckflügel
        M.box((s * .5, -2.42, .66), (.01, .24, .27), "paint", A); M.box((s * .5, -2.42, .9), (.012, .2, .03), "paint", O_); M.box((s * .14, -2.3, .6), (.01, .06, .26), "carbon", BLK)
        # Aufhängung
        for (yb, zb, xb), (yw, zw, xw) in (((1.45, .47, .2), (1.75, .5, .72)), ((2.05, .45, .18), (1.75, .5, .72)), ((1.45, .25, .2), (1.75, .24, .72)), ((2.05, .25, .18), (1.75, .24, .72)), ((1.6, .52, .2), (1.75, .27, .7)), ((-1.3, .45, .2), (-1.75, .5, .66)), ((-2.05, .42, .12), (-1.75, .5, .66)), ((-1.3, .2, .2), (-1.75, .22, .66)), ((-2.05, .2, .12), (-1.75, .22, .66))):
            M.tube([(s * xb, yb, zb), (s * xw, yw, zw)], .017, "carbon", BLK, 6, .5)
        M.box((s * .69, 1.75, .37), (.03, .1, .14), "carbon", GREY); M.box((s * .64, -1.75, .37), (.03, .1, .14), "carbon", GREY)
    M.box((0, -2.38, .87), (.49, .13, .008), "paint", A, np.array([[1, 0, 0], [0, .97, .24], [0, -.24, .97]])); M.box((0, -2.55, .93), (.49, .07, .007), "paint", O_, np.array([[1, 0, 0], [0, .75, .66], [0, -.66, .75]]))
    M.box((0, -2.3, .43), (.49, .08, .008), "carbon", BLK); M.box((0, -2.52, .35), (.05, .02, .08), "light", (1, .02, .02))
    # Halo
    arc = [(-.31, -.62, .80), (-.335, -.35, .865), (-.33, 0, .90), (-.28, .32, .905), (-.16, .54, .90), (0, .62, .895)]; arc = arc + [(-x, y, z) for x, y, z in arc[-2::-1]]
    P = np.array(arc); t = np.linspace(0, len(P) - 1, 41); P = np.c_[[np.interp(t, np.arange(len(P)), P[:, q]) for q in range(3)]].T
    for _ in range(3): P[1:-1] = (P[:-2] + 2 * P[1:-1] + P[2:]) / 4
    M.tube(P, .03, "carbon", BLK, 10, .75); M.tube([(0, .60, .885), (0, .74, .80), (0, .91, .61)], .017, "carbon", BLK, 8, 1.6)
    # Schriften
    def decal(c, u, v, w, h, uv):
        c, u, v = map(np.asarray, (c, u, v)); M.add([c - u * w / 2 - v * h / 2, c + u * w / 2 - v * h / 2, c + u * w / 2 + v * h / 2, c - u * w / 2 + v * h / 2], [[0, 1, 2, 3]], "decal", (1, 1, 1), [(uv[0], uv[1]), (uv[2], uv[1]), (uv[2], uv[3]), (uv[0], uv[3])])
    for s in (-1, 1):
        decal((s * .512, -2.42, .66), (0, s, 0), (0, 0, 1), .44, .11, (0, .25, .5, .375)); decal((s * .012, -1.62, .85), (0, s, 0), (0, 0, 1), .34, .17, (.5, .25, .75, .375)); decal((s * .837, -.02, .40), (0, s, 0), (0, 0, 1), .62, .155, (0, .125, .5, .25))
    decal((0, -2.632, .93), (1, 0, 0), (0, 0, 1), .5, .125, (.5, .125, 1, .25))
    M.obj("body")
    # Lenkrad (eigener Knoten, dreht um seine Achse)
    W = Mesh(); W.box((0, 0, 0), (.095, .012, .055), "carbon", BLK); W.box((0, -.0135, .018), (.055, .002, .03), "screen", (0, 0, 0))
    for s in (-1, 1):
        W.tube([(s * .085, 0, .062), (s * .125, -.004, .06), (s * .142, -.006, .02), (s * .14, -.006, -.03), (s * .118, -.004, -.068), (s * .08, 0, -.052)], .0155, "carbon", (.02, .02, .022), 10)
        for q, (x, z, c) in enumerate(((.075, .035, (.8, .05, .04)), (.075, .008, (.05, .5, .1)), (.075, -.02, (.9, .6, .03)), (.035, -.034, (.05, .2, .8)))): W.tube([(s * x, -.011, z), (s * x, -.019, z)], .0075, "paint", c if s > 0 else c[::-1], 10)
        W.box((s * .105, .025, .01), (.03, .003, .03), "carbon", GREY)
    for q in range(9): W.box(((q - 4) * .0125, -.0135, .0525), (.0045, .002, .0035), "led", ((.05, 1, .1), (1, .05, .03), (.2, .3, 1))[q // 3], None, (q / 9 + .05, 0))
    W.box((0, .1, 0), (.02, .09, .02), "carbon", BLK); o = W.obj("steer"); o.location = (0, .50, .56); o.rotation_euler = (math.radians(-18), 0, 0)
    # Räder
    for name, x, y, w, r in (("wheel_fl", -.82, 1.75, .305, .36), ("wheel_fr", .82, 1.75, .305, .36), ("wheel_rl", -.78, -1.75, .405, .36), ("wheel_rr", .78, -1.75, .405, .36)):
        T = Mesh(); k = 40; s = 1 if x > 0 else -1; Y = lin((.95, .75, .05)); prof = [(-.5, .22, BLK), (-.5, .235, BLK), (-.52, .29, BLK), (-.47, .345, BLK), (-.38, .36, BLK), (0, .362, BLK), (.38, .36, BLK), (.47, .345, BLK), (.51, .325, Y), (.52, .305, Y), (.52, .285, BLK), (.5, .235, BLK), (.5, .222, BLK)]; an = np.arange(k) * 2 * math.pi / k
        T.rings([np.c_[np.full(k, s * a * w), np.cos(an) * b, np.sin(an) * b] for a, b, _ in prof], "tyre", [c for *_, c in prof], (False, False))
        T.rings([np.c_[np.full(k, s * a * w), np.cos(an) * b, np.sin(an) * b] for a, b in ((.5, .224), (.44, .21), (.40, .1), (.46, .05), (.46, .001))], "paint", [O_, BLK, BLK, GREY, GREY], (False, True))
        T.rings([np.c_[np.full(k, s * a * w), np.cos(an) * b, np.sin(an) * b] for a, b in ((-.5, .224), (-.4, .19), (-.4, .001))], "tyre", BLK, (False, True))
        for q in range(10): a = q * 2 * math.pi / 10; T.tube([(s * .455 * w, math.cos(a) * .05, math.sin(a) * .05), (s * .47 * w, math.cos(a + .18) * .212, math.sin(a + .18) * .212)], .012, "paint", GREY, 5)
        T.obj(name).location = (x, y, .36)
    occlude(); export("car.glb"); print("AUTO Dreiecke", sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')); clear()


def occlude():
    """Umgebungsverdeckung in die Vertexfarben des Autos rechnen."""
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    bpy.context.view_layer.update(); V, F_ = [], []; g = np.random.default_rng(2).normal(size=(40, 3)); g /= np.linalg.norm(g, axis=1)[:, None]
    for o in bpy.data.objects: k = len(V); V += [o.matrix_world @ v.co for v in o.data.vertices]; F_ += [[a + k for a in p.vertices] for p in o.data.polygons]
    bvh = BVHTree.FromPolygons(V, F_)
    for o in bpy.data.objects:
        me = o.data; a = me.color_attributes["Col"]; n = [Vector((0, 0, 0)) for _ in me.vertices]
        for p in me.polygons:
            for q in p.vertices: n[q] += p.normal
        for v, nr in zip(me.vertices, n):
            nr = (o.matrix_world.to_3x3() @ nr).normalized(); p = o.matrix_world @ v.co + nr * .012; hit = 0
            for r in g: d = (Vector(r) + nr * 1.02).normalized(); h = bvh.ray_cast(p, d, .7)[3]; hit += 1 if h is None else h / .7
            c = a.data[v.index].color; f = .12 + .88 * (hit / len(g)) ** 1.2; a.data[v.index].color = (*(1.055 * max(q * f, .0031) ** (1 / 2.4) - .055 for q in c[:3]), 1)      # sRGB, siehe vertex_color_is_srgb in main.gd


def sound():
    """Nahtlose Motorschleife, 1 s, Grundton 80 Hz (V6, 6. Ordnung = Zündfolge)."""
    sr = 44100; t = np.arange(sr) / sr; g = np.random.default_rng(4); a = np.zeros(sr)
    for h in range(1, 110):
        amp = (1.0 if h % 6 == 0 else .42 if h % 3 == 0 else .12) / (1 + h / 14) ** 1.15 * (1.4 if 25 < h < 45 else 1); a += amp * np.sin(2 * math.pi * 80 * h * t + g.uniform(0, 6.28))
    f = np.fft.rfft(g.normal(size=sr)); fr = np.arange(len(f)); f *= np.exp(-((fr - 2600) / 1700) ** 2); nz = np.fft.irfft(f, sr); a = a / a.std() + .35 * nz / nz.std(); a = np.tanh(a * .75); a *= .8 / np.abs(a).max()
    f = np.fft.rfft(g.normal(size=sr * 2)); fr = np.arange(len(f)) / 2; f *= np.exp(-(np.log(fr + 1) - math.log(420)) ** 2 / .9); wd = np.fft.irfft(f, sr * 2); wd *= .7 / np.abs(wd).max()
    for n, s in (("engine", a), ("wind", wd)):
        with wave.open(os.path.join(OUT, n + ".wav"), "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((s * 32767).astype('<i2').tobytes())


bpy.ops.wm.read_factory_settings(use_empty=True); os.makedirs(OUT, exist_ok=True)
textures(); atlas(); trees(); car(); sound(); print("FERTIG")
