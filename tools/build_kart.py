"""Kart, Helmkopf ohne Helm (Rolf, Ruth, Kinder) und Kleinteile für die Story, ganz aus Formeln.
Aufruf (Projektordner):  blender -b --factory-startup --python tools/build_kart.py
Ergebnis: assets/generated/kart.glb mit Knoten body, steer, wheel_fl, wheel_fr, wheel_rl, wheel_rr
x rechts, y vorn, z oben, Meter, Ursprung am Boden in der Mitte des Radstands. Materialnamen wählt scripts/story/kart.gd."""
import bpy, bmesh, math, os
import numpy as np
from mathutils import Vector, Matrix

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = os.path.join(ROOT, "assets/generated")
V = lambda *a: np.array(a, float)
GROUPS = {}
FRONT, REAR = .53, -.51
STEER, TILT = Vector((0, .235, .47)), math.radians(48)  # Mitte des Lenkrads, Neigung der Säule


def add(name, v, f, mat, group="body", bevel=0.0, sub=0, smooth=40):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, p)) for p in v], [], [tuple(map(int, q)) for q in f]); b = bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-6); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(me); b.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); me.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
    if bevel: m = o.modifiers.new("b", 'BEVEL'); m.width = bevel; m.segments = 3; m.limit_method = 'ANGLE'; m.angle_limit = math.radians(30)
    if sub: m = o.modifiers.new("s", 'SUBSURF'); m.levels = m.render_levels = sub
    me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(smooth)) if not sub and not bevel else None
    if bevel: o.modifiers.new("w", 'WEIGHTED_NORMAL').keep_sharp = False
    GROUPS.setdefault(group, []).append(o); return o


def tube(pts, r, mat="metal", group="body", n=10, closed=False, dense=8):
    """Rohr entlang eines weich gerundeten Linienzugs"""
    p = [Vector(q) for q in pts]; m = len(p); w = []
    rng = range(m) if closed else range(m - 1)
    for i in rng:
        a, b, c, d = (p[(i + k) % m] if closed else p[min(max(i + k, 0), m - 1)] for k in (-1, 0, 1, 2))
        for t in np.arange(dense) / dense: w.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed: w.append(p[-1])
    v, f = [], []; k = len(w); up = Vector((0, 0, 1))
    for i, q in enumerate(w):
        t = ((w[(i + 1) % k] - w[i - 1]) if closed else (w[min(i + 1, k - 1)] - w[max(i - 1, 0)])).normalized(); x = t.cross(up); x = Vector((1, 0, 0)) if x.length < 1e-3 else x.normalized(); y = x.cross(t)
        if i and (x.dot(px)) < 0: x, y = -x, -y
        px = x; v += [q + (x * math.cos(a) + y * math.sin(a)) * r for a in np.arange(n) * 2 * math.pi / n]
    for i in range(k if closed else k - 1):
        for j in range(n): f.append([i * n + j, i * n + (j + 1) % n, ((i + 1) % k) * n + (j + 1) % n, ((i + 1) % k) * n + j])
    if not closed: f += [list(range(n))[::-1], [(k - 1) * n + j for j in range(n)]]
    return add("rohr", v, f, mat, group)


def box(c, h, mat, group="body", bevel=.006, rot=None):
    v = [V(x, y, z) * h for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]; v = [(np.array(rot) @ q if rot is not None else q) + c for q in v]
    return add("kasten", v, [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]], mat, group, bevel)


def lathe(prof, mat, group, c=(0, 0, 0), axis="x", n=40, smooth=40):
    v, f = [], []; m = len(prof)
    for r, h in prof:
        for a in np.arange(n) * 2 * math.pi / n: p = {"x": (h, r * math.cos(a), r * math.sin(a)), "y": (r * math.cos(a), h, r * math.sin(a)), "z": (r * math.cos(a), r * math.sin(a), h)}[axis]; v.append(V(*p) + c)
    for i in range(m - 1): f += [[i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j] for j in range(n)]
    for i in (0, m - 1):
        if prof[i][0] > 1e-4: f.append([i * n + j for j in range(n)])
    return add("dreh", v, f, mat, group, smooth=smooth)


