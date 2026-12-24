"""Heldenauto mit Fahrer: Netz (PC und Quest-Stufe) und Lackierung.
Aufruf (Projektordner):  blender -b --factory-startup --python tools/build_car.py [-- --mesh | --paint]
x rechts, y vorn, z oben, Ursprung am Boden in der Mitte des Radstands.
"""
import bpy, bmesh, math, os, struct, sys, zlib
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = os.path.join(ROOT, "assets/generated")
rng = np.random.default_rng(3)
NAVY, CORAL, WHITE, BLACK, GREY = (.006, .022, .085), (.85, .075, .02), (.78, .79, .8), (.010, .010, .011), (.22, .23, .25)


# ------------------------------------------------------------- Hilfen
def curve(xs, ys, x):
    """Glatte, nicht überschwingende kubische Interpolation."""
    xs, ys = np.asarray(xs, float), np.asarray(ys, float); d = np.diff(ys) / np.diff(xs); m = np.r_[d[0], np.where(d[:-1] * d[1:] > 0, 2 * d[:-1] * d[1:] / (d[:-1] + d[1:] + 1e-12), 0), d[-1]]
    i = np.clip(np.searchsorted(xs, x) - 1, 0, len(d) - 1); h = xs[i + 1] - xs[i]; t = np.clip((x - xs[i]) / h, 0, 1)
    return (2 * t**3 - 3 * t**2 + 1) * ys[i] + (t**3 - 2 * t**2 + t) * h * m[i] + (-2 * t**3 + 3 * t**2) * ys[i + 1] + (t**3 - t**2) * h * m[i + 1]


def png(name, a):
    """RGBA mit freien Kanälen schreiben. Blender würde RGB beim Speichern durch Alpha teilen. Zeile 0 oben."""
    h, w = a.shape[:2]; raw = np.empty((h, w * 4 + 1), np.uint8); raw[:, 0] = 1; q = (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8); d = q.copy(); d[:, 1:] -= q[:, :-1]; raw[:, 1:] = d.reshape(h, -1); ch = lambda t, b: struct.pack(">I", len(b)) + t + b + struct.pack(">I", zlib.crc32(t + b))
    open(os.path.join(OUT, name + ".png"), "wb").write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + ch(b"IDAT", zlib.compress(raw.tobytes(), 6)) + ch(b"IEND", b""))


PARTS = {}


def obj(name, v, f, mat, col=WHITE, group="body", uv=None, smooth=True, bevel=0, seg=3, sub=0, fix=True, sharp=35):
    me = bpy.data.meshes.new(name); me.from_pydata(np.asarray(v, float).tolist(), [], [list(map(int, q)) for q in f])
    if fix:
        b = bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-6); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(me); b.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); me.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
    if bevel: m = o.modifiers.new("b", 'BEVEL'); m.width = bevel; m.segments = seg; m.limit_method = 'ANGLE'; m.angle_limit = math.radians(30); m.harden_normals = False
    if sub: m = o.modifiers.new("s", 'SUBSURF'); m.levels = m.render_levels = sub
    if smooth: me.shade_smooth()
    if bevel: o.modifiers.new("w", 'WEIGHTED_NORMAL').keep_sharp = False
    elif not sub: me.set_sharp_from_angle(angle=math.radians(sharp))
    o["col"] = col; PARTS.setdefault(group, []).append(o); return o


def loft(name, R, mat, col=WHITE, cap=(True, True), closed=True, **k):
    n, m = len(R), len(R[0]); f = [(i * m + j, (i + 1) * m + j, (i + 1) * m + (j + 1) % m, i * m + (j + 1) % m) for i in range(n - 1) for j in range(m if closed else m - 1)]
    if cap[0]: f.append(tuple(range(m)))
    if cap[1]: f.append(tuple(range((n - 1) * m, n * m)))
    return obj(name, np.concatenate(R), f, mat, col, **k)


def sup(hw, z0, z1, e, cx=0., m=64, y=0., under=0., side=1):
    t = np.arange(m) * 2 * math.pi / m; c, s = np.cos(t), np.sin(t); x = hw * np.sign(c) * np.abs(c) ** (2 / e); z = (z0 + z1) / 2 + (z1 - z0) / 2 * np.sign(s) * np.abs(s) ** (2 / e)
    if under: q = 1 - (z - z0) / (z1 - z0); x -= side * under * q ** 2 * (side * x > -hw * .3)
    return np.c_[cx + x, np.full(m, y), z]


def body(keys, steps, m=64, under=None, side=1):
    k = np.array(sorted(keys), float); u = np.linspace(0, 1, steps); ys = k[0, 0] + (k[-1, 0] - k[0, 0]) * u; p = [curve(k[:, 0], k[:, j], ys) for j in range(1, 6)]
    un = curve([a for a, _ in under], [b for _, b in under], ys) if under else np.zeros(steps); return [sup(p[0][i], p[1][i], p[2][i], p[3][i], p[4][i], m, y, un[i], side) for i, y in enumerate(ys)]


def tube(name, P, r, mat, col=BLACK, m=16, flat=1., steps=None, **k):
    P = np.asarray(P, float)
    if steps: s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; t = np.linspace(0, s[-1], steps); P = np.c_[tuple(curve(s, P[:, j], t) for j in range(3))]
    r = np.broadcast_to(r, len(P)); T = np.gradient(P, axis=0); R = []; a = None
    for p, d, q in zip(P, T, r):
        d = d / np.linalg.norm(d)
        a = np.cross(d, [0, 0, 1.]) if a is None and abs(d[2]) < .95 else (np.cross(d, [0, 1., 0]) if a is None else a - d * (a @ d)); a /= np.linalg.norm(a); b = np.cross(a, d)
        t = np.arange(m) * 2 * math.pi / m; R.append(p + q * (np.cos(t)[:, None] * a + flat * np.sin(t)[:, None] * b))
    return loft(name, R, mat, col, **k)


def box(name, c, half, mat, col=BLACK, rot=None, bevel=.004, **k):
    h = np.asarray(half); v = np.array([(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]) * h; v = v @ (np.eye(3) if rot is None else rot).T + np.asarray(c)
    return obj(name, v, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], mat, col, bevel=min(bevel, min(half) * .9), **k)


def plate(name, pts, axis, at, th, mat, col=BLACK, bevel=.003, **k):
    """Umriss (2D) senkrecht zu axis (0: yz, 2: xy) aufdicken."""
    p = np.asarray(pts, float); n = len(p); V = []
    for s in (-1, 1):
        for a, b in p: V.append((at + s * th / 2, a, b) if axis == 0 else (a, b, at + s * th / 2))
    return obj(name, V, [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], mat, col, bevel=min(bevel, th * .45), **k)


def smooth_outline(pts, n=48, closed=True):
    p = np.asarray(pts, float)
    for _ in range(3 if closed else 0):      # Chaikin
        q = np.roll(p, -1, 0); p = np.stack([p * .75 + q * .25, p * .25 + q * .75], 1).reshape(-1, 2)
    return p


def lathe(name, prof, c, axis_x, mat, col, seg=72, uv=False, **k):
    a = np.arange(seg) * 2 * math.pi / seg; R = [np.c_[np.full(seg, c[0] + axis_x * x), c[1] + np.cos(a) * r, c[2] + np.sin(a) * r] for x, r in prof]
    return loft(name, R, mat, col, (False, False), **k)


def airfoil(chord, thick, camber, n=16):
    t = (1 - np.cos(np.linspace(0, math.pi, n))) / 2; y = 5 * thick * (.2969 * np.sqrt(t) - .126 * t - .3516 * t**2 + .2843 * t**3 - .1036 * t**4); c = -camber * 4 * t * (1 - t)
    return np.r_[np.c_[-t, c + y], np.c_[-t[1:-1][::-1], (c - y)[1:-1][::-1]]] * chord


def wing(name, st, mat, col=WHITE, steps=22, **k):
    """st: [(x, y Vorderkante, z, Sehne, Anstellung)]"""
    s = np.array(st, float); u = np.linspace(s[0, 0], s[-1, 0], steps); R = []
    sg = 1 if s[-1, 0] > s[0, 0] else -1; q = [curve(s[:, 0] * sg, s[:, j], u * sg) for j in range(1, 5)]
    for i, x in enumerate(u):
        a = airfoil(q[2][i], .09, .07); ang = q[3][i]; R.append(np.c_[np.full(len(a), x), q[0][i] + a[:, 0] * math.cos(ang) - a[:, 1] * math.sin(ang), q[1][i] - a[:, 0] * math.sin(ang) + a[:, 1] * math.cos(ang)])
    return loft(name, R, mat, col, **k)


