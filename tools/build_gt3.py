"""GT3-Auto (Adler Motorsport): Netz für PC (gt3.glb) und Quest (gt3_quest.glb). Benutzt Bausteine und Fahrer aus build_car.py.
Aufruf (Projektordner): blender -b --factory-startup --python tools/build_gt3.py   oder   python tools/build_gt3.py [-- --schnell | --fein]  (nur Quest- oder nur PC-Stufe)
x rechts, y vorn, z oben, Ursprung am Boden in der Mitte des Radstands (2,70 m). Der Fahrer sitzt links.
Die Außenhaut ist ein Gitter aus Querschnitten (hull), Öffnungen schneidet cut() sauber hinein. Dach, Scheiben und Säulen sind Flächen zwischen gemeinsamen Kanten (cabin).
Umbauten sind eigene Knoten: <teil>_neu und <teil>_alt, siehe "umbau" in data/wagen/gt3.json.
"""
import math, os, sys
import bpy, bmesh
import numpy as np
from mathutils.geometry import barycentric_transform
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_car as bc
from build_car import NAVY, CORAL, WHITE, BLACK, GREY, SILVER, PARTS, box, body, curve, lathe, lathe_y, loft, meta_ball, obj, plate, smooth_outline, wing

AXLE, RAD, TRACK = 1.35, .345, .82
HUB = {"wheel_fl": (-TRACK, AXLE, RAD), "wheel_fr": (TRACK, AXLE, RAD), "wheel_rl": (-TRACK, -AXLE, RAD), "wheel_rr": (TRACK, -AXLE, RAD)}
SEAT = -.36
bc.SHIFT = (SEAT, -.31, .215)       # Lenkrad, Arme, Helm: Augen danach bei (-.36, -.45, 1.015)
HOME = np.array(bc.STEER) + bc.SHIFT
rot = lambda a, ax: np.array(Matrix.Rotation(a, 3, ax))
DARK, MATT, RED = (.018, .018, .020), (.030, .031, .034), (.62, .012, .012)
CAGE, ALU = (.30, .31, .33), (.42, .43, .45)


def tube(name, P, r, mat, col=BLACK, m=16, flat=1., steps=None, **k):
    """Wie build_car.tube, Radien dürfen gröber angegeben sein als der Weg"""
    n = steps or len(P); r = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(r)), r) if np.ndim(r) else r; return bc.tube(name, P, r, mat, col, m, flat, steps, **k)


# ------------------------------------------------------------- Außenhaut
#         y      unten x, z    größte Breite x, z   Schulter x, z
SIDE = np.array([(-2.12, .88, .22, .940, .58, .790, .915), (-1.75, .945, .16, .988, .56, .835, .925), (-1.35, .96, .14, 1.000, .54, .845, .925), (-.80, .94, .13, .962, .50, .822, .898), (-.30, .925, .13, .935, .48, .808, .872), (.35, .925, .13, .935, .47, .803, .855),
                 (.75, .935, .13, .955, .48, .812, .842), (1.05, .95, .14, .988, .50, .828, .846), (1.35, .96, .14, .998, .50, .835, .842), (1.62, .95, .14, .984, .47, .822, .800), (1.86, .90, .14, .950, .43, .790, .720), (2.05, .80, .15, .875, .39, .735, .640)])
#        s (Mitte)  Kante x, z   Mitte z
TOP = np.array([(-2.22, .58, .962, .985), (-1.72, .66, .945, .975), (-1.0, .715, .925, .95), (-.3, .738, .900, .93), (.68, .735, .880, .905), (1.0, .575, .838, .872), (1.35, .50, .790, .828), (1.7, .475, .738, .770), (2.1, .445, .672, .690), (2.33, .42, .628, .628)])
BOW = np.array([(-2.22, -.10), (-1.72, -.02), (-.6, .05), (0, .20), (.68, .33), (1.0, .22), (1.5, .15), (2.0, .19), (2.33, .28)])
COWL, REAR, J3 = .68, -1.72, 36
col_ = lambda T, i, y: float(curve(T[:, 0], T[:, i], np.array([y]))[0])


def section(s):
    """Halber Querschnitt der Station s: von unten außen über die Schulter zur Mitte, 49 Punkte. Die Station ist in der Draufsicht gebogen."""
    b = col_(BOW, 1, s); y = s - b; w0, z0, w1, z1, w2, z2 = [col_(SIDE, i, y) for i in range(1, 7)]; w3, z3, z4 = [col_(TOP, i, s) for i in range(1, 4)]
    P = np.array([(w0, z0), (w1, z1), (w2 + (w1 - w2) * .76, z1 + (z2 - z1) * .80), (w2, z2), (w3, z3), (0, z4)]); t = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]
    q = np.concatenate([np.linspace(t[i], t[i + 1], n, endpoint=False) for i, n in enumerate((12, 8, 6, 10, 12))] + [[t[-1]]]); x, z = curve(t, P[:, 0], q), curve(t, P[:, 1], q)
    dome = np.clip((s - .72) / .35, 0, 1) * np.clip((2.25 - s) / .5, 0, 1); z = z + .020 * dome * np.exp(-(x / .27) ** 6) * (np.arange(49) > J3)       # Hutze über dem Motor
    x = x - .030 * np.exp(-((z - .36) / .10) ** 2) * np.exp(-((y + .05) / .55) ** 4) * (np.arange(49) < 14)       # eingezogene Tür
    return np.c_[x, s - b * np.minimum(x / .735, 1) ** 2, z]


def both(h): return np.r_[h, (h * [-1, 1, 1])[:-1][::-1]]


def fix_out(o, up=True):
    """Netz zusammenhängend ausrichten, oberste Fläche zeigt nach oben"""
    P = o.data.polygons; q = max(P, key=lambda p: p.center.z)
    if (q.normal.z > 0) != up: o.data.flip_normals()
    return o


def hull():
    front = np.linspace(2.33, COWL, 74); mid = np.linspace(COWL, REAR, 78); back = np.linspace(REAR, -2.22, 22); V, F = [], []
    def grid(R):
        k = sum(map(len, V)); m = len(R[0]); V.extend(R); F.extend((k + i * m + j, k + (i + 1) * m + j, k + (i + 1) * m + j + 1, k + i * m + j + 1) for i in range(len(R) - 1) for j in range(m - 1))
    A = [both(section(s)) for s in front]; Z = [both(section(s)) for s in back]; grid(A); grid(Z)
    M = [section(s)[:J3 + 1] for s in mid]; grid(M); grid([r * [-1, 1, 1] for r in M])
    # Gewölbte Bug- und Heckfläche
    def cap(ring, sg, B, lean, zc, fs):
        L = [ring]; w = np.abs(ring[:, 0]).max(); y0 = ring[:, 1].max() if sg > 0 else ring[:, 1].min(); b = np.abs(ring[:, 1] - y0).max()
        for f in fs: x = ring[:, 0] * f; z = zc + (ring[:, 2] - zc) * f; L.append(np.c_[x, y0 - sg * b * np.minimum(np.abs(x) / .735, 1) ** 2 + sg * B * math.sqrt(1 - f ** 5) - sg * lean * (z - zc) * (1 - f ** 5), z])
        grid(L); k = sum(map(len, V)); m = len(ring); F.append(tuple(range(k - m, k)))
        L2 = [r[[0, -1]] for r in L]; grid(L2)       # unterer Rand zwischen den beiden Enden
    fs = (.992, .975, .95, .91, .85, .77, .67, .55, .42, .28, .14, .03); cap(A[0], 1, .085, .16, .40, fs); cap(Z[-1], -1, .035, .10, .58, fs)
    o = obj("hull", np.concatenate(V), F, "paint", NAVY, sharp=48); return fix_out(o)


def inside(P, a, b):
    P = np.asarray(P); q = np.roll(P, -1, 0); return bool(np.all((q[:, 0] - P[:, 0]) * (b - P[:, 1]) - (q[:, 1] - P[:, 1]) * (a - P[:, 0]) > 0))


VIEW = {"r": (0, 1, (1, 2)), "l": (0, -1, (1, 2)), "v": (1, 1, (0, 2)), "h": (1, -1, (0, 2)), "t": (2, 1, (0, 1))}       # Blickachse, Richtung, Bildachsen


def cut(o, poly, view, depth=.03, lip="paint", side=None, keep=None, keep_mat="scheibe", keep_group="scheiben_rest", sink=.0, taper=1., mind=.12, only=None):
    """Konvexe Öffnung (Umriss in der Ansicht) aus o schneiden, Rand nach innen ziehen. keep: ausgeschnittene Fläche als eigenes Teil behalten."""
    ax, sg, (i, j) = VIEW[view]; P = np.asarray(poly, float); area = np.sum(P[:, 0] * np.roll(P[:, 1], -1) - np.roll(P[:, 0], -1) * P[:, 1]); P = P if area > 0 else P[::-1]
    bm = bmesh.new(); bm.from_mesh(o.data); lo, hi = P.min(0) - .10, P.max(0) + .10; n = len(P)
    ok = lambda f: f.normal[ax] * sg > mind and (side is None or f.calc_center_median()[0] * side > 0) and (only is None or only(f.calc_center_median()))
    def near(f): c = f.calc_center_median(); return ok(f) and any(lo[0] < v.co[i] < hi[0] and lo[1] < v.co[j] < hi[1] for v in f.verts)
    for k in range(n):
        p, q = P[k], P[(k + 1) % n]; d = q - p
        if np.hypot(*d) < 1e-5: continue
        no = Vector((0, 0, 0)); no[i], no[j] = d[1], -d[0]; co = Vector((0, 0, 0)); co[i], co[j] = p; L = [f for f in bm.faces if near(f)]
        # nur schneiden, was die Kante auch wirklich berührt
        a, b = np.minimum(p, q) - .012, np.maximum(p, q) + .012; L = [f for f in L if min(v.co[i] for v in f.verts) < b[0] and max(v.co[i] for v in f.verts) > a[0] and min(v.co[j] for v in f.verts) < b[1] and max(v.co[j] for v in f.verts) > a[1]]
        g = set(L)
        for f in L: g.update(f.edges); g.update(f.verts)
        if L: bmesh.ops.bisect_plane(bm, geom=list(g), dist=1e-5, plane_co=co, plane_no=no.normalized())
    bm.faces.ensure_lookup_table(); In = [f for f in bm.faces if near(f) and inside(P, f.calc_center_median()[i], f.calc_center_median()[j])]; S = set(In); out = None
    if keep:
        vs = {}; V, F = [], []
        for f in In:
            q = []
            for v in f.verts:
                if v not in vs: vs[v] = len(V); w = v.co - v.normal * sink; V.append(tuple(w))
                q.append(vs[v])
            F.append(q)
        out = obj(keep, V, F, keep_mat, BLACK, keep_group, fix=False, sharp=60)
    E = {e for f in In for e in f.edges if any(g not in S for g in e.link_faces) or (len(e.link_faces) == 1)}; bmesh.ops.delete(bm, geom=In, context='FACES'); E = [e for e in E if e.is_valid]
    if depth and E:
        if lip not in [m.name for m in o.data.materials]: o.data.materials.append(bpy.data.materials.get(lip) or bpy.data.materials.new(lip))
        mi = [m.name for m in o.data.materials].index(lip); r = bmesh.ops.extrude_edge_only(bm, edges=E)["geom"]; vv = [q for q in r if isinstance(q, bmesh.types.BMVert)]; c = P.mean(0)
        for v in vv: v.co[ax] -= sg * depth; v.co[i] = c[0] + (v.co[i] - c[0]) * taper; v.co[j] = c[1] + (v.co[j] - c[1]) * taper
        fr = [q for q in r if isinstance(q, bmesh.types.BMFace)]
        for f in fr:
            f.material_index = mi; f.smooth = True; m = f.calc_center_median(); w = c[0] - m[i], c[1] - m[j]; f.normal_update()
            if f.normal[i] * w[0] + f.normal[j] * w[1] < 0: f.normal_flip()
    bm.to_mesh(o.data); bm.free(); o.data.set_sharp_from_angle(angle=math.radians(48)); return out


SURF = {}


def on(view, a, b, off=0.):
    """Punkt auf der Außenhaut in einer Ansicht"""
    ax, sg, (i, j) = VIEW[view]; p = Vector((0, 0, 0)); p[i], p[j] = a, b; p[ax] = 5 * sg; d = Vector((0, 0, 0)); d[ax] = -sg; h = SURF["hull"].ray_cast(p, d)
    if h[0] is None: raise ValueError((view, a, b))
    n = h[1] if h[1][ax] * sg > 0 else -h[1]; return np.array(h[0] + n * off), np.array(n)


def facing(n, up=(0, 0, 1.)):
    """Drehung, deren y-Achse nach n zeigt"""
    n = np.asarray(n, float); n = n / np.linalg.norm(n); x = np.cross(n, up); x /= np.linalg.norm(x); return np.c_[x, n, np.cross(x, n)]


def patch(name, G, mat, col=BLACK, group="body", flip=False, uv=None, **k):
    """Gitterfläche G[i][j]. Vorderseite: (d/di x d/dj), mit flip umgekehrt"""
    G = np.asarray(G); a, b = G.shape[:2]; F = [(i * b + j, (i + 1) * b + j, (i + 1) * b + j + 1, i * b + j + 1) for i in range(a - 1) for j in range(b - 1)]; o = obj(name, G.reshape(-1, 3), [f[::-1] for f in F] if flip else F, mat, col, group, fix=False, **k)
    if uv is not None: at = o.data.attributes.new("uvp", 'FLOAT2', 'POINT'); at.data.foreach_set("vector", np.asarray(uv, 'f').ravel())
    return o


