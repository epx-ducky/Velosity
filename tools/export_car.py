"""Heldenauto und Gegnerfarben für Unreal: Einzelteile mit Drehpunkt, eigene UVs, gebackene PBR-Texturen, LODs, UCX-Kollision.
Aufruf (Projektordner):  blender -b --factory-startup --python tools/export_car.py
Rechnet die Oberflächen aus shaders/car.gdshader nach. Schreibt export/unreal/car (etwa 5 bis 10 Minuten).
Mit "-- --mesh" nur Netze und Kollision neu, die Backergebnisse liegen dann in .tools/car_bake.blend.
"""
import bpy, bmesh, json, math, os, sys
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); GEN = os.path.join(ROOT, "assets/generated"); OUT = os.path.join(ROOT, "export/unreal/car"); os.makedirs(OUT, exist_ok=True)
ATLAS = {"Body": (["body"], 4096), "Cockpit": (["steer", "paddle_l", "paddle_r", "helmet", "arm_l", "arm_r"], 2048), "Wheels": (["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"], 4096)}
NAMES = {"body": "Body", "steer": "SteeringWheel", "paddle_l": "Paddle_L", "paddle_r": "Paddle_R", "helmet": "Helmet", "arm_l": "Arm_L", "arm_r": "Arm_R", "wheel_fl": "Wheel_FL", "wheel_fr": "Wheel_FR", "wheel_rl": "Wheel_RL", "wheel_rr": "Wheel_RR"}
KEEP = {"mirror": "M_Mirror", "screen": "M_Screen", "led": "M_LED", "tail": "M_TailLight", "glass": "M_Glass", "visor": "M_Visor"}      # eigene Materialplätze
KIND = ["paint", "carbon", "rubber", "foam", "suit", "metal", "tyre", "helmet", "hub", "halo", "plastic"] + list(KEEP)
RIVALS = [((.10, .006, .004), (.75, .75, .72)), ((.42, .43, .45), (.02, .33, .30)), ((.006, .06, .035), (.80, .50, .02))]; BLEND = os.path.join(ROOT, ".tools/car_bake.blend")
BASE, ACC = np.array((.004, .016, .075)), np.array((.80, .045, .012)); LOD = (1.0, .28, .07); TURN = Matrix.Rotation(-math.pi / 2, 4, 'Z')      # vorn = +X


def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): return a + (b - a) * (t[:, None] if np.ndim(t) == 1 and np.ndim(b) else t)
def lin(c): return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def srgb(c): c = np.clip(c, 0, 1); return np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)


def tex(name):
    im = bpy.data.images.load(os.path.join(GEN, name + ".png")); im.colorspace_settings.name = "Non-Color"; im.alpha_mode = 'CHANNEL_PACKED'; w, h = im.size; a = np.empty(w * h * 4, 'f'); im.pixels.foreach_get(a); return a.reshape(h, w, 4)[::-1]


def samp(t, u, v, wrap=False):
    h, w = t.shape[:2]; x, y = u * w - .5, v * h - .5; i, j = np.floor(x).astype(int), np.floor(y).astype(int); fx, fy = (x - i)[:, None], (y - j)[:, None]
    f = (lambda a, n: a % n) if wrap else (lambda a, n: np.clip(a, 0, n - 1)); g = lambda jj, ii: t[f(jj, h), f(ii, w)]
    return (g(j, i) * (1 - fx) + g(j, i + 1) * fx) * (1 - fy) + (g(j + 1, i) * (1 - fx) + g(j + 1, i + 1) * fx) * fy


