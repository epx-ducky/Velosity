"""Figuren der Story aus den freien MakeHuman-Daten (CC0, npm-Paket ara3d-data).
Aufruf: python tools/menschen.py -- --daten=<ordner mit base.pack> [--nur=elias] [--bild=<png-ordner>]
Ergebnis: assets/generated/menschen/<name>.glb (ohne Bilder) und die Texturen daneben. Blick nach -z in Godot, Füße auf y = 0."""
import bpy, bmesh, sys, os, gzip, json, struct, shutil, numpy as np
from mathutils import Vector
ARG = {a.split("=")[0][2:]: a.split("=", 1)[-1] for a in sys.argv if a.startswith("--") and len(a) > 2}
D = ARG["daten"].rstrip("/") + "/"; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets/generated/menschen/"); os.makedirs(OUT, exist_ok=True)
KAT = json.load(open(D + "catalog.json")); ZIEL = json.load(open(D + "web/index.json"))["targets"]


def pack(f):
    b = gzip.decompress(open(D + f, "rb").read()); n = struct.unpack("<I", b[4:8])[0]; h = json.loads(b[8:8 + n]); o = (8 + n + 3) // 4 * 4
    T = dict(Uint32Array="<u4", Float32Array="<f4", Uint8Array="u1", Uint16Array="<u2", Int16Array="<i2", Int32Array="<i4", Int8Array="i1")
    return h["meta"], {a["name"]: np.frombuffer(b, T[a["type"]], a["length"], o + a["offset"]) for a in h["arrays"]}


BM, B = pack("base.pack"); BASE = B["positions"].reshape(-1, 3).astype(float); REG = B["regions"]; UV = B["uvs"].reshape(-1, 2); FV = B["faceVerts"].reshape(-1, 4); FU = B["faceUVs"].reshape(-1, 4)


def ziel(n):
    """Verschiebung eines Reglers als volles Feld"""
    m, a = pack("web/targets/" + ZIEL[n]); s, c, k = m["targets"][n]; i = np.cumsum(a["idx"][s:s + c].astype(np.int64)) if m["format"] >= 2 else a["idx"][s:s + c]
    d = np.zeros_like(BASE)
    for q, x in enumerate("xyz"): e = (a[x + "lo"][s:s + c].astype(np.uint16) | a[x + "hi"][s:s + c].astype(np.uint16) << 8).astype(np.int16).astype(int); d[i, q] = (np.cumsum(e) if m["format"] >= 2 else e) * k
    return d


def form(p):
    """Grundform: Geschlecht, Alter (kind, jung, alt), Muskeln, Gewicht, dazu einzelne Gesichtsregler"""
    v = BASE.copy(); g = p["g"]; mu = p.get("muskel", .5); ge = p.get("gewicht", .5); teil = lambda x: {"min": max(0, 1 - 2 * x), "average": 1 - abs(2 * x - 1), "max": max(0, 2 * x - 1)}
    for al, wa in p["alter"].items():
        v += wa * ziel(f"macrodetails/caucasian-{g}-{al}")
        for m, wm in teil(mu).items():
            for w, ww in teil(ge).items():
                k = wa * wm * ww
                if k > 0:
                    e = f"{g}-{al}-{m}muscle-{w}weight"; v += k * ziel("macrodetails/universal-" + e)
                    h = p.get("groesse", 0); v += k * abs(h) * ziel(f"macrodetails/height/{e}-{'max' if h > 0 else 'min'}height") if h else 0; v += k * p.get("ideal", .5) * ziel(f"macrodetails/proportions/{e}-idealproportions")
    for n, w in p.get("regler", {}).items():
        fund = [z for z in ZIEL if z == n or z.endswith("/" + n)]; assert fund, n
        v += w * ziel(fund[0])
    return v


# Knochen: feine Gesichts- und Rollknochen gehen in ihren Hauptknochen auf
KNOCHEN = {b["name"]: b for b in BM["bones"]}
BLEIBT = {"root", "spine05", "spine03", "spine01", "neck01", "head", "eye.L", "eye.R"} | {a + s for s in (".L", ".R") for a in ["clavicle", "upperarm01", "lowerarm01", "wrist", "upperleg01", "lowerleg01", "foot"] + [f"finger{f}-{g}" for f in range(1, 6) for g in (1, 2)]}


def heimat(n):
    while n not in BLEIBT: n = KNOCHEN[n]["parent"]
    return n


NAMEN = [b["name"] for b in BM["bones"]]; HEIM = {i: heimat(n) for i, n in enumerate(NAMEN)}
W = [dict() for _ in range(len(BASE))]
for i in range(len(BASE)):
    for k in range(B["wOff"][i], B["wOff"][i + 1]): n = HEIM[B["wBone"][k]]; W[i][n] = W[i].get(n, 0) + float(B["wVal"][k])
T = lambda v, boden: np.stack([-v[:, 0], v[:, 2], v[:, 1] - boden], 1) * .1 # dm -> m, Blick nach +y in Blender = -z in Godot
MATS = {}