def disc(c, n, r, h, col, mat="plastic", group="body", seg=20, dome=.6, name="disc", cap=False):
    """Runder Knopf oder Deckel auf einer Fläche mit der Normalen n"""
    R = facing(n) if abs(n[2]) < .98 else facing(n, (0, 1., 0)); a = np.arange(seg) * 2 * math.pi / seg; return loft(name, [(np.c_[np.cos(a) * q, np.full(seg, y), np.sin(a) * q]) @ R.T + c for q, y in ((r, 0), (r, h * .7), (r * .92, h * .92), (r * dome, h), (r * .03, h * 1.02))], mat, col, (cap, False), group=group)


def text(t, c, R, size, col, mat="plastic", group="body", align='CENTER', font=None, th=0.):
    """Schrift als Netz. R: Spalten = Leserichtung, Tiefe (weg vom Betrachter), oben"""
    cu = bpy.data.curves.new("t", 'FONT'); cu.body = t; cu.size = size; cu.align_x = align; cu.align_y = 'CENTER'; cu.resolution_u = 2
    if font: cu.font = bpy.data.fonts.load(os.path.join(bc.ROOT, "assets/fonts", font), check_existing=True)
    o = bpy.data.objects.new("t", cu); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.update(); me = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); R = np.asarray(R)
    v = np.array([(q.co.x, -th, q.co.y) for q in me.vertices]); f = [tuple(q.vertices) for q in me.polygons]; bpy.data.objects.remove(o)
    return obj("label", v @ R.T + np.asarray(c), f, mat, col, group, fix=False, smooth=False) if len(v) else None


def rounded(x0, x1, z0, z1, r, n=5):
    P = []
    for cx, cz, a in ((x1 - r, z1 - r, 0), (x0 + r, z1 - r, 90), (x0 + r, z0 + r, 180), (x1 - r, z0 + r, 270)): P += [(cx + r * math.cos(math.radians(a + 90 * k / n)), cz + r * math.sin(math.radians(a + 90 * k / n))) for k in range(n + 1)]
    return np.array(P)


def soft(P, n=2):
    P = np.asarray(P, float)
    for _ in range(n): q = np.roll(P, -1, 0); P = np.stack([P * .8 + q * .2, P * .2 + q * .8], 1).reshape(-1, 2)
    return P


def mirror2(P): return np.asarray(P) * [-1, 1]


def dark(G, view, mat="plastic", col=(.006, .006, .007)):
    """Dunkle Fläche hinter einer Öffnung, zeigt in Blickrichtung der Ansicht nach außen"""
    o = patch("dark", G, mat, col); ax, sg, _ = VIEW[view]
    if sum(p.normal[ax] * p.area for p in o.data.polygons) * sg < 0: o.data.flip_normals()
    return o


def slats(name, P, r, mat, col, group="body", m=6, flat=1.): return tube(name, P, r, mat, col, m, flat, group=group)


def grille(view, x0, x1, z0, z1, nx, nz, deep, group, mat="metal", col=(.06, .06, .065), skew=0., r=.0035, bend=None):
    """Gitter ein Stück hinter der Öffnung, der Außenhaut folgend"""
    def at(a, b):
        p, _ = on(view, np.clip(a, x0 - .01, x1 + .01), b); p[VIEW[view][0]] -= VIEW[view][1] * deep
        if bend: p[VIEW[view][0]] += VIEW[view][1] * bend(a, b)
        return p
    for k in range(nz): b = z0 + (z1 - z0) * (k + .5) / nz; slats("grid", [at(a, b + skew * (a - x0)) for a in np.linspace(x0, x1, max(4, int((x1 - x0) / .07)))], r, mat, col, group)
    for k in range(nx): a = x0 + (x1 - x0) * (k + .5) / nx; slats("grid", [at(a, b) + np.array([0, 0, 0]) for b in np.linspace(z0, z1, max(3, int((z1 - z0) / .07)))], r, mat, col, group)


def strip(name, pts, w, th, mat, col, group, view="v", lift=.002):
    """Klebeband oder Leiste auf der Außenhaut entlang der Ansichtspunkte"""
    P = np.asarray(pts, float); s = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; t = np.linspace(0, s[-1], max(4, int(s[-1] / .025))); Q = np.c_[np.interp(t, s, P[:, 0]), np.interp(t, s, P[:, 1])]; d = np.gradient(Q, axis=0); d /= np.hypot(*d.T)[:, None]; n = np.c_[-d[:, 1], d[:, 0]]
    top = [[on(view, *(q + m * w * f), lift + th)[0] for f in (-.5, -.2, .2, .5)] for q, m in zip(Q, n)]; G = np.array(top); o = patch(name, G, mat, col, group); ax, sg, _ = VIEW[view]
    if sum(p.normal[ax] for p in o.data.polygons) * sg < 0: o.data.flip_normals()
    return o


TAPE, GAFFA = (.34, .35, .37), (.035, .035, .037)


def outside(h):
    """Öffnungen, Leuchten, Lüfter und alles, was außen auf dem unteren Teil der Karosserie sitzt"""
    # Radausschnitte und Radhäuser
    for s, v in ((1, "r"), (-1, "l")):
        for y in (AXLE, -AXLE):
            a = np.linspace(-.12, math.pi + .12, 34); P = [(y + .392 * math.cos(q), RAD + .392 * math.sin(q)) for q in a] + [(y - .389, .0), (y + .389, .0)]; cut(h, P, v, .045, "rubber", s, mind=.05)
            t = np.linspace(-.35, math.pi + .35, 26); patch("arch", [[(s * x, y + .41 * math.cos(q), RAD + .41 * math.sin(q)) for q in t] for x in (.56, .75, .955)], "plastic", (.012, .012, .013)); away(PARTS["body"][-1], (s * .75, y, RAD), False)
            c = [(s * .56, y + .41 * math.cos(q), RAD + .41 * math.sin(q)) for q in t]; o = obj("archwall", c, [tuple(range(len(c)))], "plastic", (.012, .012, .013), fix=False, smooth=False)
            if o.data.polygons[0].normal.x * s < 0: o.data.flip_normals()
    # Kühlergrill: breites Maul mit Mittelsteg, seitliche Einlässe
    maul = soft([(-.40, .505), (.40, .505), (.52, .44), (.46, .225), (-.46, .225), (-.52, .44)]); cut(h, maul, "v", .10, "carbon", taper=.97)
    dark([[(x, 2.23 - .30 * x * x, z) for x in np.linspace(-.6, .6, 9)] for z in (.14, .60)], "v")
    box("kuehlernetz", (0, 2.215, .36), (.46, .01, .15), "metal", (.045, .045, .05), bevel=0)
    for s, v in ((1, "r"), (-1, "l")):
        q = soft([(s * .60, .41), (s * .80, .40), (s * .80, .20), (s * .56, .20)]); cut(h, q, "v", .09, "carbon", s, mind=.05, taper=.95)
        dark([[(s * x, 2.02 - 1.1 * (x - .5) ** 2, z) for x in np.linspace(.50, .86, 6)] for z in (.14, .46)], "v")
        for z in (.255, .305, .355): slats("lamelle", [on("v", s * x, z, -.03)[0] for x in np.linspace(.59, .79, 6)], .010, "carbon", BLACK, m=8, flat=.3)
        # Scheinwerfer: schräg nach außen steigende Form, zwei Linsen und eine Lichtleiste aus drei Federn
        L = soft([(s * .495, .572), (s * .56, .520), (s * .765, .512), (s * .800, .560), (s * .775, .668), (s * .70, .690)]); cut(h, L, "v", .05, "plastic", s, mind=.03, keep="leuchtenglas", sink=.002, taper=.98, only=lambda c: c.y > 1.55)
        c = on("v", s * .66, .60)[0]; dark([[on("v", s * x, z, -.075)[0] for x in np.linspace(.47, .82, 8)] for z in np.linspace(.49, .70, 6)], "v", "carbon", DARK)
        for x, z, r in ((.605, .578, .040), (.710, .590, .043)):
            p, n = on("v", s * x, z); n = np.array([0, 1., 0]); p = p - n * .085; lathe_y("tubus", [(-.052, r + .004), (-.055, r), (-.02, r * .96), (0, r * .5), (0, .001)], p, "metal", (.10, .10, .11), 28); lathe_y("linse", [(-.012, r * .90), (-.026, r * .72), (-.034, r * .4), (-.036, .0006)], p, "lamp", WHITE, 24)
        for k in range(3): slats("leiste", [on("v", s * (.53 + .055 * k + .16 * t), .535 + .022 * k + .115 * t ** 1.4 + .012 * k * t, -.030)[0] for t in np.linspace(.12, 1, 8)], .0042, "lamp", WHITE, m=6)
        # Kotflügel: Schlitze oben, großer Auslass hinter dem Rad
        cut(h, soft([(s * .765, 1.14), (s * .875, 1.15), (s * .860, 1.50), (s * .760, 1.47)], 1), "t", .03, "carbon", s)
        for k in range(6): y = 1.165 + k * .057; p = on("t", s * .82, y)[0]; box("lamelle", p - [0, 0, .012], (.052, .026, .0022), "carbon", BLACK, rot(-.42, "X"), .001)
        dark([[on("t", s * x, y, -.05)[0] for x in (.74, .82, .89)] for y in (1.10, 1.32, 1.54)], "t")
        A = soft([(.880, .34), (.900, .60), (.800, .680), (.690, .640), (.735, .34)], 1); cut(h, A, v, .05, "carbon", s)
        dark([[(s * .90 - s * .05 * (y < .75), y, z) for z in (.28, .5, .74)] for y in (.62, .80, .95)], v)
        for k in range(4): z = .395 + k * .065; slats("lamelle", [on(v, y, z + (.9 - y) * .22, -.018)[0] for y in np.linspace(.715 - .008 * k, .885, 6)], .013, "carbon", BLACK, m=8, flat=.28)
        # Einlass vor dem Hinterrad
        cut(h, soft([(-.655, .735), (-.665, .800), (-.905, .845), (-.880, .640)], 1), v, .07, "carbon", s, taper=.93); dark([[(s * .86, y, z) for z in (.58, .90)] for y in (-.98, -.6)], v)
        # Schweller mit Auspuffrohren vor dem Hinterrad
        plate("schweller", [(.93, .075), (.95, .11), (-.93, .11), (-.93, .075)], 0, s * .955, .10, "carbon", BLACK, .012); tube("kante", [(s * 1.0, .90, .085), (s * 1.012, 0, .085), (s * 1.0, -.92, .085)], .012, "carbon", BLACK, 10, .8, 20)
        cut(h, rounded(.335, .600, .175, .300, .045), v, .05, "carbon", s); dark([[(s * .88, y, z) for z in (.13, .34)] for y in (.28, .66)], v)
        for g, col in (("auspuff_neu", (.40, .36, .30)), ("auspuff_alt", (.17, .085, .045))):
            for y in (.420, .515): c = np.array([s * .985, y, .237]); R = rot(s * math.pi / 2, "Z"); a = np.arange(26) * 2 * math.pi / 26; loft("rohr", [np.c_[c[0] - s * d * np.ones(26), c[1] + np.cos(a) * r, c[2] + np.sin(a) * r] for d, r in ((.12, .036), (0, .038), (-.004, .036), (0, .033), (.10, .031), (.10, .001))], "metal", col, (False, False), group=g)
        for q in (.70, -.62): disc(*on(v, q, .19), .020, .003, GREY, "metal", seg=18)       # Aufnahme für die Wagenheber
        # Türgriff, Türscharniere, Spiegel
        p, n = on(v, -.52, .795); cut(h, rounded(-.60, -.45, .775, .815, .016), v, .022, "rubber", s, keep="griff", keep_mat="carbon", keep_group="body", sink=.012, taper=.9)
        for z in (.52, .74): p, n = on(v, .585, z, .004); box("scharnier", p, (.010, .040, .014), "metal", GREY, bevel=.004)
        tube("spiegelfuss", [(s * .80, .335, .855), (s * .90, .350, .900), (s * 1.00, .365, .930)], np.array([.020, .013, .013]), "carbon", BLACK, 14, .45)
        M = body([(.330, .112, .905, 1.035, 5, s * 1.055), (.36, .116, .900, 1.040, 4.6, s * 1.055), (.43, .104, .908, 1.030, 3.6, s * 1.05), (.50, .040, .945, .995, 2.6, s * 1.035)], 22, 48); c0 = M[0].mean(0)
        loft("mirror", M, "paint", CORAL, (False, True), sharp=60); loft("bezel", [M[0], c0 + (M[0] - c0) * .95, c0 + (M[0] - c0) * .94 + np.array([0, .010, 0])], "carbon", BLACK, (False, False)); obj("glass", c0 + (M[0] - c0) * .945 + np.array([0, .008, 0]), [tuple(range(48))], "mirror", WHITE, fix=False)
        # Haubenverschlüsse, Schrauben der Kotflügel
        for a, b in ((.40, 1.98), (.52, 1.12), (.56, .86)): p, n = on("t", s * a, b); disc(p, n, .022, .003, GREY, "metal", seg=20, dome=.8); disc(p + n * .003, n, .007, .004, DARK, "metal", seg=10); box("stift", p + n * .009, (.013, .0025, .0022), "metal", GREY, bevel=.001)
    # Mittlerer Auslass des Kühlers in der Haube, dahinter zwei kleinere
    cut(h, soft([(-.27, 1.36), (.27, 1.36), (.33, 1.70), (-.33, 1.70)], 1), "t", .06, "carbon", mind=.2)
    dark([[on("t", x, y, -.14)[0] for x in (-.34, 0, .34)] for y in (1.32, 1.52, 1.74)], "t")
    for s in (-1, 1): cut(h, soft([(s * .30, .90), (s * .49, .84), (s * .47, 1.02), (s * .29, 1.07)], 1), "t", .04, "carbon", s); dark([[on("t", s * x, y, -.05)[0] for x in (.26, .38, .52)] for y in (.80, .95, 1.10)], "t")
    g = "haube_neu"
    for k in range(7): y = 1.405 + k * .043; w = .268 + .009 * k; slats("lamelle", [on("t", x, y, -.018 + .004)[0] + [0, 0, 0] for x in np.linspace(-w, w, 11)], .017, "carbon", BLACK, g, 8, .22)
    for s in (-1, 1):
        for k in range(4): slats("lamelle", [on("t", s * x, .885 + k * .045 + .03 * (.49 - x), -.012)[0] for x in np.linspace(.305, .478, 5)], .014, "carbon", BLACK, g, 8, .24)
    g = "haube_alt"       # verbogenes Drahtgitter, mit Gewebeband festgeklebt
    grille("t", -.285, .285, 1.37, 1.69, 16, 9, .004, g, "metal", (.10, .075, .055), .05, .0016, lambda a, b: .006 * math.sin(a * 13 + b * 7))
    for P, w in (([(-.35, 1.40), (-.31, 1.72)], .055), ([(.24, 1.35), (.335, 1.60)], .055), ([(-.30, 1.70), (.10, 1.725)], .05), ([(-.10, 1.40), (.12, 1.33)], .055), ([(-.44, .92), (-.33, 1.03)], .06), ([(-.47, 1.00), (-.30, .93)], .06)): strip("tape", P, w, .0012, "plastic", TAPE, g, "t")
    grille("t", .30, .48, .87, 1.03, 6, 5, .004, g, "metal", (.10, .075, .055), -.1, .0016)
    g = "grill_neu"
    for k in range(5): z = .262 + k * .050; w = .452 + .05 * math.sin((z - .225) / .28 * 2.6); slats("stab", [on("v", x, z, -.030)[0] for x in np.linspace(-w, w, 15)], .0085, "carbon", BLACK, g, 8, .35)
    for x in np.linspace(-.42, .42, 13): slats("stab", [on("v", x, z, -.036)[0] for z in np.linspace(.232, .498, 6)], .0040, "carbon", BLACK, g, 6)
    p = on("v", 0, .375, -.008)[0]       # Adler als Zeichen im Grill
    for s in (-1, 1):
        for k in range(3): obj("feder", [np.array(p) + [s * a, .004 - .12 * a * a, b] for a, b in ((.008, -.010 - .016 * k), (.085 - .018 * k, .030 - .014 * k), (.075 - .018 * k, .018 - .014 * k), (.010, -.022 - .016 * k))], [(0, 1, 2, 3)[::-s]], "metal", (.62, .60, .55), g, fix=False)
    g = "grill_alt"; grille("v", -.46, .46, .235, .495, 26, 9, .030, g, "metal", (.10, .075, .055), .018, .0018, lambda a, b: .012 * math.sin(a * 9))
    for P in ([(-.50, .47), (-.36, .50)], [(.38, .50), (.50, .42)], [(-.49, .30), (-.40, .225)]): strip("tape", P, .05, .0012, "plastic", TAPE, g)
    # Abschleppschlaufen, Antenne, Notaus-Griffe
    for x, y, z, d in ((.42, 2.335, .185, 1), (-.45, -2.30, .30, -1)): tube("schlaufe", [(x - .018, y, z), (x - .022, y + d * .055, z - .008), (x, y + d * .085, z - .012), (x + .022, y + d * .055, z - .008), (x + .018, y, z)], .009, "suit", CORAL, 10, .35, 24)
    p, n = on("t", -.60, .60); disc(p, n, .016, .006, RED, "plastic", seg=16); p, n = on("t", -.50, .56); tube("griff", [p, p + [.0, .01, .022], p + [.045, .01, .022], p + [.045, 0, 0]], .0035, "metal", RED, 8)
    # Heck: Netz in der Mitte, Rückleuchten als drei Federn je Seite, dazu Regenlicht
    cut(h, soft([(-.52, .615), (.52, .615), (.46, .43), (-.46, .43)], 1), "h", .06, "carbon", mind=.2); dark([[(x, -2.13 + .10 * x * x, z) for x in (-.6, 0, .6)] for z in (.36, .68)], "h")
    grille("h", -.50, .50, .44, .605, 34, 7, .02, "body", "metal", (.045, .045, .05), 0, .0022)
    for s in (-1, 1):
        L = soft([(s * .27, .705), (s * .28, .745), (s * .80, .868), (s * .865, .820), (s * .835, .650), (s * .72, .655)], 1); cut(h, L, "h", .035, "plastic", s, mind=.05, taper=.98); dark([[on("h", s * x, z, -.036)[0] for x in np.linspace(.24, .87, 12)] for z in np.linspace(.63, .88, 7)], "h", col=(.012, .010, .011))
        for k in range(3):       # Federn, zur Mitte hin zusammenlaufend
            P = [on("h", s * (.300 + .045 * k + (.505 - .055 * k) * t), .722 - .016 * k + (.108 - .052 * k) * t - .02 * k * t * t, -.006)[0] for t in np.linspace(0, 1, 16)]; slats("feder", P, np.r_[np.linspace(.0045, .0125, 13), .0125, .010, .006], "tail", (1, .02, .01), m=10, flat=1.)
    slats("steg", [on("h", x, .728 - .0 * x, .0)[0] for x in np.linspace(-.285, .285, 18)], .0045, "tail", (1, .02, .01), m=8)
    for k in range(6):
        for j in range(3): box("regen", (-.055 + k * .022, -2.355, .195 + j * .022), (.008, .006, .008), "tail", (1, .02, .01), bevel=0)
    box("regenbox", (0, -2.325, .217), (.075, .028, .042), "carbon", bevel=.01)
    cut(h, soft([(-.80, .05), (.80, .05), (.76, .335), (-.76, .335)], 1), "h", .10, "carbon", mind=.05); tube("abriss", [p + [0, -.006, .004] for p in section(-2.21)[30:]] + [p * [-1, 1, 1] + [0, -.006, .004] for p in section(-2.21)[30:-1][::-1]], .011, "carbon", BLACK, 8, 1.)
    # Unterboden, Diffusor
    plate("boden", [(-.90, -.93), (-.93, .93), (-.55, .97), (-.52, 2.0), (.52, 2.0), (.55, .97), (.93, .93), (.90, -.93), (.52, -.97), (.52, -1.72), (-.52, -1.72), (-.52, -.97)], 2, .085, .02, "carbon", BLACK, .004)
    g = np.linspace(-.78, .78, 24); loft("diffusor", [np.r_[np.c_[g, np.full(24, y), np.full(24, z)], np.c_[g[::-1], np.full(24, y), np.full(24, z + .012)]] for y, z in ((-1.70, .08), (-1.95, .11), (-2.18, .19), (-2.36, .285))], "carbon", BLACK)
    for x in (-.78, -.52, -.27, .27, .52, .78): plate("leitblech", [(-1.72, .070), (-2.05, .080), (-2.38, .150), (-2.40, .325), (-2.10, .235), (-1.8, .13)], 0, x, .010, "carbon", BLACK, .003)
    away(patch("heckblende", [[(x, -2.02, z) for x in np.linspace(-.82, .82, 9)] for z in (.10, .40)], "plastic", (.008, .008, .009)), (0, 0, .3))