def loft(rings, mat, group="body", sub=1, cap=True, closed=True):
    n = len(rings[0]); v = [p for r in rings for p in r]; f = []
    for i in range(len(rings) - 1): f += [[i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j] for j in range(n if closed else n - 1)]
    if cap: f += [list(range(n)), [(len(rings) - 1) * n + j for j in range(n)]]
    return add("form", v, f, mat, group, sub=sub)


def sup(cx, cy, cz, a, b, e=.55, n=16, plane="xz", lean=0.0):
    """Superellipse als Ring"""
    o = []
    for t in np.arange(n) * 2 * math.pi / n:
        u = math.copysign(abs(math.cos(t)) ** e, math.cos(t)) * a; w = math.copysign(abs(math.sin(t)) ** e, math.sin(t)) * b; o.append(V(cx + u, cy + lean * w, cz + w) if plane == "xz" else V(cx, cy + u, cz + w) if plane == "yz" else V(cx + u, cy + w, cz))
    return o


def chassis():
    for s in (-1, 1):
        tube([(s * .20, .72, .075), (s * .24, .55, .07), (s * .33, .30, .06), (s * .34, 0, .06), (s * .32, -.35, .065), (s * .28, -.72, .085)], .015)
        tube([(s * .24, .56, .075), (s * .36, .545, .10), (s * .44, FRONT, .125)], .014); box(V(s * .455, FRONT, .13), V(.018, .03, .045), "metal")
        tube([(s * .455, FRONT, .13), (s * .53, FRONT, .13)], .011, n=8, dense=2)
        tube([(s * .30, .33, .085), (s * .43, .47, .12)], .007, "chrome", n=8, dense=2)      # Spurstange
        tube([(s * .33, .24, .07), (s * .46, .24, .075), (s * .555, .20, .10), (s * .565, -.05, .11), (s * .54, -.27, .095), (s * .33, -.27, .07)], .010, "chrome")
        # Seitenkasten
        R = [(.33, .070, .040, .30), (.27, .105, .070, .45), (.10, .112, .088, .5), (-.10, .110, .092, .5), (-.24, .100, .080, .45), (-.31, .060, .045, .3)]
        loft([sup(s * (.505 if k else .485), 0, .150, w * .86, h, e, plane="xz") if False else [p + V(0, y, 0) for p in sup(s * (.505 + .02 * (k > 0)), 0, .145, w * .82, h, e)] for k, (y, w, h, e) in enumerate(R)], "lack")
        box(V(s * .30, -.60, .16), V(.012, .05, .075), "metal")      # Lagerbock
        box(V(s * .165, .655, .175), V(.012, .035, .075), "pedal", rot=Matrix.Rotation(math.radians(-24), 3, 'X')); tube([(s * .165, .67, .07), (s * .165, .665, .14)], .008, n=8, dense=2)
        tube([(s * .15, -.30, .10), (s * .19, -.36, .30), (s * .17, -.40, .44)], .010, "metal")      # Sitzstrebe
    for y, w in ((.72, .20), (.34, .325), (-.05, .335), (-.45, .31), (-.72, .28)): tube([(-w, y, .072), (w, y, .072)], .013, n=8, dense=2)
    tube([(-.60, REAR - .04 + .04, .14), (.60, REAR, .14)], .018, "chrome", n=16, dense=2)
    v = [(-.225, .74), (.225, .74), (.30, .40), (.30, .02), (-.30, .02), (-.30, .40)]; add("boden", [(x, y, z) for z in (.046, .052) for x, y in v], [[0, 1, 2, 3, 4, 5], [6, 7, 8, 9, 10, 11]] + [[i, (i + 1) % 6, (i + 1) % 6 + 6, i + 6] for i in range(6)], "blech")
    tube([(-.30, .74, .11), (-.33, .86, .12), (-.20, .90, .13), (.20, .90, .13), (.33, .86, .12), (.30, .74, .11)], .011, "chrome")
    # Bug: breite, flache Nase
    ys = [(.71, .30, .045, .16), (.78, .46, .070, .155), (.87, .52, .080, .145), (.95, .475, .066, .130), (1.0, .37, .035, .115)]
    loft([[V(p[0], y - .34 * abs(p[0]) ** 2.2, p[2]) for p in sup(0, 0, z, w, h, .62, 24)] for y, w, h, z in ys], "lack")
    # Schild vor dem Lenkrad
    P = [(.60, .165, .06, .27), (.565, .175, .11, .36), (.50, .155, .11, .46), (.445, .115, .07, .54)]
    rows = []
    for k, (y, w, _, z) in enumerate(P): rows.append([V(w * u, y - .10 * abs(u) ** 2.4, z) for u in np.linspace(-1, 1, 9)])
    o = add("schild", [p for r in rows for p in r], [[i * 9 + j, i * 9 + j + 1, (i + 1) * 9 + j + 1, (i + 1) * 9 + j] for i in range(3) for j in range(8)], "lack2", sub=2); m = o.modifiers.new("d", 'SOLIDIFY'); m.thickness = .006
    for s in (-1, 1): tube([(s * .08, .57, .08), (s * .07, .55, .30)], .008, n=8, dense=2)
    # Heckauffahrschutz
    loft([[V(x, -.80 + .05 * abs(x) ** 2 * 4 * 0 + p[0], p[2] + .155) for p in sup(0, 0, 0, .055 - .02 * (abs(x) > .6), .085 - .03 * (abs(x) > .6), .6, 12)] for x in (-.66, -.62, -.45, -.2, 0, .2, .45, .62, .66)], "plastik")
    for s in (-1, 1): tube([(s * .28, -.70, .09), (s * .28, -.80, .15)], .011, n=8, dense=2)