def mat(n):
    if n not in MATS: MATS[n] = bpy.data.materials.new(n)
    return MATS[n]


def netz(name, v, faces, uvs, fu, gew, arm, stoff, formen=None):
    """Netz mit Knochengewichten und Gesichtsformen. v liegt schon im Blender-Raum."""
    used = np.unique(np.concatenate([np.asarray(f) for f in faces])); neu = -np.ones(len(v), int); neu[used] = np.arange(len(used))
    faces = [list(dict.fromkeys(int(neu[i]) for i in f)) for f in faces]; keep = [k for k, f in enumerate(faces) if len(f) > 2]
    me = bpy.data.meshes.new(name); me.from_pydata(v[used].tolist(), [], [faces[k] for k in keep]); me.update()
    l = me.uv_layers.new(name="UVMap"); co = []
    for k in keep:
        f = [int(x) for x in fu[k]]; roh = list(dict.fromkeys(zip([int(neu[i]) for i in alt[k]], f))) if (alt := netz.alt) is not None else None
        s = {}
        for a, b in roh: s.setdefault(a, b)
        co += [uvs[s[i]] for i in faces[k]]
    l.data.foreach_set("uv", np.asarray(co, float).ravel()); me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); me.materials.append(mat(stoff)); gr = {}
    for j, i in enumerate(used):
        for n, w in gew[i].items():
            if w > .01: (gr.get(n) or gr.setdefault(n, o.vertex_groups.new(name=n))).add([j], w, "REPLACE")
    o.parent = arm; o.modifiers.new("arm", "ARMATURE").object = arm
    if formen:
        o.shape_key_add(name="Basis")
        for n, d in formen.items(): s = o.shape_key_add(name=n); s.data.foreach_set("co", (v[used] + d[used]).ravel())
    return o


netz.alt = None


def flaechen(a):
    """Vielecke mit Ecken- und UV-Nummern aus einem Kleidungsstück"""
    s = np.concatenate([[0], np.cumsum(a["faceSizes"].astype(int))]); return [a["faceVerts"][s[i]:s[i + 1]] for i in range(len(s) - 1)], [a["faceUVs"][s[i]:s[i + 1]] for i in range(len(s) - 1)]


def sitzt(a, m, v):
    """Lage und Gewichte eines Teils, das am Körper hängt"""
    r = a["refs"].reshape(-1, 3); w = a["weights"].reshape(-1, 3); sc = np.ones(3)
    if m.get("scale"):
        for q, s in enumerate(m["scale"]):
            if s: sc[q] = abs(v[s[0], q] - v[s[1], q]) / s[2]
    p = (v[r] * w[..., None]).sum(1) + a["offsets"].reshape(-1, 3) * sc; g = []
    for i in range(len(r)):
        d = {}
        for j in range(3):
            for n, x in W[r[i, j]].items(): d[n] = d.get(n, 0) + x * max(0., w[i, j])
        s = sum(d.values()) or 1; g.append({n: x / s for n, x in d.items()})
    return p, g, r, w


def _rausch(p, seed):
    """weiches Rauschen im Raum, etwa -1 bis 1"""
    r = np.random.RandomState(seed); o = 0
    for k in range(5): d = r.normal(size=3); d /= np.linalg.norm(d); o = o + np.sin(p @ d * r.uniform(.7, 1.5) + r.uniform(0, 6.3) + 1.3 * np.sin(p @ np.roll(d, 1) * 1.1))
    return o / 3


def falten(p, gelenke):
    """Höhe der Stofffalten in Metern: stark an Ellbogen, Knien und Taille"""
    nah = sum(np.exp(-((p - g) ** 2).sum(-1) / (2 * b * b)) for g, b in gelenke).clip(0, 1); w = p + .02 * np.stack([_rausch(p * 14, k) for k in (1, 2, 3)], -1)
    grat = 1 - np.abs(np.sin(w[..., 2] * 62 + 2.6 * _rausch(p * 9, 5))); grob = _rausch(w * 24, 7)
    return .0042 * nah * grat ** 2 + .0016 * grob + .0007 * _rausch(p * 70, 9)


_schrift = {}
def schrift(t, hoch=160):
    if t not in _schrift:
        from PIL import Image, ImageDraw, ImageFont
        f = ImageFont.truetype(os.path.join(OUT, "../../fonts/BarlowCondensed-BoldItalic.ttf"), hoch); b = f.getbbox(t); i = Image.new("L", (b[2] + 8, b[3] + 8)); ImageDraw.Draw(i).text((4, 4), t, 255, f); _schrift[t] = np.asarray(i, float) / 255
    return _schrift[t]