def shade(kind, p, n, col, ao, T, BASE=BASE, ACC=ACC):
    """car.gdshader ohne bildschirmabhängiges Mikrokorn. p, n in Godot-Achsen (x rechts, y hoch, z hinten)."""
    m = len(p); c = col.copy(); rough = np.full(m, .5); metal = np.zeros(m); coat = np.zeros(m); a = np.abs(n); x, y, z = p.T
    top = a[:, 1] > np.maximum(a[:, 0], a[:, 2]); sd = ~top & (a[:, 0] > a[:, 2]); uv = np.where(top[:, None], p[:, [0, 2]], np.where(sd[:, None], p[:, [2, 1]], p[:, [0, 1]])); g = np.zeros((m, 3)); det = lambda q: samp(T["detail"], q[:, 0], q[:, 1], True)
    if kind == "paint":
        side = a[:, 0] > .52; f = (-z + 3.1) / 6.2; v = np.where(side, 1 - (np.where(x > 0, .8, .6) + y / 6.2), 1 - (.2 + (1.2 - x) / 6.2))
        l = lin(samp(T["livery"], f, v)[:, :3]); q = samp(T["livery_n"], f, v); white = ss(.25, .6, l.min(1)); red = ss(.12, .45, l[:, 0] - l[:, 2]); r = col[:, 0] > .4; red[r] = 1; white[r] = 0
        c = mix(mix(np.tile(BASE, (m, 1)), ACC, red), np.full(3, .74), white); b = (q[:, :2] * 2 - 1) * .9; g[:, 1] = np.where(side, -b[:, 1], 0); g[:, 2] = b[:, 0]; g[:, 0] = np.where(side, 0, b[:, 1])
        gap = ss(.1, .9, q[:, 3]); d = q[:, 2] * (1 - ss(.1, .75, y)) * .55 + .05 * q[:, 2]; metal = .9 * (1 - white) * (1 - red * .55); coat = 1 - gap * .9 - d * .5; c = c * (1 - .75 * gap)[:, None]
        c = mix(c, np.array((.05, .046, .042)), np.clip(d, 0, 1) * .5); rough = .30 + .5 * d * .6; metal *= 1 - d; ao = ao * (1 - gap * .6)
    elif kind == "carbon":
        d = det(uv * .6)[:, 2]; sil = (col[:, 0] > .2) & (col[:, 2] > col[:, 0] + .05); w = np.floor(uv * 420); tw = (w.sum(1) % 4 < 2); c = mix(np.where(sil[:, None], (.116 + .112 * tw)[:, None], .016) * np.ones(3), np.array((.035, .032, .029)), ss(.35, 1, d) * (1 - ss(0, .5, y)) * .45); rough = .30 + .25 * d; metal[:] = .35; coat = .55 * (1 - d * .5)
    elif kind == "tyre":
        r = np.hypot(y, z); an = np.arctan2(z, y) / (2 * np.pi); wall = a[:, 0] > .55; dt = det(np.c_[an * 3, x * 1.4]); k = samp(T["tyre"], -an * np.sign(x) * 2, 1 - (r - .245) / .082, True) * ((r > .245) & (r < .327))[:, None]
        cw = np.full((m, 3), .02) * (.8 + dt[:, 2:3] * .6); cw = mix(cw, np.full(3, .62), k[:, 0]); cw = mix(cw, np.array((.75, .42, .01)), k[:, 1]); gr = det(np.c_[x * 9, an * 6])[:, 3] * .5 + det(np.c_[x * 11, an * 1.5])[:, 2]; ed = ss(.55, 1, np.abs(x) / .19)
        c = np.where(wall[:, None], cw, (.03 * (.55 + .7 * gr) * (1 + .5 * ed))[:, None]); rough = np.where(wall, .62, .58 + .27 * ed + gr * .08); g[:, 0] = np.where(wall, 0, (gr - .5) * .25)
    elif kind == "helmet":
        q = (p - (0, .795, .15)) / (.122, .142, .15); u = np.arctan2(np.abs(q[:, 0]), -q[:, 2]) / np.pi; v = q[:, 1]; e = .006; E = lambda t: ss(-e, e, t); w1 = v - .55 + 1.15 * u - .55 * u * u; metal[:] = .1; c = np.tile((.70, .71, .73), (m, 1)); c = mix(c, ACC, E(w1 - .10) * E(.62 - w1))
        r2 = np.clip(E(w1 - .02) * E(.06 - w1) + E(w1 - .66) * E(.71 - w1), 0, 1); c = mix(c, np.array((.55, .42, .22)), r2); metal = mix(metal, 1., r2); b1 = E(-.30 - v + .28 * np.sin(u * 5)); c = mix(c, BASE * 1.3, b1); metal = mix(metal, .75, b1); t = E(.10 - np.abs(q[:, 0])) * E(v - .1); c = mix(c, BASE * 1.3, t); metal = mix(metal, .7, t)
        c[(col[:, 0] > .8) & (col[:, 1] < .2)] = ACC; rough[:] = .30; coat[:] = 1
    elif kind in ("foam", "suit"): fo = det(uv * 1.7)[:, 2] - .5; g = np.c_[fo, fo * .7, -fo] * .8; c = np.maximum(c * (.9 + fo * .25)[:, None], .012); rough[:] = .92
    elif kind == "metal": rough = .28 + det(uv * 1.3)[:, 3] * .25; metal[:] = 1; c = np.maximum(c, .16) * 1.4
    elif kind == "hub": metal[:] = .7; rough[:] = .35; coat[:] = .8; c = mix(np.tile(BASE * .5 + .01, (m, 1)), ACC, 1 - ss(0, .002, np.abs(np.hypot(y, z) - .19) - .006))
    elif kind == "rubber": rough[:] = .75
    elif kind in ("visor", "glass"): c[:] = .012; rough[:] = .05; coat[:] = 1
    elif kind == "mirror": c[:] = .7; metal[:] = 1; rough[:] = .04
    elif kind == "tail": c[:] = (.2, 0, 0)
    elif kind in ("screen", "led"): c[:] = (.004, .005, .008); rough[:] = .15
    else: rough[:] = .34; coat[:] = .5; c = np.maximum(c, .014)
    nn = n - (g - n * (g * n).sum(1, keepdims=True)); nn /= np.linalg.norm(nn, axis=1, keepdims=True) + 1e-9
    return c, np.c_[ao, np.clip(rough, .04, 1), np.clip(metal, 0, 1), np.clip(coat, 0, 1)], nn