def aero():
    # Splitter neu: breites Schwert mit Endplatten und Streben, dazu Leitflächen an den Ecken
    F = lambda d: [(x, 2.42 + d - (.28 + .05) * (abs(x) / .735) ** 2) for x in np.linspace(-.88, .88, 27)]
    g = "splitter_neu"; plate("schwert", [(-.90, 1.72), *F(.055), (.90, 1.72)], 2, .092, .016, "carbon", BLACK, .006, group=g)
    for s in (-1, 1):
        plate("endplatte", soft([(1.72, .08), (2.03, .08), (1.99, .17), (1.74, .23)], 1), 0, s * .905, .010, "paint", CORAL, .003, group=g)
        tube("strebe", [(s * .33, 2.415, .10), (s * .33, 2.345, .215)], .006, "metal", GREY, 10, group=g); box("fuss", (s * .33, 2.415, .104), (.014, .020, .005), "metal", GREY, group=g, bevel=.002)
        v = "r" if s > 0 else "l"
        for z0, z1, y0, y1, w in ((.30, .43, 1.955, 1.76, .085), (.415, .575, 1.915, 1.755, .070)):       # Canards
            R = []
            for t in np.linspace(0, 1, 12): y, z = y0 + (y1 - y0) * t, z0 + (z1 - z0) * t ** 1.5; p, n = on(v, y, z, -.012); q = np.array([s, .25, 0]) * w * math.sin(min(t * 1.6 + .25, 1.57)); d = np.array([0, 0, .0035]); R.append([p - d, p + q * .5 - d + [0, 0, .004], p + q - d + [0, 0, .016], p + q + d + [0, 0, .016], p + q * .5 + d + [0, 0, .004], p + d])
            loft("canard", np.array(R), "carbon", BLACK, group=g, sharp=40)
    g = "splitter_alt"; P = [(-.80, 1.75), *[(x, y - .045 + .012 * math.sin(x * 23)) for x, y in F(0)[2:20]], (.42, 2.18), (.50, 2.19), (.60, 2.10), (.80, 1.75)]; plate("schwert", P, 2, .098, .010, "rubber", (.03, .03, .032), .003, group=g)
    for x in (-.62, -.30, .16, .52): p = on("v", x, .185, .004)[0]; tube("kabelbinder", [p + [-.006, 0, .0], p + [-.004, .015, -.06], p + [.004, .012, -.09], p + [.008, -.02, -.085]], .0022, "plastic", (.72, .73, .74), 6, group=g, steps=12)
    strip("tape", [(.30, .20), (.62, .19)], .05, .001, "plastic", TAPE, g)
    # Heckflügel neu: Schwanenhals, breites Profil mit Klappe, große Endplatten
    g = "fluegel_neu"; wing("blatt", [(-.90, -2.02, 1.205, .33, .05), (-.45, -2.00, 1.222, .345, .10), (0, -1.99, 1.225, .35, .11), (.45, -2.00, 1.222, .345, .10), (.90, -2.02, 1.205, .33, .05)], "carbon", BLACK, 48, group=g); wing("klappe", [(-.90, -2.325, 1.262, .115, .42), (0, -2.325, 1.262, .115, .42), (.90, -2.325, 1.262, .115, .42)], "paint", CORAL, 30, group=g)
    for s in (-1, 1):
        plate("endplatte", soft([(-1.95, 1.235), (-2.12, 1.285), (-2.44, 1.325), (-2.45, 1.13), (-2.40, 1.09), (-2.00, 1.12)], 1), 0, s * .907, .012, "paint", NAVY, .004, group=g)
        plate("hals", soft([(-1.80, .93), (-1.86, 1.16), (-1.95, 1.275), (-2.08, 1.300), (-2.14, 1.262), (-2.14, 1.236), (-2.05, 1.262), (-1.99, 1.235), (-1.985, 1.12), (-2.06, .93)], 1), 0, s * .36, .014, "metal", (.05, .05, .055), .004, group=g)
        box("halter", (s * .36, -1.93, .945), (.030, .14, .014), "metal", GREY, rot(-.02, "X"), .004, group=g)
        for y in (-1.83, -2.03): disc(np.array([s * .36 + .02, y, .960]), np.array([0, 0, 1.]), .007, .005, GREY, "metal", g, 10, .8)
    # Heckflügel alt: kleines Brett aus einem anderen Auto, eine Stütze schief, mit Band umwickelt
    g = "fluegel_alt"; wing("blatt", [(-.70, -2.05, 1.045, .20, .10), (0, -2.05, 1.062, .20, .10), (.70, -2.05, 1.085, .20, .10)], "paint", CORAL, 30, group=g)
    for s, l in ((-1, 0), (1, .02)):
        plate("endplatte", [(-2.02, 1.10 + l), (-2.27, 1.12 + l), (-2.27, 1.01 + l), (-2.02, .99 + l)], 0, s * .705, .007, "metal", ALU, .002, group=g)
        tube("stuetze", [(s * .40, -2.05 - .05 * (s > 0), .93), (s * .43, -2.13, 1.06 + l * .6)], .012, "metal", (.20, .19, .18), 10, group=g); box("platte", (s * .40, -2.05, .955), (.045, .05, .004), "metal", ALU, bevel=.001, group=g)
    for x in (.43, .30, -.62): lathe("tape", [(-.030, .001), (-.030, 1), (.030, 1), (.030, .001)], (x, 0, 0), 1, "plastic", TAPE, 20, group=g); o = PARTS[g][-1]; c = np.array([v.co for v in o.data.vertices]); o.data.vertices.foreach_set("co", np.c_[c[:, 0], -2.15 + c[:, 1] * .112, 1.052 + .029 * x + c[:, 2] * .019 + c[:, 1] * .012].ravel())
    # Radläufe: Verbreiterungen aus Carbon, alt nur angenietetes Blech auf einer Seite
    for s, v in ((1, "r"), (-1, "l")):
        for y in (AXLE, -AXLE):
            R = []
            for a in np.linspace(.02, math.pi - .02, 40):
                c, z = math.cos(a), math.sin(a); G = []
                for r, d in ((.386, .006), (.388, .020), (.402, .024), (.440, .012), (.462, -.004)): q = on(v, y + r * c, max(RAD + r * z, .16))[0]; G.append(np.array([q[0] + s * d, y + r * c, RAD + r * z]))
                R.append(G)
            patch("radlauf", R, "carbon", BLACK, "kotfluegel_neu", flip=s > 0)
        if s > 0:
            R = [[on(v, AXLE + r * math.cos(a), RAD + r * math.sin(a), d)[0] for r, d in ((.388, .022), (.405, .026), (.475, .004))] for a in np.linspace(.35, 2.5, 26)]; patch("blech", R, "metal", (.20, .19, .18), "kotfluegel_alt", flip=s > 0)
            for a in np.linspace(.45, 2.4, 12): disc(*on(v, AXLE + .455 * math.cos(a), RAD + .455 * math.sin(a), .006), .0065, .003, GREY, "metal", "kotfluegel_alt", 8, .8)
    # Klebeband und fremde Spuren, solange der Lack alt ist
    g = "flicken"
    for v, P, w, c in (("l", [(.62, .47), (.70, .80)], .05, TAPE), ("l", [(.10, .84), (-.42, .83)], .05, GAFFA), ("r", [(-.95, .52), (-.62, .44)], .05, TAPE), ("r", [(-.92, .60), (-.80, .36)], .05, TAPE), ("v", [(-.30, .575), (.12, .60)], .05, TAPE), ("v", [(-.62, .46), (-.78, .44)], .05, GAFFA), ("t", [(.62, 1.80), (.40, 1.96)], .05, TAPE), ("t", [(-.62, .72), (-.40, .80)], .05, GAFFA), ("h", [(.40, .80), (.62, .88)], .05, TAPE), ("h", [(-.66, .56), (-.56, .40)], .05, GAFFA)): strip("tape", P, w, .0012, "plastic", c, g, v)