def stempel(rgb, p, t, mitte, breite, farbe, wo, spiegel=1):
    """Schriftzug von vorn (spiegel -1) oder hinten (1) auf den Stoff"""
    b = schrift(t); h, w = b.shape; u = ((p[..., 0] - mitte[0]) * spiegel / breite + .5) * w; v = (mitte[1] - p[..., 2]) / breite * w + h / 2; ok = wo & (u >= 0) & (u < w - 1) & (v >= 0) & (v < h - 1); a = np.zeros(p.shape[:-1]); a[ok] = b[v[ok].astype(int), u[ok].astype(int)]
    return rgb * (1 - a[..., None]) + np.asarray(farbe) * a[..., None]


def raster(uv, tri, werte, n):
    """Werte je Ecke über die Dreiecke in ein Bild mit n Punkten Kantenlänge rechnen"""
    out = np.zeros((n, n, werte.shape[-1])); da = np.zeros((n, n), bool)
    for a, w in zip(uv[..., :] * [n, n] - .5, werte):
        x0, y0 = np.floor(a.min(0)).astype(int).clip(0, n - 1); x1, y1 = np.ceil(a.max(0)).astype(int).clip(0, n - 1); X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1)); d = np.cross(a[1] - a[0], a[2] - a[0])
        if abs(d) < 1e-9: continue
        l1 = ((X - a[0, 0]) * (a[2, 1] - a[0, 1]) - (Y - a[0, 1]) * (a[2, 0] - a[0, 0])) / d; l2 = ((a[1, 0] - a[0, 0]) * (Y - a[0, 1]) - (a[1, 1] - a[0, 1]) * (X - a[0, 0])) / d; m = (l1 >= -.05) & (l2 >= -.05) & (l1 + l2 <= 1.05)
        out[Y[m], X[m]] = w[0] + l1[m][:, None] * (w[1] - w[0]) + l2[m][:, None] * (w[2] - w[0]); da[Y[m], X[m]] = True
    return out, da