def meta(name, balls, mat, col, group="body", res=.012):
    mb = bpy.data.metaballs.new(name); mb.resolution = res; mb.threshold = .35; o = bpy.data.objects.new(name, mb); bpy.context.scene.collection.objects.link(o)
    for c, r in balls: e = mb.elements.new(); e.co = c; e.radius = r * 1.55
    bpy.context.view_layer.update(); ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh(); v = [tuple(q.co) for q in me.vertices]; f = [tuple(p.vertices) for p in me.polygons]; ev.to_mesh_clear(); bpy.data.objects.remove(o)
    return obj(name, v, f, mat, col, group, sharp=180)


def knob(c, r, h, col, rot, group="steer", notch=True):
    a = np.arange(24) * 2 * math.pi / 24; R = []
    for rr, y in ((r, 0), (r * 1.0, h * .7), (r * .86, h), (r * .1, h * 1.02)):
        q = rr * (1 + (.05 * np.sign(np.sin(a * 6)) if notch and rr > r * .9 else 0)); R.append((np.c_[np.cos(a) * q, np.full(24, -y), np.sin(a) * q]) @ rot.T + c)
    loft("knob", R, "plastic", col, group=group)


# ------------------------------------------------------------- Auto
NOSE = [(3.05, .085, .235, .30, 2.6, 0), (2.95, .115, .215, .335, 2.8, 0), (2.6, .145, .215, .405, 3.0, 0), (2.1, .185, .20, .50, 3.2, 0), (1.6, .235, .175, .575, 3.6, 0), (1.1, .295, .145, .615, 4.0, 0), (.7, .335, .125, .63, 4.2, 0), (.2, .365, .115, .645, 4.2, 0), (-.3, .375, .11, .67, 4.0, 0), (-.72, .36, .11, .69, 3.6, 0)]
COCK = np.array([(0, .80), (.13, .79), (.215, .70), (.245, .52), (.252, .25), (.25, 0), (.235, -.25), (.2, -.45), (.12, -.55), (0, -.57)])


def chassis():
    R = body(NOSE, 110, 72); o = loft("tub", R, "paint", NAVY, sharp=60)
    # Cockpitausschnitt
    q = np.r_[COCK, (COCK * [-1, 1])[1:-1][::-1]]; q = smooth_outline(q); n = len(q)
    c = obj("cut", np.r_[np.c_[q, np.full(n, .26)], np.c_[q, np.full(n, 1.2)]], [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], "carbon", BLACK, group="tmp")
    m = o.modifiers.new("c", 'BOOLEAN'); m.object = c; m.solver = 'EXACT'; m.operation = 'DIFFERENCE'; o.data.materials.append(c.data.materials[0]); m.material_mode = 'TRANSFER'
    ztop = lambda y: float(curve([k[0] for k in sorted(NOSE)], [k[3] for k in sorted(NOSE)], np.array([y]))[0])
    P = [(x, y, ztop(y) - .012 * abs(x) / .25 + .004) for x, y in np.r_[q, q[:1]]]; tube("rim", P[:-1] + [P[0]], .0105, "rubber", BLACK, 10, cap=(False, False))
    # Innenwand mit gleichmäßigem Netz: die langen Schnittflächen allein geben streifige Verdeckung
    zt = np.array([ztop(y) - .012 * abs(x) / .25 - .004 for x, y in q]); iq = q * .988; L = [np.c_[iq, .27 + (zt - .27) * t] for t in np.linspace(0, 1, 12)]; loft("liner", L, "carbon", BLACK, (False, False), fix=False); liner = PARTS["body"][-1]
    if sum(p.normal.x * p.center.x for p in liner.data.polygons) > 0: liner.data.flip_normals()
    # Kopfstütze: gepolsterter Bügel hinter und neben dem Helm
    P = [(s * x, y, z) for s, L in ((-1, ((.225, .12, .655), (.218, -.05, .70), (.205, -.25, .725), (.17, -.42, .735), (.09, -.49, .735))), (1, ((0, -.505, .735), (.09, -.49, .735), (.17, -.42, .735), (.205, -.25, .725), (.218, -.05, .70), (.225, .12, .655)))) for x, y, z in L]
    tube("headrest", P, .042, "foam", (.02, .021, .024), 18, 1.0, 60)
    box("seat", (0, -.40, .42), (.19, .07, .22), "foam", (.015, .015, .017), bevel=.05); box("dash", (0, .70, .54), (.17, .10, .028), "carbon", bevel=.02)
    for s in (-1, 1): box("belt", (s * .075, -.31, .56), (.026, .012, .15), "suit", CORAL, np.array(Matrix.Rotation(-.35, 3, 'X')), bevel=.004)
    # Motorhaube mit Lufteinlass
    E = [(-.60, .115, .70, .965, 2.6, 0), (-.72, .20, .40, .985, 2.4, 0), (-.95, .285, .14, .965, 2.3, 0), (-1.35, .255, .14, .87, 2.2, 0), (-1.8, .17, .17, .70, 2.1, 0), (-2.2, .105, .22, .54, 2.1, 0), (-2.42, .075, .26, .45, 2.1, 0)]
    R = body(E, 80, 72); inn = [R[-1] * 1.0 for _ in range(3)]
    c0 = R[-1].mean(0); lip = [c0 + (R[-1] - c0) * f + np.array([0, d, 0]) for f, d in ((.97, .012), (.90, .012), (.86, -.01), (.80, -.12))]; loft("cover", R, "paint", NAVY, (True, False), sharp=60)
    loft("intake", [R[-1]] + lip, "carbon", BLACK, (False, True), sharp=70); box("splitter", (0, -.61, .83), (.004, .02, .12), "carbon", bevel=.002)
    plate("fin", smooth_outline([(-1.05, .80), (-1.25, .985), (-2.30, .93), (-2.33, .84), (-2.36, .45), (-1.8, .6)]), 0, 0, .009, "paint", NAVY)
    box("tcam", (0, -.80, 1.035), (.075, .055, .022), "paint", CORAL, bevel=.016); box("tcamfoot", (0, -.80, 1.0), (.012, .035, .03), "carbon", bevel=.005); box("lens", (0, -.742, 1.035), (.016, .006, .013), "glass", BLACK)
    tube("antenna", [(0, 1.35, .59), (0, 1.33, .72)], .0035, "carbon", BLACK, 8); tube("pitot", [(0, 1.62, .565), (0, 1.62, .62), (0, 1.70, .63)], .004, "metal", GREY, 8, steps=14)
    # Auspuff, Diffusor, Rücklicht
    lathe_y("exhaust", [(0, .052), (.10, .055), (.10, .047), (0, .045), (-.1, .04)], (0, -2.46, .40), "metal", (.3, .22, .16))
    for i in range(3):
        for j in range(5): box("rain", (0 + (i - 1) * .022, -2.72, .30 + j * .022), (.008, .006, .008), "tail", (1, .02, .01), bevel=.002)
    box("rainbox", (0, -2.69, .345), (.04, .028, .068), "carbon", bevel=.01)
    for s in (-1, 1):
        for x in (.12, .26, .40): plate("strake", [(-1.95, .05), (-2.6, .07), (-2.62, .27), (-2.3, .2)], 0, s * x, .006, "carbon", BLACK, .002)
    g = np.linspace(-.52, .52, 20); R = [np.r_[np.c_[g, np.full(20, y), np.full(20, z)], np.c_[g[::-1], np.full(20, y), np.full(20, z + .012)]] for y, z in ((-1.85, .05), (-2.1, .085), (-2.35, .16), (-2.6, .27))]; loft("diffuser", R, "carbon", BLACK)


def lathe_y(name, prof, c, mat, col, seg=40, **k):
    a = np.arange(seg) * 2 * math.pi / seg; return loft(name, [np.c_[c[0] + np.cos(a) * r, np.full(seg, c[1] - y), c[2] + np.sin(a) * r] for y, r in prof], mat, col, (False, False), **k)


