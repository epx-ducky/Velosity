"""Prüft export/unreal durch Rückimport: Maße, Ursprung, Normalen, UVs, UCX-Namen und Konvexität, Mauerlage, Dateigrößen.
Aufruf:  blender -b --factory-startup --python tools/check_unreal.py -- car|track|bild
"""
import bpy, bmesh, csv, glob, json, math, os, re, sys
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); EX = os.path.join(ROOT, "export/unreal"); bad = []
def ok(c, t):
    if not c: bad.append(t); print("FEHLER", t)
def load(p):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=p); bpy.context.view_layer.update(); return [o for o in bpy.data.objects if o.type == 'MESH']
def verts(o): v = np.empty(len(o.data.vertices) * 3); o.data.vertices.foreach_get("co", v); return v.reshape(-1, 3) @ np.array(o.matrix_world.to_3x3()).T + np.array(o.matrix_world.translation)
def ucx(L):
    names = {o.name for o in L if not o.name.startswith("UCX_")}
    for h in [o for o in L if o.name.startswith("UCX_")]:
        m = re.fullmatch(r"UCX_(.+)_\d\d\d?", h.name); ok(m and m[1] in names, "UCX ohne Netz: " + h.name); V = verts(h); b = bmesh.new(); b.from_mesh(h.data); ok(all(e.is_manifold for e in b.edges), "offen: " + h.name); ok(b.calc_volume(signed=True) > 0, "Normalen innen: " + h.name); b.free(); c = V.mean(0)
        for f in h.data.polygons:
            P = V[list(f.vertices)]; n = np.cross(P[1] - P[0], P[2] - P[0]); n /= np.linalg.norm(n) + 1e-12
            if (P[0] - c) @ n < 0: n = -n
            if len(P) and ((V - P[0]) @ n).max() > .03: ok(False, "nicht konvex: " + h.name); break


def car():
    info = json.load(open(EX + "/car/car_parts.json"))["teile"]; hub = {"FL": .36, "FR": .36, "RL": .36, "RR": .36}; lo, hi = np.full(3, 9.), np.full(3, -9.)
    for sm in info:
        ref = None
        for q in ("", "_LOD1", "_LOD2"):
            L = load(f"{EX}/car/{sm}{q}.fbx"); m = [o for o in L if not o.name.startswith("UCX_")]; ok(len(m) == 1, "mehr als ein Netz: " + sm + q); o = m[0]; V = verts(o); d = np.r_[V.min(0), V.max(0)]; ok(np.abs(np.array(o.matrix_world.translation)).max() < 1e-4, "Ursprung: " + sm + q)
            if ref is None: ref = d
            ok(np.abs(d - ref).max() < .03, f"LOD weicht ab {np.abs(d - ref).max():.3f}: " + sm + q); ok(len(o.data.uv_layers) == 1, "UV: " + sm + q); b = bmesh.new(); b.from_mesh(o.data); u = b.loops.layers.uv[0]; uv = np.array([l[u].uv[:] for f in b.faces for l in f.loops]); ok(uv.min() >= -.001 and uv.max() <= 1.001, "UV außerhalb: " + sm + q); b.free()
            if not q:
                ucx(L); ok(any(o.name.startswith("UCX_") for o in L) or "Arm" in sm or "Paddle" in sm, "keine Kollision: " + sm); p = np.array(info[sm]["ort"]) / 100 * (1, -1, 1); a = math.radians(info[sm]["pitch_grad"]); lo, hi = np.minimum(lo, V.min(0) + p), np.maximum(hi, V.max(0) + p)
                if "Wheel_" in sm: ok(abs((ref[3] + ref[0])) < .01 and abs(ref[5] + ref[2]) < .01 and abs(ref[5] - .36) < .01, "Rad nicht um die Nabe: " + sm)
            print(sm + q, len(o.data.polygons), "Maße m", (d[3:] - d[:3]).round(3), [x.name for x in o.data.materials], len(L) - 1, "UCX", flush=True)
    print("Auto gesamt L/B/H m", (hi - lo).round(3), "Boden", lo[2].round(3)); ok(4.5 < hi[0] - lo[0] < 6.2 and 1.7 < hi[1] - lo[1] < 2.1 and abs(lo[2]) < .03, "Gesamtmaße")


