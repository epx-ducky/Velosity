"""Strecke für Unreal: Abschnitte als FBX, Mauern als UCX-Körper, Verlauf und Platzierungen als CSV.
Aufruf (Projektordner):  blender -b --factory-startup --python tools/export_track.py
Zahlen in den CSV: Unreal-Achsen in cm (X = Osten, Y = Süden, Z = oben), Gier in Grad.
"""
import bpy, bmesh, csv, json, math, os, re, sys
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); GEN = os.path.join(ROOT, "assets/generated"); TRACK = os.path.join(GEN, "monte_velora"); OUT = os.path.join(ROOT, "export/unreal/track"); os.makedirs(OUT, exist_ok=True)
d = json.load(open(os.path.join(TRACK, "track.json"))); n = d["n"]; DS = d["length"] / n; S = np.arange(n) * DS
g = np.array(d["pos"]).reshape(-1, 3); P = g[:, [0, 2, 1]]; R = np.array(d["right"]).reshape(-1, 2); BK = np.array(d["bank"]); WALL_H = 4.0      # P, R schon in Unreal-Achsen, Meter


def table(name, head, rows):
    with open(os.path.join(OUT, name + ".csv"), "w", newline="") as f: w = csv.writer(f); w.writerow(["Name"] + head); w.writerows([[i, *(round(float(v), 4) if not isinstance(v, str) else v for v in r)] for i, r in enumerate(rows)])
def at(i, q, h=0.): return np.array([P[i, 0] + R[i, 0] * q, P[i, 1] + R[i, 1] * q, P[i, 2] - BK[i] * np.clip(q, -12, 12) + h])
def yaw(v): return math.degrees(math.atan2(v[1], v[0]))


def fbx(path, objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, path + ".fbx"), use_selection=True, object_types={'MESH'}, mesh_smooth_type='FACE', use_tspace=False, colors_type='LINEAR', add_leaf_bones=False, bake_anim=False, axis_forward='-Z', axis_up='Y', apply_scale_options='FBX_SCALE_NONE')


def join(name, L):
    with bpy.context.temp_override(active_object=L[0], selected_editable_objects=L, selected_objects=L): bpy.ops.object.join()
    L[0].name = L[0].data.name = name; return L[0]


def prism(name, a, b):       # a, b: je vier Ecken (unten/oben, innen/außen), Blender-Achsen
    me = bpy.data.meshes.new(name); me.from_pydata([p.tolist() for p in (*a, *b)], [], [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]); b_ = bmesh.new(); b_.from_mesh(me); bmesh.ops.recalc_face_normals(b_, faces=b_.faces); b_.to_mesh(me); b_.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o