def sides():
    for s in (-1, 1):
        S = [(.46, .185, .30, .60, 3.6, s * .555), (.30, .235, .24, .625, 3.8, s * .56), (0, .285, .16, .63, 3.8, s * .53), (-.5, .285, .12, .60, 3.4, s * .47), (-1.0, .235, .11, .52, 3.0, s * .37), (-1.5, .15, .11, .42, 2.8, s * .24), (-1.95, .08, .12, .34, 2.6, s * .15)]
        R = body(S, 80, 72, [(-1.95, 0), (-1.0, .05), (-.2, .13), (.3, .09), (.46, .04)], s); c0 = R[-1].mean(0)
        for r in R:
            if r[0, 1] > -.55: r[:, 0] = s * np.maximum(s * r[:, 0], .268)       # nicht durch die Cockpitwand
        loft("pod", R, "paint", NAVY, (True, False), sharp=60); loft("inlet", [R[-1]] + [c0 + (R[-1] - c0) * f + np.array([0, d, 0]) for f, d in ((.985, .012), (.94, .014), (.90, 0), (.82, -.22))], "carbon", BLACK, (False, True), sharp=70)
        for z in (.40, .46, .52): box("vane", (s * .555, .36, z), (.16, .02, .003), "carbon", bevel=.001)
        F = smooth_outline([(s * .20, 1.0), (s * .52, .98), (s * .80, .72), (s * .86, .3), (s * .84, -.6), (s * .80, -1.18), (s * .62, -1.32), (s * .50, -1.9), (s * .20, -1.95)]); plate("floor", F, 2, .062, .014, "carbon", BLACK, .004)
        P = [(s * .80, .70, .085), (s * .875, .30, .09), (s * .872, -.5, .09), (s * .83, -1.1, .10)]; tube("edge", P, .013, "carbon", BLACK, 10, 3.0, 40)
        for q in range(4): plate("fence", smooth_outline([(1.02 - q * .03, .07), (.55, .07), (.6, .17), (.95 - q * .03, .22)]), 0, s * (.42 + q * .085), .005, "carbon", BLACK, .002)
        # Spiegel
        tube("stalk", [(s * .325, .66, .625), (s * .42, .69, .705), (s * .50, .70, .72)], .0085, "carbon", BLACK, 12, .5, 18); tube("stalk2", [(s * .50, .36, .612), (s * .535, .66, .69)], .007, "carbon", BLACK, 12, .5)
        R = body([(.655, .088, .688, .756, 5, s * .585), (.68, .092, .684, .760, 4.6, s * .585), (.73, .082, .69, .755, 3.4, s * .583), (.775, .03, .71, .735, 2.4, s * .58)], 26, 48); c0 = R[0].mean(0)
        loft("mirror", R, "paint", CORAL, (False, True), sharp=60); loft("bezel", [R[0], c0 + (R[0] - c0) * .93, c0 + (R[0] - c0) * .92 + np.array([0, .008, 0])], "carbon", BLACK, (False, False)); obj("glass", c0 + (R[0] - c0) * .925 + np.array([0, .006, 0]), [tuple(range(48))], "mirror", WHITE, fix=False)


def wings():
    for s in (-1, 1):
        # Frontflügel: vier Elemente, zur Nase hin flacher
        for q, (z0, z1, y0, y1, c0, c1, a0, a1) in enumerate(((.115, .085, 3.08, 2.93, .24, .20, .06, .10), (.155, .135, 2.90, 2.78, .15, .15, .16, .30), (.195, .195, 2.78, 2.665, .12, .13, .22, .44), (.225, .255, 2.68, 2.565, .09, .115, .28, .58))):
            wing("fw", [(s * (.085 if q == 0 else .16), y0, z0, c0, a0), (s * .5, (y0 * .6 + y1 * .4), z0 * .6 + z1 * .4 + .012, (c0 + c1) / 2, (a0 + a1) / 2 + .03), (s * .955, y1, z1, c1, a1)], "carbon" if q < 2 else "paint", BLACK if q < 2 else (NAVY if q == 2 else CORAL))
        plate("fep", smooth_outline([(3.02, .045), (2.42, .05), (2.40, .20), (2.50, .325), (2.68, .315), (2.95, .15)]), 0, s * .962, .011, "paint", CORAL, .004); box("foot", (s * .985, 2.70, .05), (.03, .26, .005), "carbon", bevel=.003)
        for x in (.38, .66): box("slotgap", (s * x, 2.70, .185), (.003, .13, .012), "metal", GREY, np.array(Matrix.Rotation(-.35, 3, 'X')), bevel=.001)
        plate("pylon", smooth_outline([(2.98, .24), (2.80, .27), (2.80, .12), (2.98, .11)]), 0, s * .075, .012, "carbon", BLACK, .004)
        # Heckflügel
        plate("rep", smooth_outline([(-2.12, .93), (-2.60, .95), (-2.66, .86), (-2.62, .55), (-2.50, .36), (-2.36, .35), (-2.26, .55), (-2.12, .78)]), 0, s * .487, .013, "paint", NAVY, .005)
        tube("swan", [(s * .10, -2.28, .45), (s * .10, -2.20, .70), (s * .10, -2.22, .90), (s * .10, -2.32, .935), (s * .10, -2.40, .91)], .016, "carbon", BLACK, 14, .35, 30)
        # Aufhängung: profilierte Lenker mit Gelenkköpfen
        for y0, z0, x0, y1, z1, x1, r in ((1.36, .53, .25, 1.72, .505, .70, .017), (2.10, .485, .185, 1.78, .505, .70, .017), (1.42, .235, .25, 1.72, .225, .71, .016), (2.12, .245, .18, 1.78, .225, .71, .016), (1.62, .555, .22, 1.75, .27, .69, .013), (1.98, .33, .19, 1.90, .33, .70, .011), (-1.25, .47, .22, -1.70, .50, .62, .017), (-2.10, .42, .10, -1.80, .50, .62, .017), (-1.20, .20, .24, -1.70, .215, .64, .016), (-2.12, .24, .10, -1.80, .215, .64, .016), (-1.55, .24, .20, -1.74, .47, .62, .013)):
            P = np.linspace((s * (x0 - (.05 if z0 > .4 else .02)), y0, z0), (s * x1, y1, z1), 10); tube("arm", P, np.array([.8, 1, 1.15, 1.2, 1.2, 1.2, 1.15, 1.05, .9, .7]) * r, "carbon", BLACK, 16, .42)
            for e in (P[0], P[-1]): meta_ball("joint", e, r * .95, "metal", GREY)
        for y, x in ((1.75, .69), (-1.75, .625)):
            lathe("duct", [(-.055, .02), (-.055, .15), (-.045, .168), (.03, .172), (.045, .172)], (s * x, y, .36), s, "carbon", BLACK); box("scoop", (s * (x - .075), y + .09, .37), (.03, .075, .07), "carbon", bevel=.02)
    wing("rw1", [(-.482, -2.16, .80, .30, .20), (0, -2.14, .775, .33, .15), (.482, -2.16, .80, .30, .20)], "paint", NAVY, 40); wing("rw2", [(-.482, -2.45, .885, .17, .62), (0, -2.45, .885, .17, .62), (.482, -2.45, .885, .17, .62)], "paint", CORAL, 24)
    wing("beam", [(-.482, -2.30, .40, .16, .25), (0, -2.28, .42, .18, .2), (.482, -2.30, .40, .16, .25)], "carbon", BLACK, 30); box("drs", (0, -2.40, .93), (.016, .07, .018), "carbon", bevel=.007)


def meta_ball(name, c, r, mat, col):
    v, f = [], []; a, b = 12, 8
    for i in range(b + 1):
        for j in range(a): t, p = math.pi * i / b, 2 * math.pi * j / a; v.append((c[0] + r * math.sin(t) * math.cos(p), c[1] + r * math.sin(t) * math.sin(p), c[2] + r * math.cos(t)))
    f = [(i * a + j, (i + 1) * a + j, (i + 1) * a + (j + 1) % a, i * a + (j + 1) % a) for i in range(b) for j in range(a)]; obj(name, v, f, mat, col, sharp=180)


def halo():
    P = [(-.285, -.60, .72), (-.325, -.50, .80), (-.345, -.30, .865), (-.342, -.05, .895), (-.315, .20, .912), (-.24, .42, .918), (-.125, .555, .918), (0, .59, .917)]; P = P + [(-x, y, z) for x, y, z in P[-2::-1]]
    tube("halo", P, np.r_[np.linspace(.034, .031, 45), np.linspace(.031, .034, 45)], "halo", BLACK, 24, .82, 90)
    st = [(0, .585, .905, .030, .013), (0, .66, .86, .038, .013), (0, .76, .77, .046, .014), (0, .88, .64, .060, .018), (0, .92, .60, .072, .026)]; R = []
    for x, y, z, l, w in st: t = np.arange(24) * 2 * math.pi / 24; R.append(np.c_[x + w * np.sin(t), y + l * np.cos(t) * .75, z + l * np.cos(t) * .55])
    loft("pillar", R, "halo", BLACK)
    for s in (-1, 1):
        box("mount", (s * .285, -.61, .70), (.04, .06, .03), "carbon", bevel=.014)
        for y in (-.64, -.58): meta_ball("bolt", (s * .30, y, .733), .007, "metal", GREY)