def speichern(n, a, da):
    from PIL import Image
    k = lambda x: x.reshape(len(x) // 2, 2, len(x) // 2, 2, -1).sum((1, 3)); m = k(da.astype(float)); a = k(a * da[..., None]) / np.maximum(m, 1); d = m[..., 0] > 0 # halbe Größe, weiche Kanten
    for _ in range(10): # Rand auffüllen
        for ax in (0, 1):
            for r in (1, -1): b = np.roll(a, r, ax); e = np.roll(d, r, ax) & ~d; a[e] = b[e]; d |= e
    Image.fromarray((a[::-1].clip(0, 1) * 255).astype(np.uint8)).save(OUT + n, quality=88)


def huelle(name, q, k, gel, arm, v):
    """Anzug, Jacke oder Pullover: Körperflächen nach außen gesetzt, geglättet, Falten und Farben als eigenes Bild. Gibt die verdeckten Flächen zurück."""
    art = k["art"]; tief = {"anzug": -9, "jacke": gel("upperleg01.L____head")[2] - .02}[art]; hals = gel("neck01____head")[2] + k.get("kragen", .045)
    hand = {s: (gel(f"wrist.{s}____head"), gel(f"lowerarm01.{s}____head")) for s in "LR"}; fuss = min(gel("foot.L____head")[2], gel("foot.R____head")[2]) + .02; c = q[FV].mean(1); an = np.isin(REG[FV], [0, 1, 2, 3, 4, 5, 7, 8]).all(1) & (c[:, 2] < hals + .05) & (c[:, 2] > max(tief - .06, fuss - .05)) # Hals und Rumpf
    for s, (h, e) in hand.items(): d = (h - e) / np.linalg.norm(h - e); an &= ~(((c - h) @ d > .03) & (np.linalg.norm(c - h, axis=1) < .3) & (np.isin(REG[FV], [5, 6]).any(1)))
    f = FV[an]; fu = FU[an]; no = np.zeros_like(q); n = np.cross(q[f[:, 1]] - q[f[:, 0]], q[f[:, 3]] - q[f[:, 0]])
    for j in range(4): np.add.at(no, f[:, j], n)
    no /= np.linalg.norm(no, axis=1)[:, None] + 1e-12; nb = {}
    for a in f:
        for j in range(4): nb.setdefault(int(a[j]), set()).update((int(a[j - 1]), int(a[(j + 1) % 4])))
    ids = np.array(sorted(nb)); g = q.copy(); g[ids] += no[ids] * k.get("dick", .011); rand = {i for i in nb if len(nb[i]) < 4 and sum((f == i).any(1)) < 4}
    for _ in range(k.get("glatt", 5)): h = g.copy(); g = h; g2 = np.array([g[list(nb[i])].mean(0) if i not in rand else g[i] for i in ids]); g = g.copy(); g[ids] = g[ids] * .45 + g2 * .55
    zurueck = ((g[ids] - q[ids]) * no[ids]).sum(1); g[ids] += no[ids] * np.maximum(0, .006 - zurueck)[:, None] # nie unter die Haut
    gl = [(gel(a), b) for a, b in [("lowerarm01.L____head", .07), ("lowerarm01.R____head", .07), ("lowerleg01.L____head", .09), ("lowerleg01.R____head", .09), ("spine05____head", .10), ("upperleg01.L____head", .10), ("upperleg01.R____head", .10), ("upperarm01.L____head", .09), ("upperarm01.R____head", .09), ("foot.L____head", .10), ("foot.R____head", .10), ("wrist.L____head", .06), ("wrist.R____head", .06)] if a in BM["joints"]]
    netz.alt = list(f); o = netz("huelle", g, list(f), UV, list(fu), W, arm, "huelle"); me = o.data; bm = bmesh.new(); bm.from_mesh(me)
    def schnitt(co, no, wo):
        fl = [x for x in bm.faces if wo(np.array(x.calc_center_median()))]; ge = list({y for x in fl for y in x.verts}) + list({y for x in fl for y in x.edges}) + fl; bmesh.ops.bisect_plane(bm, geom=ge, plane_co=co, plane_no=no, clear_outer=True)
    nk = gel("neck01____head"); schnitt((0, nk[1], hals - .012), (0, .20, 1), lambda x: x[2] > hals - .11 and abs(x[0]) < .20) # Säume sauber abschneiden, Kragen vorn tiefer
    for h, e in hand.values(): d = (h - e) / np.linalg.norm(h - e); schnitt(h - d * .006, d, lambda x, h=h: np.linalg.norm(x - h) < .11)
    if art == "jacke": schnitt((0, 0, tief), (0, 0, -1), lambda x: x[2] < tief + .1 and abs(x[0]) < .27)
    else: schnitt((0, 0, fuss + .015), (0, 0, -1), lambda x: x[2] < fuss + .12)
    bm.to_mesh(me); bm.free()
    s = o.modifiers.new("d", "SOLIDIFY"); s.thickness = -.004; s.offset = -1; s.use_rim_only = True; bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_move_to_index(modifier="d", index=0); bpy.ops.object.modifier_apply(modifier="d")
    # Bild: Lage und Normale je Bildpunkt, daraus Farbe und Falten
    N = 2048; tri = np.concatenate([[(0, 1, 2)], [(0, 2, 3)]]); U = UV[fu][:, tri].reshape(-1, 3, 2); K = f[:, tri].reshape(-1, 3); P, da = raster(U, None, np.concatenate([g[K], no[K]], -1), N); p, nn = P[..., :3], P[..., 3:]
    hoch = falten(p, gl); wer = lambda a: np.roll(a, -1, 1) - np.roll(a, 1, 1); sen = lambda a: np.roll(a, -1, 0) - np.roll(a, 1, 0); du, dv = wer(p), sen(p); lu = np.linalg.norm(du, axis=-1) + 1e-6; lv = np.linalg.norm(dv, axis=-1) + 1e-6
    ok = da & np.roll(da, 1, 0) & np.roll(da, -1, 0) & np.roll(da, 1, 1) & np.roll(da, -1, 1) & (lu < .03) & (lv < .03); a = np.where(ok, -wer(hoch) / lu, 0) * 1.5; b = np.where(ok, -sen(hoch) / lv, 0) * 1.5; z = 1 / np.sqrt(1 + a * a + b * b); speichern(name + "_huelle_n.jpg", np.stack([a * z, b * z, z], -1) * .5 + .5, da)
    vorn = nn[..., 1] > .1; hint = nn[..., 1] < -.1; F = [np.asarray(x, float) for x in k["farben"]]; rgb = np.zeros((N, N, 3)) + F[0]; x, y, zz = p[..., 0], p[..., 1], p[..., 2]; sch = gel("upperarm01.L____head"); ell = gel("lowerarm01.L____head"); hue = gel("upperleg01.L____head")[2]; mal = lambda wo, c: rgb.__setitem__(wo, c); ax = np.abs(x); arme = ax > abs(sch[0]) + .02
    if art == "anzug":
        mal((np.abs(nn[..., 0]) > .72) & ~arme, F[1]); mal(arme & (zz > np.interp(ax, [abs(sch[0]), abs(ell[0])], [sch[2] + .035, ell[2] + .030])), F[1]); br = hals - .19; mal((zz > br + .5 * ax) & ~arme, F[1]); mal((np.abs(zz - br - .5 * ax) < .006) & ~arme, F[2]); mal((np.abs(zz - hue - .075) < .024) & ~arme, F[1] * .6) # Gürtel
        mal(vorn & (ax < .004) & (zz > hue), F[1] * .3)
        if k.get("text"): rgb = stempel(rgb, p, k["text"], (0, hals - .245), .21, k.get("schrift", (1, 1, 1)), vorn & ~arme, -1); rgb = stempel(rgb, p, k["text"], (0, hals - .17), .26, k.get("schrift", (1, 1, 1)), hint & ~arme, 1)
        if k.get("name"): rgb = stempel(rgb, p, k["name"], (0, hue + .072), .10, (1, 1, 1), hint & ~arme, 1)
    else:
        mal(vorn & (ax < .006), F[1]); mal(zz < tief + .05, F[1]); [mal((np.linalg.norm(p - h[0], axis=-1) < .07), F[1]) for h in hand.values()]; mal(zz > hals - .035, F[1]); mal(vorn & (np.abs(ax - .10) < .055) & (np.abs(zz - tief - .15) < .003), F[1] * .5)
        if k.get("text"): rgb = stempel(rgb, p, k["text"], (-.085, hals - .20), .085, k.get("schrift", (1, 1, 1)), vorn, -1); rgb = stempel(rgb, p, k["text"], (0, hals - .20), .28, k.get("schrift", (1, 1, 1)), hint, 1)
    schmutz = (_rausch(p * 6, 21) * .5 + _rausch(p * 23, 22) * .5).clip(0, 1) * k.get("schmutz", .15); rgb = rgb * (1 - .55 * schmutz[..., None]) * (1 + 28 * (hoch - .001))[..., None].clip(.7, 1.15); speichern(name + "_huelle.jpg", rgb, da)
    innen = q[FV].mean(1); nah = innen[:, 2] > hals - .035
    for h, e in hand.values(): nah |= (np.linalg.norm(innen - h, axis=1) < .045)
    if art == "jacke": nah |= innen[:, 2] < tief + .05
    return set(np.flatnonzero(an & ~nah).tolist())


EX = lambda n: ziel("expression/units/caucasian/" + n)
def beide(n): return EX(n.replace("*", "left")) + EX(n.replace("*", "right"))
MIENE = {"lid": lambda: beide("eye-*-closure"), "auf": lambda: EX("mouth-open"), "spitz": lambda: EX("mouth-pursing") * .8 + EX("mouth-open") * .25, "breit": lambda: EX("mouth-retraction") * .7 + EX("mouth-part-later") * .5,
         "lachen": lambda: EX("mouth-corner-puller") + .35 * EX("mouth-elevation") + beide("eye-*-slit") * .35, "trauer": lambda: EX("mouth-depression") * .9 + beide("eyebrows-*-inner-up") + beide("eye-*-slit") * .25, "zorn": lambda: beide("eyebrows-*-down") + EX("mouth-compression") * .5, "staunen": lambda: beide("eyebrows-*-up") + beide("eye-*-opened-up") * .7}


def mensch(name, p):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    MATS.clear(); [bpy.data.materials.remove(m) for m in list(bpy.data.materials)]
    v = form(p); teile = p["teile"]; weg = set(); schuhe = [t for t in teile if t.startswith("shoes")]; geladen = {}
    for t in teile: geladen[t] = pack(f"proxies/{t}.pack"); weg |= set(int(x) for x in geladen[t][1].get("deleteVerts", [])) if not t.startswith(("hair", "eye", "teeth")) else set()
    boden = min([v[:13380, 1].min()] + [sitzt(geladen[t][1], geladen[t][0], v)[0][:, 1].min() for t in schuhe]); q = T(v, boden)
    gel = lambda k: T(np.stack([v[BM["joints"][k]].mean(0)]), boden)[0]
    a = bpy.data.armatures.new("rig"); arm = bpy.data.objects.new("rig", a); bpy.context.collection.objects.link(arm); bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode="EDIT")
    for b in BM["bones"]:
        if b["name"] in BLEIBT: e = a.edit_bones.new(b["name"]); e.head = gel(b["head"]); e.tail = gel(b["tail"]); e.length = max(e.length, .02)
    for b in BM["bones"]:
        if b["name"] in BLEIBT and b["parent"]: a.edit_bones[b["name"]].parent = a.edit_bones[heimat(b["parent"])]
    bpy.ops.object.mode_set(mode="OBJECT"); R = lambda d: np.stack([-d[:, 0], d[:, 2], d[:, 1]], 1) * .1
    mienen = {n: f() for n, f in MIENE.items()}; koerper = [f for f in range(len(FV)) if (REG[FV[f]] < 10).all() and not any(int(i) in weg for i in FV[f])]
    if p.get("huelle"): zu = huelle(name, q, p["huelle"], gel, arm, v); koerper = [f for f in koerper if f not in zu]
    kopf = [f for f in koerper if (REG[FV[f]] == 0).any()]; rest = [f for f in koerper if (REG[FV[f]] != 0).all()]
    netz.alt = [FV[f] for f in kopf]; netz("kopf", q, [FV[f] for f in kopf], UV, FU[kopf], W, arm, "haut", {n: R(d) for n, d in mienen.items()})
    if rest: netz.alt = [FV[f] for f in rest]; netz("haut", q, [FV[f] for f in rest], UV, FU[rest], W, arm, "haut")
    for t in teile:
        m, d = geladen[t]; pos, g, r, w = sitzt(d, m, v); fv, fu = flaechen(d); art = t.split("_")[0]; f = None; k = p.get("huelle")
        if k and art == "outfit": ob = T(pos, boden)[:, 2]; hoch = gel("upperleg01.L____head")[2] + .05; ja = [i for i, x in enumerate(fv) if ob[x].max() < hoch]; fv = [fv[i] for i in ja]; fu = [fu[i] for i in ja] # unter der Jacke braucht es kein Hemd
        netz.alt = fv
        if art in ("eyebrows", "eyelashes", "teeth", "tongue"): f = {n: R((x[r] * w[..., None]).sum(1)) for n, x in mienen.items()}
        netz(art if art != "outfit" else "kleid", T(pos, boden), fv, d["uvs"].reshape(-1, 2), fu, g, arm, art if art != "outfit" else "kleid", f)
    if p.get("nur_arme"): # Arme des Spielers bis zur Schulter, links und rechts getrennt
        for o in [o for o in bpy.data.objects if o.type == "MESH"]:
            if o.name.split(".")[0] not in ("haut", "huelle"): bpy.data.objects.remove(o); continue
            for seite, vz in (("L", -1), ("R", 1)):
                n = o.copy(); n.data = o.data.copy(); n.name = o.name + "_" + seite; bpy.context.collection.objects.link(n); nr = {g.index for g in n.vertex_groups if g.name.startswith(("upperarm", "lowerarm", "wrist", "finger")) and g.name.endswith(seite)}; arm_ = [sum(g.weight for g in v.groups if g.group in nr) for v in n.data.vertices]; bm = bmesh.new(); bm.from_mesh(n.data); bm.verts.ensure_lookup_table()
                bmesh.ops.delete(bm, geom=[x for x in bm.verts if arm_[x.index] < .6], context="VERTS"); so = gel(f"upperarm01.{seite}____head"); d = gel(f"lowerarm01.{seite}____head") - so; bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=so + d * .55, plane_no=-d, clear_outer=True); bmesh.ops.holes_fill(bm, edges=[x for x in bm.edges if x.is_boundary and abs((np.array((x.verts[0].co + x.verts[1].co) / 2) - so - d * .55) @ d) < .003], sides=0); bm.to_mesh(n.data); bm.free()
            bpy.data.objects.remove(o)
    if p.get("nur_beine"): # was der Spieler von sich sieht, wenn er sitzt: Beine und Becken bis zur Hüfte
        for o in [o for o in bpy.data.objects if o.type == "MESH"]:
            if o.name.split(".")[0] not in ("huelle", "shoes"): bpy.data.objects.remove(o); continue
            nr = {g.index for g in o.vertex_groups if g.name.startswith(("upperarm", "lowerarm", "wrist", "finger", "clavicle"))}; weg_ = [sum(g.weight for g in v.groups if g.group in nr) > .15 for v in o.data.vertices]; bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table(); oben = gel("upperleg01.L____head")[2] + .13
            bmesh.ops.delete(bm, geom=[x for x in bm.verts if weg_[x.index]], context="VERTS"); bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, oben), plane_no=(0, 0, 1), clear_outer=True); bmesh.ops.holes_fill(bm, edges=[x for x in bm.edges if x.is_boundary and abs(x.verts[0].co.z - oben) < .003], sides=0); bm.to_mesh(o.data); bm.free()
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=OUT + name + ".glb", export_format="GLB", use_selection=True, export_image_format="NONE", export_animations=False, export_morph=True, export_morph_normal=False, export_skins=True, export_yup=True)
    print("FIGUR", name, "Größe %.2f m" % (q[:13380, 2].max()), sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH"), "Flächen", os.path.getsize(OUT + name + ".glb") // 1024, "KB", flush=True)
    if "bild" in ARG: bild(name, p, q[:13380, 2].max())


def tex(m, datei, c=None, alpha=False):
    m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = .6; i = nt.nodes.new("ShaderNodeTexImage"); i.image = bpy.data.images.load(datei if "/" in datei else D + "textures/" + datei); nt.links.new(i.outputs[0], b.inputs[0])
    if alpha: nt.links.new(i.outputs[1], b.inputs["Alpha"])
    if c: x = nt.nodes.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = "MULTIPLY"; x.inputs[0].default_value = 1; x.inputs[7].default_value = (*c, 1); nt.links.new(i.outputs[0], x.inputs[6]); nt.links.new(x.outputs[2], b.inputs[0])


def bild(name, p, h):
    for n, m in MATS.items():
        b = p["bilder"].get(n)
        if b: tex(m, *b)
        if n == "huelle": tex(m, OUT + name + "_huelle.jpg"); nt = m.node_tree; i = nt.nodes.new("ShaderNodeTexImage"); i.image = bpy.data.images.load(OUT + name + "_huelle_n.jpg"); i.image.colorspace_settings.name = "Non-Color"; k = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(i.outputs[0], k.inputs[1]); nt.links.new(k.outputs[0], nt.nodes["Principled BSDF"].inputs["Normal"])
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 40; sc.cycles.use_denoising = True; sc.render.resolution_x, sc.render.resolution_y = 760, 760; w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.35, .38, .42, 1)
    l = bpy.data.objects.new("l", bpy.data.lights.new("l", "AREA")); l.data.energy = 90; l.data.size = 1.5; l.location = (1.6, 2.2, 2.4); l.rotation_euler = (Vector((0, 0, 1.3)) - l.location).to_track_quat("-Z", "Y").to_euler(); sc.collection.objects.link(l)
    c = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(c); sc.camera = c
    for k, (at, z, f) in {"gesicht": ((.35, .95, h - .08), h - .12, 60), "ganz": ((.9, 3.6, 1.2), h * .5, 50)}.items():
        c.data.lens = f; c.location = at; c.rotation_euler = (Vector((0, 0, z)) - c.location).to_track_quat("-Z", "Y").to_euler(); sc.render.filepath = f"{ARG['bild']}/{name}_{k}.png"; bpy.ops.render.render(write_still=True)