# ------------------------------------------------------------- Dach, Säulen, Scheiben
RAIL = np.array([(0, .535, -.08, 1.168), (.14, .546, -.34, 1.192), (.30, .535, -.66, 1.186), (.46, .512, -.96, 1.150), (.62, .505, -1.22, 1.090), (.82, .555, -1.52, 1.005), (1, .660, -1.70, .945)])
MITTE = np.array([0, -.45, .75])
rail = lambda t: np.array([col_(RAIL, i, t) for i in (1, 2, 3)])
_belt = None


def belt(a):
    global _belt
    if _belt is None: _belt = np.array([section(s)[J3] for s in np.linspace(COWL, REAR, 60)])
    t = np.clip(a, 0, 1) * 59; i = min(int(t), 58); return _belt[i] * (1 - t + i) + _belt[i + 1] * (t - i)


def across(t, u):
    """Dach und Heckscheibe: Querlinie bei t auf dem Dachholm, u von -1 bis 1"""
    p = rail(t); return np.array([p[0] * u, p[1] + .055 * (1 - u * u) * np.interp(t, [0, .5, .9, 1], [1, .3, 0, -.36]), p[2] + np.interp(t, [0, .3, .8, 1], [.020, .030, .034, .030]) * (1 - abs(u) ** 2.4)])


_cowl = None


def screen(u, v):
    """Windschutzscheibe: v = 0 oben am Dach, 1 unten an der Haube"""
    global _cowl
    if _cowl is None: _cowl = both(section(COWL)[J3:])[::1]
    x = .735 * u; C = _cowl[np.argsort(_cowl[:, 0])]; c = np.array([x, np.interp(x, C[:, 0], C[:, 1]), np.interp(x, C[:, 0], C[:, 2])]); f = across(0, u); k = 4 * v * (1 - v); return f * (1 - v) + c * v + np.array([0, .30, .85]) * .022 * k


def flank(a, v, s=1): p = belt(a) * (1 - v) + rail(a) * v; p = p + np.array([.80, 0, .5]) * .016 * 4 * v * (1 - v) * (1 - a) * min(a / .12, 1); return p * [s, 1, 1]


def away(o, c=MITTE, out=True):
    """Flächen vom Punkt c weg (oder zu ihm hin) ausrichten"""
    k = sum(p.normal.dot(p.center - Vector(c)) * p.area for p in o.data.polygons)
    if (k > 0) != out: o.data.flip_normals()
    return o


def skin(name, f, A, B, mat, col, group="body", inner=None, dick=.014, **k):
    """Fläche f(a, b) außen, dazu die Innenseite als eigene Fläche mit Farbe inner"""
    G = np.array([[f(a, b) for b in B] for a in A]); away(patch(name, G, mat, col, group, **k))
    if inner is not None: away(patch(name + "_innen", G + (MITTE - G) / np.linalg.norm(MITTE - G, axis=2)[..., None] * dick, "rubber", inner, group), out=False)


INNEN = (.21, .215, .225)


def glass(group_w="scheibe", group_r="scheiben_rest", mat="scheibe", off=0.):
    U, W = np.linspace(-1, 1, 33), np.linspace(.085, .972, 15); f = lambda v, u: screen(u * (.935 + .012 * v), v); G = np.array([[f(v, u) for u in U] for v in W])
    uv = np.array([[((u + 1) / 2, j / 14) for u in U] for j in range(15)]); away(patch("scheibe", G, mat, BLACK, group_w, uv=uv.reshape(-1, 2), smooth=True))
    for s in (-1, 1): away(patch("seite", np.array([[flank(a, v, s) for v in np.linspace(.07, .925, 7)] for a in np.linspace(.055, .565, 22)]), mat, BLACK, group_r))
    away(patch("heck", np.array([[across(t, u) for u in np.linspace(-.86, .86, 21)] for t in np.linspace(.50, .955, 14)]), mat, BLACK, group_r))


def cabin():
    L = np.linspace; skin("dach", across, L(0, .46, 20), L(-1, 1, 29), "paint", NAVY, inner=INNEN)
    skin("heckrahmen", across, [.46, .48, .50], L(-1, 1, 29), "paint", NAVY, inner=INNEN); skin("heckrahmen", across, L(.955, 1, 3), L(-1, 1, 29), "paint", NAVY, inner=INNEN)
    for s in (-1, 1):
        skin("holm", across, L(.50, .955, 14), [s, s * .97, s * .93, s * .86], "paint", NAVY, inner=INNEN)
        fl = lambda a, v: flank(a, v, s); skin("holm", fl, L(0, 1, 40), L(.925, 1, 4), "paint", NAVY, inner=INNEN); skin("gummi", fl, L(0, .60, 24), L(0, .07, 3), "rubber", BLACK, inner=INNEN)
        skin("saeule", fl, L(0, .055, 4), L(.07, .925, 9), "paint", NAVY, inner=INNEN); skin("saeule", lambda v, u: screen(s * u, v), L(0, 1, 18), [1, .985, .96, .925], "paint", NAVY, inner=INNEN)
        skin("viertel", fl, L(.565, 1, 18), L(.07, .925, 9), "paint", NAVY, inner=INNEN); skin("viertel", fl, L(.60, 1, 14), L(0, .07, 3), "paint", NAVY, inner=INNEN)
        # Lamellen in der hinteren Seitenscheibe, Fensterschieber in der vorderen
        for k in range(5): a = .600 + k * .030; tube("lamelle", [flank(a, v, s) + [s * .004, 0, 0] for v in L(.20, .80, 6)], .010, "carbon", BLACK, 8, .4)
        tube("fensterband", [flank(a, v, s) + [s * .003, 0, .001] for a, v in ((.055, .07), (.055, .925))], .0035, "rubber", BLACK, 6, steps=12)
        tube("fensterband", [flank(.33, v, s) + [s * .003, 0, 0] for v in L(.07, .925, 6)], .005, "rubber", BLACK, 6)
        for a in L(.075, .55, 9):
            for v in (.050, .945): p = flank(a, v, s); disc(p, np.array([s * .8, 0, .5]), .0055, .003, GREY, "metal", seg=8, cap=True)
    skin("rahmen", lambda v, u: screen(u, v), L(0, .085, 4), L(-.93, .93, 25), "rubber", DARK, inner=DARK); skin("rahmen", lambda v, u: screen(u, v), L(.972, 1, 3), L(-.95, .95, 25), "rubber", BLACK, inner=DARK)
    tube("dichtung", [screen(u, 1.) + [0, .004, .004] for u in L(-1, 1, 41)], .008, "rubber", BLACK, 8)
    # Schrift auf dem Sonnenstreifen, nur beim eigenen Team
    a, b = screen(0, .02), screen(0, .085); up = (a - b) / np.linalg.norm(a - b); n = np.cross([1., 0, 0], up); n *= np.sign(n[2]); o = text("ADLER  MOTORSPORT", (0, 0, 0), np.eye(3), .062, WHITE, "plastic", "banner", font="BarlowCondensed-BoldItalic.ttf")
    c = np.array([v.co for v in o.data.vertices]); o.data.vertices.foreach_set("co", np.array([screen(-x / .70, np.clip(.0455 - z * 1.18, .001, .085)) + n * .0035 for x, _, z in c]).ravel()); away(o)
    # Dach: Lufthutze, Luken, Startnummernlicht, Antennen
    R = body([(-.04, .13, 1.206, 1.232, 4, 0), (-.10, .125, 1.210, 1.262, 4, 0), (-.25, .10, 1.216, 1.262, 3.4, 0), (-.48, .03, 1.218, 1.234, 2.4, 0)], 20, 40); c0 = R[-1].mean(0); loft("hutze", R, "paint", NAVY, (True, False), sharp=60); loft("hutze_maul", [R[-1]] + [c0 + (R[-1] - c0) * f + [0, d, 0] for f, d in ((.94, .004), (.86, 0), (.80, -.06))], "carbon", BLACK, (False, True), sharp=60)
    for x, y, h in ((.18, -.70, .16), (-.16, -.78, .07)): p = across(.33, x / .53); p[1] = y; tube("antenne", [p, p + [0, -.03, h]], np.array([.0035, .0015]), "carbon", BLACK, 8); disc(p - [0, 0, .003], np.array([0, 0, 1.]), .016, .008, BLACK, "rubber")
    for t in (.10, .21, .32): tube("spriegel", [across(t, u) - [0, 0, .020] for u in L(-.96, .96, 17)], .016, "rubber", INNEN, 8, .5)
    # Tankstutzen hinter der rechten Scheibe, Wischer
    for q, r in ((0, .040), (.012, .028)): p = flank(.80, .42, 1); n = np.array([.78, 0, .62]); disc(p + n * q * .3, n / np.linalg.norm(n), r, .010 + q * .5, GREY if q else BLACK, "metal" if q else "rubber", seg=28)


WIPE = {}


def wiper():
    p = screen(.04, .985); a, b = screen(.04, .90), screen(.04, 1.); up = (a - b) / np.linalg.norm(a - b); x = np.array([1., 0, 0]); n = np.cross(x, up); n *= np.sign(n[2]); y = np.cross(n, x); WIPE["m"] = Matrix([[x[i], y[i], n[i], p[i]] for i in range(3)] + [[0, 0, 0, 1]])
    g = "wischer"; loft("nabe", [np.c_[np.cos(t) * r, np.sin(t) * r, np.full(20, z)] for t in [np.arange(20) * math.pi / 10] for r, z in ((.018, -.004), (.018, .016), (.012, .022), (.001, .022))], "metal", (.05, .05, .055), (False, False), group=g)
    d = 1 if up @ y > 0 else -1; tube("arm", [(0, 0, .018), (.10, d * .010, .030), (.27, d * .018, .024)], np.array([.008, .006, .004]), "metal", (.04, .04, .045), 8, .6, 14, group=g)
    for z, r, m in ((.010, .0035, "metal"), (.004, .0028, "rubber")): tube("blatt", [(.04, d * .020, z), (.27, d * .021, z + .004), (.50, d * .020, z)], r, m, BLACK, 8, 1, 14, group=g)
    WIPE["d"] = d