SILVER = (.30, .32, .40)       # Carbon mit diesem Farbton wird silbergrau (car.gdshader, export_car.py)
STEER, TILT = (0, .41, .60), 20       # Lenkradmitte im Auto, Neigung in Grad
# Arme rechts in Autokoordinaten: Schulter, Ellbogen, Handgelenk (gleiche Werte liest driver_arms.gd aus den Knochen)
SHOULDER, ELBOW, WRIST = np.array([.190, -.170, .525]), np.array([.206, .083, .400]), np.array([.187, .346, .5785])
SHIFT = (0., 0., 0.)       # verschiebt Lenkrad, Arme und Helm gemeinsam, wenn der Fahrer woanders sitzt (GT3: links)
HINGE = {"paddle_l": (-.066, .022, .035), "paddle_r": (.066, .022, .035)}       # Drehachse der Schaltwippen im Lenkrad


def steering():
    """Flaches Formel-Lenkrad ohne Kranz, Gesamtbreite 33 cm. Fahrerseite ist -y. P(X, Y) rechnet Fotomaße um (Breite 100, Höhe 64, y nach unten).
    Leuchten: Index in COLOR.r * 32 (0-14 Reihe, 15-17 links, 18-20 rechts)."""
    P = lambda X, Y: ((X - 50) * .0033, (32 - Y) * .0033)
    g = "steer"; MB = (.012, .012, .013); mir = lambda P: [(x, z) for x, z in P] + [(-x, z) for x, z in P[::-1]]
    def slab(name, P, y0, y1, mat, col, bevel): n = len(P); return obj(name, [(x, y, z) for y in (y0, y1) for x, z in P], [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], mat, col, g, bevel=bevel)
    def disc(c, r, h, col, mat="plastic", seg=24, dome=.5, name="disc"):       # runder Knopf zur Fahrerseite
        a = np.arange(seg) * 2 * math.pi / seg; q = [(r, 0), (r, h * .72), (r * .93, h * .9), (r * dome, h), (r * .04, h * 1.02)]; return loft(name, [np.c_[c[0] + np.cos(a) * k, np.full(seg, c[1] - y), c[2] + np.sin(a) * k] for k, y in q], mat, col, group=g)
    def label(x, z, t, size=.0042, col=(.75, .76, .78), y=-.01225):
        cu = bpy.data.curves.new("t", 'FONT'); cu.body = t; cu.size = size; cu.align_x = cu.align_y = 'CENTER'; cu.resolution_u = 2; o = bpy.data.objects.new("t", cu); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.update()
        me = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); v = [(x + q.co.x, y, z + q.co.y) for q in me.vertices]; f = [tuple(q.vertices) for q in me.polygons]; bpy.data.objects.remove(o); obj("label", v, f, "plastic", col, g, fix=False, smooth=False)
    # Trägerplatte: Carbon steht rundum 2 mm über die mattschwarze Front hinaus, Aussparung zum Griff bei y 40 bis 52
    E = [P(*q) for q in ((50, 0), (76, 0), (80, 1.5), (91, 6), (92, 14), (90, 24), (89, 36), (87, 39.5), (82, 40.5), (80, 46), (82, 51.5), (88, 53), (89, 60), (84, 62), (50, 62))]
    O = E[1:-1]
    for _ in range(2): O = [O[0]] + [(a[0] * t + b[0] * (1 - t), a[1] * t + b[1] * (1 - t)) for a, b in zip(O, O[1:]) for t in (.78, .22)] + [O[-1]]
    O = np.array(mir(O)); slab("carbon", O, -.008, .010, "carbon", BLACK, .0022); slab("front", O * (.984, .980), -.012, -.006, "rubber", MB, .0015)
    for s in (-1, 1): slab("silver", smooth_outline([(s * x, z) for x, z in (P(71.5, 56), P(77, 47), P(80, 52.5), P(86.5, 54.5), P(87.3, 59), P(83.5, 61), P(72, 61))][::s]), -.0132, -.010, "carbon", SILVER, .001)
    # Anzeige im schwarzen Rahmen mit vier Schrauben: Rahmen x 28 bis 71, y 2 bis 31, Fläche x 32 bis 67, y 6 bis 25
    for x0, x1, y0, y1 in ((28.5, 71.5, 1.6, 6), (28.5, 71.5, 25, 31), (28.5, 32.5, 5.6, 25.4), (67.5, 71.5, 5.6, 25.4)): (a, c), (b, d) = P(x0, y0), P(x1, y1); box("frame", ((a + b) / 2, -.0150, (c + d) / 2), ((b - a) / 2, .0040, (c - d) / 2), "plastic", MB, group=g, bevel=.0010)
    (a, c), (b, d) = P(32.3, 5.9), P(67.7, 25.1); obj("screen", [(a, -.0145, d), (b, -.0145, d), (b, -.0145, c), (a, -.0145, c)], [(0, 1, 2, 3)], "screen", (0, 0, 0), g, fix=False)
    for X in (30.2, 69.8):
        for Y in (15.8, 29): x, z = P(X, Y); disc((x, -.0188, z), .0026, .0012, (.45, .45, .47), "metal", 12, .8, "screw"); box("slot", (x, -.0201, z), (.0018, .0002, .0004), "plastic", MB, group=g, bevel=0)
    label(0, P(0, 28.2)[1], "VELOSITY", .0085, CORAL, -.01915)
    # Leuchten: 15 oben, je drei seitlich
    for q in range(21): X, Y = (33.2 + q * 2.4, 3.7) if q < 15 else (29.8 if q < 18 else 70.2, 6 + (q % 3) * 3); x, z = P(X, Y); disc((x, -.0186, z), .0030, .0028, (q / 32, 0, 0), "led", 14, .62, "led")
    # Druckknöpfe mit Fassung
    RED, GRN, WHT, BLU, YEL, ORG = (.62, .012, .012), (.01, .34, .05), (.72, .73, .74), (.01, .08, .55), (.78, .50, .01), (.85, .20, .01)
    def button(x, z, col, t, r=.0070, side=0): disc((x, -.0115, z), r + .0020, .0022, MB, "metal", 24, .9); disc((x, -.0132, z), r, .0052, col, "plastic", 28, .6); label(x + side * .0165, z if side else z - r - .0050, t)
    for X, Y, c, t, k in ((14, 9, GRN, "BOX", .0092), (21, 13, WHT, "N", .0070), (25, 22, RED, "ALARM", .0074), (28, 35, BLU, "FUNK", .0070), (28, 41, YEL, "GELB", .0070), (86, 9, RED, "STOP", .0092), (79, 13, WHT, "LICHT", .0070), (75, 22, ORG, "BOOST", .0074), (72, 35, BLU, "TRINK", .0070), (72, 41, YEL, "OK", .0070)): button(*P(X, Y), c, t, k, (0 if Y < 30 else -1 if X < 50 else 1))
    for X, Y in ((21, 7), (25, 17), (79, 7), (75, 17)): x, z = P(X, Y); disc((x, -.0115, z), .0026, .0026, (.9, .28, .02), "plastic", 14, .6)       # kleine Orange-Leuchten
    # Drehregler: Ring liegt auf der Platte, Knopf mit Kerben und Zeiger
    def rotary(X, Y, dia, ring, t, ang):
        x, z = P(X, Y); r = dia * .00165; k = len(ring); w = 60 // k; ri = r * (.70 if k > 1 else .80)
        for i, c in enumerate(ring): a = (np.arange(w + 1) + i * w) * 2 * math.pi / (w * k); n = w + 1; obj("ring", [(x + math.cos(b) * q, y, z + math.sin(b) * q) for y in (-.0140, -.0118) for q in (ri, r) for b in a], [(j, j + 1, n + j + 1, n + j) for j in range(w)] + [(n + j, n + j + 1, 3 * n + j + 1, 3 * n + j) for j in range(w)], "plastic", c, g)
        for q in range(12): b = q * math.pi / 6; R = np.array(Matrix.Rotation(b, 3, 'Y')); box("tick", np.array([x, -.01415, z]) + R @ np.array([0, 0, r * .92]), (.0004, .00015, r * .05), "plastic", MB if k == 1 and ring[0][0] > .3 else WHT, R, 0, group=g)       # Skala
        disc((x, -.0118, z), ri * .98, .0075, MB, "plastic", 36, .92); R = np.array(Matrix.Rotation(ang, 3, 'Y')); box("handle", np.array([x, -.0235, z]), (ri * .26, .0055, ri * .90), "plastic", (.02, .02, .022), R, .0018, group=g)       # Knebel
        box("arrow", np.array([x, -.0292, z]) + R @ np.array([0, 0, ri * .42]), (.0007, .0003, ri * .36), "plastic", WHT, R, 0, group=g); tip = [np.array([x, -.0294, z]) + R @ np.array(q) for q in ((-.0022, 0, ri * .55), (.0022, 0, ri * .55), (0, 0, ri * .86))]; obj("tip", tip, [(0, 1, 2)], "plastic", WHT, g, fix=False)
        label(x, z - r - .0036, t)
    rotary(41, 38, 17, [GRN, ORG, RED, WHT, BLU], "MOTOR", -.6); rotary(61, 38, 11, [BLU], "BREMSE", .5)
    rotary(36, 52, 10.5, [WHT], "DIFF", .3); rotary(51, 50, 10.5, [(.62, .47, .30)], "MISCH", -.4); rotary(67, 52, 10.5, [(.80, .16, .34)], "REIFEN", .8)
    for s in (-1, 1):
        S = np.array([s, 1, 1])
        # Griff: matt gummiert, außen gebogen, unten leicht nach innen, vorn eine Mulde für den Daumen
        G = np.array([(.1290, -.001, .0800), (.1400, -.004, .0760), (.1475, -.007, .0600), (.1470, -.008, .0350), (.1455, -.008, .0050), (.1465, -.008, -.0250), (.1465, -.007, -.0550), (.1400, -.005, -.0820), (.1240, -.001, -.0960), (.1080, .001, -.0920)]) * S; u = np.arange(64)
        rr = np.interp(u, [0, 6, 14, 22, 34, 46, 56, 63], [.0100, .0150, .0180, .0162, .0178, .0185, .0150, .0090]); tube("grip", G, rr, "rubber", (.014, .014, .015), 26, 1.05, 64, group=g)
        for q in range(7): z = -.010 - q * .0080; tube("rib", [(s * (.1455 + .0186 * math.cos(b)), -.008 - .0196 * math.sin(b), z) for b in np.linspace(-.2, 2.2, 14)], .0010, "rubber", (.02, .02, .021), 6, group=g)       # Griffrillen
        x, z = P(95, 15); disc((s * x, -.0225, z), .0074, .0030, MB, "metal", 24, .9); disc((s * x, -.0245, z), .0058, .0048, RED, "plastic", 24, .6)       # roter Knopf auf dem Griffkopf
        for (x, z), y, q, w in ((P(94.5, 10), -.0150, .0085, .0045), (P(82.5, 32.5), -.0085, .0100, .0034)):       # Daumenräder, senkrecht drehend
            prof = [(-w, q * .3), (-w, q * .93), (-w * .7, q), (w * .7, q), (w, q * .93), (w, q * .3)]; a = np.arange(60) * 2 * math.pi / 60; k = 1 - .08 * (np.arange(60) % 4 < 2); loft("thumb", [np.c_[np.full(60, s * x + d), y + np.cos(a) * h * k, z + np.sin(a) * h * k] for d, h in prof], "plastic", (.035, .035, .038), group=g)
            box("well", (s * x, -.0115, z), (w + .0022, .0014, q + .0015), "plastic", MB, group=g, bevel=.0010)
        # Schaltwippe: eigener Knoten hinter der Platte, ragt oben an der Schulter heraus
        Q = smooth_outline([(s * x, z) for x, z in ((.060, .015), (.095, -.008), (.122, -.016), (.128, .010), (.126, .060), (.134, .098), (.124, .116), (.106, .112), (.092, .070), (.060, .055))][::s]); n = len(Q); pg = "paddle_l" if s < 0 else "paddle_r"
        obj("paddle", [(x, y, z) for y in (.020, .024) for x, z in Q], [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], "carbon", SILVER, pg, bevel=.0012)
        glove(s, S)
    disc((0, .045, 0), .034, .034, (.05, .05, .055), "metal", 40, .9, "hub"); tube("column", [(0, .04, 0), (0, .22, 0)], .021, "carbon", BLACK, 18, group=g)