def emit(mat, link):
    mat.use_nodes = True; nt = mat.node_tree; nt.nodes.clear(); o = nt.nodes.new('ShaderNodeOutputMaterial'); e = nt.nodes.new('ShaderNodeEmission'); nt.links.new(e.outputs[0], o.inputs[0]); link(nt, e.inputs[0])


def bake(objs, size, link, kind='EMIT', **k):
    im = bpy.data.images.new("b", size, size, float_buffer=True, alpha=True); im.colorspace_settings.name = "Non-Color"
    for m in {s.material for o in objs for s in o.material_slots}:
        if kind == 'EMIT': emit(m, lambda nt, i, m=m: link(nt, i, m))
        else: link(m)
        n = m.node_tree.nodes.new('ShaderNodeTexImage'); n.image = im; m.node_tree.nodes.active = n
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.bake(type=kind, margin=8, margin_type='EXTEND', use_clear=True, **k)
    a = np.empty(size * size * 4, 'f'); im.pixels.foreach_get(a); bpy.data.images.remove(im); return a.reshape(-1, 4)


def write(name, a, size):       # a zeilenweise von unten, 0..1
    im = bpy.data.images.new(name, size, size, alpha=a.shape[1] == 4); im.colorspace_settings.name = "Non-Color"; im.alpha_mode = 'CHANNEL_PACKED'; im.pixels.foreach_set((a if a.shape[1] == 4 else np.c_[a, np.ones(len(a))]).astype('f').ravel())
    im.filepath_raw = os.path.join(OUT, name + ".png"); im.file_format = 'PNG'; im.save(); return im


def attr(name, out="Color"):
    def f(nt, i, m): n = nt.nodes.new('ShaderNodeVertexColor'); n.layer_name = name; nt.links.new(n.outputs[out], i)
    return f
def geo(out): return lambda nt, i, m: nt.links.new(nt.nodes.new('ShaderNodeNewGeometry').outputs[out], i)
def ident(nt, i, m): i.default_value = ((KIND.index(m["kind"]) + 1) / 32, 0, 0, 1)