# ------------------------------------------------------------- Innenraum
def cage(fein=True):
    r = .0185; T = lambda P, q=r, st=None: tube("kaefig", P, q, "plastic", CAGE, 12, steps=st)
    for s in (-1, 1):
        T([(s * .69, -.76, .14), (s * .70, -.76, .55), (s * .675, -.76, .86), (s * .60, -.76, 1.02), (s * .485, -.76, 1.135), (s * .36, -.76, 1.160), (0, -.76, 1.166)], st=34)
        T([(s * .485, -.76, 1.135), (s * .505, -.50, 1.150), (s * .500, -.20, 1.140), (s * .535, -.02, 1.080), (s * .640, .22, .925), (s * .675, .33, .80), (s * .69, .40, .55), (s * .69, .42, .14)], st=44)       # Dachholm und A-Säule
        T([(s * .69, -.75, .30), (s * .72, -.20, .42), (s * .70, .41, .62)], st=16); T([(s * .69, -.75, .66), (s * .725, -.20, .45), (s * .70, .41, .34)], st=16)       # Kreuz in der Tür
        T([(s * .47, -.77, 1.12), (s * .54, -1.55, .78)])
        for p in ((s * .69, -.76, .14), (s * .69, .42, .14)): box("fuss", (p[0], p[1], .142), (.05, .05, .004), "metal", GREY, bevel=.002)
        for y, z in ((-.60, 1.147), (-.42, 1.148)): tube("polster", [(s * .497, y - .10, z), (s * .502, y + .06, z)], .030, "foam", (.02, .02, .022), 14)
        for q in (.30, .55): p = np.array([s * (.50 + .1 * q), -.06 + .25 * q, 1.10 - .13 * q])
    T([(-.500, -.19, 1.139), (0, -.17, 1.160), (.500, -.19, 1.139)], st=14); T([(-.67, .36, .72), (.67, .36, .72)]); T([(.68, -.76, .20), (-.44, -.76, 1.13)]); T([(-.69, -.76, .62), (.69, -.76, .62)])
    T([(-.52, -1.50, .80), (.46, -.78, 1.11)])
    for s in (-1, 1):       # Kabelbaum am Käfig, mit Bindern befestigt
        P = np.array([(s * .478, -.74, 1.115), (s * .492, -.50, 1.128), (s * .486, -.20, 1.118), (s * .518, -.03, 1.062), (s * .620, .20, .915), (s * .655, .31, .80)]); tube("kabelbaum", P, .0065, "rubber", BLACK, 8, steps=30)
        for q, w, t in (((.505, -.50, 1.150), (.492, -.50, 1.128), (0, 1, -.02)), ((.500, -.20, 1.140), (.486, -.20, 1.118), (.08, 1, -.18)), ((.535, -.02, 1.080), (.518, -.03, 1.062), (.40, 1, -.57)), ((.640, .22, .925), (.620, .20, .915), (.45, 1, -.95))) if fein else ():
            q, w, t = (np.array(v) * (s, 1, 1) for v in (q, w, t)); t /= np.linalg.norm(t); w = w - q; w -= t * (w @ t); u = w / np.linalg.norm(w); v = np.cross(t, u)
            tube("binder", [q + (w + d * .0085 if d @ u > .05 else d * .0205) for d in (u * math.cos(a) + v * math.sin(a) for a in np.linspace(0, 2 * math.pi, 17))], .0016, "plastic", (.72, .73, .74), 5, steps=32)


def dash():
    """Armaturenbrett, Anzeige mit Schaltleuchten, Schalttafel, Mitteltunnel"""
    C = lambda x: screen(x / .735, 1.); R = []
    for x in np.linspace(-.715, .715, 45):
        c = C(x); e = .355 - .075 * (abs(x) / .72) ** 3; hump = .012 * math.exp(-((x - SEAT) / .20) ** 4)
        P = np.array([(c[1] - .004, c[2] - .006), (c[1] - .03, c[2] + .004), (min(e + .10, c[1] - .035), .905 + hump), (e + .03, .908 + hump), (e + .004, .898 + hump), (e, .880 + hump), (e + .018, .862), (e + .030, .76), (e + .042, .66), (e + .07, .635), (e + .20, .62)]); t = np.linspace(0, len(P) - 1, 40); R.append(np.c_[np.full(40, x), curve(np.arange(len(P)), P[:, 0], t), curve(np.arange(len(P)), P[:, 1], t)])
    away(patch("brett", R, "rubber", (.016, .016, .018), sharp=50), (0, .60, .74))
    tube("brettnaht", [(x, .355 - .075 * (abs(x) / .72) ** 3 - .001, .884 + .012 * math.exp(-((x - SEAT) / .20) ** 4)) for x in np.linspace(-.70, .70, 50)], .0016, "suit", CORAL, 5, group="brett_neu")
    for x in (-.60, -.02, .30, .56):       # runde Luftdüsen
        y = .355 - .075 * (abs(x) / .72) ** 3 + .020; c = np.array([x, y, .815]); lathe_y("duese", [(.012, .036), (.016, .034), (.012, .030), (-.012, .029), (-.020, .001)], c, "metal", (.05, .05, .055), 28)
        for k in (-1, 0, 1): box("lamelle", c + [0, -.004, k * .014], (.026, .006, .0012), "carbon", BLACK, rot(-.3, "X"), 0)
    e = lambda x: .355 - .075 * (abs(x) / .72) ** 3       # Carbonblende vor dem Beifahrer mit Schriftzug, Schrauben und Typenschild
    away(patch("blende", [[(x, np.interp(z, [.67, .76, .855], [e(x) + .036, e(x) + .026, e(x) + .012]), z) for z in np.linspace(.675, .855, 6)] for x in np.linspace(.20, .665, 16)], "carbon", SILVER), (.4, .6, .75))
    for x in (.215, .43, .65):
        for z in (.69, .842): disc(np.array([x, e(x) + (.012 if z > .8 else .032), z]), np.array([0, -1., .05]), .0060, .003, GREY, "metal", seg=10, dome=.8)
    box("schild", (.55, e(.55) + .024, .725), (.055, .001, .022), "metal", ALU, rot(-.06, "X"), .0006)
    for k, t in enumerate(("ADLER MOTORSPORT  GT3-02", "FAHRGESTELL 0417", "1295 KG  V8")): text(t, (.55, e(.55) + .0218, .738 - k * .013), rot(-.06, "X"), .0105, (.02, .02, .02), font="BarlowCondensed-SemiBold.ttf")
    # Anzeige im eigenen Gehäuse vor dem Fahrer
    a = -.20; Rm = rot(a, "X"); D = np.array([SEAT, .325, .885]); at = lambda x, y, z: D + Rm @ np.array([x, y, z]); W, H = .105, .0569
    P = rounded(-W - .020, W + .020, -H - .014, H + .034, .016); n = len(P); L = [np.array([at(x * k, y, z * k) for x, z in P]) for y, k in ((.075, .86), (.060, .97), (.010, 1.), (.000, .99), (-.001, .975))]; loft("gehaeuse", L, "carbon", BLACK, (True, True), sharp=30)
    for x0, x1, z0, z1 in ((-W - .008, W + .008, H, H + .007), (-W - .008, W + .008, -H - .007, -H), (-W - .008, -W, -H, H), (W, W + .008, -H, H)): box("rahmen", at((x0 + x1) / 2, -.0035, (z0 + z1) / 2), ((x1 - x0) / 2, .0035, (z1 - z0) / 2), "plastic", (.012, .012, .013), Rm, .0012)
    obj("schirm", [at(*q) for q in ((-W, -.0015, -H), (W, -.0015, -H), (W, -.0015, H), (-W, -.0015, H))], [(0, 1, 2, 3)], "screen", (0, 0, 0), fix=False)
    nn = Rm @ np.array([0, -1., 0])
    for q in range(21): x, z = ((q - 7) * .0142, H + .020) if q < 15 else ((-W - .0145 if q < 18 else W + .0145), .022 - (q % 3) * .020); disc(at(x, -.001, z), nn, .0052 if q < 15 else .0046, .005, (q / 32, 0, 0), "led", seg=16, dome=.62)
    for x in (-W - .0135, W + .0135):
        for z in (H + .021 - .0, -H - .006): disc(at(x, -.001, z), nn, .0036, .0016, GREY, "metal", seg=10, dome=.8)
    # Schalttafel in der Mitte, zum Fahrer gedreht
    Rm2 = rot(.30, "Z") @ rot(-.34, "X"); M = np.array([.015, .335, .765]); mt = lambda x, y, z: M + Rm2 @ np.array([x, y, z]); m2 = Rm2 @ np.array([0, -1., 0])
    P = rounded(-.150, .150, -.085, .085, .012); loft("tafel", [np.array([mt(x * k, y, z * k) for x, z in P]) for y, k in ((.05, .95), (0, 1), (-.003, .985))], "carbon", BLACK, sharp=30); lab = lambda x, z, t, s=.0088, c=(.78, .79, .80): text(t, mt(x, -.0038, z), Rm2, s, c, font="BarlowCondensed-SemiBold.ttf")
    for i, (t, col) in enumerate((("ZÜNDUNG", RED), ("PUMPE", GREY), ("LICHT", GREY), ("LÜFTER", GREY), ("SCHEIBE", GREY), ("FUNK", GREY))):
        x = -.120 + i * .048; c = mt(x, -.003, .046); disc(c, m2, .0105, .003, (.35, .36, .38), "metal", seg=6, dome=.9); up = i in (0, 1, 2, 5); d = Rm2 @ np.array([0, -.026, .010 if up else -.010]); tube("kipphebel", [c, c + d], np.array([.0032, .0052]), "metal", (.62, .63, .65), 10); meta_ball("kopf", c + d, .0054, "metal", (.62, .63, .65)); lab(x, .022, t)
        if i == 0:
            for q in (-1, 1): box("buegel", mt(x + q * .0135, -.013, .046), (.0018, .012, .020), "plastic", RED, Rm2, .001)
    for i, (t, col) in enumerate((("START", (.01, .34, .05)), ("BOX", (.78, .50, .01)), ("WISCHER", (.72, .73, .74)), ("NEBEL", (.85, .20, .01)))):
        x = -.112 + i * .050; disc(mt(x, -.002, -.018), m2, .0165, .004, (.05, .05, .055), "metal", seg=24, dome=.92); disc(mt(x, -.005, -.018), m2, .0120, .007, col, "plastic", seg=24, dome=.75); lab(x, -.044, t)
    disc(mt(.105, -.002, -.022), m2, .024, .004, (.72, .73, .74), "plastic", seg=30, dome=.96); disc(mt(.105, -.006, -.022), m2, .017, .016, DARK, "plastic", seg=24, dome=.9); box("zeiger", mt(.105, -.0225, -.014), (.0012, .0006, .007), "plastic", WHITE, Rm2, 0); lab(.105, -.056, "KENNFELD")
    for i in range(6): box("sicherung", mt(-.118 + i * .017, -.005, -.066), (.0062, .004, .0062), "plastic", ((.62, .012, .012), (.01, .08, .55), (.78, .50, .01))[i % 3], Rm2, .001)
    # Gelbe Warnleuchte: eigener Knoten, darf flackern
    disc(at(-W - .0145, -.001, -.045), nn, .0062, .006, (1., .55, .02), "plastic", "warnleuchte", 16, .62)
    # Mitteltunnel mit Bremswaage und Feuerlöschergriff
    T = body([(-.90, .15, .12, .42, 5, 0), (-.40, .15, .12, .43, 5, 0), (0, .15, .12, .46, 5, 0), (.36, .16, .12, .56, 5, 0), (.70, .20, .12, .66, 5, 0)], 30, 40); loft("tunnel", T, "carbon", BLACK, sharp=50)
    box("konsole", (-.045, .02, .475), (.075, .17, .018), "carbon", BLACK, rot(.10, "X"), .008); c = np.array([-.075, .09, .498]); disc(c, np.array([0, 0, 1.]), .026, .030, RED, "plastic", seg=20, dome=.85); text("BREMSE  V / H", c + [0, -.045, .002], np.c_[(1, 0, 0), (0, 0, -1), (0, 1, 0)], .012, WHITE, font="BarlowCondensed-SemiBold.ttf")
    for k in range(4): disc(np.array([-.015, .13 - k * .055, .498 - .005 * k]), np.array([0, 0, 1.]), .0095, .008, ((.01, .08, .55), (.72, .73, .74), (.01, .34, .05), (.85, .20, .01))[k], "plastic", seg=16, dome=.8)
    tube("tgriff", [(-.09, -.10, .49), (-.09, -.105, .535)], .005, "metal", GREY, 10); tube("tgriff", [(-.125, -.105, .538), (-.055, -.105, .538)], .009, "plastic", RED, 12)
    # Lenksäule vom Brett zum Lenkrad
    tube("saeulenrohr", [(SEAT, .24, HOME[2] - .052), (SEAT, .42, HOME[2] - .118)], .032, "carbon", BLACK, 20)