def glove(s, S):
    """Handschuh am Griff, im Lenkrad modelliert und dann ins Auto gestellt: Handrücken außen, Finger hinter dem Griff herum, Daumen vorn auf dem Griff."""
    g = "arm_l" if s < 0 else "arm_r"; first = len(PARTS.get(g, [])); GL, DARK = (.40, .40, .42), (.035, .035, .04)
    meta("hand", [((s * x, y, z), q) for x, y, z, q in ((.177, .004, .026, .0205), (.179, .008, .006, .0225), (.180, .004, -.014, .0225), (.177, -.010, -.030, .0235), (.181, -.028, -.034, .0245), (.185, -.044, -.037, .0245), (.187, -.060, -.040, .0235), (.171, -.014, .004, .0185), (.170, -.014, -.018, .0190))], "suit", GL, g, .0040)
    for k in range(4):
        z = .034 - k * .0195; q = (.0098, .0102, .0098, .0088)[k]; F = np.array([(.1800, -.002, z), (.1815, .016, z), (.1700, .034, z - .001), (.1480, .0405, z - .002), (.1250, .0390, z - .003), (.1050, .0350, z - .004)]) * S
        jr = np.interp(np.arange(30), [0, 6, 10, 14, 18, 22, 27, 29], np.array([.95, 1.06, .97, 1.06, .95, 1.02, .88, .45]) * q); L = [tube("finger", F, jr, "suit", GL, 18, 1, 30, group=g), tube("seam", F[1:5] + np.array([0, 0, q * .98]), .0007, "suit", DARK, 6, 1, 22, group=g)]
        box("pad", (s * .1895, .009, z), (.0022, .0085, .0068), "rubber", CORAL, bevel=.0018, group=g)       # Knöchelpolster
        if k == 0:       # Zeigefinger zieht die Schaltwippe
            for o in L: w = o.vertex_groups.new(name="finger" + g[3:]); [w.add([v.index], min(max((v.co.y - .012) / .012, 0.), 1.), 'REPLACE') for v in o.data.vertices]
    T = np.array([(.1760, -.022, -.018), (.1700, -.0300, .002), (.1600, -.0335, .018), (.1510, -.0325, .031), (.1455, -.0300, .042)]) * S; tr = np.interp(np.arange(26), [0, 7, 13, 18, 23, 25], [.0135, .0128, .0112, .0116, .0096, .0050]); tube("thumbf", T, tr, "suit", GL, 20, .92, 26, group=g)
    M = Matrix.Translation(STEER) @ Matrix.Rotation(math.radians(-TILT), 4, 'X')
    for o in PARTS[g][first:]: o.data.transform(M)