def walls():
    """Lückenlose Kette konvexer Körper: Innenseite genau auf wall_r/wall_l, Abweichung höchstens 5 cm."""
    B = lambda p: np.array([p[0], -p[1], p[2]]); out = []; cnt = 0
    runs = [(k, 0, n, lambda i, k=k: (k * d["wall_r" if k > 0 else "wall_l"][i % n], k * (d["wall_r" if k > 0 else "wall_l"][i % n] + .6)), -1., WALL_H) for k in (1, -1)]
    a0, a1, q0, q1 = d["island"]; runs.append((1, int(math.ceil(a0 / DS)), int(math.ceil(a0 / DS)) + int(((a1 - a0) % d["length"]) / DS), lambda i: (q0, q1), -.3, 1.15)); sec = {}
    for k, i0, i1, f, h0, h1 in runs:
        i = i0
        while i < i1:
            j = i + 1
            while j < i1 and j - i < 12 and (j // 163) == (i // 163):      # 163 Punkte = etwa ein Abschnitt
                t = np.arange(i, j + 2); q = np.array([at(m % n, f(m)[0]) for m in t]); e = q[-1] - q[0]; u = np.linspace(0, 1, len(t))[:, None]
                if np.linalg.norm(q - (q[0] + e * u), axis=1).max() > .05: break
                j += 1
            c = [[B(at(m % n, f(m)[w], h)) for w, h in ((0, h0), (1, h0), (1, h1), (0, h1))] for m in (i, j)]; sec.setdefault((i % n) // 163, []).append(c); i = j
    for s, L in sorted(sec.items()):
        nm = f"SM_WallCollision_{s:02d}"; hs = [prism(f"UCX_{nm}_{q:03d}", *c) for q, c in enumerate(L)]; vis = []
        for h in hs: o = h.copy(); o.data = h.data.copy(); bpy.context.scene.collection.objects.link(o); vis.append(o)
        m = join(nm, vis); m.data.materials.append(bpy.data.materials.get("M_Collision") or bpy.data.materials.new("M_Collision")); out += [m, *hs]; cnt += len(hs)
    fbx("SM_WallCollision", out); print("MAUERN", cnt, "Körper in", len(sec), "Netzen")


def data():
    T = np.roll(P, -1, 0) - np.roll(P, 1, 0); a = lambda k: np.array(d[k], float)
    line = np.array([at(i, d["line"][i]) for i in range(n)]); hd = np.unwrap(np.radians([yaw(t) for t in np.roll(line, -1, 0) - np.roll(line, 1, 0)])); dh = (np.roll(hd, -1) - np.roll(hd, 1) + np.pi) % (2 * np.pi) - np.pi
    curv = dh / np.linalg.norm(np.roll(line, -1, 0) - np.roll(line, 1, 0), axis=1)
    table("centerline", ["S_cm", "X", "Y", "Z", "YawDeg", "PitchDeg", "BankDeg", "HalfWidth", "WallRight", "WallLeft", "RunoffRight", "RunoffLeft", "SurfaceRight", "SurfaceLeft", "KerbRight", "KerbLeft"],
          [(S[i] * 100, *P[i] * 100, yaw(T[i]), math.degrees(math.atan2(T[i, 2], math.hypot(*T[i, :2]))), math.degrees(math.atan(BK[i])), d["half"] * 100, d["wall_r"][i] * 100, d["wall_l"][i] * 100, d["band_r"][i] * 100, d["band_l"][i] * 100, d["type_r"][i], d["type_l"][i], d["kerb_r"][i], d["kerb_l"][i]) for i in range(n)])
    table("racing_line", ["S_cm", "X", "Y", "Z", "Offset", "CurvaturePerM"], [(S[i] * 100, *line[i] * 100, d["line"][i] * 100, curv[i]) for i in range(n)])
    m = np.array(d["masts"]).reshape(-1, 5); near = lambda s: int(round(s / DS)) % n
    table("light_masts", ["X", "Y", "Z", "YawDeg", "S_cm", "Offset"], [(q[0] * 100, q[2] * 100, q[1] * 100, yaw(-np.sign(q[4]) * R[near(q[3])]), q[3] * 100, q[4] * 100) for q in m])
    for name, c in (("palms", 6), ("trees", 7)):
        q = np.array(d[name]).reshape(-1, c); table(name, ["X", "Y", "Z", "YawDeg", "Scale", "Kind"], [(a[0] * 100, a[2] * 100, a[1] * 100, -math.degrees(a[3]) % 360, a[4], a[5]) for a in q])
    src = open(os.path.join(ROOT, "tools/build_track.py")).read(); b = {"__file__": os.path.join(ROOT, "tools/build_track.py"), "__name__": "plan"}; exec(compile(re.sub(r"\nmain\(\)\s*$", "\n", src), "build_track.py", "exec"), b); rows = []
    for s0, s1, sd, r, roof, _c in b["plan_stands"]():
        i = near((s0 + s1) / 2); q = sd * (d["wall_r" if sd > 0 else "wall_l"][i] + 5); p = at(i, q); rows.append((*p * 100, yaw(-sd * R[i]), (s0 % d["length"]) * 100, (s1 % d["length"]) * 100, sd, (s1 - s0) * 100, r * 85, r, int(roof)))
    table("grandstands", ["X", "Y", "Z", "YawDeg", "S0_cm", "S1_cm", "Side", "Length", "Depth", "Rows", "Roof"], rows)
    i = near(d["start"]); grid = [(*at(near(d["start"] - 8 - 8 * q), (3.2 if q % 2 else -3.2)) * 100, yaw(T[near(d["start"] - 8 - 8 * q)])) for q in range(20)]; table("start_grid", ["X", "Y", "Z", "YawDeg"], grid)
    json.dump({"einheit": "cm, Unreal-Achsen", "laenge_cm": round(d["length"] * 100, 1), "start_s_cm": round(d["start"] * 100, 1), "start": [round(v * 100, 1) for v in P[i]], "boxenmauer": {"s0_cm": round(d["island"][0] * 100, 1), "s1_cm": round(d["island"][1] * 100, 1), "abstand_cm": [round(v * 100, 1) for v in d["island"][2:]]},
               "belag": {"0": "Gras (ggf. mit Kerb)", "1": "Kies", "2": "Asphalt"}, "kurven": [{"name": c["name"], "s_cm": round(c["s"] * 100, 1)} for c in d["corners"]]}, open(os.path.join(OUT, "track_info.json"), "w"), indent=1, ensure_ascii=False)
    assert abs(np.linalg.norm(np.roll(P, -1, 0) - P, axis=1).sum() / d["length"] - 1) < .01 and np.abs(np.linalg.norm(R, axis=1) - 1).max() < .01; print("DATEN", n, "Punkte,", len(m), "Masten,", len(rows), "Tribünen")


def meshes():
    bpy.ops.import_scene.gltf(filepath=os.path.join(TRACK, "track.glb")); G = {}
    for o in list(bpy.data.objects):
        mat, key = o.name.split("_", 1); f = f"SM_Track_{key}" if key.isdigit() else "SM_City" if mat == "city" else "SM_Terrain" if key[0] == "t" else "SM_Landmarks"
        o.name = f"SM_{mat.capitalize()}_{key}".replace("-", "m"); o.data.name = o.name; G.setdefault(f, []).append(o)
        for m in o.data.materials: m.name = m.name if m.name.startswith("M_") else "M_" + m.name.capitalize()
    tri = 0
    for f, L in sorted(G.items()):
        L = [join(f, L)] if f.startswith("SM_Track") else L; k = sum(len(o.data.polygons) for o in L); tri += k; fbx(f, L); print(f, len(L), k, flush=True)
    print("STRECKE", tri, "Dreiecke")
    for src in ("trees", "palms"):
        old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(GEN, src + ".glb")); L = [o for o in bpy.data.objects if o not in old and o.type == 'MESH']
        for m in bpy.data.materials: m.use_nodes = False       # keine lokalen Bildpfade in die FBX
        for o in L: o.name = o.data.name = f"SM_{src.capitalize()}_{o.name.split('.')[0]}"
        fbx("SM_" + src.capitalize(), L); print(src, [(o.name, tuple(round(v, 2) for v in o.dimensions), tuple(o.location)) for o in L])


bpy.ops.wm.read_factory_settings(use_empty=True); walls(); data(); bpy.ops.wm.read_factory_settings(use_empty=True); meshes(); print("STRECKE EXPORT OK")