def seat():
    """Schale: Querschnitte von der Sitzkante bis zur Lehne, oben offen"""
    R = [(.13, .10, .165, .05), (.05, .072, .185, .10), (-.08, .070, .195, .135), (-.20, .095, .200, .165), (-.29, .175, .200, .185), (-.345, .29, .195, .170), (-.385, .42, .180, .12), (-.415, .53, .150, .06), (-.425, .56, .10, .02)]
    n = 13; v = []
    for y, z, w, side in R:
        k = min(1, max(0, (z - .10) / .22))      # unten hochgezogene Seiten, oben umgreifend
        for u in np.linspace(-1, 1, n): a = abs(u) ** 2.6; v.append((w * math.copysign(abs(u) ** .8, u), y + side * a * k, z + side * a * (1 - k)))
    o = add("sitz", v, [[i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j] for i in range(len(R) - 1) for j in range(n - 1)], "sitz", sub=2); m = o.modifiers.new("d", 'SOLIDIFY'); m.thickness = .012; m.offset = -1


def engine():
    c = V(.36, -.26, .19); box(c, V(.085, .10, .085), "metal", bevel=.015)
    for k in range(8): box(c + V(.0, .02, .10 + k * .013), V(.075 - .002 * abs(k - 4), .078, .0035), "guss", bevel=.001)
    box(c + V(0, .02, .215), V(.045, .05, .018), "metal", bevel=.008); lathe([(.0, 0), (.055, 0), (.075, .012), (.075, .045), (.05, .06), (.0, .06)], "rot", "body", c + V(.085, 0, .0), n=28)
    lathe([(.0, 0), (.028, 0), (.028, .11), (.0, .11)], "schwarz", "body", c + V(-.03, -.13, .09), "z", 20); box(c + V(.03, -.16, .12), V(.055, .045, .055), "schwarz", bevel=.02)
    tube([c + V(-.02, .11, .10), c + V(-.02, .17, .06), c + V(.0, .16, -.04), c + V(.03, -.02, -.10), c + V(.03, -.18, -.06)], .019, "rost", n=12); lathe([(.0, 0), (.02, 0), (.045, .03), (.045, .24), (.022, .27), (.022, .33), (0, .33)], "rost", "body", c + V(.03, -.50, -.055), "y", 24)
    tube([c + V(-.11, .0, -.02), V(.225, REAR, .14)], .006, "schwarz", n=6, dense=2); lathe([(.0, 0), (.085, 0), (.085, .008), (.0, .008)], "chrome", "body", V(.225, REAR, .14), n=36); lathe([(.02, 0), (.095, 0), (.095, .006), (.02, .006)], "chrome", "body", V(-.24, REAR, .14), n=36)
    box(V(-.24, REAR + .10, .15), V(.03, .035, .035), "rot"); lathe([(.0, 0), (.085, 0), (.095, .02), (.095, .17), (.085, .19), (0, .19)], "tank", "body", V(0, .18, .06), "z", 28); lathe([(.0, 0), (.025, 0), (.025, .025), (0, .025)], "schwarz", "body", V(0, .18, .25), "z", 16)
    box(c + V(-.02, .13, .02), V(.05, .02, .03), "schwarz")