def sleeves():
    """Ärmel aus einem Stück von der Schulter bis zum Handgelenk, darüber die Stulpe des Handschuhs."""
    for s, g in ((-1, "arm_l"), (1, "arm_r")):
        S = np.array([s, 1, 1]); A, E, W = SHOULDER * S, ELBOW * S, WRIST * S; u = (E - A) / np.linalg.norm(E - A); f = (W - E) / np.linalg.norm(W - E)
        t = np.linspace(0, 1, 9)[:, None]; bend = (1 - t) ** 2 * (E - u * .075) + 2 * t * (1 - t) * (E + (f - u) * -.004) + t ** 2 * (E + f * .075)       # runder Ellbogen
        P = np.concatenate([[A - u * .03, A + u * .06, A + u * .13], bend, [E + f * .14, E + f * .20, E + f * .235, W - f * .040]]); n = 110; q = np.linspace(0, 1, n)
        R = np.interp(q, [0, .12, .30, .44, .52, .62, .76, .90, 1], [.062, .060, .053, .049, .050, .0495, .043, .0325, .0265]); i = np.arange(n)
        R = R + .0022 * np.sin(i * .62 + 1.6 * np.sin(i * .23)) * np.interp(q, [0, .25, .42, .55, .75, .9], [.4, .8, 1.3, 1.3, .7, 0]); o = tube("sleeve", P, R, "suit", NAVY, 40, .94, n, group=g)
        c = np.array([v.co for v in o.data.vertices]); fold = .0016 * np.sin(c[:, 1] * 150 + c[:, 2] * 95 + 2 * np.sin(c[:, 0] * 70)) * np.interp(np.linalg.norm(c - E, axis=1), [.03, .16], [1, .25]); nor = np.array([v.normal for v in o.data.vertices])
        o.data.vertices.foreach_set("co", (c + nor * fold[:, None]).ravel())
        at = lambda d: W - f * d
        tube("cuff", [at(d) for d in (-.020, -.004, .016, .045, .070, .092)], np.interp(np.arange(30), [0, 5, 10, 17, 24, 29], [.0225, .0275, .0300, .0350, .0400, .0418]), "suit", CORAL, 40, .92, 30, group=g, cap=(False, True))
        x = np.cross(f, [0, 0, 1.]); x /= np.linalg.norm(x); y = np.cross(x, f)
        ring = lambda d, r, h, c: tube("hem", [at(d) + (math.cos(b) * x + .92 * math.sin(b) * y) * r for b in np.linspace(0, 2 * math.pi, 41)], h, "suit", c, 6, group=g, cap=(False, False))
        ring(.0915, .0420, .0011, WHITE)
        tube("strap", [at(.022) + (math.cos(b) * x + .92 * math.sin(b) * y) * .0320 for b in np.linspace(.35, 2.6, 24)], .0075, "rubber", BLACK, 12, .30, group=g)


def driver():
    # Helm um (0, -0.14, 0.80): Schale, Visier, Dichtung, Spoiler
    g = "helmet"; c = np.array([0, -.15, .795]); nu, nv = 72, 48
    def surf(u, v, k=1.0):       # u um die Hochachse (0 = vorn), v von oben (0) nach unten
        fr = math.cos(u); r = math.sin(v); z = math.cos(v); x = .122 * r * math.sin(u) * (1 - .10 * max(-z, 0) ** 1.5); y = .150 * r * fr; y += .022 * max(fr, 0) ** 2 * math.exp(-((z + .45) / .28) ** 2); y -= .010 * max(-fr, 0) * max(z, 0)
        return c + np.array([x, y, .142 * z * (1.0 if z > 0 else .92)]) * k
    vm = 2.42; V = [surf(2 * math.pi * j / nu, vm * i / nv) for i in range(nv + 1) for j in range(nu)]; F = [(i * nu + j, (i + 1) * nu + j, (i + 1) * nu + (j + 1) % nu, i * nu + (j + 1) % nu) for i in range(nv) for j in range(nu)]
    obj("shell", V, F, "helmet", WHITE, g, sharp=180); um, a, b = 1.42, 1.18, 1.72; n, m = 60, 22
    V = [surf(-um + 2 * um * j / n, a + (b - a) * i / m + .10 * (abs(-1 + 2 * j / n)) ** 3 * (1 - 2 * i / m) * .5, 1.018) for i in range(m + 1) for j in range(n + 1)]; F = [(i * (n + 1) + j, (i + 1) * (n + 1) + j, (i + 1) * (n + 1) + j + 1, i * (n + 1) + j + 1) for i in range(m) for j in range(n)]
    obj("visor", V, F, "visor", (.02, .02, .025), g, sharp=180); L = [V[j] for j in range(n + 1)] + [V[i * (n + 1) + n] for i in range(m + 1)] + [V[m * (n + 1) + j] for j in range(n, -1, -1)] + [V[i * (n + 1)] for i in range(m, -1, -1)]
    P = np.array(L); P = P[np.r_[True, np.linalg.norm(np.diff(P, axis=0), axis=1) > 1e-4]]; tube("seal", P, .0042, "rubber", BLACK, 8, group=g, cap=(False, False))
    for s in (-1, 1):
        lathe("pivot", [(0, .001), (0, .017), (-.004, .020), (-.012, .021)], (s * .1285, -.135, .80), s, "metal", GREY, 28, group=g); box("vent", (s * .045, -.035, .925), (.016, .022, .005), "carbon", rot=np.array(Matrix.Rotation(-.55, 3, 'X')), bevel=.004, group=g)
    plate_ = [surf(math.pi + t, 1.05, 1.0) for t in np.linspace(-.8, .8, 20)]; tube("spoiler", plate_, .010, "helmet", CORAL, 10, .5, group=g)
    tube("collar", [(0, -.16, .60), (0, -.155, .675)], .085, "suit", BLACK, 32, 1.05, group=g)
    for s in (-1, 1):
        meta("shoulder", [((s * .05, -.24, .55), .10), ((s * .13, -.24, .545), .085), ((s * .19, -.21, .52), .07)], "suit", NAVY, "body", .02)
    sleeves()


HUB = {"wheel_fl": (-.80, 1.75), "wheel_fr": (.80, 1.75), "wheel_rl": (-.755, -1.75), "wheel_rr": (.755, -1.75)}


def wheels():
    for g, (x, y) in HUB.items():
        s = 1 if x > 0 else -1; w = .305 if y > 0 else .405; c = (x, y, .36); h = w / 2
        T = [(-h + .012, .232), (-h - .004, .245), (-h - .012, .27), (-h - .014, .30), (-h - .006, .325), (-h + .012, .343), (-h + .032, .354), (-h * .5, .3595), (0, .3605), (h * .5, .3595), (h - .032, .354), (h - .012, .343), (h + .006, .325), (h + .014, .30), (h + .012, .27), (h + .004, .245), (h - .012, .232)]
        lathe("tyre", T, c, s, "tyre", BLACK, 96, group=g, sharp=60)
        lathe("rim", [(h - .012, .232), (h - .004, .236), (h - .002, .229), (h - .012, .222), (h - .030, .214)], c, s, "metal", (.05, .05, .055), 96, group=g)
        lathe("cover", [(h - .030, .214), (h - .022, .19), (h - .012, .12), (h - .014, .07), (h - .030, .052)], c, s, "paint", NAVY, 72, group=g, sharp=60)
        for q in range(10):      # Schlitze der Radkappe
            a = q * math.pi / 5; R = np.array(Matrix.Rotation(a, 3, 'X')); box("slot", np.array(c) + R @ np.array([s * (h - .0165), .165, 0]), (.004, .036, .0075), "carbon", BLACK, R, bevel=.003, group=g)
        lathe("nut", [(h - .035, .052), (h - .035, .034), (h - .008, .031), (h - .004, .026), (h - .010, .016), (h - .010, .0005)], c, s, "metal", (.55, .06, .04), 24, group=g); lathe("inner", [(-h + .012, .232), (-h + .03, .20), (-h + .035, .17)], c, s, "metal", (.05, .05, .055), 72, group=g)


def rig():
    """Knochen für beide Arme: Oberarm, Unterarm, Drehung des Unterarms, Hand, Zeigefinger. Gewichte aus der Lage am Arm."""
    ar = bpy.data.objects.new("arms", bpy.data.armatures.new("arms")); bpy.context.scene.collection.objects.link(ar); bpy.context.view_layer.objects.active = ar; bpy.ops.object.mode_set(mode='EDIT'); M = Matrix.Translation(STEER) @ Matrix.Rotation(math.radians(-TILT), 4, 'X')
    for s, k in ((-1, "_l"), (1, "_r")):
        S = np.array([s, 1, 1]); A, E, W = SHOULDER * S, ELBOW * S, WRIST * S; mid = W + (E - W) * .45; tip = M @ Vector((s * .172, 0, -.004)); fi = M @ Vector((s * .1815, .016, .034))
        for n, a, b, p in (("upper", A, E, None), ("fore", E, mid, "upper"), ("twist", mid, W, "fore"), ("hand", W, tip, "fore"), ("finger", fi, fi + Vector((0, .02, 0)), "hand")): e = ar.data.edit_bones.new(n + k); e.head = a; e.tail = b; e.parent = ar.data.edit_bones[p + k] if p else None
    bpy.ops.object.mode_set(mode='OBJECT'); st = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
    for s, k in ((-1, "_l"), (1, "_r")):
        S = np.array([s, 1, 1]); A, E, W = SHOULDER * S, ELBOW * S, WRIST * S; u = (E - A) / np.linalg.norm(E - A); f = (W - E) / np.linalg.norm(W - E); b = (u + f) / np.linalg.norm(u + f)
        o = bpy.data.objects["arm" + k]; o.data.transform(Matrix.Translation(-Vector(SHIFT))); c = np.array([v.co for v in o.data.vertices]); fg = o.vertex_groups.get("finger" + k); fi = fg.index if fg else -1; F = np.array([next((g.weight for g in v.groups if g.group == fi), 0.) for v in o.data.vertices])
        d = (W - c) @ f; up = 1 - st(-.045, .045, (c - E) @ b); hand = 1 - st(-.004, .050, d); tw = (1 - st(.055, .200, d)) * (1 - hand); o.vertex_groups.clear()
        for n, w in (("upper", up), ("fore", (1 - up) * np.clip(1 - tw - hand, 0, 1)), ("twist", (1 - up) * tw), ("hand", (1 - up) * hand * (1 - F)), ("finger", (1 - up) * hand * F)):
            g = o.vertex_groups.new(name=n + k)
            for i in np.nonzero(w > .002)[0]: g.add([int(i)], float(w[i]), 'REPLACE')
        o.data.transform(Matrix.Translation(SHIFT)); o.parent = ar; o.modifiers.new("a", 'ARMATURE').object = ar
    ar.data.transform(Matrix.Translation(SHIFT))


