"""Erzeugt Detailtexturen (Risse, Flicken, Reifenflanke) und Palmen.
Aufruf (Projektordner):  blender -b --factory-startup --python tools/build_detail.py
"""
import bpy, math, os, struct, zlib
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = os.path.join(ROOT, "assets/generated"); rng = np.random.default_rng(21); N = 2048


def png(name, a):
    """RGBA mit freien Kanälen schreiben. Blender würde RGB beim Speichern durch Alpha teilen. Zeile 0 oben."""
    h, w = a.shape[:2]; raw = np.empty((h, w * 4 + 1), np.uint8); raw[:, 0] = 1; q = (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8); d = q.copy(); d[:, 1:] -= q[:, :-1]; raw[:, 1:] = d.reshape(h, -1); ch = lambda t, b: struct.pack(">I", len(b)) + t + b + struct.pack(">I", zlib.crc32(t + b))
    open(os.path.join(OUT, name + ".png"), "wb").write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + ch(b"IDAT", zlib.compress(raw.tobytes(), 6)) + ch(b"IEND", b""))


def noise(f0, slope=1.0, seed=0):
    """kachelndes Rauschen, Energie ab Frequenz f0 mit 1/f^slope"""
    fr = np.hypot(*np.meshgrid(np.fft.fftfreq(N) * N, np.fft.rfftfreq(N) * N, indexing='ij')); g = np.random.default_rng(seed).normal(size=(N, N)); a = np.where(fr < f0, 0, 1 / np.maximum(fr, 1) ** slope); r = np.fft.irfft2(np.fft.rfft2(g) * a, (N, N)); return r / r.std()


def walk(img, x, y, ang, n, w, val, branch=.0):
    """Riss als Zufallsweg"""
    for q in range(n):
        ang += rng.normal(0, .22); x += math.cos(ang); y += math.sin(ang); r = max(w * (1 - .7 * q / n), .6); k = int(r + 1)
        for dy in range(-k, k + 1):
            for dx in range(-k, k + 1):
                v = val * max(0, min(1, r + .5 - math.hypot(dx, dy))); i, j = int(y + dy) % N, int(x + dx) % N; img[i, j] = max(img[i, j], v)
        if branch and rng.random() < branch: walk(img, x, y, ang + rng.choice([-1, 1]) * rng.uniform(.5, 1.1), n // 3, w * .7, val * .8)


def detail():
    """Kachel 16 m: R Risse und Fugen, G Flicken (Helligkeit), B Flecken, A feine Kratzer"""
    cr = np.zeros((N, N)); pa = np.full((N, N), .5); yy, xx = np.mgrid[0:N, 0:N]
    for _ in range(9):         # Flicken mit vergossenem Rand
        w, h = rng.integers(130, 420), rng.integers(200, 900); x, y = rng.integers(0, N, 2); dx = np.minimum((xx - x) % N, (x - xx) % N) - w / 2; dy = np.minimum((yy - y) % N, (y - yy) % N) - h / 2; d = np.maximum(dx, dy) + noise(20, 1.2, 77)[...] * 1.2
        pa = np.where(d < 0, rng.uniform(.2, .85), pa); cr = np.maximum(cr, np.exp(-(d / 4.0) ** 2) * .85)
    for _ in range(26): walk(cr, *rng.uniform(0, N, 2), rng.uniform(0, 6.28), rng.integers(250, 900), rng.uniform(.9, 1.9), rng.uniform(.5, 1), .006)
    st = noise(2, 1.35, 5); st = np.clip(.5 + .2 * st, 0, 1); sc = np.zeros((N, N))
    for _ in range(420): x, y = rng.uniform(0, N, 2); a = math.pi / 2 + rng.normal(0, .12); L = np.arange(int(rng.uniform(60, 520))); sc[(y + L * math.sin(a)).astype(int) % N, (x + L * math.cos(a)).astype(int) % N] = rng.uniform(.3, 1)
    png("detail", np.dstack([cr, pa, st, np.maximum(sc, .02)]))


def tyre():
    """Reifenflanke: u zweimal um den Reifen, oben außen. R Schrift, G Farbring, B Gummiabrieb"""
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; W, H = 4096, 256
    def mat(c): m = bpy.data.materials.new("m"); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); e = nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value = (*c, 1); o = nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(e.outputs[0], o.inputs[0]); return m
    def text(s, x, y, size, c, sh=0., bold=.018):
        cu = bpy.data.curves.new("t", 'FONT'); cu.body = s; cu.size = size; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'; cu.shear = sh; cu.materials.append(mat(c))
        for k in range(10): o = bpy.data.objects.new("t", cu); o.location = (x + bold * size * math.cos(k * .628), y + bold * size * math.sin(k * .628), 0); o.scale = (1.35, 1, 1); sc.collection.objects.link(o)
    def bar(x0, x1, y0, y1, c): me = bpy.data.meshes.new("b"); me.from_pydata([(x0, y0, -.01), (x1, y0, -.01), (x1, y1, -.01), (x0, y1, -.01)], [], [(0, 1, 2, 3)]); me.materials.append(mat(c)); sc.collection.objects.link(bpy.data.objects.new("b", me))
    text("KORVYX", 4, .56, .66, (1, 0, 0), .15); text("GP-S", 11.4, .56, .60, (0, 1, 0), .15); text("305/720 R18", 8.2, .60, .20, (.6, 0, 0)); text("VELOSITY SPEC", 14.4, .60, .20, (.6, 0, 0))
    for a, b in ((.7, 1.6), (6.4, 7.0), (9.4, 10.0), (12.8, 13.2)): bar(a, b, .40, .72, (0, 1, 0))
    cd = bpy.data.cameras.new("c"); cd.type = 'ORTHO'; cd.ortho_scale = 16; c = bpy.data.objects.new("c", cd); c.location = (8, .5, 5); sc.collection.objects.link(c); sc.camera = c; w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (0, 0, 0, 1)
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 16; sc.view_settings.view_transform = 'Raw'; sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = W, H, 100; sc.render.image_settings.file_format = 'PNG'; sc.render.filepath = os.path.join(OUT, "tyre.png"); bpy.ops.render.render(write_still=True)