def atlas(name, objs, size, T):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True); o.data.uv_layers.remove(o.data.uv_layers[0]) if o.data.uv_layers else None; o.data.uv_layers.new(name="UVMap")
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=4 / size, margin_method='ADD', scale_to_bounds=False); bpy.ops.object.mode_set(mode='OBJECT')
    for o in objs:       # entartete Dreiecke dürfen keine fremden Inseln überdecken
        me = o.data; me.calc_loop_triangles(); u = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", u); u = u.reshape(-1, 2); t = np.array([p.loop_start for p in me.polygons]); assert all(p.loop_total == 3 for p in me.polygons); e, f = u[t + 1] - u[t], u[t + 2] - u[t]
        ua = np.abs(e[:, 0] * f[:, 1] - e[:, 1] * f[:, 0]) / 2; ar = np.array([p.area for p in me.polygons]); bad = np.nonzero(ua > 30 * np.median(ua / np.maximum(ar, 1e-12)) * np.maximum(ar, 1e-9))[0]
        for k in (0, 1, 2): u[t[bad] + k] = u[t[bad]]
        me.uv_layers[0].data.foreach_set("uv", u.ravel()); print("UV", o.name, "entartet", len(bad), "Fläche", ua[np.setdiff1d(np.arange(len(ua)), bad)].sum().round(3), flush=True)
    kid = bake(objs, size, ident); hit = kid[:, 0] > .5 / 32; k = np.round(kid[hit, 0] * 32).astype(int) - 1; P, N, C, A = (bake(objs, size, f)[hit, :3].astype(float) for f in (geo("Position"), geo("Normal"), attr("Color"), attr("Color", "Alpha")))
    # Teile lagen zum Backen auseinander: zurück in lokale Koordinaten (Schritt 10 m in x)
    P[:, 0] -= np.round(P[:, 0] / 10) * 10; g = lambda v: np.c_[v[:, 0], v[:, 2], -v[:, 1]]; N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9; P, N = g(P), g(N)
    D, O, M = np.zeros((size * size, 3), 'f'), np.zeros((size * size, 4), 'f'), np.full((size * size, 3), .5, 'f'); idx = np.nonzero(hit)[0]; O[:, :2] = 1
    for q, kn in enumerate(KIND):
        for w in np.array_split(np.nonzero(k == q)[0], 8):
            if len(w): c, o, n = shade(kn, P[w], N[w], C[w], A[w, 0], T); D[idx[w]] = srgb(c); O[idx[w]] = o; M[idx[w]] = np.c_[n[:, 0], -n[:, 2], n[:, 1]] * .5 + .5
    write(f"T_Car_{name}_BaseColor", D, size)
    for i, (b, a) in enumerate(RIVALS):       # Gegner: gleiche Netze und ORM/Normal, eigene Farben in halber Auflösung
        E = D.copy()
        for q, kn in enumerate(KIND):
            if kn in ("paint", "helmet", "hub"):
                for w in np.array_split(np.nonzero(k == q)[0], 8):
                    if len(w): E[idx[w]] = srgb(shade(kn, P[w], N[w], C[w], A[w, 0], T, np.array(b), np.array(a))[0])
        write(f"T_Rival{i + 1}_{name}_BaseColor", E.reshape(size // 2, 2, size // 2, 2, 3).mean((1, 3)).reshape(-1, 3), size // 2)
    write(f"T_Car_{name}_ORM", O, size); im = bpy.data.images.new("on", size, size, float_buffer=True); im.colorspace_settings.name = "Non-Color"; im.pixels.foreach_set(np.c_[M, np.ones(len(M))].astype('f').ravel())
    def nl(m):
        nt = m.node_tree; nt.nodes.clear(); o = nt.nodes.new('ShaderNodeOutputMaterial'); b = nt.nodes.new('ShaderNodeBsdfDiffuse'); nm = nt.nodes.new('ShaderNodeNormalMap'); nm.space = 'OBJECT'; t = nt.nodes.new('ShaderNodeTexImage'); t.image = im; nt.links.new(t.outputs[0], nm.inputs[1]); nt.links.new(nm.outputs[0], b.inputs['Normal']); nt.links.new(b.outputs[0], o.inputs[0])
    t = bake(objs, size, nl, 'NORMAL', normal_space='TANGENT', normal_r='POS_X', normal_g='NEG_Y', normal_b='POS_Z')[:, :3]; t[~hit] = (.5, .5, 1); write(f"T_Car_{name}_Normal", t, size); print("ATLAS", name, f"gefüllt {hit.mean():.0%}", "Normale mittel", t[hit].mean(0).round(3), flush=True)


def hull(name, pts, n=40):
    """Kleiner konvexer Körper aus den Stützpunkten in n Richtungen."""
    i = np.arange(n) + .5; ph = np.arccos(1 - 2 * i / n); th = np.pi * (1 + 5 ** .5) * i; d = np.c_[np.cos(th) * np.sin(ph), np.sin(th) * np.sin(ph), np.cos(ph)]; d = np.r_[d, np.eye(3), -np.eye(3)]; q = np.unique(pts[(pts @ d.T).argmax(0)].round(5), axis=0); b = bmesh.new()
    for v in q: b.verts.new(v)
    r = bmesh.ops.convex_hull(b, input=b.verts); bmesh.ops.delete(b, geom=[v for v in set(r["geom_interior"] + r["geom_unused"]) if isinstance(v, bmesh.types.BMVert)], context='VERTS'); bmesh.ops.triangulate(b, faces=b.faces); me = bpy.data.meshes.new(name); b.to_mesh(me); b.free(); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o


# Bereiche der Karosserie: x quer, y vorn, z hoch
ZONES = [("Frontflügel", lambda x, y, z: (y > 2.05) & (z < .42)), ("Nase", lambda x, y, z: (y > .95) & (np.abs(x) < .24)), ("Rumpf", lambda x, y, z: (y > -1.0) & (y < 1.0) & (np.abs(x) < .42) & (z < .72)), ("Seitenkasten links", lambda x, y, z: (y > -1.3) & (y < .75) & (x < -.3) & (z < .62)), ("Seitenkasten rechts", lambda x, y, z: (y > -1.3) & (y < .75) & (x > .3) & (z < .62)), ("Überrollbügel", lambda x, y, z: (y > -1.0) & (y < .75) & (np.abs(x) < .40) & (z > .62)), ("Heck", lambda x, y, z: (y > -2.35) & (y < -.95) & (np.abs(x) < .38)), ("Heckflügel", lambda x, y, z: (y < -2.05) & (z > .2))]


def fbx(path, objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, path + ".fbx"), use_selection=True, object_types={'MESH'}, use_mesh_modifiers=True, mesh_smooth_type='FACE', use_tspace=True, add_leaf_bones=False, bake_anim=False, axis_forward='-Z', axis_up='Y', colors_type='LINEAR', apply_scale_options='FBX_SCALE_NONE')


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=os.path.join(GEN, "car.glb")); sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 1; sc.cycles.device = 'CPU'; T = {k: tex(k) for k in ("livery", "livery_n", "detail", "tyre")}
    info = {"einheit": "cm, Unreal-Achsen (X vorn, Y rechts, Z oben), Ursprung am Boden in der Mitte des Radstands", "teile": {}, "kollision": {}}
    world = {g: bpy.data.objects[g].matrix_world.copy() for g in NAMES}; local = {g: bpy.data.objects[g].location.copy() for g in NAMES}
    for i, g in enumerate(NAMES):
        o = bpy.data.objects[g]; o.parent = None; l = world[g].translation; o.rotation_mode = 'XYZ'; e = world[g].to_euler()
        info["teile"]["SM_Car_" + NAMES[g]] = {"ort": [round(l.y * 100, 2), round(l.x * 100, 2), round(l.z * 100, 2)], "pitch_grad": round(math.degrees(e.x), 2)}; o.rotation_euler = (0, 0, 0); o.location = (0, 0, 0)
        if g.startswith("paddle"): q = local[g]; info["teile"]["SM_Car_" + NAMES[g]].update(eltern="SM_Car_SteeringWheel", ort_im_lenkrad=[round(q.y * 100, 2), round(q.x * 100, 2), round(q.z * 100, 2)])
        o.data = o.data.copy(); o["g"] = g
        for s in o.material_slots:
            kn = s.material.name.split(".")[0]; kn = "hub" if kn == "paint" and g.startswith("wheel") else kn; nm = kn if kn in KIND else "plastic"; m = bpy.data.materials.get("bk_" + nm) or bpy.data.materials.new("bk_" + nm); m["kind"] = nm; s.link = 'DATA'; s.material = m
    for name, (parts, size) in ATLAS.items():
        objs = [bpy.data.objects[p] for p in parts]
        for i, o in enumerate(objs): o.data.transform(Matrix.Translation((10 * i, 0, 0)))
        atlas(name, objs, size, T)
        for i, o in enumerate(objs): o.data.transform(Matrix.Translation((-10 * i, 0, 0)))
    bpy.data.objects["body"]["info"] = json.dumps(info); bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)