def finish(ratio, path):
    """Modifikatoren anwenden, Gruppen verbinden, Verdeckung rechnen, exportieren."""
    dg = bpy.context.evaluated_depsgraph_get(); new = {}
    for g, L in PARTS.items():
        if g == "tmp": continue
        new[g] = []
        for o in L:
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg); n = len(me.vertices); a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.tile((*o["col"], 1), n).astype('f'))
            uv = me.uv_layers.new(name="UVMap"); uv.data.foreach_set("uv", np.tile((o.get("u", 0.0), 0.0), len(me.loops)).astype('f')); q = bpy.data.objects.new(o.name, me); bpy.context.scene.collection.objects.link(q); new[g].append(q)
    for L in PARTS.values():
        for o in L: bpy.data.objects.remove(o)
    ob = {}
    for g, L in new.items():
        with bpy.context.temp_override(active_object=L[0], selected_editable_objects=L, selected_objects=L): bpy.ops.object.join()
        ob[g] = L[0]; L[0].name = g; L[0].data.name = g
    for o in ob.values():        # Netz verfeinert behalten oder reduzieren, Normalen vom feinen Netz übernehmen
        tr = o.modifiers.new("t", 'TRIANGULATE'); tr.keep_custom_normals = True
        if ratio < 1:
            hi = o.copy(); hi.data = o.data.copy(); bpy.context.scene.collection.objects.link(hi); hi.modifiers.clear(); hi.hide_render = True; hi["hi"] = 1
            d = o.modifiers.new("d", 'DECIMATE'); d.ratio = ratio * (1.5 if o.name in ("steer", "helmet", "paddle_l", "paddle_r") else 1.0); m = o.modifiers.new("n", 'DATA_TRANSFER'); m.object = hi; m.use_loop_data = True; m.data_types_loops = {'CUSTOM_NORMAL'}; m.loop_mapping = 'POLYINTERP_NEAREST'
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); fin = {g: bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg) for g, o in ob.items()}
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    V, F = [], []
    for g in ("arm_l", "arm_r", "helmet"):
        if g in fin: fin[g].transform(Matrix.Translation(SHIFT))
    for g, me in fin.items():
        k = len(V); off = Vector(STEER) + Vector(SHIFT) if g == "steer" or g in HINGE else Vector((0, 0, 0)); V += [v.co + off for v in me.vertices]; F += [[a + k for a in p.vertices] for p in me.polygons]
    F += [[len(V), len(V) + 1, len(V) + 2, len(V) + 3]]; V += [Vector(p) for p in ((-9, -9, 0), (9, -9, 0), (9, 9, 0), (-9, 9, 0))]; bvh = BVHTree.FromPolygons(V, F); G = np.random.default_rng(1).normal(size=(48, 3)); G /= np.linalg.norm(G, axis=1)[:, None]; tot = {}
    for g, me in fin.items():
        off = Vector(STEER) + Vector(SHIFT) if g == "steer" or g in HINGE else Vector((0, 0, 0)); a = me.color_attributes["Col"]; me.color_attributes.active_color = a
        for v in me.vertices:
            n = v.normal; p = v.co + off + n * .006; hit = 0.
            for r in G: h = bvh.ray_cast(p, (Vector(r) + n * 1.02).normalized(), .9)[3]; hit += 1 if h is None else (h / .9) ** .6
            c = a.data[v.index].color; a.data[v.index].color = (c[0], c[1], c[2], max(hit / len(G), .30 if g.startswith("arm") else 0.))       # Arme bewegen sich, ihre Verdeckung bleibt milder
        org = {"steer": Vector(STEER) + Vector(SHIFT), "arm_l": (0, 0, 0), "arm_r": (0, 0, 0), "helmet": (0, 0, 0), "body": (0, 0, 0), **HINGE}.get(g) or ((*HUB[g], .36) if g in HUB else (0, 0, 0)); o = bpy.data.objects.new(g, me)
        if g in HUB or g in HINGE: me.transform(Matrix.Translation(-Vector(org)))
        o.location = org; bpy.context.scene.collection.objects.link(o); tot[g] = len(me.polygons)
        if g == "steer": o.rotation_euler = (math.radians(-TILT), 0, 0)
    for g in HINGE: bpy.data.objects[g].parent = bpy.data.objects["steer"]
    rig()
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, path), use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False)
    print("AUTO", path, sum(tot.values()), tot)


def mesh():
    for ratio, path in ((1.0, "car.glb"), (.21, "car_quest.glb")):
        bpy.ops.wm.read_factory_settings(use_empty=True); PARTS.clear(); chassis(); sides(); wings(); halo(); steering(); driver(); wheels(); finish(ratio, path)