NAVY, ROT, WEISS = (.035, .05, .085), (.86, .16, .06), (.86, .86, .83) # Adler Motorsport


def leute():
    def p(g, alter, haut, haar, auge, braue, schuh, kleid=None, farbe=None, ton=None, **k):
        t = [f"hair_{haar}", "eyes_low-poly", f"eyebrows_{braue}", "eyelashes_eyelashes01", "teeth_teeth_base", "tongue_tongue01", f"shoes_{schuh}"] + ([f"outfit_{kleid}"] if kleid else [])
        b = {"haut": [f"skin_{haut}.jpg"], "hair": [f"hair_{haar}{'_dye' if farbe else ''}.png", farbe, True], "eyes": [f"eyes_{auge}.png"], "eyebrows": [f"eyebrows_{braue}.png", None, True], "eyelashes": ["eyelashes_eyelashes01.png", None, True], "teeth": ["teeth_teeth_base.png"], "tongue": ["tongue_tongue01.jpg"], "shoes": [f"outfit_{schuh}.jpg"]}
        if kleid: b["kleid"] = [f"outfit_{kleid}{'_dye' if ton else ''}.jpg", ton]
        return dict(g=g, alter=alter, teile=t, bilder=b, **k)
    adler = lambda n: dict(art="anzug", farben=[(.10, .165, .35), (.065, .105, .235), ROT], text="ADLER", name=n, schrift=WEISS) # wie der Lack und die Ärmel im Rennen
    E = dict(muskel=.62, gewicht=.42, groesse=.12, ideal=.8, regler={"nose/nose-hump-incr": .35, "chin/chin-width-incr": .3, "mouth/mouth-scale-horiz-incr": .35, "head/head-oval": .3}); N = dict(muskel=.45, gewicht=.42)
    seiten = lambda n, w: {f"{o}/{s}-{x}": w for s in "lr" for o, x in [n.split("/")]}
    M = dict(muskel=.38, gewicht=.50, ideal=.6, regler={"nose/nose-scale-vert-decr": .3, "head/head-oval": .5, "chin/chin-bones-decr": .7, "chin/chin-width-decr": .45, "chin/chin-prominent-decr": .25, "eyebrows/eyebrows-angle-up": .55, "eyebrows/eyebrows-trans-up": .45, "mouth/mouth-angles-up": .45, "mouth/mouth-lowerlip-volume-incr": .3, **seiten("cheek/cheek-bones-incr", .15), **seiten("cheek/cheek-volume-incr", .35), **seiten("eyes/eye-scale-incr", .42), **seiten("eyes/eye-height2-incr", .35)})
    return {
        "elias": p("male", {"young": 1}, "young_caucasian_male", "short02", "brown", "eyebrow001", "shoes04", huelle=adler("VARGA"), **E),
        "elias_zivil": p("male", {"young": 1}, "young_caucasian_male", "short02", "brown", "eyebrow001", "shoes02", "male_casualsuit04", huelle=dict(art="jacke", farben=[(.30, .06, .04), (.05, .05, .055)], text="ADLER", dick=.018, schmutz=.3), **E),
        "mila": p("female", {"young": 1}, "young_caucasian_female", "ponytail01", "green", "eyebrow010", "shoes04", "male_worksuit01", ton=(.16, .19, .27), huelle=dict(art="jacke", farben=[(.085, .125, .24), (.70, .15, .05)], text="ADLER", dick=.012, schmutz=.45), **M),
        "rolf": p("male", {"old": .72, "young": .28}, "old_caucasian_male", "short04", "grey", "eyebrow008", "shoes02", "male_casualsuit04", farbe=(.62, .62, .60), huelle=dict(art="jacke", farben=[(.13, .15, .10), (.07, .055, .04)], dick=.020, schmutz=.5, glatt=14), muskel=.5, gewicht=.62, groesse=.05, regler={"nose/nose-volume-incr": .5, "chin/chin-jaw-drop-incr": .3}),
        "ruth": p("female", {"old": .55, "young": .45}, "middleage_caucasian_female", "short02", "blue", "eyebrow006", "shoes04", "male_casualsuit04", farbe=(.72, .70, .68), huelle=dict(art="jacke", farben=[NAVY, ROT], text="ADLER", dick=.016, schmutz=.1), muskel=.5, gewicht=.5, regler={"head/head-rectangular": .4}),
        "nora": p("female", {"child": 1}, "young_caucasian_female2", "long01", "brown", "eyebrow004", "shoes06", "female_casualsuit01", huelle=dict(art="jacke", farben=[(.80, .50, .06), (.70, .42, .05)], dick=.016), groesse=-.2, **N),
        "nora_gross": p("female", {"child": .42, "young": .58}, "young_caucasian_female2", "long01", "brown", "eyebrow010", "shoes06", "female_casualsuit01", huelle=dict(art="jacke", farben=[(.025, .026, .03), (.015, .015, .018)], dick=.014, schmutz=0), groesse=-.1, ideal=.6, regler={"head/head-oval": .4, "chin/chin-bones-decr": .5, "chin/chin-width-decr": .3, "eyebrows/eyebrows-angle-up": .8, "eyebrows/eyebrows-trans-up": .3, **seiten("cheek/cheek-volume-incr", .3), **seiten("eyes/eye-scale-incr", .3)}, **N),
        "reuss": p("male", {"young": .85, "old": .15}, "young_caucasian_male2", "short01", "ice", "eyebrow011", "shoes04", huelle=dict(art="anzug", farben=[(.42, .43, .45), (.02, .022, .025), (.10, .45, .75)], text="KRONWERK", name="REUSS", schmutz=.75), muskel=.65, gewicht=.4, groesse=.25, ideal=1, regler={"chin/chin-prominent-incr": .5, "cheek/l-cheek-bones-incr": .7, "cheek/r-cheek-bones-incr": .7, "head/head-rectangular": .4}),
        "spieler": p("male", {"young": 1}, "young_caucasian_male", "short02", "brown", "eyebrow001", "shoes04", huelle=adler("SPATZ"), nur_arme=True, muskel=.55, gewicht=.4),
        "spieler_beine": p("male", {"young": 1}, "young_caucasian_male", "short02", "brown", "eyebrow001", "shoes04", huelle=adler("SPATZ"), nur_beine=True, muskel=.55, gewicht=.4),
        "mechaniker": p("male", {"young": .6, "old": .4}, "middleage_caucasian_male", "short01", "blue", "eyebrow009", "shoes04", huelle=dict(art="anzug", farben=[NAVY, (.06, .08, .13), ROT], text="ADLER", schrift=WEISS, schmutz=.4), muskel=.6, gewicht=.6),
        "kind": p("male", {"child": 1}, "young_caucasian_female2", "short02", "blue", "eyebrow010", "shoes06", huelle=dict(art="anzug", farben=[(.10, .32, .20), (.75, .75, .72), (.8, .6, .1)], schmutz=.5, kragen=.02), groesse=-.25, muskel=.40, gewicht=.52, regler={"head/head-age-decr": .7, "head/head-round": .5, "head/head-fat-incr": .25, "nose/nose-volume-decr": .5, "nose/nose-scale-vert-decr": .45, "nose/nose-scale-depth-decr": .3, "nose/nose-point-up": .3, "chin/chin-bones-decr": .5, "chin/chin-height-decr": .35, "chin/chin-prominent-decr": .3, "eyebrows/eyebrows-angle-up": .8, "eyebrows/eyebrows-trans-up": .5, "mouth/mouth-angles-up": .4, "mouth/mouth-scale-horiz-decr": .15, **seiten("cheek/cheek-volume-incr", .7), **seiten("cheek/cheek-bones-decr", .4), **seiten("eyes/eye-scale-incr", .45)})}


def begleiter():
    """Texturen der Figuren verkleinert ins Projekt, dazu die Liste, welches Material welches Bild und welche Farbe trägt"""
    from PIL import Image
    liste = {}
    for n, p in leute().items():
        liste[n] = {k: [b[0], list(b[1]) if len(b) > 1 and b[1] else [1, 1, 1], int(len(b) > 2 and b[2])] for k, b in p["bilder"].items()}
        if p.get("huelle"): liste[n]["huelle"] = [n + "_huelle.jpg", [1, 1, 1], 0]
        for b in p["bilder"].values():
            i = Image.open(D + "textures/" + b[0]); m = 1024 if b[0].startswith(("skin", "hair", "outfit_male_w", "outfit_male_c")) else 512 if not b[0].startswith("eyes") else 256; i.thumbnail((m, m), Image.LANCZOS); i.save(OUT + b[0], quality=88)
    json.dump(liste, open(OUT + "figuren.json", "w"), indent=1)


if __name__ == "__main__":
    begleiter()
    for n, p in leute().items():
        if ARG.get("nur", n) == n or n in ARG.get("nur", "").split(","): mensch(n, p)