def tub():
    """Wanne innen: Boden, Seiten, Schottwände, Rückwand mit Ablage"""
    IN = (.17, .175, .185); S = np.linspace(COWL + .02, REAR, 40); G = []
    for s in S:
        p = section(min(s, COWL))[J3]; b = p * [.985, 1, 1] - [0, 0, .004]; y = b[1]; H = [(b[0], y, b[2]), (b[0] + .035, y, b[2] - .05), (.775, y, .66), (.785, y, .40), (.77, y, .20), (.72, y, .140), (.40, y, .136), (0, y, .136)]; G.append(H + [(-a, c, d) for a, c, d in H[-2::-1]])
    G = [[(x, .80, min(z, .87)) for x, y, z in G[0]]] + G; away(patch("wanne", G, "rubber", IN, sharp=30), (0, -.4, .55), False)
    away(patch("spritzwand", [[(x, .74, z) for x in np.linspace(-.79, .79, 9)] for z in (.13, .5, .88)], "metal", (.20, .205, .215)), (0, -.4, .5), False)
    away(patch("rueckwand", [[(x, -.88, z) for x in np.linspace(-.80, .80, 13)] for z in (.13, .45, .79)], "carbon", BLACK), (0, 0, .5), False)
    away(patch("ablage", [[(x * w, y, z) for x in np.linspace(-1, 1, 13)] for y, z, w in ((-.88, .79, .80), (-1.2, .80, .74), (-1.55, .87, .70), (-1.74, .935, .66))], "carbon", BLACK), (0, -1.1, 1.1), False)
    for x in (-.34, 0, .34): box("sicke", (x, -1.2, .806), (.012, .28, .006), "carbon", BLACK, rot(-.05, "X"), .003)
    box("tank", (0, -1.22, .85), (.24, .17, .035), "metal", (.10, .10, .11), rot(-.10, "X"), .012); disc(np.array([.10, -1.22, .885]), np.array([0, .1, 1.]), .055, .012, GREY, "metal", seg=30)
    for k in range(8): a = k * math.pi / 4; disc(np.array([.10 + .046 * math.cos(a), -1.22 + .046 * math.sin(a), .897]), np.array([0, .1, 1.]), .004, .003, GREY, "metal", seg=6)
    box("blech", (.40, .10, .150), (.27, .50, .006), "metal", (.36, .37, .39), bevel=.002)       # Trittblech Beifahrer
    for i in range(5):
        for j in range(9): disc(np.array([.20 + i * .10, -.32 + j * .105, .155]), np.array([0, 0, 1.]), .020, .003, (.36, .37, .39), "metal", seg=8, dome=.8)
    box("fussbrett", (SEAT, .52, .20), (.20, .16, .008), "metal", (.36, .37, .39), rot(.55, "X"), .003)
    for x, w in ((-.24, .030), (-.37, .035), (-.48, .025)): box("pedal", (x, .46, .30), (w, .006, .055), "metal", ALU, rot(.35, "X"), .003); tube("pedalarm", [(x, .47, .28), (x, .62, .42)], .008, "metal", GREY, 8)
    # Feuerlöscher quer hinter dem Trittblech
    lathe("loescher", [(-.17, .001), (-.165, .040), (-.145, .055), (.13, .055), (.155, .040), (.165, .020), (.19, .020), (.19, .001)], (.40, -.50, .245), 1, "plastic", RED, 30)
    for x in (.29, .49): lathe("schelle", [(-.012, .0565), (-.012, .059), (.012, .059), (.012, .0565)], (x, -.50, .245), 1, "metal", GREY, 30); box("bock", (x, -.50, .175), (.02, .05, .02), "metal", GREY)
    tube("leitung", [(.60, -.50, .245), (.66, -.42, .25), (.68, -.10, .22), (.66, .30, .22), (.40, .60, .30)], .006, "metal", ALU, 8, steps=30)
    # Türen innen: Griffmulde, Riemen, Verkleidungsschrauben
    for s in (-1, 1):
        tube("tuerriemen", [(s * .745, -.42, .72), (s * .725, -.36, .705), (s * .745, -.30, .70)], .011, "suit", CORAL, 8, .3, 12); box("riegel", (s * .752, -.12, .80), (.008, .045, .012), "metal", RED, bevel=.004)
        for y, z in ((.18, .82), (-.10, .84), (-.38, .85), (-.62, .85)): disc(np.array([s * .758, y, z]), np.array([-s, 0, 0.]), .006, .003, GREY, "metal", seg=8)


def seat():
    x0 = SEAT; F = (.022, .022, .025); zs = [(.30, -.62, .19), (.45, -.70, .21), (.62, -.745, .225), (.80, -.770, .235), (.96, -.785, .19), (1.10, -.790, .150), (1.165, -.790, .11)]; k = np.array(zs)
    def shell(d, mat, col, front):       # Schale: hinten gewölbt, an den Seiten nach vorn gezogen
        G = []
        for z in np.linspace(.30, 1.165, 26):
            y, w = curve(k[:, 0], k[:, 1], np.array([z]))[0], curve(k[:, 0], k[:, 2], np.array([z]))[0]; dep = np.interp(z, [.30, .5, .72, .86, .95, 1.06, 1.165], [.30, .26, .22, .12, .23, .22, .05]); G.append([(x0 + (w + d) * math.copysign(min(abs(u) * 1.35, 1), u) * (1 + .04 * max(abs(u) - .74, 0)), y - d + dep * max(abs(u) - .60, 0) ** 1.3 / .4 ** 1.3, z) for u in np.linspace(-1, 1, 31)])
        away(patch("sitz", G, mat, col, sharp=60), (x0, .2, .8), not front); return G
    a = shell(0, "foam", F, True); b = shell(.018, "carbon", BLACK, False)
    for i in (0, -1): tube("sitzrand", [(np.array(p[i]) + q[i]) / 2 for p, q in zip(a, b)], .013, "rubber", BLACK, 8)
    tube("sitzrand", [(np.array(p) + q) / 2 for p, q in zip(a[-1], b[-1])], .013, "rubber", BLACK, 8)
    box("sitzkissen", (x0, -.42, .30), (.19, .27, .05), "foam", F, rot(.14, "X"), .03)
    for s in (-1, 1): box("wange", (x0 + s * .215, -.40, .36), (.022, .28, .10), "carbon", BLACK, rot(.10, "X"), .012); box("schiene", (x0 + s * .15, -.42, .18), (.018, .30, .04), "metal", GREY)
    for s in (-1, 1): tube("gurt_hinten", [(x0 + s * .075, -.775, .90), (x0 + s * .10, -.86, .88), (x0 + s * .14, -.875, .80)], .022, "suit", CORAL, 8, .10, 14)


def person():
    """Rumpf und Beine im Sitz, von oben im Blickfeld des Fahrers"""
    x0 = SEAT; K = [(.40, .165, -.53, .115), (.50, .175, -.555, .125), (.62, .190, -.575, .130), (.72, .200, -.590, .120), (.79, .165, -.600, .095), (.835, .085, -.600, .07)]; k = np.array(K); R = []; t = np.arange(48) * 2 * math.pi / 48
    front = lambda x, z: float(curve(k[:, 0], k[:, 2], np.array([z]))[0] + curve(k[:, 0], k[:, 3], np.array([z]))[0] * (1 - min(abs(x) / curve(k[:, 0], k[:, 1], np.array([z]))[0], 1) ** 2.4) ** (1 / 2.4))
    for z in np.linspace(.40, .835, 40):
        w, y, d = [curve(k[:, 0], k[:, i], np.array([z]))[0] for i in (1, 2, 3)]; e = 2 / 2.4; f = .0022 * np.sin(z * 190 + 3 * np.sin(t * 2 + z * 20)); R.append(np.c_[x0 + (w + f) * np.sign(np.cos(t)) * np.abs(np.cos(t)) ** e, y + (d + f) * np.sign(np.sin(t)) * np.abs(np.sin(t)) ** e, np.full(48, z)])
    loft("rumpf", R, "suit", NAVY, sharp=180)
    for s in (-1, 1):
        bc.meta("schulter", [((x0 + s * .06, -.60, .79), .085), ((x0 + s * .135, -.585, .775), .082), ((x0 + s * .19, -.545, .748), .070)], "suit", NAVY, "body", .02)
        G = [(x0 + s * (.085 - .035 * u), front(s * (.085 - .035 * u), z) + .006, z) for u, z in ((0, .80), (.2, .74), (.5, .64), (.8, .56), (1, .515))]; G = [(x0 + s * .075, -.70, .865), (x0 + s * .085, -.62, .860), (x0 + s * .088, -.53, .835)] + G; tube("gurt", G, .024, "suit", CORAL, 10, .12, 40); box("versteller", (np.array(G[5]) + [0, .004, 0]), (.027, .005, .016), "metal", GREY, bevel=.002)
        tube("beckengurt", [(x0 + s * .05, -.415, .505), (x0 + s * .13, -.455, .480), (x0 + s * .195, -.55, .42)], .024, "suit", CORAL, 10, .12, 16)
        P = [(x0 + s * .085, -.56, .415), (x0 + s * .105, -.30, .455), (x0 + s * .130, -.02, .520), (x0 + s * .132, .06, .515), (x0 + s * .120, .16, .445), (x0 + s * .095, .36, .285), (x0 + s * .090, .42, .235)]; n = 52; q = np.linspace(0, 1, n); r = np.interp(q, [0, .25, .5, .62, .8, 1], [.092, .088, .068, .064, .054, .046]) + .0020 * np.sin(np.arange(n) * .9 + 2 * np.sin(np.arange(n) * .3)); tube("bein", P, r, "suit", NAVY, 24, .95, n)
        tube("beinstreifen", [np.array(p) + [s * rr, 0, .012] for p, rr in zip(P[1:-1], (.086, .066, .064, .060, .049))], .010, "suit", CORAL, 6, .25, 40)
        tube("schuh", [(x0 + s * .090, .40, .235), (x0 + s * .090, .46, .24), (x0 + s * .090, .50, .32), (x0 + s * .090, .505, .36)], np.array([.046, .050, .040, .026]), "suit", (.03, .03, .033), 18, steps=16)
    c = np.array([x0, front(0, .515) + .010, .515]); disc(c, np.array([0, .94, .34]), .034, .014, GREY, "metal", seg=28, dome=.8); disc(c + [0, .013, .005], np.array([0, .94, .34]), .018, .006, RED, "plastic", seg=20)
    text("ADLER", (x0 + .125, front(.095, .70) + .003, .70), np.c_[(-1, 0, 0), (0, -1, 0), (0, 0, 1)], .020, WHITE, "suit", font="BarlowCondensed-BoldItalic.ttf")


def fittings():
    """Netz zum Beifahrer, Innenspiegel, Trinkflasche, Dachkonsole"""
    A = lambda t, z: np.array([-.055 + .045 * t, -.62 + .96 * t, z]); top = lambda t: 1.02 - .13 * t - .03 * math.sin(t * math.pi); low = lambda t: .70 - .02 * t
    for k in range(4): tube("netz", [A(t, top(t) * (1 - k / 3) + low(t) * k / 3) for t in np.linspace(0, 1, 14)], .011, "suit", (.02, .02, .022), 6, .12)
    for t in np.linspace(.06, .94, 8): tube("netz", [A(t, top(t)), A(t, low(t))], .011, "suit", (.02, .02, .022), 6, .12)
    c = np.array([-.05, .04, 1.098]); P = rounded(-.125, .125, -.034, .034, .014); R = rot(.18, "Z"); at = lambda x, y, z: c + R @ np.array([x, y, z]); loft("innenspiegel", [np.array([at(x * k, y, z * k) for x, z in P]) for y, k in ((.022, .80), (.012, .97), (0, 1), (-.002, .985))], "plastic", DARK, (True, False), sharp=40)
    Q = np.array([at(x * .95, -.0005, z * .90) for x, z in P]); loft("rand", [np.array([at(x * .985, -.002, z * .985) for x, z in P]), Q], "plastic", DARK, (False, False)); obj("glass", Q, [tuple(range(len(P)))], "mirror", WHITE, fix=False); o = PARTS["body"][-1]
    if o.data.polygons[0].normal.y > 0: o.data.flip_normals()
    tube("spiegelarm", [c + [0, .015, .01], c + [.01, .03, .05], c + [.02, -.10, .078]], .006, "metal", GREY, 8, steps=12)
    lathe_y("flasche", [(-.07, .001), (-.07, .036), (.05, .036), (.07, .015), (.09, .013), (.09, .001)], (-.10, -.44, .52), "plastic", (.55, .57, .60), 20); tube("trinkschlauch", [(-.10, -.53, .52), (-.12, -.62, .62), (-.20, -.66, .85), (-.24, -.60, 1.0)], .004, "plastic", (.45, .47, .5), 6, steps=20)
    box("dachkonsole", (SEAT + .12, -.17, 1.128), (.07, .035, .010), "carbon", BLACK, bevel=.004)
    for k in range(3): x = SEAT + .075 + k * .045; disc(np.array([x, -.17, 1.118]), np.array([0, 0, -1.]), .008, .006, (.72, .73, .74) if k else RED, "plastic", seg=14)
    tube("luftschlauch", [(.22, .60, .70), (.10, .50, .60), (.16, .36, .50), (.34, .30, .42)], .034 + .0025 * np.sin(np.arange(60) * 1.6), "rubber", (.02, .02, .021), 16, steps=60)