def track():
    rows = list(csv.DictReader(open(EX + "/track/centerline.csv"))); f = lambda k: np.array([float(r[k]) for r in rows]) / 100; P = np.c_[f("X"), -f("Y"), f("Z")]; yw = np.radians(f("YawDeg") * 100); right = np.c_[-np.sin(yw), -np.cos(yw)]
    L = load(EX + "/track/SM_WallCollision.fbx"); ucx(L); H = [o for o in L if o.name.startswith("UCX_")]; from mathutils.bvhtree import BVHTree; V, F = [], []
    for o in H: k = len(V); V += verts(o).tolist(); F += [[a + k for a in p.vertices] for p in o.data.polygons]
    t = BVHTree.FromPolygons(V, F); e = []; free = []
    pit = json.load(open(EX + "/track/track_info.json"))["boxenmauer"]; s = f("S_cm") * 100; inp = (s - pit["s0_cm"]) % 455933.4 < (pit["s1_cm"] - pit["s0_cm"]) % 455933.4
    for i in range(len(P)):
        for sg, k in ((1, "WallRight"), (-1, "WallLeft")):
            w = float(rows[i][k]) / 100; h = t.ray_cast((*P[i, :2], P[i, 2] + 1.0), (*(right[i] * sg), 0), 60); x = 99 if h[3] is None else h[3]
            if sg > 0 and inp[i]: w = pit["abstand_cm"][0] / 100
            e.append(abs(x - w)); free.append(x)
    e = np.array(e); print("Mauern", len(H), "Körper, Abstand zur Tabelle Median/99%/max", np.median(e).round(3), np.percentile(e, 99).round(3), e.max().round(2), "kleinster freier Raum", round(min(free), 2)); ok(max(free) < 61, "Lücke in der Mauer"); ok(np.percentile(e, 99) < .6, "Mauerlage"); ok(min(free) > 7.0, "Mauer auf der Fahrbahn")
    z = []
    for p in sorted(glob.glob(EX + "/track/SM_Track_*.fbx")):
        L = load(p); ok(len(L) == 1, p); o = L[0]; ok(len(o.data.uv_layers) == 2 and len(o.data.color_attributes) >= 1, "UV/Farben: " + p); ok(all(m.name.startswith("M_") for m in o.data.materials), "Material: " + p); V, i = verts(o), [m.name for m in o.data.materials].index("M_Asphalt"); fs = [q for q in o.data.polygons if q.material_index == i]
        c = np.array([V[list(q.vertices)].mean(0) for q in fs]); nz = np.array([(o.matrix_world.to_3x3() @ q.normal).z for q in fs]); ok((nz > 0).mean() > .99, f"Asphalt zeigt nach unten {(nz > 0).mean():.2f}: " + p); t = BVHTree.FromPolygons(V.tolist(), [list(q.vertices) for q in fs]); k = int(p[-6:-4]); 
        for i in np.nonzero((s // (45593.34 * 0 + 1)) >= 0)[0][::3]:
            h = t.ray_cast((*P[i, :2], P[i, 2] + .5), (0, 0, -1), 1.0)
            if h[3] is not None: z.append((i, abs(h[3] - .5)))
    z = np.array(z); print("Mittellinie auf Asphalt:", len(set(z[:, 0])), "von", len(P[::3]), "größte Abweichung m", z[:, 1].max().round(3)); ok(len(set(z[:, 0])) >= len(P[::3]) * .99 and z[:, 1].max() < .05, "Mittellinie passt nicht zur Fahrbahn")


def bild():
    """Zusammengesetztes Auto mit den gebackenen Texturen, LOD0 links, LOD2 rechts, Gegner hinten."""
    bpy.ops.wm.read_factory_settings(use_empty=True); info = json.load(open(EX + "/car/car_parts.json"))["teile"]; sc = bpy.context.scene; T = {}
    def mat(n, look):
        if (n, look) in T: return T[n, look]
        m = bpy.data.materials.new(n + look); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]; T[n, look] = m
        if n.startswith("M_Car_"):
            a = n[6:]; im = lambda f, cs: (lambda t: (setattr(t, "image", bpy.data.images.load(f"{EX}/car/{f}.png")), setattr(t.image.colorspace_settings, "name", cs), t)[2])(nt.nodes.new('ShaderNodeTexImage')); nt.links.new(im(f"T_{look}_{a}_BaseColor", "sRGB").outputs[0], b.inputs["Base Color"]); s = nt.nodes.new('ShaderNodeSeparateColor'); o = im(f"T_Car_{a}_ORM", "Non-Color"); o.image.alpha_mode = 'CHANNEL_PACKED'; nt.links.new(o.outputs[0], s.inputs[0]); nt.links.new(s.outputs[1], b.inputs["Roughness"]); nt.links.new(s.outputs[2], b.inputs["Metallic"]); nt.links.new(o.outputs[1], b.inputs["Coat Weight"])
            c = nt.nodes.new('ShaderNodeSeparateColor'); inv = nt.nodes.new('ShaderNodeInvert'); j = nt.nodes.new('ShaderNodeCombineColor'); nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(im(f"T_Car_{a}_Normal", "Non-Color").outputs[0], c.inputs[0]); nt.links.new(c.outputs[0], j.inputs[0]); nt.links.new(c.outputs[1], inv.inputs[1]); nt.links.new(inv.outputs[0], j.inputs[1]); nt.links.new(c.outputs[2], j.inputs[2]); nt.links.new(j.outputs[0], nm.inputs[1]); nt.links.new(nm.outputs[0], b.inputs["Normal"])
        else: b.inputs["Base Color"].default_value = (.3, 0, 0, 1) if "Tail" in n else (.01, .01, .012, 1); b.inputs["Roughness"].default_value = .05
        return m
    for q, look, x, y in (("", "Car", 0, 0), ("_LOD2", "Car", 0, 2.6), ("_LOD1", "Rival1", 5.5, 0), ("_LOD1", "Rival2", 5.5, 2.6), ("_LOD1", "Rival3", 5.5, 5.2)):
        for sm, i in info.items():
            old = set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=f"{EX}/car/{sm}{q}.fbx")
            for o in set(bpy.data.objects) - old:
                if o.name.startswith("UCX_"): bpy.data.objects.remove(o); continue
                l = np.array(i["ort"]) / 100; o.rotation_mode = 'XYZ'; o.matrix_world = __import__("mathutils").Matrix.Translation((l[0] - x, -l[1] + y, l[2])) @ __import__("mathutils").Matrix.Rotation(math.radians(-i["pitch_grad"]), 4, 'Y') @ o.matrix_world
                for s in o.material_slots: s.material = mat(s.material.name.split(".")[0], look)
    bpy.ops.mesh.primitive_plane_add(size=80); g = bpy.data.materials.new("g"); g.use_nodes = True; g.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.12, .12, .125, 1); bpy.context.object.data.materials.append(g)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.5, .6, .75, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .7
    for p, e, s in (((3, -4, 6), 900, 3), ((-4, 5, 5), 500, 3)): bpy.ops.object.light_add(type='AREA', location=p); a = bpy.context.object; a.data.energy = e; a.data.size = s; a.rotation_euler = (-__import__("mathutils").Vector(p)).to_track_quat('-Z', 'Y').to_euler()
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.use_denoising = True; sc.render.resolution_x, sc.render.resolution_y = 1500, 850; sc.view_settings.view_transform = 'AgX'
    for n, loc, tgt, lens in (("a", (6.5, -5.2, 2.6), (-.6, .8, .4), 38), ("b", (1.6, -3.4, 1.5), (0, 0, .5), 34)):
        c = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(c); c.location = loc; c.data.lens = lens; c.rotation_euler = (__import__("mathutils").Vector(tgt) - c.location).to_track_quat('-Z', 'Y').to_euler(); sc.camera = c; sc.render.filepath = os.path.join(ROOT, f".tools/unreal_{n}.png"); bpy.ops.render.render(write_still=True)


{"car": car, "track": track, "bild": bild}[sys.argv[-1]]()
for p in glob.glob(EX + "/**/*", recursive=True): ok(os.path.isdir(p) or os.path.getsize(p) < 50e6, "über 50 MB: " + p); ok(os.path.isdir(p) or b"/Users/" not in open(p, "rb").read(), "lokaler Pfad in " + p)
print(sys.argv[-1].upper(), "FEHLER " + str(len(bad)) if bad else "OK"); sys.exit(bool(bad))