def meshes():
    # Endgültige Materialplätze: ein Atlas je Gruppe plus Sonderflächen
    # Aus einer leeren Szene exportieren: sonst steht der lokale Pfad der Blend-Datei in jeder FBX
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
    with bpy.data.libraries.load(BLEND) as (a, b): b.objects = [o for o in a.objects if o in NAMES]
    for o in b.objects: sc.collection.objects.link(o)
    info = json.loads(bpy.data.objects["body"]["info"]); tot = {0: 0, 1: 0, 2: 0}
    for name, (parts, size) in ATLAS.items():
        for g in parts:
            o = bpy.data.objects[g]; me = o.data; old = [m["kind"] for m in me.materials]; want = [KEEP.get(k, "M_Car_" + name) for k in old]; uniq = list(dict.fromkeys(want)); mi = np.empty(len(me.polygons), int); me.polygons.foreach_get("material_index", mi); me.materials.clear()
            for w in uniq: me.materials.append(bpy.data.materials.get(w) or bpy.data.materials.new(w))
            me.polygons.foreach_set("material_index", np.array([uniq.index(w) for w in want])[mi]); V = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", V); V = V.reshape(-1, 3); sm = "SM_Car_" + NAMES[g]; hs = []; o.name = sm
            if g == "body":
                for zn, f in ZONES: h = hull(f"UCX_{sm}_{len(hs):02d}", V[f(*V.T)]); hs.append(h); info["kollision"][h.name] = zn
            elif not g.startswith(("arm", "paddle")): hs.append(hull(f"UCX_{sm}_00", V, 60)); info["kollision"][hs[0].name] = NAMES[g]
            if g == "helmet":        # Drehpunkt am Hals statt am Boden
                neck = Vector((0, -.15, .66)); [m.transform(Matrix.Translation(-neck)) for m in (me, *(h.data for h in hs))]; info["teile"][sm]["ort"] = [-15.0, 0.0, 66.0]
            me.transform(TURN)
            for h in hs: h.data.transform(TURN)
            for q, r in enumerate(LOD):
                c = o
                if q:
                    c = o.copy(); c.data = me.copy(); sc.collection.objects.link(c); d = c.modifiers.new("d", 'DECIMATE'); d.ratio = r; d.use_collapse_triangulate = True; dg = bpy.context.evaluated_depsgraph_get(); new = bpy.data.meshes.new_from_object(c.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg); c.modifiers.clear(); c.data = new; c.name = f"{sm}_LOD{q}"
                tot[q] += len(c.data.polygons); info["teile"][sm][f"dreiecke_lod{q}"] = len(c.data.polygons); fbx(sm + (f"_LOD{q}" if q else ""), [c] + (hs if not q else []))
    json.dump(info, open(os.path.join(OUT, "car_parts.json"), "w"), indent=1, ensure_ascii=False); print("AUTO EXPORT", tot, flush=True)


if "--mesh" not in sys.argv: main()
meshes()