def trim_new():
    """innen_neu: Carbon, geordnet. innen_alt: Reste eines Straßenautos, lose Kabel. brett_*: Armaturenbrett zusammengestückelt oder sauber"""
    for s in (-1, 1):
        g = "innen_neu"; pan = [[(s * (.752 + .012 * (z < .70)), y, z) for z in np.linspace(.44, .83, 7)] for y in np.linspace(-.66, .22, 13)]; away(patch("tafel", pan, "carbon", BLACK, g), (0, -.3, .6), False)
        R = np.c_[(0, -s, 0), (s, 0, 0), (0, 0, 1)] if s > 0 else np.c_[(0, 1, 0), (-1, 0, 0), (0, 0, 1)]; text("ADLER MOTORSPORT", (s * .755, -.18, .66), R, .034, WHITE, "plastic", g, font="BarlowCondensed-BoldItalic.ttf")
        g = "innen_alt"; pan = [[(s * (.748 + .012 * (z < .70) + .004 * math.sin(y * 9 + z * 14)), y, z) for z in np.linspace(.40, .84, 9)] for y in np.linspace(-.70, .26, 19)]; away(patch("tuerpappe", pan, "suit", (.115, .085, .060), g), (0, -.3, .6), False)
        tube("armlehne", [(s * .735, -.55, .64), (s * .705, -.45, .655), (s * .705, -.10, .665), (s * .74, .02, .66)], .026, "rubber", (.05, .038, .030), 12, 1, 24, group=g); disc(np.array([s * .742, .08, .60]), np.array([-s, 0, 0.]), .070, .008, (.02, .02, .02), "rubber", g, 28, .9)
        d = np.array([-s, 0, 0.]); disc(np.array([s * .738, -.02, .74]), d, .018, .02, GREY, "metal", g, 16); tube("kurbel", [(s * .718, -.02, .74), (s * .712, .04, .775), (s * .69, .045, .778)], .006, "metal", GREY, 8, group=g)
        for y0, z0, y1, z1 in ((-.40, .80, -.18, .83), (.10, .50, .22, .44)): away(patch("tape", [[(s * .741, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t + q) for q in (-.024, .024)] for t in np.linspace(0, 1, 6)], "plastic", TAPE, g), (0, -.3, .6), False)
    g = "innen_neu"; box("wannenblech", (.42, .30, .46), (.20, .02, .12), "carbon", BLACK, rot(-.2, "X"), .006, group=g)
    for x, z, w, h, c in ((.33, .49, .075, .045, (.05, .05, .055)), (.50, .47, .060, .060, (.36, .37, .39)), (.40, .39, .050, .030, (.01, .05, .20))): box("steuergeraet", (x, .268, z), (w, .018, h), "metal", c, rot(-.2, "X"), .005, group=g)
    for k in range(3): tube("baum", [(.30 + k * .012, .25, .44), (.31 + k * .012, .20, .30), (.26 + k * .012, .05, .172), (.25 + k * .012, -.40, .170), (.20, -.84, .20)], .006, "rubber", BLACK, 8, steps=30, group=g)
    for y in (0, -.18, -.36): box("schelle", (.262, y, .178), (.024, .006, .010), "metal", GREY, bevel=.002, group=g)
    g = "innen_alt"; rg = np.random.default_rng(4)       # Kabelgewirr unter dem Brett, Werkzeugkiste, Teppichrest
    for k in range(13):
        c = ((.62, .012, .012), (.01, .08, .45), (.70, .45, .01), (.02, .02, .02), (.01, .25, .05))[k % 5]; x = rg.uniform(.02, .60); P = [(x, .40, .66), (x + rg.uniform(-.1, .1), .33 - rg.uniform(0, .08), .60 - rg.uniform(.02, .12)), (x + rg.uniform(-.2, .2), .28 - rg.uniform(0, .10), .48 - rg.uniform(0, .18)), (x + rg.uniform(-.25, .25), .34, .40), (.20 + rg.uniform(0, .3), .42, .24)]; tube("kabel", P, .0034, "plastic", c, 6, steps=26, group=g)
    box("kiste", (.46, -.12, .21), (.17, .10, .055), "metal", (.05, .12, .30), rot(.15, "Z"), .006, group=g); tube("kistengriff", [(.40, -.13, .265), (.40, -.13, .29), (.52, -.11, .29), (.52, -.11, .265)], .006, "metal", GREY, 8, group=g); box("schluessel", (.44, -.27, .165), (.10, .010, .004), "metal", (.42, .43, .45), rot(.6, "Z"), .002, group=g)
    box("steuergeraet", (.36, .28, .52), (.09, .02, .055), "metal", (.36, .37, .39), rot(.10, "Y"), .005, group=g)
    # Brett: alt mit Loch, Zusatzuhr, Klebeband, Draht und Zetteln
    g = "brett_alt"; e = lambda x: .355 - .075 * (abs(x) / .72) ** 3
    for x0, z0, x1, z1, c in ((-.58, .895, -.50, .80, TAPE), (.19, .896, .24, .80, TAPE), (.20, .80, .42, .78, GAFFA)): away(patch("tape", [[(x0 + (x1 - x0) * t + dx, min(e(x0 + (x1 - x0) * t), .36) + (.012 if z0 + (z1 - z0) * t < .87 else -.004), z0 + (z1 - z0) * t + (dx * .2)) for dx in (-.024, .024)] for t in np.linspace(0, 1, 7)], "plastic", c, g), (0, -.3, .85), False)
    top = lambda x, y: screen(x / .735, 1.)[2]       # Band quer über das Gehäuse der Anzeige
    away(patch("tape", [[(SEAT + .1255, .322 + q, .955 - .10 * t) for q in (.0, .045)] for t in (0, .5, 1)], "plastic", TAPE, g), (2, .3, .9), False); away(patch("tape", [[(SEAT + .127 - .055 * t, .328 + q, .9775 - .0 * t) for q in (.0, .045)] for t in (0, .5, 1)], "plastic", TAPE, g), (SEAT, .3, .5))
    c = np.array([-.60, e(-.6) - .010, .935]); lathe_y("zusatzuhr", [(-.045, .001), (-.045, .034), (0, .036), (.006, .036), (.006, .031), (.001, .031), (.001, .0005)], c, "metal", (.05, .05, .055), 30, group=g); box("nadel", c + [.007, -.0025, .008], (.0012, .0006, .015), "plastic", RED, rot(-.7, "Y"), 0, group=g); text("°C", c + [0, -.0022, -.014], np.eye(3), .012, WHITE, "plastic", g, font="BarlowCondensed-SemiBold.ttf")
    for a in np.linspace(-2.2, 2.2, 9): box("strich", c + [.026 * math.sin(a), -.0020, .026 * math.cos(a)], (.0008, .0003, .003), "plastic", RED if a > 1.4 else WHITE, rot(a, "Y"), 0, group=g)
    tube("draht", [c + [0, .03, -.03], c + [.03, .02, -.10], c + [.10, .0, -.13], (-.40, .30, .72), (-.30, .37, .64)], .003, "plastic", RED, 6, steps=24, group=g); box("schelle", c + [0, .01, -.045], (.012, .012, .010), "metal", GREY, bevel=.002, group=g)
    g = "zettel"
    for x, z, w, h, a, col, T in ((.245, .905, .062, .040, .10, (.72, .60, .10), ("2. GANG HAKT!", "SACHTE  -E.")), (-.155, .925, .040, .028, -.12, (.70, .70, .66), ("ZIEHT NACH", "RECHTS"))):
        R = rot(a, "Y") @ rot(-.42, "X"); c = np.array([x, e(x) - .012, z]); box("papier", c, (w, .0005, h), "suit", col, R, 0, group=g); box("tape", c + R @ np.array([0, -.0012, h - .002]), (.022, .0005, .010), "plastic", TAPE, R, 0, group=g)
        for k, t in enumerate(T): text(t, c + R @ np.array([0, -.0012, .010 - k * .024 * h / .040 - .004]), R @ rot(.03, "Y"), .0215 * h / .040, (.02, .03, .16), "plastic", g, font="BarlowCondensed-SemiBoldItalic.ttf")
    # Riss in der Scheibe unten rechts
    g = "riss"; rg = np.random.default_rng(11); o0 = (.34, .80)
    def crack(u, v, a, n, l, w):
        P = []
        for _ in range(n):
            P.append(screen(u, v) - [0, .002, .004]); a += rg.normal(0, .22); u += math.cos(a) * l * 1.36; v += math.sin(a) * l * 1.35
            if not (.09 < v < .965 and abs(u) < .92): break
            if rg.random() < .16 and w > .0007: crack(u, v, a + rg.choice((-1, 1)) * rg.uniform(.5, 1.1), n // 2, l, w * .7)
        if len(P) > 2: tube("riss", P, w, "plastic", (.62, .66, .68), 4, group=g, cap=(False, False))
    for a, n in ((-2.75, 24), (-1.9, 12), (-.5, 15), (.5, 8), (2.7, 9)): crack(*o0, a, n, .022, .0009)
    for r in (.012, .024): tube("stern", [screen(o0[0] + r * math.cos(t) * (1 + .2 * math.sin(5 * t)), o0[1] + r * 2.2 * math.sin(t)) - [0, .002, .004] for t in np.linspace(0, 2 * math.pi, 15)], .0008, "plastic", (.62, .66, .68), 4, group=g)


# ------------------------------------------------------------- Lenkrad, Räder
def steering():
    """GT-Lenkrad: oben offen und flach, damit die Anzeige frei bleibt, unten geschlossen, zehn Knöpfe, drei Regler"""
    g = "steer"; MB = (.012, .012, .013); mir = lambda P: [(x, z) for x, z in P] + [(-x, z) for x, z in P[::-1]]; N = np.array([0, -1., 0])
    def slab(name, P, y0, y1, mat, col, bevel): n = len(P); return obj(name, [(x, y, z) for y in (y0, y1) for x, z in P], [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], mat, col, g, bevel=bevel)
    lab = lambda x, z, t, s=.0062, y=-.0128, c=(.76, .77, .79): text(t, (x, y, z), np.eye(3), s, c, "plastic", g, font="BarlowCondensed-SemiBold.ttf")
    E = np.array([(0, .058), (.062, .058), (.100, .064), (.132, .074), (.137, .060), (.128, .044), (.112, .022), (.108, -.010), (.118, -.036), (.134, -.052), (.131, -.068), (.108, -.066), (.072, -.070), (0, -.070)]); O = [tuple(q) for q in E[1:-1]]
    for _ in range(2): O = [O[0]] + [(a[0] * t + b[0] * (1 - t), a[1] * t + b[1] * (1 - t)) for a, b in zip(O, O[1:]) for t in (.77, .23)] + [O[-1]]
    O = np.array(mir(O)); slab("carbon", O, -.007, .010, "carbon", BLACK, .0022); slab("front", O * (.95, .93), -.0112, -.006, "rubber", MB, .0014)
    slab("feld", np.array(mir([(.0, .050), (.044, .050), (.056, .038), (.056, -.052), (.046, -.062), (0, -.062)][1:-1])), -.0128, -.010, "carbon", SILVER, .0010)
    RED_, GRN, WHT, BLU, YEL, ORG = RED, (.01, .34, .05), (.72, .73, .74), (.01, .08, .55), (.78, .50, .01), (.85, .20, .01)
    for x, z, col, t, r in ((-.104, .050, ORG, "FUNK", .0092), (-.078, .040, WHT, "N", .0078), (-.078, .012, BLU, "ABS -", .0078), (-.078, -.016, BLU, "ABS +", .0078), (-.084, -.046, YEL, "BOX", .0092), (.104, .050, RED_, "LICHTHUPE", .0092), (.078, .040, WHT, "WISCHER", .0078), (.078, .012, GRN, "TC -", .0078), (.078, -.016, GRN, "TC +", .0078), (.084, -.046, YEL, "TEMPO 80", .0092)):
        disc(np.array([x, -.0108, z]), N, r + .0030, .0030, col, "plastic", g, 26, .92); disc(np.array([x, -.0128, z]), N, r + .0008, .0022, MB, "metal", g, 26, .95); disc(np.array([x, -.0140, z]), N, r, .0060, MB if col != WHT else WHT, "plastic", g, 26, .72); lab(x, z - r - .0066, t, .0056)
    for x, z, r, col, t, a in ((-.030, -.018, .0145, ORG, "ABS", -.6), (.030, -.018, .0145, GRN, "TC", .5), (0, -.040, .0120, WHT, "MOTOR", .1)):
        disc(np.array([x, -.0126, z]), N, r * 1.14, .0014, col, "plastic", g, 32, .95); disc(np.array([x, -.0138, z]), N, r * .90, .0100, MB, "plastic", g, 26, .92); R = rot(a, "Y"); box("griff", (x, -.0255, z), (r * .24, .0045, r * .80), "plastic", (.02, .02, .022), R, .0016, group=g); box("pfeil", np.array([x, -.0303, z]) + R @ np.array([0, 0, r * .42]), (.0008, .0003, r * .36), "plastic", WHT, R, 0, group=g)
        for q in range(12): R = rot(q * math.pi / 6, "Y"); box("skala", np.array([x, -.0143, z]) + R @ np.array([0, 0, r * 1.02]), (.0004, .00015, .0012), "plastic", MB, R, 0, group=g)
    lab(-.030, -.0400, "ABS", y=-.0133); lab(.030, -.0400, "TC", y=-.0133); text("ADLER", (0, -.0132, .034), np.eye(3), .0180, CORAL, "plastic", g, font="BarlowCondensed-BoldItalic.ttf"); text("MOTORSPORT", (0, -.0132, .0195), np.eye(3), .0088, WHT, "plastic", g, font="BarlowCondensed-SemiBold.ttf")
    for s in (-1, 1):
        S = np.array([s, 1, 1])
        for x, z in ((.050, .044), (.052, -.056), (.122, .0665), (.122, -.061)): disc(np.array([s * x, -.0125 if x < .1 else -.0106, z]), N, .0030, .0014, GREY, "metal", g, 12, .8)
        G = np.array([(.1240, -.001, .0720), (.1370, -.004, .0800), (.1470, -.007, .0660), (.1475, -.008, .0350), (.1455, -.008, .0050), (.1465, -.008, -.0250), (.1465, -.007, -.0550), (.1370, -.005, -.0860), (.1100, -.001, -.1060), (.0600, .001, -.1130), (0, .001, -.1140)]) * S; n = 84
        rr = np.interp(np.arange(n), [0, 6, 14, 22, 32, 44, 54, 66, 83], [.0100, .0150, .0180, .0162, .0178, .0180, .0155, .0125, .0125]); tube("grip", G, rr, "foam", (.040, .041, .045), 24, 1.05, n, group=g); tube("naht", G[1:-1] + np.array([-s * .0168, -.004, .002]) * [1, 1, 1], .0009, "suit", CORAL, 6, steps=60, group=g)
        tube("steg", [(s * .056, .001, -.066), (s * .050, .001, -.112)], .008, "carbon", BLACK, 10, .6, group=g)
        Q = smooth_outline([(s * x, z) for x, z in ((.060, .004), (.095, -.010), (.126, -.010), (.131, .026), (.131, .070), (.120, .092), (.100, .084), (.060, .046))][::s]); n = len(Q); pg = "paddle_l" if s < 0 else "paddle_r"
        obj("paddle", [(x, y, z) for y in (.020, .024) for x, z in Q], [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], "carbon", SILVER, pg, bevel=.0012); bc.glove(s, S)
    lathe_y("nabe", [(-.018, .040), (-.060, .034), (-.070, .042), (-.082, .042), (-.082, .001)], (0, 0, 0), "metal", (.05, .05, .055), 36, group=g); tube("welle", [(0, .07, 0), (0, .30, 0)], .021, "carbon", BLACK, 18, group=g)


def wheels():
    RIM = (.075, .076, .082)
    for g, (x, y, z) in HUB.items():
        s = 1 if x > 0 else -1; w = .30 if y > 0 else .31; c = (x, y, z); h = w / 2; C = np.array(c); X = np.array([s, 0, 0])
        T = [(-h + .012, .232), (-h - .004, .245), (-h - .010, .27), (-h - .012, .295), (-h - .006, .318), (-h + .010, .333), (-h + .030, .341), (-h * .5, .3445), (0, .3455), (h * .5, .3445), (h - .030, .341), (h - .010, .333), (h + .006, .318), (h + .012, .295), (h + .010, .27), (h + .004, .245), (h - .012, .232)]
        lathe("tyre", T, c, s, "tyre", BLACK, 96, group=g, sharp=60)
        lathe("lip", [(h - .012, .234), (h - .001, .238), (h + .002, .231), (h - .004, .223), (h - .022, .217), (h - .060, .212), (-h + .03, .210), (-h + .012, .222), (-h + .008, .234)], c, s, "metal", RIM, 96, group=g, sharp=50); lathe("bett", [(-h + .008, .234), (-h + .03, .216), (h - .05, .218), (h - .012, .232)], c, s, "metal", (.05, .05, .055), 72, group=g)
        for q in range(10):       # fünf Doppelspeichen, zur Nabe zusammenlaufend und nach innen gewölbt
            a = (q // 2) * math.pi * 2 / 5 + (.215 if q % 2 else -.215); d = np.array([0, math.cos(a), math.sin(a)]); b = np.array([0, -math.sin(a), math.cos(a)]) * (1 if q % 2 else -1); K = [C + X * (h - .078) + d * .044 - b * .012, C + X * (h - .066) + d * .095 - b * .006, C + X * (h - .038) + d * .165 + b * .003, C + X * (h - .012) + d * .222 + b * .012]; R = []
            for t in np.linspace(0, 3, 13):
                p = np.array([float(curve([0, 1, 2, 3], [k[i] for k in K], np.array([t]))[0]) for i in range(3)]); u, v = np.interp(t, [0, 1, 2, 2.7, 3], [.021, .0135, .0120, .017, .026]), np.interp(t, [0, 1, 2, 3], [.022, .019, .014, .010]); e = np.cross(X, d); R.append(np.array([p - e * u - X * v, p + e * u - X * v, p + e * u * .95 + X * v * .3, p + e * u * .55 + X * v, p - e * u * .55 + X * v, p - e * u * .95 + X * v * .3]))
            loft("spoke", R, "metal", RIM, group=g, sharp=40)
        lathe("nabe", [(h - .105, .066), (h - .064, .062), (h - .052, .050), (h - .052, .030)], c, s, "metal", RIM, 40, group=g); lathe("nut", [(h - .056, .038), (h - .036, .036), (h - .030, .030), (h - .034, .017), (h - .034, .0005)], c, s, "metal", (.55, .06, .04) if s > 0 else (.04, .10, .55), 12, group=g, sharp=20)
        for q in range(20): a = q * math.pi / 10; R = rot(a, "X"); box("bolt", C + R @ np.array([s * (h - .010), .2275, 0]), (.003, .0030, .0030), "metal", GREY, R, 0, group=g)
        a = .9; d = np.array([0, math.cos(a), math.sin(a)]); tube("ventil", [C + X * (h - .012) + d * .216, C + X * (h + .008) + d * .206], .0032, "metal", GREY, 8, group=g)
        m = h - .125; f = y > 0       # Bremsscheibe dreht mit, Sättel stehen in bremsen_neu oder bremsen_alt
        lathe("disc", [(m - .016, .085), (m - .016, .190), (m + .016, .190), (m + .016, .085)], c, s, "metal", (.16, .155, .15), 64, group=g, sharp=40); lathe("topf", [(m + .016, .088), (m + .022, .084), (m + .030, .060), (m + .030, .02)], c, s, "metal", (.045, .045, .05), 40, group=g)
        for q in range(24): a = q * math.pi / 12; r = .115 + .055 * (q % 3) / 2; p = C + X * (m + .0165) + np.array([0, r * math.cos(a), r * math.sin(a)]); disc(p, X * 1., .0042, .0004, (.02, .02, .02), "metal", g, 8, .9)
        for g2, col, big in (("bremsen_neu", CORAL, 1), ("bremsen_alt", (.12, .060, .035), 0)):
            R = []; a0 = math.pi - .55 if f else .55; k = 1.25 if big else .85
            for t in np.linspace(-.5 * k, .5 * k, 14): e = np.array([0, math.cos(a0 + t), math.sin(a0 + t)]); q = 1 - .16 * abs(t / k * 2) ** 4; r0, r1, v = .135, .135 + (.074 if big else .062) * q, (.052 if big else .040) * q; R.append(np.array([C + X * (m - v) + e * r0, C + X * (m + v) + e * r0, C + X * (m + v * 1.06) + e * (r0 + (r1 - r0) * .6), C + X * (m + v * .7) + e * r1, C + X * (m - v * .7) + e * r1, C + X * (m - v * 1.06) + e * (r0 + (r1 - r0) * .6)]))
            loft("sattel", R, "paint" if big else "metal", col, group=g2, sharp=40)
            for t in (-.3, 0, .3)[: 3 if big else 2]: e = np.array([0, math.cos(a0 + t * k), math.sin(a0 + t * k)]); disc(C + X * (m + (.053 if big else .041)) + e * .165, X * 1., .017, .003, GREY if big else (.09, .05, .03), "metal", g2, 18, .8)


# ------------------------------------------------------------- Ausgabe
ALT = ("fluegel_alt", "splitter_alt", "haube_alt", "grill_alt", "auspuff_alt", "kotfluegel_alt", "bremsen_alt", "innen_alt", "brett_alt", "zettel", "flicken", "riss")
CLEAR = ("scheibe", "scheiben_rest", "glas_dunkel", "riss", "banner", "wischer")
FINE = {"steer": 1.6, "helmet": .85, "arm_l": .85, "arm_r": .85, "paddle_l": 1.5, "paddle_r": 1.5, "body": 1., "innen_neu": 1.2, "brett_alt": 1.5, "zettel": 3., "banner": 1.4, "scheibe": 9., "scheiben_rest": 9., "glas_dunkel": 9., "wischer": 2.}


PC = {"arm_l": .75, "arm_r": .75, "helmet": .6, "body": .95}


def plan(lo, hi):
    """Ebene Dreiecke behalten nach dem Vereinfachen eine ebene Normale (sonst ziehen gerundete Kanten Glanzkeile über die ganze Fläche)"""
    hi.calc_loop_triangles(); C = [v.co.copy() for v in hi.vertices]; T = [tuple(t.vertices) for t in hi.loop_triangles]; K = [tuple(t.loops) for t in hi.loop_triangles]; H = [c.vector.copy() for c in hi.corner_normals]; tree = BVHTree.FromPolygons(C, T)
    N = [c.vector.copy() for c in lo.corner_normals]; X = [v.co for v in lo.vertices]; many = 0

    def at(p):
        q, _, i, _ = tree.find_nearest(p)
        w = barycentric_transform(q, C[T[i][0]], C[T[i][1]], C[T[i][2]], Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))); return (H[K[i][0]] * w.x + H[K[i][1]] * w.y + H[K[i][2]] * w.z).normalized()

    for f in lo.polygons:
        n = f.normal; c = f.center
        if n.length < .5 or f.area < 2e-6: continue
        P = [at(X[v].lerp(c, .35)) for v in f.vertices]
        if min(q.dot(n) for q in P) > .985:
            many += 1
            for l, q in zip(f.loop_indices, P): N[l] = q
    lo.normals_split_custom_set(N); return many