def palms():
    """Zwei Palmen aus Stamm und gefiederten Wedeln, Vertexfarbe, je rund 1400 Dreiecke"""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for q in range(2):
        V, F, C = [], [], []; H = (8.5, 11.0)[q]; seg = 14; lean = rng.uniform(.4, 1.1)
        for i in range(seg + 1):
            t = i / seg; r = (.21 - .07 * t) * (1.35 if i == 0 else 1) * (1.0 + .12 * (i % 2))
            for j in range(8): a = j * math.pi / 4; V.append((lean * t * t + r * math.cos(a), r * math.sin(a), H * t)); C.append([(.16, .11, .07), (.10, .07, .045)][i % 2])
        F += [(i * 8 + j, i * 8 + (j + 1) % 8, i * 8 + 8 + (j + 1) % 8, i * 8 + 8 + j) for i in range(seg) for j in range(8)]
        for f in range(26):
            a = f * 2.399 + rng.normal(0, .1); el = rng.uniform(-.35, 1.15); L = rng.uniform(2.6, 3.7); d = np.array([math.cos(a), math.sin(a), 0]); s = np.array([-math.sin(a), math.cos(a), 0]); P = []; p = np.array([lean, 0, H]); e = el
            for i in range(13): P.append(p.copy()); p = p + (d * math.cos(e) + np.array([0, 0, math.sin(e)])) * L / 12; e -= .17 + .012 * i
            g = rng.uniform(.6, 1.1) * (.55 if el < .1 else 1); col = (.055 * g, .085 * g, .025 * g)
            for i in range(1, 13):
                l = .95 * math.sin(math.pi * min(i / 12 * .9 + .12, 1)) ** .7 + .08; fw = P[i] - P[i - 1]; fw /= np.linalg.norm(fw)
                for sg in (-1, 1):
                    for h in (0, .5): b0 = P[i - 1] + (P[i] - P[i - 1]) * h; tip = b0 + sg * s * l * .8 + fw * l * .55 - np.array([0, 0, .32 * l]); k = len(V); V += [tuple(b0), tuple(b0 + fw * .085), tuple(tip)]; C += [col, col, tuple(1.5 * v for v in col)]; F.append((k, k + 1, k + 2))
        me = bpy.data.meshes.new(f"palm{q}"); me.from_pydata([tuple(map(float, v)) for v in V], [], F); me.shade_smooth(); a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.c_[np.array(C), np.ones(len(C))].astype('f').ravel()); me.color_attributes.active_color = a; me.materials.append(bpy.data.materials.new("palm"))
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(me.name, me)); print(me.name, len(me.polygons))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "palms.glb"), export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False)


bpy.ops.wm.read_factory_settings(use_empty=True); detail(); tyre(); palms(); print("FERTIG")