# ------------------------------------------------------------- Lackierung
def paintwork():
    """livery.png: oben rechte Seite, Mitte linke Seite, unten Draufsicht. y -3.1..3.1 m, 660 Pixel je Meter.
    livery_n.png: Normalmap (RG), Schmutz (B), Fugen (A)."""
    W, H, PX = 4096, 4096, 4096 / 6.2
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; lin = lambda c: c
    def em(c):
        m = bpy.data.materials.new("e"); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); e = nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value = (*c, 1); o = nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(e.outputs[0], o.inputs[0]); return m
    lay = [0]
    def poly(view, pts, col):
        lay[0] += 1; P = [(*place(view, a, b), .0005 * lay[0]) for a, b in pts]; me = bpy.data.meshes.new("p"); me.from_pydata(P, [], [tuple(range(len(P)))]); me.materials.append(em(col)); sc.collection.objects.link(bpy.data.objects.new("p", me))
    OFF = {"r": 6.2 * .8, "l": 6.2 * .6, "t": 6.2 * .2}        # Unterkante des Streifens in Metern
    def place(view, a, b): return (a + 3.1, OFF[view] + (b if view != "t" else b + 1.2))
    def text(view, a, b, s, size, col, shear=.2, rot=0., bold=.02):
        lay[0] += 1; cu = bpy.data.curves.new("t", 'FONT'); cu.body = s; cu.size = size; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'; cu.shear = shear; cu.materials.append(em(col)); fl = -1 if view == "l" else 1
        for k in range(12):
            t = k * math.pi / 6; o = bpy.data.objects.new("t", cu); x, y = place(view, a, b); o.location = (x + bold * size * math.cos(t), y + bold * size * math.sin(t), .0005 * lay[0]); o.rotation_euler[2] = rot; o.scale = (fl, 1, 1); sc.collection.objects.link(o)
    for v in ("r", "l"):
        poly(v, [(-3.1, 0), (3.1, 0), (3.1, 1.2), (-3.1, 1.2)], NAVY)
        poly(v, [(3.1, .20), (3.1, .36), (2.2, .36), (1.0, .43), (.42, .47), (-.4, .30), (-1.9, .16), (-1.9, .10), (-.3, .20), (.5, .33), (1.2, .30), (2.3, .245)], CORAL)
        poly(v, [(2.3, .235), (1.2, .288), (.5, .316), (-.3, .186), (-1.9, .088), (-1.9, .076), (-.3, .170), (.5, .302), (1.2, .276), (2.3, .225)], WHITE)
        poly(v, [(-.6, 1.1), (-1.35, 1.1), (-2.7, .74), (-2.7, .60), (-1.9, .70), (-1.2, .82)], CORAL); poly(v, [(-1.2, .805), (-1.9, .685), (-2.7, .585), (-2.7, .565), (-1.9, .665), (-1.2, .785), (-.6, 1.05), (-.6, 1.07)], WHITE)
        text(v, -.18, .475, "NIMBORA", .165, WHITE, .15); text(v, -1.05, .43, "KORVYX", .085, WHITE); text(v, 1.72, .455, "VOLTARQ", .085, WHITE); text(v, -1.72, .765, "07", .17, WHITE, .2); text(v, -2.40, .70, "VELOSITY", .078, WHITE); text(v, .42, .375, "ZYNTRIQ", .05, (.02, .55, .45), 0); text(v, 2.68, .16, "PULZENT", .072, WHITE); text(v, -.70, .56, "aerylon", .05, WHITE, 0)
    poly("t", [(-3.1, -1.2), (3.1, -1.2), (3.1, 1.2), (-3.1, 1.2)], NAVY)
    for s in (-1, 1):
        poly("t", [(3.1, 0), (3.1, s * .13), (2.4, s * .105), (1.5, s * .055), (.85, 0)][::s], CORAL); poly("t", [(3.1, s * .145), (2.4, s * .12), (1.5, s * .07), (.80, s * .012), (.78, 0), (.85, 0), (1.5, s * .055), (2.4, s * .105), (3.1, s * .13)][::s], WHITE)
        poly("t", [(-.62, 0), (-.62, s * .12), (-1.3, s * .075), (-2.45, s * .02), (-2.45, 0)][::s], CORAL); text("t", .02, s * .56, "PULZENT", .11, WHITE, .2)
        poly("t", [(-2.62, 0), (-2.62, s * .49), (-2.44, s * .49), (-2.44, 0)][::s], CORAL); poly("t", [(2.70, s * .1), (2.70, s * .97), (2.40, s * .97), (2.40, s * .1)][::s], CORAL)
    text("t", 1.95, 0, "07", .15, WHITE, .15, -math.pi / 2); text("t", -2.27, 0, "VELOSITY", .13, WHITE, .2, math.pi / 2); 
    cd = bpy.data.cameras.new("c"); cd.type = 'ORTHO'; cd.ortho_scale = 6.2; c = bpy.data.objects.new("c", cd); c.location = (3.1, 3.1, 10); sc.collection.objects.link(c); sc.camera = c; sc.render.engine = 'CYCLES'; sc.cycles.samples = 12; sc.view_settings.view_transform = 'Standard'
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = W, H, 100; sc.render.image_settings.file_format = 'PNG'; sc.render.filepath = os.path.join(OUT, "livery.png"); bpy.ops.render.render(write_still=True)
    # Fugen und Schrauben als Höhenbild
    hgt = np.zeros((H, W), 'f'); gap = np.zeros((H, W), 'f'); 
    def seg(p, q, w=.0028, depth=1., bolts=0.):
        (x0, y0), (x1, y1) = np.array(p) * PX, np.array(q) * PX; r = 14; a, b = int(min(y0, y1)) - r, int(max(y0, y1)) + r; e, f = int(min(x0, x1)) - r, int(max(x0, x1)) + r; a, e = max(a, 0), max(e, 0); yy, xx = np.mgrid[a:min(b, H), e:min(f, W)]; d = np.array([x1 - x0, y1 - y0]); L = np.hypot(*d); d /= L
        t = np.clip((xx - x0) * d[0] + (yy - y0) * d[1], 0, L); dist = np.hypot(xx - x0 - t * d[0], yy - y0 - t * d[1]); g = np.exp(-(dist / (w * PX)) ** 2) * depth; sl = np.s_[a:min(b, H), e:min(f, W)]; hgt[sl] = np.minimum(hgt[sl], -g); gap[sl] = np.maximum(gap[sl], g)
        if bolts:
            for u in np.arange(bolts * PX / 2, L, bolts * PX):
                for sg in (-1, 1): bolt(x0 + d[0] * u - d[1] * sg * .016 * PX, y0 + d[1] * u + d[0] * sg * .016 * PX)
    def bolt(cx, cy, r=.0052):
        k = int(9); a, e = int(cy) - k, int(cx) - k
        if a < 0 or e < 0 or a + 2 * k > H or e + 2 * k > W: return
        yy, xx = np.mgrid[a:a + 2 * k, e:e + 2 * k]; d = np.hypot(xx - cx, yy - cy) / (r * PX); sl = np.s_[a:a + 2 * k, e:e + 2 * k]; hgt[sl] += .5 * np.clip(1.2 - d, 0, .4) - .8 * np.exp(-((d - 1.35) / .25) ** 2) - .7 * (d < .4); gap[sl] = np.maximum(gap[sl], .8 * np.exp(-((d - 1.35) / .3) ** 2) + .7 * (d < .4))
    def pl(view, pts, **k):
        P = [place(view, a, b) for a, b in pts]
        for a, b in zip(P, P[1:]): seg(a, b, **k)
    for v in ("r", "l"):
        for x in (2.55, .98, -.62): pl(v, [(x, .1), (x, 1.1)], bolts=.09)
        pl(v, [(2.55, .30), (.98, .36)]); pl(v, [(.3, .56), (-.3, .575), (-1.0, .5), (-1.7, .36)], bolts=.16); pl(v, [(-.35, .1), (-.42, .57)]); pl(v, [(-1.12, .1), (-1.05, .62), (-.95, .95)], bolts=.1); pl(v, [(-1.05, .60), (-2.3, .47)], bolts=.14); pl(v, [(1.55, .42), (1.25, .43), (1.25, .53), (1.55, .52), (1.55, .42)], bolts=.1)
        for q in range(9): pl(v, [(-1.18 - q * .062, .535 - q * .012), (-1.23 - q * .062, .635 - q * .012)], w=.007, depth=1.6)       # Kühlschlitze
        for q in range(6): pl(v, [(.12 - q * .05, .20), (.09 - q * .05, .27)], w=.006, depth=1.3)
    for x in (2.55, .98, -.62, -1.12): pl("t", [(x, -1.0), (x, 1.0)], bolts=.09)
    for s in (-1, 1):
        pl("t", [(2.55, s * .09), (.98, s * .16)], bolts=.2); pl("t", [(.3, s * .42), (-.35, s * .38), (-1.1, s * .25)], bolts=.12); pl("t", [(1.62, s * .10), (1.36, s * .10), (1.36, -s * .10)], bolts=.09); pl("t", [(-1.12, s * .16), (-2.3, s * .06)], bolts=.12)
        for q in range(10): pl("t", [(-.35 - q * .055, s * .47), (-.39 - q * .055, s * .66)], w=.008, depth=1.7)
    pl("t", [(1.62, -.1), (1.62, .1)], bolts=.09)
    gy, gx = np.gradient(hgt); s = 2.2; nx, ny = -gx * s, -gy * s; q = 1 / np.sqrt(nx**2 + ny**2 + 1)
    def noise(f, seed):      # kachelndes Rauschen über Fourier
        g = np.random.default_rng(seed).normal(size=(1024, 1024)); fr = np.hypot(*np.meshgrid(np.fft.fftfreq(1024), np.fft.fftfreq(1024))) * 1024; g = np.fft.ifft2(np.fft.fft2(g) * np.exp(-(np.log((fr + 1e-3) / f)) ** 2)).real; return np.tile(g / g.std(), (4, 4))
    dirt = np.clip(.35 + .22 * noise(6, 1) + .16 * noise(40, 2), 0, 1); sp = noise(170, 3); dirt = np.maximum(dirt, (sp > 2.6) * .95)      # Schmutz, Gummispritzer
    ll = np.random.default_rng(5)
    for _ in range(900): x, y = ll.uniform(0, W - 120), ll.uniform(4, H - 5); L = int(ll.uniform(20, 110)); a = ll.normal(0, .12); xs = np.arange(L); ys = np.clip((y + xs * a).astype(int), 0, H - 1); dirt[ys, (x + xs).astype(int)] = np.maximum(dirt[ys, (x + xs).astype(int)], ll.uniform(.5, .9))
    im = np.dstack([nx * q * .5 + .5, ny * q * .5 + .5, dirt, np.clip(gap, .02, 1)]).astype('f'); png("livery_n", im[::-1]); print("LACK FERTIG")


if __name__ == "__main__":       # build_gt3.py und build_f2.py benutzen nur die Funktionen
    if "--paint" not in sys.argv: mesh()
    if "--mesh" not in sys.argv: paintwork()