def finish(ratio, path):
    """Wie build_car.finish, aber mit eigenen Knoten, Radhöhen und UV der Scheibe"""
    dg = bpy.context.evaluated_depsgraph_get(); new = {}; bill = {}
    for g, L in PARTS.items():
        new[g] = []
        for o in L:
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg); n = len(me.vertices)
            if not n: continue
            bill[g + ' ' + o.name.split('.')[0]] = bill.get(g + ' ' + o.name.split('.')[0], 0) + sum(len(p.vertices) - 2 for p in me.polygons); a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.tile((*o["col"], 1), n).astype('f')); uv = me.uv_layers.new(name="UVMap"); q = me.attributes.get("uvp")
            if q: d = np.empty(n * 2, 'f'); q.data.foreach_get("vector", d); li = np.empty(len(me.loops), 'i'); me.loops.foreach_get("vertex_index", li); uv.data.foreach_set("uv", (d.reshape(-1, 2)[li] * (1, -1) + (0, 1)).astype('f').ravel()); me.attributes.remove(q)
            q = bpy.data.objects.new(o.name, me); bpy.context.scene.collection.objects.link(q); new[g].append(q)
    for L in PARTS.values():
        for o in L: bpy.data.objects.remove(o)
    ob = {}; fine = {}
    for g, L in new.items():
        if len(L) > 1:
            with bpy.context.temp_override(active_object=L[0], selected_editable_objects=L, selected_objects=L): bpy.ops.object.join()
        ob[g] = L[0]; L[0].name = g; L[0].data.name = g
    for g, o in ob.items():
        o.modifiers.new("t", 'TRIANGULATE').keep_custom_normals = True; r = PC.get(g, 1.) if ratio == 1 else min(1., ratio * FINE.get(g, 1.))
        if r < 1:
            hi = o.copy(); hi.data = o.data.copy(); bpy.context.scene.collection.objects.link(hi); hi.modifiers.clear(); fine[g] = hi.data; d = o.modifiers.new("d", 'DECIMATE'); d.ratio = r; m = o.modifiers.new("n", 'DATA_TRANSFER'); m.object = hi; m.use_loop_data = True; m.data_types_loops = {'CUSTOM_NORMAL'}; m.loop_mapping = 'POLYINTERP_NEAREST'
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); fin = {g: bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg) for g, o in ob.items()}
    for g, hi in fine.items(): plan(fin[g], hi)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    for g in ("arm_l", "arm_r", "helmet"): fin[g].transform(Matrix.Translation(bc.SHIFT))
    H = Vector(HOME); off = lambda g: H if g == "steer" or g in bc.HINGE else Vector((0, 0, 0)); V, F = [], []
    fin["wischer"].transform(WIPE["m"])
    for g, me in fin.items():
        if g in ALT or g in CLEAR: continue
        k = len(V); V += [v.co + off(g) for v in me.vertices]; F += [[a + k for a in p.vertices] for p in me.polygons]
    F += [[len(V), len(V) + 1, len(V) + 2, len(V) + 3]]; V += [Vector(p) for p in ((-9, -9, 0), (9, -9, 0), (9, 9, 0), (-9, 9, 0))]; bvh = BVHTree.FromPolygons(V, F); G = np.random.default_rng(1).normal(size=(32 if ratio == 1 else 48, 3)); G /= np.linalg.norm(G, axis=1)[:, None]; G = [Vector(r) for r in G]; tot = {}
    for g, me in fin.items():
        a = me.color_attributes["Col"]; me.color_attributes.active_color = a; f = off(g); low = .30 if g.startswith("arm") else 0.
        if g not in CLEAR:
            for v in me.vertices:
                n = v.normal; p = v.co + f + n * .006; hit = 0.; n = n * 1.02
                for r in G: h = bvh.ray_cast(p, (r + n).normalized(), .9)[3]; hit += 1 if h is None else (h / .9) ** .6
                c = a.data[v.index].color; a.data[v.index].color = (c[0], c[1], c[2], max(hit / len(G), low))
        org = H if g == "steer" else Vector(bc.HINGE.get(g) or HUB.get(g) or (0, 0, 0)); o = bpy.data.objects.new(g, me)
        if g in HUB or g in bc.HINGE: me.transform(Matrix.Translation(-org))
        o.location = org; bpy.context.scene.collection.objects.link(o); tot[g] = len(me.polygons)
        if g == "steer": o.rotation_euler = (math.radians(-bc.TILT), 0, 0)
        if g == "wischer": me.transform(WIPE["m"].inverted()); o.matrix_world = WIPE["m"]
    for g in bc.HINGE: bpy.data.objects[g].parent = bpy.data.objects["steer"]
    bc.rig(); bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=os.path.join(bc.OUT, path), use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False)
    if "--liste" in sys.argv: print("TEILE", sorted(bill.items(), key=lambda q: -q[1])[:45])
    print("AUTO", path, sum(tot.values()), tot)


def mesh():
    for ratio, path in ((1.0, "gt3.glb"), (.19, "gt3_quest.glb")):
        if ratio == 1.0 and "--schnell" in sys.argv or ratio < 1 and "--fein" in sys.argv: continue
        bpy.ops.wm.read_factory_settings(use_empty=True); PARTS.clear(); h = hull(); bm = bmesh.new(); bm.from_mesh(h.data); SURF["hull"] = BVHTree.FromBMesh(bm); bm.free()
        outside(h); aero(); cabin(); glass(); wiper(); cage(ratio == 1); dash(); tub(); seat(); person(); fittings(); trim_new(); steering(); bc.driver(); wheels()
        for o in list(PARTS["body"]):       # Schultern aus build_car sitzen im Formel-1-Auto
            if o.name.startswith("shoulder"): PARTS["body"].remove(o); bpy.data.objects.remove(o)
        if ratio < 1: glass("glas_dunkel", "glas_dunkel", "glass")
        finish(ratio, path)


if __name__ == "__main__": mesh()