def steering():
    n = 40; R = lambda a: (.150 * math.cos(a), .150 * math.sin(a) if math.sin(a) < .62 else .150 * .62 + (.150 * math.sin(a) - .150 * .62) * .35)
    tube([(*R(a), 0) for a in np.arange(n) * 2 * math.pi / n], .0145, "griff", "steer", 14, True, 2)
    for a in (math.radians(8), math.radians(172), math.radians(270)): tube([(.03 * math.cos(a), .03 * math.sin(a), -.012), (.142 * math.cos(a), .142 * math.sin(a), -.002)], .008, "chrome", "steer", 8, dense=2); 
    lathe([(0, -.025), (.045, -.025), (.045, -.010), (.034, .004), (0, .004)], "lack2", "steer", (0, 0, 0), "z", 28)
    for k in range(3): lathe([(0, 0), (.006, 0), (.006, .004), (0, .004)], "chrome", "steer", V(.025 * math.cos(k * 2.09), .025 * math.sin(k * 2.09), .003), "z", 8)
    d = Vector((0, math.sin(TILT), -math.cos(TILT))); tube([STEER + d * .02, STEER + d * .50], .010, "metal", n=10, dense=2)


def wheel(name, c, r, w, s):
    h = w / 2; k = r * .5; T = [(k * .98, -h * .80), (k * 1.12, -h * .94), (r * .80, -h), (r * .95, -h * .90), (r, -h * .70), (r, h * .70), (r * .95, h * .90), (r * .80, h), (k * 1.12, h * .94), (k * .98, h * .80)]
    lathe(T, "reifen", name, n=44, smooth=50); lathe([(k, -h * .86), (k * 1.05, -h * .84), (k * .93, -h * .70), (k * .86, -h * .2), (k * .86, h * .2), (k * .93, h * .70), (k * 1.05, h * .84), (k, h * .86)], "felge", name, n=36)
    lathe([(0, -h * .18), (.022, -h * .18), (k * .87, -h * .10), (k * .87, h * .02), (.03, h * .02), (.03, h * .55), (0, h * .55)], "felge", name, n=28) if s > 0 else lathe([(0, -h * .55), (.03, -h * .55), (.03, -h * .02), (k * .87, -h * .02), (k * .87, h * .10), (.022, h * .18), (0, h * .18)], "felge", name, n=28)
    for q in range(3): a = q * 2.094; lathe([(0, 0), (.007, 0), (.007, .012), (0, .012)], "chrome", name, V(s * h * .12 - .006, .034 * math.cos(a), .034 * math.sin(a)), n=6)


def finish():
    WH = {"wheel_fl": (-.60, FRONT, .13), "wheel_fr": (.60, FRONT, .13), "wheel_rl": (-.63, REAR, .14), "wheel_rr": (.63, REAR, .14)}; dg = bpy.context.evaluated_depsgraph_get(); out = []
    for g, objs in GROUPS.items():
        b = bmesh.new(); me = bpy.data.meshes.new(g); mats = []
        for o in objs:
            e = o.evaluated_get(dg).to_mesh(); m = o.data.materials[0]
            if m not in mats: mats.append(m)
            for p in e.polygons: p.material_index = mats.index(m)
            b.from_mesh(e)
        b.to_mesh(me); b.free()
        for m in mats: me.materials.append(m)
        o = bpy.data.objects.new(g + "_", me); o.name = g; bpy.context.scene.collection.objects.link(o); out.append(o)
        if g == "steer": o.location = STEER; o.rotation_euler = (math.pi / 2 - TILT + math.pi * 0, 0, 0)
        if g in WH: o.location = WH[g]
    print("DREIECKE", {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in out}); return out


bpy.ops.wm.read_factory_settings(use_empty=True); chassis(); seat(); engine(); steering()
for n_, s_, r_, w_ in (("wheel_fl", -1, .13, .125), ("wheel_fr", 1, .13, .125), ("wheel_rl", -1, .14, .19), ("wheel_rr", 1, .14, .19)): wheel(n_, None, r_, w_, s_)
o_ = finish(); bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in o_]
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "kart.glb"), use_selection=True, export_yup=True, export_animations=False, export_apply=False); print("FERTIG")
