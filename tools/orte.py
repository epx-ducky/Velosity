"""Orte der Story mit gebackenem Licht. Maße und Punkte wie in Godot (x rechts, y hoch, -z vorn).
Aufruf: python tools/orte.py -- --ort=werkstatt [--proben=96] [--nobake] [--bild=<png>]
Ergebnis: assets/generated/orte/<ort>.glb, <ort>_licht.webp (alles außer dem direkten Hauptlicht), <ort>_haupt.webp (nur das), <ort>.json.
Das Hauptlicht leuchtet am Rechner echt und wirft Schatten, auf der Quest kommt es aus dem Bild."""
import bpy, bmesh, sys, os, json, math, numpy as np
from mathutils import Vector, Matrix
ARG = {a.split("=")[0][2:]: a.split("=", 1)[-1] for a in sys.argv if a.startswith("--") and len(a) > 2}
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); OUT = os.path.join(ROOT, "assets/generated/orte/"); TEX = os.path.join(ROOT, "assets/textures/"); os.makedirs(OUT, exist_ok=True)
B = lambda p: Vector((p[0], -p[2], p[1])) # Godot -> Blender
STOFF, TEILE, ANKER, LICHT = {}, [], {}, []
HIMMEL, EXTRA = {}, {} # Tageslicht im Freien, zusätzliche Angaben für ort.gd


# ------------------------------------------------------------ Stoffe
def rauschen(n, zellen, rs, okt=4):
    o = np.zeros((n, n)); a = 1
    for k in range(okt):
        z = zellen * 2 ** k; g = rs.rand(z, z); x = np.arange(n) * z / n; i = x.astype(int); f = x - i; f = f * f * (3 - 2 * f); j = (i + 1) % z; q = g[i][:, i] * (1 - f) + g[i][:, j] * f; w = g[j][:, i] * (1 - f) + g[j][:, j] * f; o += a * (q * (1 - f[:, None]) + w * f[:, None]); a *= .5
    return (o - o.min()) / (o.max() - o.min())


def bild(name, rgb, hoch=None, tiefe=6.):
    from PIL import Image
    Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).save(OUT + f"t_{name}.jpg", quality=90)
    if hoch is not None: dx = (np.roll(hoch, -1, 1) - np.roll(hoch, 1, 1)) * tiefe; dy = (np.roll(hoch, -1, 0) - np.roll(hoch, 1, 0)) * tiefe; z = 1 / np.sqrt(1 + dx * dx + dy * dy); Image.fromarray(((np.stack([-dx * z, dy * z, z], -1) * .5 + .5) * 255).astype(np.uint8)).save(OUT + f"t_{name}_n.jpg", quality=90)


def texturen():
    """Eigene Bilder: gestrichene Ziegel, Holz, Riffelblech"""
    rs = np.random.RandomState(4); n = 1024; Y, X = np.mgrid[0:n, 0:n] / n
    reihen, spalten = 16, 5; r = (Y * reihen).astype(int); u = (X * spalten + .5 * (r % 2)) % spalten; s = u.astype(int); fu = np.minimum(np.minimum(u % 1, 1 - u % 1) / spalten, np.minimum(Y * reihen % 1, 1 - Y * reihen % 1) / reihen); fuge = np.clip(fu / .0055, 0, 1); ton = rs.rand(reihen, spalten)[r, s]
    fein = rauschen(n, 32, rs); grob = rauschen(n, 5, rs); h = fuge * .05 + fein * .012 * fuge + ton * .006; ab = np.clip((grob * .75 + fein * .35 - .85) * 11, 0, 1)[..., None] * fuge[..., None]; farbe = np.array([.80, .79, .75]) * (.86 + .12 * ton + .10 * fein)[..., None] * (.62 + .38 * fuge)[..., None]; bild("ziegel", farbe * (1 - ab) + np.array([.48, .25, .17]) * (.7 + .5 * fein)[..., None] * ab, h, 34)
    br = 5; b = (X * br).astype(int); versatz = rs.rand(br)[b]; ma = np.sin((X * br % 1 + .25 * rauschen(n, 6, rs, 3)) * 34 + rauschen(n, 4, rs, 2) * 9 + versatz * 40) * .5 + .5; faser = np.repeat(rauschen(n, 64, rs, 3).mean(0)[None], n, 0) * .3 + rauschen(n, 128, rs, 2) * .2; fu = np.clip(np.minimum(X * br % 1, 1 - X * br % 1) / .012, 0, 1); w = (.62 + .22 * ma + faser + .14 * versatz) * (.3 + .7 * fu); bild("holz", np.array([.46, .30, .17]) * w[..., None], fu * .05 + ma * .006, 24)
    k = 8; x, y = X * k % 1 - .5, Y * k % 1 - .5; f = ((X * k).astype(int) + (Y * k).astype(int)) % 2; a = np.where(f, x + y, x - y); b2 = np.where(f, x - y, x + y); e = np.clip((1 - (a / .52) ** 2 - (b2 / .13) ** 2) * 2, 0, 1); bild("riffel", (np.array([.50, .51, .52]) * (.72 + .2 * e + .16 * fein)[..., None]), e * .06 + fein * .004, 24)
    kx, ky = (X * 4 % 1 < .5) * 1., (Y * 4 % 1 < .5) * 1.; f = (kx + ky) / 2 + .25 * (np.abs(X * 4 % 1 - .75) < .03) + .25 * (np.abs(Y * 4 % 1 - .75) < .03); w = .5 + .5 * np.sin((X + Y) * n * .8); bild("karo", (np.array([.42, .07, .06]) * f[..., None] + np.array([.62, .56, .46]) * np.clip(1 - f, 0, 1)[..., None]) * (.66 + .2 * w + .2 * rauschen(n, 6, rs))[..., None], w * .01 + fein * .006, 10)
    m = rauschen(n, 7, rs, 6); bild("schmutz", np.repeat((.72 + .28 * m)[..., None], 3, 2), m * .01, 8)


def stoff(name, farbe=(1, 1, 1), tex=None, kachel=1., rau=.7, metall=0., glueh=0., nor=1., klar=0.):
    """tex: Datei in assets/textures (ohne Endung) oder eigenes Bild t_..; kachel = Meter je Wiederholung; glueh = Leuchtstärke"""
    if name in STOFF: return name
    STOFF[name] = dict(farbe=list(farbe), tex=tex, kachel=kachel, rau=rau, metall=metall, glueh=glueh, nor=nor, klar=klar); m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = rau; b.inputs["Metallic"].default_value = metall * .5; b.inputs["Base Color"].default_value = (*farbe, 1)
    if tex:
        d = OUT + tex + ".jpg" if tex.startswith("t_") else TEX + tex + "_diff.jpg"; i = nt.nodes.new("ShaderNodeTexImage"); i.image = bpy.data.images.load(d, check_existing=True); x = nt.nodes.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = "MULTIPLY"; x.inputs[0].default_value = 1; x.inputs[7].default_value = (*farbe, 1); nt.links.new(i.outputs[0], x.inputs[6]); nt.links.new(x.outputs[2], b.inputs["Base Color"])
        uv = nt.nodes.new("ShaderNodeUVMap"); uv.uv_map = "UVMap"; nt.links.new(uv.outputs[0], i.inputs[0])
    if glueh: b.inputs["Emission Color"].default_value = (*farbe, 1); b.inputs["Emission Strength"].default_value = glueh
    return name


# ------------------------------------------------------------ Formen
def objekt(bm, st, uv=True, eigen=None, glatt=False):
    """Netz übernehmen. eigen = Name: bleibt ein bewegliches Teil ohne gebackenes Licht"""
    me = bpy.data.meshes.new("t"); bm.normal_update()
    if uv:
        k = STOFF[st]["kachel"]; l = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
        for f in bm.faces:
            n = f.normal; a = max(range(3), key=lambda i: abs(n[i]))
            for lo in f.loops: p = lo.vert.co; lo[l].uv = {0: (p.y * (1 if n.x > 0 else -1), p.z), 1: (p.x * (-1 if n.y > 0 else 1), p.z), 2: (p.x, p.y)}[a]; lo[l].uv /= k
    for f in bm.faces: f.smooth = glatt
    bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(eigen or "t", me); me.materials.append(bpy.data.materials[st]); bpy.context.collection.objects.link(o)
    if glatt: me.set_sharp_from_angle(angle=math.radians(38))
    (TEILE if eigen is None else BEWEGT.setdefault(eigen, [])).append(o); return o


BEWEGT = {}
def dreh(ry=0, rx=0, rz=0): return Matrix.Rotation(ry, 4, "Z") @ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(-rz, 4, "Y")


def kasten(gr, at, st, ry=0, rx=0, rz=0, fase=.004, eigen=None):
    """gr = Breite, Höhe, Tiefe; at = Mitte"""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=(gr[0], gr[2], gr[1]), verts=bm.verts)
    f = min(fase, min(gr) * .3)
    if f > .0005: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=f, segments=1, affect="EDGES")
    if not ry and not rx and not rz: pass
    bm.transform(Matrix.Translation(B(at)) @ dreh(ry, rx, rz)); return objekt(bm, st, eigen=eigen)


def zyl(r, h, at, st, achse="y", n=20, r2=None, fase=.002, eigen=None, ry=0, rx=0, rz=0, deckel=True):
    bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=deckel, segments=n, radius1=r, radius2=r if r2 is None else r2, depth=h)
    if fase and deckel: bmesh.ops.bevel(bm, geom=[e for e in bm.edges if e.is_manifold and len(e.link_faces) == 2 and e.calc_face_angle(0) > 1.], offset=min(fase, r * .3, h * .3), segments=1, affect="EDGES")
    d = {"y": Matrix(), "x": Matrix.Rotation(math.pi / 2, 4, "Y"), "z": Matrix.Rotation(math.pi / 2, 4, "X")}[achse]; bm.transform(Matrix.Translation(B(at)) @ dreh(ry, rx, rz) @ d); return objekt(bm, st, eigen=eigen, glatt=True)


def rohr(punkte, r, st, n=10, eigen=None, weich=True, teil=5):
    """Rohr oder Schlauch durch Punkte"""
    P = [np.array(B(p)) for p in punkte]
    if weich and len(P) > 2:
        Q = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]; R = []
        for i in range(1, len(Q) - 2):
            for t in np.linspace(0, 1, teil, endpoint=False): a, b, c, d = Q[i - 1:i + 3]; R.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
        P = R + [P[-1]]
    bm = bmesh.new(); ringe = []; up = Vector((0.13, .21, .97)).normalized()
    for i, p in enumerate(P):
        d = Vector(P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized(); x = d.cross(up).normalized() if abs(d.dot(up)) < .97 else d.cross(Vector((1, 0, 0))).normalized(); y = d.cross(x); up = (up - d * up.dot(d)).normalized() if abs(up.dot(d)) < .97 else up; x = d.cross(up).normalized(); y = d.cross(x)
        ringe.append([bm.verts.new(Vector(p) + (x * math.cos(a) + y * math.sin(a)) * r) for a in np.linspace(0, 2 * math.pi, n, endpoint=False)])
    for a, b in zip(ringe, ringe[1:]):
        for i in range(n): bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bm.faces.new(ringe[0][::-1]); bm.faces.new(ringe[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return objekt(bm, st, eigen=eigen, glatt=True)


def drehform(profil, at, st, achse="y", n=32, eigen=None, ry=0, rx=0, rz=0):
    """Rotationskörper aus (Radius, Höhe)-Punkten"""
    bm = bmesh.new(); ringe = [[bm.verts.new((r * math.cos(a), r * math.sin(a), h)) for a in np.linspace(0, 2 * math.pi, n, endpoint=False)] for r, h in profil]
    for a, b in zip(ringe, ringe[1:]):
        for i in range(n): bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0002); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); d = {"y": Matrix(), "x": Matrix.Rotation(math.pi / 2, 4, "Y"), "z": Matrix.Rotation(math.pi / 2, 4, "X")}[achse]; bm.transform(Matrix.Translation(B(at)) @ dreh(ry, rx, rz) @ d); return objekt(bm, st, eigen=eigen, glatt=True)


def flaeche(raster, st, dick=0., eigen=None, beide=True):
    """Blech aus einem Punktgitter [[p, p, ...], ...]"""
    bm = bmesh.new(); V = [[bm.verts.new(B(p)) for p in r] for r in raster]
    for a, b in zip(V, V[1:]):
        for i in range(len(a) - 1): bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    bm.normal_update()
    if dick: bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=dick)
    return objekt(bm, st, eigen=eigen, glatt=True)


_schild = 0
def schild(text, at, breite, farbe, ry=0, rx=0, grund=None, hoch=None, font="BarlowCondensed-BoldItalic", eigen=None):
    """Schriftzug als eigenes kleines Bild auf einer Fläche"""
    global _schild
    from PIL import Image, ImageDraw, ImageFont
    _schild += 1; f = ImageFont.truetype(os.path.join(ROOT, f"assets/fonts/{font}.ttf"), 96); zeilen = text.split("\n"); w = max(f.getbbox(z)[2] for z in zeilen) + 40; h = 104 * len(zeilen) + 24; g = tuple(int(255 * x) for x in (grund or (.05, .06, .09))); i = Image.new("RGB", (w, h), g); d = ImageDraw.Draw(i)
    for k, z in enumerate(zeilen): d.text(((w - f.getbbox(z)[2]) / 2, 4 + 104 * k), z, tuple(int(255 * x) for x in farbe), f)
    n = f"t_{ARG['ort']}_schild{_schild}"; i.save(OUT + n + ".jpg", quality=92); st = stoff(n[2:], (1, 1, 1), n, 1., .6, nor=0); hh = hoch or breite * h / w; bm = bmesh.new(); l = bm.loops.layers.uv.new("UVMap"); m = Matrix.Translation(B(at)) @ dreh(ry, rx); V = [bm.verts.new(m @ Vector(p)) for p in [(-breite / 2, 0, -hh / 2), (breite / 2, 0, -hh / 2), (breite / 2, 0, hh / 2), (-breite / 2, 0, hh / 2)]]; q = bm.faces.new(V)
    for lo, u in zip(q.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]): lo[l].uv = u
    return objekt(bm, st, uv=False, eigen=eigen)


def anker(name, at, ry=0): ANKER[name] = [round(float(x), 4) for x in at] + [ry]
def lampe(at, watt, farbe=(1, .93, .84), ziel=None, winkel=120, radius=.12, haupt=False, art=None):
    """Lampe. haupt = leuchtet im Spiel echt"""
    d = bpy.data.lights.new("l", "SPOT" if ziel else "POINT"); d.energy = watt; d.color = farbe; d.shadow_soft_size = radius
    if ziel: d.spot_size = math.radians(winkel); d.spot_blend = .55
    o = bpy.data.objects.new("l", d); o.location = B(at); bpy.context.collection.objects.link(o)
    if ziel: o.rotation_euler = (B(ziel) - B(at)).to_track_quat("-Z", "Y").to_euler()
    LICHT.append(dict(o=o, haupt=haupt, at=list(at), watt=watt, farbe=list(farbe), ziel=list(ziel) if ziel else None, winkel=winkel)); return o


# ------------------------------------------------------------ Dinge, die öfter vorkommen
def rad(at, ry=0, r=.345, b=.30, eigen=None, reifen="gummi", felge="felge", achse="x"):
    k = dict(eigen=eigen, achse=achse, ry=ry); h = b / 2; drehform([(r * .68, -h * .92), (r * .80, -h), (r * .93, -h * .96), (r * .992, -h * .82), (r, -h * .6), (r, h * .6), (r * .992, h * .82), (r * .93, h * .96), (r * .80, h), (r * .68, h * .92), (r * .66, h * .7), (r * .66, -h * .7), (r * .68, -h * .92)], at, reifen, n=48, **k)
    drehform([(r * .67, -h * .85), (r * .62, -h * .8), (r * .60, 0), (r * .62, h * .8), (r * .67, h * .85)], at, felge, n=40, **k)
    m = Matrix.Translation(B(at)) @ dreh(ry) @ (Matrix.Rotation(math.pi / 2, 4, "Y") if achse == "x" else Matrix())
    for i in range(10): # Speichen
        a = 2 * math.pi * i / 10; bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=(r * .52, .022 + .012 * (i % 2), .03), verts=bm.verts); bm.transform(m @ Matrix.Rotation(a + .12 * (1 if i % 2 else -1), 4, "Z") @ Matrix.Translation((r * .35, 0, h * .45))); objekt(bm, felge, eigen=eigen)
        if i % 2 == 0: bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=(r * .52, .022, .03), verts=bm.verts); bm.transform(m @ Matrix.Rotation(a + math.pi, 4, "Z") @ Matrix.Translation((r * .35, 0, -h * .45))); objekt(bm, felge, eigen=eigen)
    zyl(r * .16, h * 1.1, at, felge, n=20, **k); zyl(.022, h * 1.3, at, "stahl", n=6, **k)


def roehre(at, l=1.5, ry=0, watt=0, an=True, farbe=(.93, .97, 1.)):
    c, s = math.cos(ry), math.sin(ry); kasten((l + .08, .05, .11), (at[0], at[1] + .05, at[2]), "weisslack", ry=ry); zyl(.016, l, at, "roehre_an" if an else "roehre_aus", achse="x", n=10, ry=ry)
    for v in (-.35, .35): rohr([(at[0] + c * v * l, at[1] + .07, at[2] - s * v * l), (at[0] + c * v * l, at[1] + .6, at[2] - s * v * l)], .004, "stahl", n=5, weich=False)


def werkzeugwand(at, b, h, seite, rs):
    """Lochwand mit Schlüsseln und Zangen. seite: 1 = hängt an der linken Wand (Blick nach +x), -1 rechts"""
    x, y, z = at; kasten((.02, h, b), at, "lochwand"); f = seite * .022
    for i in range(11): # Gabelschlüssel, der Größe nach
        l = .13 + .017 * i; zz = z - b / 2 + .10 + i * .062; kasten((.006, l, .013), (x + f, y + h / 2 - .06 - l / 2, zz), "chrom"); zyl(.013 + .0006 * i, .007, (x + f, y + h / 2 - .06, zz), "chrom", achse="x", n=8); zyl(.013 + .0006 * i, .007, (x + f, y + h / 2 - .06 - l, zz), "chrom", achse="x", n=8)
    for i in range(6): zz = z - b / 2 + .12 + i * .085; g = ["griff_rot", "griff_blau", "griff_gelb"][i % 3]; zyl(.013, .10, (x + f, y - .12, zz), g, n=10); zyl(.0035, .13, (x + f, y - .235, zz), "chrom", n=6)
    for i in range(3): # Hämmer
        zz = z + .16 + i * .11; kasten((.02, .27, .024), (x + f, y - .20, zz), "holz"); kasten((.03, .032, .10), (x + f, y - .055, zz), "stahl_dunkel")
    for i in range(2): zz = z + b / 2 - .10 - i * .13; [rohr([(x + f, y + .02, zz), (x + f, y - .06, zz + s * .02), (x + f, y - .17, zz + s * .035)], .007, "griff_rot", n=6) for s in (-1, 1)]; kasten((.012, .05, .022), (x + f, y + .04, zz), "stahl_dunkel")


def kiste(at, gr, st, rs, ry=0): kasten(gr, at, st, ry=ry, fase=.006); kasten((gr[0] + .012, .03, gr[2] + .012), (at[0], at[1] + gr[1] / 2 - .02, at[2]), st, ry=ry)


def grundstoffe():
    s = stoff; s("beton", (.62, .62, .63), "concrete_floor_02", 2.4, .42); s("ziegel", (.88, .88, .86), "t_ziegel", 1.25, .8); s("ziegel_blau", (.075, .10, .155), "t_ziegel", 1.25, .55); s("putz", (.52, .52, .51), "t_schmutz", 2., .9); s("holz", (1, 1, 1), "t_holz", .9, .55); s("holz_hell", (1.7, 1.55, 1.3), "t_holz", .7, .6); s("riffel", (1, 1, 1), "t_riffel", .5, .4, .8)
    s("stahl", (.42, .43, .45), "t_schmutz", .7, .38, .9); s("stahl_dunkel", (.10, .105, .115), "t_schmutz", .6, .42, .8); s("chrom", (.72, .73, .75), None, 1, .18, 1.); s("alu", (.62, .63, .65), "t_schmutz", .5, .34, .9); s("gummi", (.022, .022, .024), "t_schmutz", .5, .82); s("felge", (.16, .165, .18), "t_schmutz", .4, .35, .7); s("schwarz", (.028, .03, .034), "t_schmutz", .6, .55); s("weisslack", (.72, .72, .70), "t_schmutz", .8, .45)
    s("blau", (.035, .05, .085), "t_schmutz", .9, .35); s("rot", (.62, .06, .03), "t_schmutz", .7, .38); s("gelb", (.75, .48, .05), "t_schmutz", .7, .45); s("gruen", (.05, .16, .09), "t_schmutz", .7, .5); s("pappe", (.42, .29, .17), "t_schmutz", .4, .9); s("stoff_braun", (.16, .085, .05), "t_schmutz", .3, .95); s("lochwand", (.12, .15, .20), "t_schmutz", .5, .6); s("griff_rot", (.55, .04, .03), None, 1, .4); s("griff_blau", (.03, .10, .40), None, 1, .4); s("griff_gelb", (.80, .50, .04), None, 1, .4)
    s("roehre_an", (.93, .97, 1.), None, 1, .5, glueh=22.); s("roehre_aus", (.5, .52, .53), None, 1, .3); s("glas_nacht", (.014, .022, .040), None, 1, .06, 0, .22, klar=1.); s("schirm", (.10, .42, .62), None, 1, .3, glueh=2.2); s("birne", (1., .78, .48), None, 1, .5, glueh=60.); s("lampe_rot", (1., .08, .03), None, 1, .4, glueh=6.); s("lampe_gruen", (.1, 1., .25), None, 1, .4, glueh=4.); s("oel", (.012, .011, .010), None, 1, .12)


# ------------------------------------------------------------ Die Werkstatt von Adler Motorsport, nachts
def werkstatt():
    rs = np.random.RandomState(11); X, Z, H = 4.6, 4.2, 3.5
    kasten((2 * X, .1, 2 * Z), (0, -.05, 0), "beton", fase=0)
    for s in (-1, 1): kasten((.2, 1.25, 2 * Z), (s * (X + .1), .625, 0), "ziegel_blau", fase=0); kasten((.2, H - 1.25, 2 * Z), (s * (X + .1), 1.25 + (H - 1.25) / 2, 0), "ziegel", fase=0); kasten((.03, .05, 2 * Z), (s * (X - .012), 1.265, 0), "rot")
    kasten((2 * X, 1.25, .2), (0, .625, Z + .1), "ziegel_blau", fase=0); kasten((2 * X, H - 1.25, .2), (0, 1.25 + (H - 1.25) / 2, Z + .1), "ziegel", fase=0); kasten((2 * X, .05, .03), (0, 1.265, Z - .012), "rot")
    kasten((2 * X, .1, 2 * Z), (0, H + .05, 0), "putz", fase=0)
    for z in np.linspace(-Z + .7, Z - .7, 4): # Stahlträger
        kasten((2 * X, .012, .16), (0, H - .02, z), "stahl_dunkel", fase=0); kasten((2 * X, .22, .012), (0, H - .13, z), "stahl_dunkel", fase=0); kasten((2 * X, .012, .16), (0, H - .24, z), "stahl_dunkel", fase=0)
    # Rolltor vorn
    tb = 3.4; [kasten(((X - tb / 2), H, .2), (s * (tb / 2 + (X - tb / 2) / 2), H / 2, -Z - .1), "ziegel", fase=0) for s in (-1, 1)]; kasten((tb, .62, .2), (0, H - .31, -Z - .1), "ziegel", fase=0)
    for i in range(24): zyl(.062, tb, (0, .06 + i * .12, -Z - .02), "alu", achse="x", n=8, fase=0)
    for s in (-1, 1): kasten((.10, 2.95, .10), (s * (tb / 2 + .03), 1.47, -Z + .05), "stahl_dunkel")
    kasten((tb, .10, .08), (0, .05, -Z + .05), "gummi"); kasten((.24, .035, .05), (0, .92, -Z + .085), "stahl"); zyl(.17, tb + .2, (0, 2.98, -Z + .16), "stahl_dunkel", achse="x", n=20)
    # Fenster rechts mit Regennacht
    for z in (-1.9, .3): kasten((.05, 1.0, 1.5), (X - .01, 2.35, z), "weisslack"); kasten((.02, .90, 1.40), (X - .035, 2.35, z), "glas_nacht", fase=0); [kasten((.035, .90, .035), (X - .045, 2.35, z + d), "weisslack") for d in (-.35, 0, .35)]; kasten((.035, .035, 1.40), (X - .045, 2.35, z), "weisslack"); kasten((.16, .03, 1.6), (X - .08, 1.83, z), "holz")
    # Werkbank links
    kasten((.78, .06, 3.3), (-X + .42, .90, -.6), "holz", fase=.008)
    for z in (-2.15, -.6, .95): [kasten((.07, .87, .07), (-X + .42 + d, .435, z), "stahl_dunkel") for d in (-.32, .32)]
    kasten((.66, .03, 3.1), (-X + .42, .22, -.6), "holz"); kasten((.60, .56, .52), (-X + .42, .56, .55), "rot")
    for i in range(4): kasten((.02, .115, .47), (-X + .725, .355 + i * .135, .55), "rot"); kasten((.022, .014, .30), (-X + .742, .395 + i * .135, .55), "chrom")
    werkzeugwand((-X + .012, 1.62, -.6), 2.6, .95, 1, rs)
    kasten((.12, .10, .16), (-X + .68, .98, -2.0), "blau"); kasten((.06, .09, .15), (-X + .70, 1.06, -2.07), "stahl"); kasten((.06, .09, .15), (-X + .70, 1.06, -1.93), "stahl"); zyl(.009, .24, (-X + .84, 1.0, -2.0), "chrom", n=8) # Schraubstock
    for i, (st, z) in enumerate([("rot", .95), ("gelb", .82), ("blau", -.95)]): zyl(.045, .19, (-X + .20, 1.025, z), st, n=18); zyl(.030, .04, (-X + .20, 1.14, z), "schwarz", n=14)
    for i in range(5): drehform([(0, 0), (.038, 0), (.040, .07), (.036, .07), (.034, .01), (0, .01)], (-X + .17, .93, -1.35 + i * .10), ["alu", "weisslack"][i % 2], n=16)
    for i in range(16): zyl(.008 + .003 * rs.rand(), .014, (-X + .45 + rs.rand() * .25, .937, -1.55 + rs.rand() * .35), "chrom", n=6)
    kasten((.30, .012, .22), (-X + .52, .937, .05), "pappe", ry=.3); kasten((.21, .008, .297), (-X + .50, .946, -.35), "weisslack", ry=-.25)
    # Reifenregal rechts hinten
    for y in (.10, .95, 1.80): [zyl(.018, 2.5, (X - .20 - d, y, 2.75), "stahl", achse="z", n=8) for d in (0, .36)]
    for z in (1.5, 4.0): [zyl(.022, 2.45, (X - .20 - d, 1.22, z), "stahl", n=8) for d in (0, .36)]
    for y in (0, 1, 2):
        for i in range(6 - (y == 2) * 2): rad((X - .38, .44 + .85 * y, 1.76 + i * .385), ry=math.pi / 2, r=.335, b=.29)
    # Sofa, Kühlschrank, Spind an der Rückwand
    kasten((1.9, .20, .80), (-.9, .30, Z - .48), "stoff_braun", fase=.05); kasten((1.9, .52, .22), (-.9, .62, Z - .16), "stoff_braun", fase=.08)
    for s in (-1, 1): kasten((.20, .40, .82), (-.9 + s * .95, .42, Z - .48), "stoff_braun", fase=.07); kasten((.78, .16, .62), (-.9 + s * .41, .46, Z - .56), "stoff_braun", fase=.06)
    [zyl(.025, .20, (-.9 + a * .85, .10, Z - .48 + b * .32), "holz", n=10) for a in (-1, 1) for b in (-1, 1)]; kasten((.55, .07, .42), (-.35, .57, Z - .60), "gruen", ry=.4, rx=.15, fase=.03)
    kasten((.58, 1.25, .60), (1.15, .635, Z - .32), "weisslack", fase=.03); kasten((.56, .012, .02), (1.15, .92, Z - .632), "schwarz"); kasten((.02, .30, .03), (.93, 1.10, Z - .645), "chrom"); schild("KEIN KAFFEE\nSEIT 1998", (1.20, .60, Z - .625), .26, (.1, .1, .1), ry=math.pi, grund=(.95, .88, .45), font="BarlowCondensed-SemiBold")
    kasten((.26, .30, .30), (1.12, 1.41, Z - .30), "schwarz"); kasten((.20, .03, .20), (1.12, 1.29, Z - .42), "stahl"); zyl(.055, .11, (1.12, 1.355, Z - .44), "stahl_dunkel", n=18); kasten((.012, .012, .006), (1.22, 1.50, Z - .452), "lampe_rot")
    for i in range(3): kasten((.38, 1.85, .45), (2.0 + i * .39, .955, Z - .24), "blau", fase=.006); kasten((.02, .10, .02), (2.14 + i * .39, 1.05, Z - .475), "chrom"); [kasten((.20, .008, .006), (2.0 + i * .39, 1.62 + .03 * j, Z - .467), "schwarz") for j in range(4)]
    schild("SPATZ", (2.39, 1.42, Z - .47), .16, (.9, .9, .88), ry=math.pi, grund=(.02, .03, .05)); schild("VARGA", (2.0, 1.42, Z - .47), .16, (.9, .9, .88), ry=math.pi, grund=(.02, .03, .05))
    schild("ADLER MOTORSPORT", (-.9, 2.35, Z - .02), 2.6, (.92, .20, .08), ry=math.pi, grund=(.80, .79, .75))
    # Kleinkram
    zyl(.29, .88, (-X + .38, .44, 2.2), "blau", n=28); zyl(.29, .88, (-X + .42, .44, 2.85), "gelb", n=28); [drehform([(.291, y - .012), (.300, y), (.291, y + .012)], (-X + .38 + .04 * k, 0, 2.2 + .65 * k), "stahl_dunkel", n=28) for y in (.30, .60) for k in (0, 1)]
    kiste((-X + .42, 1.03, 2.2), (.36, .26, .30), "pappe", rs, .2); kiste((3.35, .16, -3.7), (.50, .32, .40), "pappe", rs, .1); kiste((3.38, .43, -3.72), (.38, .22, .34), "pappe", rs, -.2); kiste((3.95, .20, -3.75), (.45, .40, .36), "gruen", rs)
    rohr([(2.1, .012, 1.9), (2.6, .012, 1.2), (3.3, .012, 1.5), (3.6, .012, .6), (3.2, .012, -.3), (2.4, .012, -.2), (2.0, .012, -1.0), (2.05, .02, -1.55)], .011, "gelb", n=7); rohr([(-2.2, .010, 2.6), (-1.6, .010, 2.3), (-1.5, .010, 1.5), (-2.4, .010, 1.2), (-3.2, .010, 1.7), (-3.9, .02, 1.2)], .009, "rot", n=7)
    for p, r in [((.45, .0015, -1.55), .13), ((-1.9, .0015, .9), .10)]: # Ölflecken
        bm = bmesh.new(); ph = rs.rand(4) * 6; mitte = bm.verts.new(B(p)); K = [bm.verts.new(B((p[0] + math.cos(a) * q, p[1] - .001, p[2] + math.sin(a) * q * .7))) for a in np.linspace(0, 2 * math.pi, 40, endpoint=False) for q in [r * (1 + .25 * math.sin(2 * a + ph[0]) + .16 * math.sin(5 * a + ph[1]) + .07 * math.sin(9 * a + ph[2]))]]
        for i in range(40): bm.faces.new((mitte, K[(i + 1) % 40], K[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bm.faces[:][0].normal.z < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
        objekt(bm, "oel")
    kiste((1.35, .30, -2.85), (.80, .60, .46), "holz_hell", rs, .12); kasten((.70, .012, .40), (1.35, .612, -2.85), "pappe", ry=.12)
    kasten((.46, .72, .40), (-1.95, .40, -2.35), "rot", ry=.5, fase=.01); [kasten((.40, .10, .012), (-1.95 + .205 * math.sin(.5), .20 + i * .13, -2.35 + .205 * math.cos(.5)), "rot", ry=.5) for i in range(5)] # Werkzeugwagen
    # Feuerlöscher, Uhr
    zyl(.075, .42, (X - .14, 1.0, 1.2), "rot", n=18); zyl(.03, .06, (X - .14, 1.24, 1.2), "schwarz", n=12); zyl(.15, .03, (-X + .02, 2.55, 1.5), "weisslack", achse="x", n=28); kasten((.006, .09, .010), (-X + .04, 2.585, 1.5), "schwarz", rx=0); kasten((.006, .010, .07), (-X + .04, 2.55, 1.465), "schwarz")
    # Arbeitsleuchte auf Stativ, Hauptlicht
    st = (1.95, 0, -1.75); [rohr([(st[0], .55, st[2]), (st[0] + math.cos(a) * .42, .012, st[2] + math.sin(a) * .42)], .010, "gelb", n=7, weich=False) for a in (.4, 2.5, 4.6)]; rohr([(st[0], .5, st[2]), (st[0], 1.86, st[2])], .012, "gelb", n=8, weich=False)
    kasten((.30, .20, .07), (1.93, 1.93, -1.73), "gelb", ry=.95, rx=-.35); kasten((.25, .15, .012), (1.90, 1.915, -1.705), "birne", ry=.95, rx=-.35, fase=0)
    roehre((-1.9, 2.95, -.6), 1.5, math.pi / 2); roehre((1.6, 2.95, .8), 1.5, math.pi / 2, an=False); roehre((-1.0, 2.95, 2.9), 1.5, 0)
    lampe((-1.9, 2.90, -.6), 95, (.90, .96, 1.), haupt=False, radius=.3); lampe((-1.0, 2.90, 2.9), 60, (.90, .96, 1.), radius=.3)
    lampe((1.80, 1.90, -1.62), 330, (1., .84, .62), ziel=(.1, .45, -.9), winkel=118, radius=.10, haupt=True)
    lampe((X - .5, 2.4, -1.0), 14, (.35, .5, 1.), radius=.5)
    # Das ausgeräumte Auto: Rohrrahmen, Räder ab, vorn offen. Nase nach -z
    auto()
    anker("spieler", (.75, 0, -2.55), 0); anker("elias", (-1.32, 0, -2.05), 0); anker("bank", (-3.7, .93, -.6)); anker("schalter", (1.55, 1.2, -4.1))


def auto(y0=.42, kaputt=False):
    """Rohrrahmen der Gurke. y0 = Höhe der Bodenrohre, kaputt = auf Rädern, verkleidet und gegen die Wand gefahren"""
    r = .021; g = "blau"; T = lambda *p, d=r, st=g: rohr(list(p), d, st, n=9, weich=False)
    for s in (-1, 1):
        x = s * .62; T((x, y0, -1.95), (x, y0, 1.7)); T((x * .82, y0 + .34, -1.85), (x, y0 + .40, -.75)); T((x, y0 + .40, -.75), (x * .98, y0 + .42, .55)); T((x, y0, -.75), (x, y0 + .40, -.75)); T((x, y0 + .40, -.75), (x * .80, y0 + 1.0, -.18)); T((x * .80, y0 + 1.0, -.18), (x * .80, y0 + 1.02, .55)); T((x * .80, y0 + 1.02, .55), (x, y0, .62)); T((x * .80, y0 + 1.02, .55), (x * .85, y0 + .32, 1.65)); T((x, y0, 1.7), (x * .85, y0 + .32, 1.65)); T((x, y0, -.75), (x, y0 + .42, .55), d=.016); T((x, y0 + .40, -.75), (x, y0, .62), d=.016)
        T((x * .82, y0 + .34, -1.85), (x, y0, -1.95)); T((x, y0, -.75), (x * .82, y0 + .34, -1.85), d=.016)
        for z in (-1.35, 1.35): # Achsen: Querlenker, Radträger, Scheibe, Sattel, Feder
            for dy in (.02, .22): T((s * .60, y0 + dy, z - .18), (s * .80, y0 + dy - .03, z), d=.012, st="stahl"); T((s * .60, y0 + dy, z + .18), (s * .80, y0 + dy - .03, z), d=.012, st="stahl")
            kasten((.05, .30, .10), (s * .82, y0 + .09, z), "alu", fase=.012); zyl(.165, .026, (s * .885, y0 + .09, z), "stahl", achse="x", n=36); zyl(.075, .06, (s * .895, y0 + .09, z), "stahl_dunkel", achse="x", n=20); kasten((.075, .11, .15), (s * .885, y0 + .20, z + .10), "rot", rx=.5, fase=.014)
            [zyl(.0085, .05, (s * .94, y0 + .09 + .045 * math.sin(a), z + .045 * math.cos(a)), "chrom", achse="x", n=6) for a in np.linspace(0, 2 * math.pi, 5, endpoint=False)]
            zyl(.022, .36, (s * .66, y0 + .24, z), "chrom", n=12, rz=-s * .35); [drehform([(.042, k * .033), (.049, k * .033 + .006), (.042, k * .033 + .012), (.036, k * .033 + .006), (.042, k * .033)], (s * (.61 + k * .011), y0 + .12, z), "gelb", n=20, rz=-s * .35) for k in range(8)]
        for z in () if kaputt else (-.62, .72): kasten((.14, .03, .14), (s * .60, .015, z), "stahl_dunkel"); [T((s * .60 + a * .06, .03, z + b * .06), (s * .60, .33, z), d=.008, st="rot") for a in (-1, 1) for b in (-1, 1)]; zyl(.018, .16, (s * .60, .34, z), "chrom", n=10) # Böcke
    for z, y in ((-1.95, y0), (-1.85, y0 + .34), (-.75, y0 + .40), (-.75, y0), (.62, y0), (1.7, y0), (1.65, y0 + .32), (-.18, y0 + 1.0), (.55, y0 + 1.02)): f = {(-1.85, y0 + .34): .82, (1.65, y0 + .32): .85, (-.18, y0 + 1.0): .8, (.55, y0 + 1.02): .8}.get((z, y), 1.); T((-.62 * f, y, z), (.62 * f, y, z))
    T((-.496, y0 + 1.02, .55), (.62, y0, .62), d=.016); T((.496, y0 + 1.02, .55), (-.62, y0, .62), d=.016)
    kasten((1.18, .012, 2.35), (0, y0 - .02, .50), "alu", fase=0); kasten((1.16, .52, .012), (0, y0 + .20, -.70), "alu", fase=0) # Boden, Spritzwand
    # Sitz, Lenkrad, Pedalwand
    kasten((.42, .07, .46), (-.27, y0 + .03, .22), "schwarz", fase=.03); kasten((.44, .68, .10), (-.27, y0 + .42, .46), "schwarz", rx=-.22, fase=.04); [kasten((.06, .30, .20), (-.27 + s * .22, y0 + .40, .40), "schwarz", rx=-.22, fase=.025) for s in (-1, 1)]; [kasten((.05, .56, .008), (-.27 + s * .08, y0 + .42, .395), "rot", rx=-.22) for s in (-1, 1)]
    zyl(.022, .05, (-.27, y0 + .425, -.23), "alu", n=16, rx=1.22); T((-.27, y0 + .43, -.22), (-.27, y0 + .22, -.70), d=.013, st="stahl")
    kasten((1.0, .17, .10), (0, y0 + .42, -.58), "schwarz", fase=.02); kasten((.24, .12, .015), (-.27, y0 + .47, -.525), "schirm", rx=-.3)
    # Motor vorn hinter der Achse
    kasten((.40, .30, .52), (0, y0 + .10, -1.12), "stahl_dunkel", fase=.02); [kasten((.17, .15, .50), (s * .15, y0 + .28, -1.12), "alu", rz=-s * .55, fase=.02) for s in (-1, 1)]; [kasten((.12, .035, .46), (s * .205, y0 + .355, -1.12), "rot", rz=-s * .55, fase=.012) for s in (-1, 1)]
    kasten((.20, .10, .44), (0, y0 + .37, -1.12), "schwarz", fase=.03); [zyl(.032, .10, (s * .06, y0 + .45, -1.28 + i * .11), "alu", n=14, r2=.042) for s in (-1, 1) for i in range(4)]
    for s in (-1, 1): [rohr([(s * .27, y0 + .24, -1.30 + i * .12), (s * .36, y0 + .20, -1.29 + i * .11), (s * .40, y0 + .08, -1.18 + i * .06), (s * .38, y0 + .02, -.95)], .017, "kruemmer", n=9) for i in range(4)]
    zyl(.085, .02, (0, y0 + .06, -1.40), "stahl", achse="z", n=24); zyl(.05, .02, (.13, y0 + .17, -1.40), "stahl", achse="z", n=20); zyl(.045, .02, (-.13, y0 + .19, -1.40), "stahl", achse="z", n=20); rohr([(-.18, y0 + .20, -1.412), (0, y0 + .15, -1.412), (.18, y0 + .18, -1.412), (.12, y0 - .02, -1.412), (-.05, y0 - .025, -1.412), (-.18, y0 + .20, -1.412)], .008, "gummi", n=6)
    rohr([(.16, y0 + .32, -1.36), (.24, y0 + .36, -1.50), (.27, y0 + .33, -1.62)], .021, "gummi", n=12); rohr([(-.10, y0 + .02, -1.38), (-.22, y0 + .02, -1.50), (-.27, y0 + .06, -1.62)], .021, "gummi", n=12) # Kühlerschläuche warten
    zyl(.10, .20, (.42, y0 + .28, -.90), "weisslack", n=18); zyl(.035, .03, (.42, y0 + .39, -.90), "schwarz", n=14); kasten((.17, .17, .22), (-.42, y0 + .27, -.92), "schwarz"); rohr([(-.40, y0 + .37, -.88), (-.25, y0 + .46, -.95), (0, y0 + .50, -.80), (.2, y0 + .44, -.72)], .008, "rot", n=6)
    [kasten((.03, .30, .03), (s * .36, y0 + .17, -1.72), "stahl_dunkel") for s in (-1, 1)]; [kasten((.07, .012, .05), (s * .36, y0 + y, -1.75), "stahl_dunkel") for s in (-1, 1) for y in (.04, .30)] # Kühlerhalter
    if kaputt: karosse(y0)
    # Dach und hinterer Kotflügel hängen noch dran
    flaeche([[(x * (.50 + .02 * i), y0 + 1.035 + .015 * math.cos(x * 1.4) + .02 * math.sin(i * .9), -.18 + i * .185) for x in np.linspace(-1, 1, 9)] for i in range(5)], "lack_marin", .003)
    for s in (-1, 1): flaeche([[(s * (.70 + .22 * math.sin(math.pi * min(1, k / 6)) ** .6), y0 + .10 + .50 * math.sin(math.pi * i / 12) ** .7, 1.35 - .52 * math.cos(math.pi * i / 12) + 0 * k) if k else (s * .62, y0 + .12 + .52 * math.sin(math.pi * i / 12) ** .7, 1.35 - .50 * math.cos(math.pi * i / 12)) for k in range(0, 6)] for i in range(13)], "lack_marin" if s < 0 or kaputt else "lack_rot", .003)
    kasten((1.5, .02, .28), (0, y0 + .98, 1.78), "schwarz", rx=.12, fase=.006); [T((s * .3, y0 + .32, 1.66), (s * .3, y0 + .97, 1.78), d=.012, st="stahl_dunkel") for s in (-1, 1)]; [kasten((.012, .16, .32), (s * .755, y0 + .96, 1.78), "schwarz") for s in (-1, 1)]
    for i, (x, z, w) in [] if kaputt else enumerate([(-2.35, 1.95, 0), (-2.62, 2.35, .5)]): rad((x, .15 + .0 * i, z), achse="y", ry=w)
    if not kaputt: rad((2.35, .345, -3.55), ry=.35, b=.29); rad((-2.35, .445, 1.95), achse="y")
    anker("kuehler", (0, y0 + .17, -1.79)); [anker(f"schraube{i}", (s * .36, y0 + y, -1.80)) for i, (s, y) in enumerate([(-1, .30), (1, .30), (1, .04), (-1, .04)])]; anker("motor", (0, y0 + .3, -1.35)); anker("sattel", (-.885, y0 + .2, -1.25)); anker("lenkrad", (-.27, y0 + .43, -.22)); anker("armatur", (.12, y0 + .50, -.53)); anker("pedal", (.0, y0 + .20, -.72))


def karosse(y0):
    """Blech der Gurke nach dem Einschlag: rechts vorn zerdrückt, Haube gefaltet"""
    rs = np.random.RandomState(21); ph = rs.rand(8) * 6
    zer = lambda x, z: .5 * math.sin(9 * x + ph[0] + 5 * z) + .3 * math.sin(17 * z + ph[1] + 6 * x) + .2 * math.sin(31 * x + ph[2] - 13 * z)
    for s in (-1, 1): # Türen und Schweller
        x = lambda k, z: s * (.655 + .105 * max(0, math.sin(math.pi * (k + .6) / 7.2)) ** .7 - (.035 * max(0, zer(k * .1, z)) if s > 0 else 0))
        for k0, k1, st in ((0, 6, "lack_hell"),) if s > 0 else ((0, 1, "lack_marin"), (1, 3, "lack_rot"), (3, 6, "lack_marin")): flaeche([[(x(k, z), y0 - .07 + .085 * k, z) for k in range(k0, k1 + 1)] for z in np.linspace(-.76, .66, 12)], st, .003)
        kasten((.05, .07, 1.44), (s * .66, y0 - .08, -.05), "schwarz", fase=.015)
        # Seitenteil bis zum hinteren Radlauf, vorderer Kotflügel
        flaeche([[(s * (.735 - .05 * k / 3), y0 + .30 + .10 * k, z) for k in range(4)] for z in np.linspace(.66, 1.95, 8)], "lack_marin", .003)
        q = 1. if s > 0 else .10; flaeche([[(s * ((.70 if k else .62) + .20 * math.sin(math.pi * min(1, k / 6)) ** .6 - q * .10 * (1 + zer(k * .2, i * .3))), y0 + .10 + (.50 if k else .52) * math.sin(math.pi * i / 14) ** .7 + q * .09 * zer(i * .3, k * .2), -1.35 - .52 * math.cos(math.pi * i / 14) * (1 - .30 * q) + q * .16) for k in range(0, 6)] for i in range(15)], "lack_marin" if s > 0 else "lack_rot", .003)
    def haube(x, z):
        v = (-.74 - z) / 1.15; stau = 1 + .5 * max(0, x); return (x, y0 + .475 - .17 * v ** 2 + .27 * stau * math.exp(-((z + 1.16 - .16 * x) / .17) ** 2) - .07 * math.exp(-((z + .92) / .10) ** 2) + .045 * v * zer(x, z), z + .10 * v * stau)
    for a, b, st in ((-.66, -.22, "lack_marin"), (-.22, .22, "lack_marin"), (.22, .66, "lack_marin")): flaeche([[haube(x, z) for x in np.linspace(a, b, 8)] for z in np.linspace(-.74, -1.89, 30)], st, .003)
    kasten((.92, .16, .05), (-.24, y0 + .02, -1.86), "schwarz", ry=-.22, rz=.16, fase=.02); schild("ADLER", (-.775, y0 + .275, -.05), .52, (.90, .90, .88), ry=-math.pi / 2, grund=(.10, .20, .42)); schild("FAHRSCHULE", (.775, y0 + .20, -.05), .60, (.10, .20, .42), ry=math.pi / 2, grund=(.86, .86, .84), font="BarlowCondensed-SemiBold"); schild("ADLER MOTORSPORT", (0, y0 + .40, 1.973), .80, (.90, .90, .88), grund=(.10, .20, .42)); schild("SPATZ", (-.545, y0 + .985, .20), .20, (.05, .06, .09), ry=-math.pi / 2, grund=(.80, .80, .77), font="BarlowCondensed-SemiBold")
    flaeche([[(x, y0 + .60 + .03 * math.cos(x * 2), z) for x in np.linspace(-.66, .66, 7)] for z in np.linspace(.98, 1.92, 5)], "lack_marin", .003); kasten((1.36, .30, .04), (0, y0 + .40, 1.95), "lack_marin", fase=.015); [kasten((.22, .07, .02), (s * .48, y0 + .46, 1.975), "griff_rot") for s in (-1, 1)]
    for s in (-1, 1): rad((s * .80, y0 + .09, 1.35), b=.25)
    rad((-.80, y0 + .09, -1.35), ry=.10, b=.25); rad((.74, y0 + .075, -1.20), ry=.62, b=.25)
    kasten((.16, .09, .012), (.02, y0 + .47, -.526), "stahl_dunkel", rx=-.3); schild("STROM", (.02, y0 + .500, -.508), .06, (.95, .30, .10), rx=-.3, grund=(.05, .05, .06), font="BarlowCondensed-SemiBold")


# ------------------------------------------------------------ Streckenrand im Nordwald, Nebel am Vormittag. Das Auto steckt in der Mauer
WINKEL = .30
def W(s, t, y=0.): return (.4 + s * math.cos(WINKEL) - t * math.sin(WINKEL), y, -1.93 + s * math.sin(WINKEL) + t * math.cos(WINKEL)) # s an der Mauer entlang, t zur Strecke hin


def wand():
    rs = np.random.RandomState(5); f = "fern"; stoff("kies", (.80, .76, .70), "gravel_floor_02", .9, .95, nor=1.6); stoff("gras", (.62, .66, .58), "leafy_grass", 2.6, .95); stoff("asphalt", (.42, .43, .45), "asphalt_track", 3., .55); stoff("waldboden", (.34, .30, .24), "leafy_grass", 3., .98); stoff("mauer", (.80, .80, .79), "concrete_floor_02", 1.9, .8); stoff("mauer_rot", (.52, .10, .07), "concrete_floor_02", 1.9, .7); stoff("ruß", (.035, .034, .033), "t_schmutz", .5, .9)
    HIMMEL.update(farbe=[.80, .86, .92], staerke=.86, nebel=[.62, .67, .72], dichte=.017, sonne=[.35, .86, .30], kraft=.55)
    wellen = [(rs.rand(2) * 5 - 2.5, rs.rand() * 6) for _ in range(9)]
    def hoch(s, t): # Kies mit Wellen und den zwei Furchen, die das Auto gezogen hat
        rand = min(1, (8.4 - abs(s)) / 1., t / .4, (10.4 - t) / 1., abs(t - 6.2) / .4); x, _, z = W(s, t); h = .014 * sum(math.sin(k[0] * 1.7 * x + k[1] * 1.7 * z + p) for k, p in wellen) / 3
        if z > 1.2 and t < 6.4:
            v = (z - 1.35); mitte = -.028 * v * v
            for r in (-.80, .80): d = abs(x - r - mitte); h += -.10 * math.exp(-(d / .14) ** 2) + .055 * math.exp(-((d - .24) / .09) ** 2)
        elif abs(x) < 1.1 and z < 1.6: h += .05 * math.exp(-((z + 1.62) / .16) ** 2) - .02 # vor den Rädern aufgeschoben
        return h * max(0, rand)
    for t0, t1, st, n in ((0, 6.2, "kies", 52), (6.2, 8.4, "gras", 10), (8.4, 10.4, "asphalt", 4)):
        flaeche([[W(s, t, hoch(s, t) if st != "asphalt" else 0) for s in np.linspace(-8.4, 8.4, 140 if st == "kies" else 30)] for t in np.linspace(t1, t0, n)], st)
        for a, b in ((-90, -8.4), (8.4, 90)): flaeche([[W(s, t) for s in np.linspace(a, b, 8)] for t in (t1, t0)], st, eigen=f)
    flaeche([[W(s, t) for s in np.linspace(-90, 90, 12)] for t in (22, 10.4)], "asphalt", eigen=f); flaeche([[W(s, t, .012) for s in np.linspace(-90, 90, 12)] for t in (8.72, 8.58)], "weisslack", eigen=f); flaeche([[W(s, t, .4 * max(0, (t - 26) / 14)) for s in np.linspace(-90, 90, 24)] for t in (80, 40, 26, 22)], "gras", eigen=f); flaeche([[W(s, t, .03 * max(0, -t - 2) + .02) for s in np.linspace(-90, 90, 24)] for t in (0, -2, -10, -40)], "waldboden", eigen=f)
    # Betonmauer aus Fertigteilen, Fangzaun dahinter
    for i in range(-22, 23):
        s = i * 4. + .9; e = None if abs(s) < 9 else f; y = .02 * rs.randn(); g = dict(ry=-WINKEL, eigen=e); kasten((3.96, .80, .28), W(s, -.16, .62), "mauer", fase=.02, **g); kasten((3.96, .26, .52), W(s, -.16, .11), "mauer", fase=.03, **g); kasten((3.97, .22, .285), W(s, -.16, .92), "mauer_rot" if i % 2 else "weisslack", fase=.02, **g)
        zyl(.045, 3.9, W(s + 2, -.50, 1.95), "stahl_dunkel", eigen=e, n=10); rohr([W(s + 2, -.50, 3.88), W(s + 2, -.38, 4.15), W(s + 2, -.02, 4.42)], .04, "stahl_dunkel", eigen=e, n=8)
    for y in (1.3, 2.1, 3.0, 3.85): zyl(.009, 180, W(0, -.46, y), "stahl", achse="x", eigen=f, n=5, ry=-WINKEL, deckel=False)
    # Reifenstapel, die ersten hat es umgeworfen
    P = [(.21, -.10), (.27, -.125), (.32, -.10), (.335, 0), (.32, .10), (.27, .125), (.21, .10), (.20, 0), (.21, -.10)]; reifen = lambda at, st="gummi", e=None, **k: drehform(P[1:6] if e else P, at, st, n=10 if e else 20, eigen=e, **k)
    for seite, von in ((1, 2.7), (-1, 3.5)):
        for i in range(32):
            s = seite * (von + i * .69); e = None if abs(s) < 8.6 else f
            for k in range(4): reifen(W(s + .02 * rs.randn(), .40 + .02 * rs.randn(), .13 + .25 * k), "gummi" if (i // 3) % 2 else "reifen_weiss", e, ry=rs.rand())
    for s, t, y, rx, rz in ((2.05, .75, .16, .25, .1), (1.75, 1.45, .13, 0, .06), (2.75, 1.25, .33, 1.45, .2), (-2.75, .55, .13, .03, 0), (-3.0, 1.35, .30, 1.35, -.3)): reifen(W(s, t, y), "gummi", rx=rx, rz=rz, ry=rs.rand() * 3)
    # Das Auto setzt Godot hinein (scripts/story/buehne/auto.gd), hier wirft es nur seinen Schatten
    for g, at in (((1.80, .52, 3.95), (0, .47, .02)), ((1.30, .40, 1.70), (0, .95, .28)), ((1.55, .05, .30), (0, 1.05, 2.02))):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(at[0], -at[2], at[1])); bpy.context.object.scale = (g[0], g[2], g[1])
    for x, z in ((-.82, 1.23), (.82, 1.23), (-.82, -1.40), (.80, -1.20)): bpy.ops.mesh.primitive_cylinder_add(radius=.34, depth=.30, location=(x, -z, .33), rotation=(0, math.pi / 2, 0))
    for i in range(26): # Splitter
        x, _, z = W(rs.rand() * 3.6 - 2.2, .25 + rs.rand() ** 1.6 * 2.6); q = .02 + .06 * rs.rand(); a = rs.rand() * 6; flaeche([[(x, .03, z), (x + q * math.cos(a), .035 + .02 * rs.rand(), z + q * math.sin(a))], [(x + q * math.cos(a + 1.1), .03, z + q * math.sin(a + 1.1)), (x + q * .8 * math.cos(a + .6), .05 * rs.rand() + .02, z + q * .8 * math.sin(a + .6))]], ["lack_marin", "lack_rot", "schwarz"][i % 3], .003)
    k = (-2.58, 0, -.55); [kasten(g, (k[0] + dx, y, k[2] + dz), "holz_hell") for g, dx, y, dz in [((.66, .02, .44), 0, .03, 0), ((.66, .24, .02), 0, .15, -.22), ((.66, .24, .02), 0, .15, .22), ((.02, .24, .44), -.33, .15, 0), ((.02, .24, .44), .33, .15, 0)]]
    baeume = []
    for i in range(300):
        hinten = i % 4 != 0; s = rs.rand() * 100 - 50; t = -2.6 - rs.rand() ** 1.5 * 24 if hinten else 27 + rs.rand() ** 1.4 * 30; x, _, z = W(s, t)
        if all((x - b[0]) ** 2 + (z - b[1]) ** 2 > 2.2 ** 2 for b in baeume): baeume.append([round(x, 2), round(z, 2), round(rs.rand() * 6.28, 2), round(.85 + rs.rand() * .7, 2), int(rs.rand() < .16), round(rs.rand(), 2)])
    EXTRA["baeume"] = baeume; EXTRA["zaun"] = [list(W(-90, -.47, 1.0)), list(W(90, -.47, 1.0)), 2.9]
    gr = []
    for i in range(1500):
        s = rs.rand() * 22 - 11; t = 6.0 + 2.5 * rs.rand() if i % 3 else -.8 - rs.rand() * 2.5; x, _, z = W(s, t); gr.append([round(x, 2), round(z, 2), round(.10 + .16 * rs.rand(), 2)])
    EXTRA["gras"] = gr
    anker("auto", (0, -.02, -.12)); anker("dach", (-.45, 1.17, .25)); anker("kiste", (k[0], .06, k[2]))


# ------------------------------------------------------------ Lagerfeuer hinter den Boxen, nachts
SCHEIBE = ((0, .985, -.80), (0, 1.80, -.42)) # Frontscheibe des Transporters: Mitte unten, Mitte oben


def transporter():
    """Fahrerhaus nachts im Regen, drei Sitze. Was draußen vorbeizieht, macht die Szene in Godot"""
    HIMMEL.update(farbe=[.10, .14, .24], staerke=.05, nebel=[.010, .013, .020], dichte=.020, sonne=[0, .6, -.8], kraft=.10)
    stoff("plastik", (.050, .052, .056), "t_schmutz", .5, .75); stoff("plastik_hell", (.17, .17, .165), "t_schmutz", .7, .8); stoff("himmelstoff", (.36, .34, .31), "t_schmutz", .5, .95); stoff("sitzstoff", (.060, .070, .10), "t_schmutz", .25, .95); stoff("sitzstreifen", (.34, .09, .035), "t_schmutz", .25, .95); stoff("matte", (.02, .02, .021), "t_riffel", .4, .9); stoff("tacho", (.35, .85, .55), None, 1, .4, glueh=1.1); stoff("dachlampe", (1., .74, .42), None, 1, .4, glueh=3.5); stoff("papier", (.62, .60, .54), "t_schmutz", .5, .95)
    (_, yu, zu), (_, yo, zo) = SCHEIBE; H = 1.16
    kasten((2.4, .04, 2.0), (0, -.02, .05), "matte", fase=0); kasten((2.4, .60, .04), (0, .28, -.86), "plastik", fase=0)
    # Armaturenbrett: oben flach bis zur Scheibe, vorn schräg, Ablage und Mittelkonsole
    P = [(yu - .02, zu - .02), (yu - .015, -.62), (yu - .03, -.50), (yu - .09, -.445), (.74, -.40), (.62, -.43), (.50, -.52), (.30, -.66)]; flaeche([[(x, y + .018 * math.cos(min(1, abs(x + .72) / .34) * math.pi / 2) * (k in (1, 2, 3)), z) for k, (y, z) in enumerate(P)] for x in np.linspace(-1.16, 1.16, 40)], "plastik")
    kasten((.34, .10, .14), (-.72, .965, -.505), "plastik", fase=.03, rx=-.25); kasten((.27, .075, .006), (-.72, .952, -.428), "schwarz", rx=-.25, fase=.002); [drehform([(.028, 0), (.030, .003), (.027, .004)], (-.72 + s * .065, .953, -.424), "tacho", achse="z", n=28, rx=-.25) for s in (-1, 1)]; [kasten((.0022, .020, .001), (-.72 + s * .065, .961, -.4215), "lampe_rot", rx=-.25, rz=.5 * s, fase=0) for s in (-1, 1)]; [kasten((.010, .006, .001), (-.745 + i * .025, .928, -.4185), ("lampe_rot", "griff_gelb", "lampe_gruen")[i], rx=-.25, fase=0) for i in range(3)]
    kasten((.30, .20, .05), (0, .80, -.415), "schwarz", fase=.012, rx=-.10); kasten((.19, .052, .01), (0, .855, -.386), "plastik_hell", rx=-.10, fase=.002); kasten((.10, .022, .003), (0, .862, -.381), "tacho", rx=-.10, fase=0); [zyl(.017, .022, (x, .775, -.378), "plastik_hell", achse="z", n=20) for x in (-.09, 0, .09)]
    for x in (-1.0, -.42, .42, 1.0): kasten((.15, .075, .012), (x, .845, -.418), "schwarz", rx=-.12, fase=.004); [kasten((.14, .006, .014), (x, .822 + i * .015, -.410), "plastik_hell", rx=.4, fase=0) for i in range(4)]
    kasten((.46, .20, .01), (.72, .70, -.404), "plastik_hell", rx=.22, fase=.004); kasten((.10, .018, .012), (.72, .755, -.392), "schwarz", rx=.22, fase=.004); schild("KEIN KAFFEE\nAUF DEM SITZ", (.72, .665, -.397), .15, (.10, .10, .12), rx=.22, grund=(.86, .82, .66), font="BarlowCondensed-SemiBold")
    # Säulen, Dach, Rahmen der Scheibe, Rückwand mit Koje
    for s in (-1, 1):
        rohr([(s * 1.13, yu - .06, zu + .02), (s * 1.10, 1.42, -.60), (s * 1.06, yo + .02, zo + .02)], .045, "plastik_hell", n=12); kasten((.05, 1.02, 1.95), (s * 1.19, .50, .06), "plastik", fase=0); kasten((.045, .10, 1.45), (s * 1.165, 1.01, .24), "plastik_hell", fase=.02); kasten((.05, .10, 1.45), (s * 1.12, 1.79, .24), "plastik_hell", fase=.03); kasten((.06, .85, .10), (s * 1.15, 1.42, .72), "plastik_hell", fase=.02); kasten((.05, .85, .45), (s * 1.18, 1.42, 1.0), "plastik_hell", fase=0)
        kasten((.05, .055, .42), (s * 1.12, .80, .05), "plastik_hell", fase=.02); kasten((.02, .30, .60), (s * 1.155, .45, .05), "plastik_hell", fase=.01); rohr([(s * 1.14, .92, -.22), (s * 1.10, .93, -.20), (s * 1.10, .93, -.10), (s * 1.14, .92, -.08)], .009, "chrom", n=8)
        kasten((.02, .30, .20), (s * 1.42, 1.42, -.62), "schwarz", fase=.01, ry=s * .3); kasten((.004, .26, .17), (s * 1.408, 1.42, -.606), "glas_nacht", fase=0, ry=s * .3); rohr([(s * 1.20, 1.56, -.62), (s * 1.32, 1.60, -.64), (s * 1.42, 1.56, -.63)], .012, "schwarz", n=8)
        kasten((.38, .02, .15), (s * .60, yo - .015, zo + .13), "himmelstoff", rx=.12, fase=.008)
    kasten((2.3, .05, .10), (0, yo + .02, zo + .02), "plastik_hell", fase=.02); flaeche([[(x, yo + .035 + .03 * math.cos(x * 1.3) , z) for x in np.linspace(-1.16, 1.16, 12)] for z in np.linspace(zo, 1.05, 10)], "himmelstoff"); kasten((2.4, 1.95, .04), (0, .96, 1.05), "himmelstoff", fase=0); kasten((.10, .055, .16), (0, yo + .035, .12), "plastik_hell", fase=.012); kasten((.08, .012, .12), (0, yo + .006, .12), "dachlampe", fase=.004)
    kasten((.24, .065, .022), (.0, 1.70, -.40), "schwarz", fase=.01, rx=.2); kasten((.225, .052, .003), (.0, 1.699, -.387), "glas_nacht", fase=0, rx=.2); rohr([(0, yo, zo + .03), (0, 1.735, -.41)], .008, "schwarz", n=8)
    # Sitze
    for x in (-.72, 0, .72):
        w = .23 if x else .20; kasten((2 * w, .14, .50), (x, .385, .20), "sitzstoff", fase=.045); kasten((2 * w - .16, .012, .44), (x, .455, .20), "sitzstreifen", fase=.004); kasten((2 * w, .66, .13), (x, .80, .52), "sitzstoff", rx=-.16, fase=.045); kasten((2 * w - .16, .56, .012), (x, .80, .452), "sitzstreifen", rx=-.16, fase=.004); kasten((.25, .17, .08), (x, 1.24, .60), "sitzstoff", rx=-.10, fase=.03); kasten((2 * w - .06, .30, .42), (x, .16, .22), "plastik", fase=.01)
    # Kram: Karte, Becher, Tannenbaum am Spiegel, Zettel
    flaeche([[(.16 + .30 * u, .985 + .006 * math.sin(u * 20) + .004 * math.cos(v * 9), -.74 + .15 * v) for u in np.linspace(0, 1, 14)] for v in np.linspace(0, 1, 4)], "papier", .001); drehform([(.030, 0), (.036, .085), (.033, .085), (.028, .004)], (-.27, .966, -.60), "papier"); rohr([(.02, 1.665, -.385), (.022, 1.60, -.383)], .0012, "papier", n=5); kasten((.055, .085, .002), (.022, 1.555, -.383), "gruen", fase=0)
    schild("WISCHER: 200 €", (-.30, .905, -.44), .17, (.70, .10, .05), rx=-.35, grund=(.90, .86, .45), font="BarlowCondensed-SemiBold"); schild("ADLER MOTORSPORT", (0, 1.40, 1.028), .9, (.90, .90, .88), ry=math.pi, grund=(.10, .20, .42))
    rohr([(-.72, .80, -.42), (-.72, .90, -.36)], .030, "schwarz", weich=False); rohr([(-.46, .28, -.30), (-.42, .55, -.20), (-.40, .72, -.18)], .010, "schwarz", n=8); drehform([(0, -.026), (.022, -.016), (.026, .004), (.016, .022), (0, .028)], (-.40, .74, -.18), "schwarz")
    lampe((0, yo - .03, .02), 12., (1., .76, .48), radius=.06, haupt=True); lampe((-.72, 1.02, -.36), 1.1, (.45, 1., .65), radius=.08); lampe((0, .87, -.30), .6, (.5, 1., .7), radius=.05); lampe((0, 1.30, -1.25), 9., (.62, .74, 1.), radius=.6)
    anker("spieler", (.72, H, .24)); anker("elias", (-.72, 0, .20)); anker("ruth", (0, 0, .20)); anker("griff_r", (.90, 1.29, -.38)); anker("griff_l", (-.98, 1.29, -.36)); anker("steuer", (-.72, .93, -.30)); anker("handy", (.05, 1.005, -.53))


def stein(at, r, st, rs, eigen=None):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r); q = rs.rand(3) * .5 + .75; ph = rs.rand(3) * 6
    for v in bm.verts: n = 1 + .16 * math.sin(v.co.x / r * 2.3 + ph[0]) + .13 * math.sin(v.co.y / r * 3.1 + ph[1]); v.co = Vector((v.co.x * q[0] * n, v.co.y * q[1] * n, v.co.z * q[2] * .8 * n))
    bm.transform(Matrix.Translation(B(at))); return objekt(bm, st, eigen=eigen, glatt=True)


def stamm(a, b, r, rs, eigen=None, rinde="rinde", n=18):
    """Liegender oder stehender Stamm mit Rinde und hellen Schnittflächen"""
    a, b = np.array(a, float), np.array(b, float); d = (b - a) / np.linalg.norm(b - a); u = np.cross(d, (0, 1, 0) if abs(d[1]) < .8 else (1, 0, 0)); u /= np.linalg.norm(u); w = np.cross(d, u); ph = rs.rand(4) * 6
    rr = lambda t, k: r * (1 + .05 * math.sin(3 * t + ph[0] + k * .5) + .035 * math.sin(7 * t + ph[1] - k) + .03 * math.sin(13 * t + ph[2] + 2 * k)); T_ = np.linspace(2 * math.pi, 0, n + 1)
    flaeche([[a + (b - a) * k / 7 + (u * math.cos(t) + w * math.sin(t)) * rr(t, k) for t in T_] for k in range(8)], rinde, eigen=eigen)
    for p, k, s in ((a, 0, -1), (b, 7, 1)): flaeche([[p + d * s * .001 + (u * math.cos(t) + w * math.sin(t)) * rr(t, k) * q for t in (T_ if s > 0 else T_[::-1])] for q in (1, .55, .02)], "schnitt", eigen=eigen)


def feuer():
    rs = np.random.RandomState(31); f = "fern"; stoff("erde", (.40, .33, .26), "gravel_floor_02", 1.3, .95, nor=1.4); stoff("gras", (.45, .50, .40), "leafy_grass", 2.4, .95); stoff("rinde", (.30, .21, .14), "t_schmutz", .16, .95, nor=3.); stoff("schnitt", (.62, .45, .27), "t_holz", .5, .8); stoff("kohle", (.022, .020, .019), "t_schmutz", .12, .95, nor=3.); stoff("glut", (1., .22, .03), "t_schmutz", .10, .9, glueh=2.4); stoff("stein", (.36, .35, .34), "concrete_floor_02", .6, .9); stoff("fenster", (1., .62, .27), None, 1, .4, glueh=1.3); stoff("plane_weiss", (.66, .66, .64), "t_schmutz", 2.2, .5); stoff("latte_rot", (.50, .08, .05), "t_holz", .5, .75); stoff("latte_weiss", (.70, .69, .65), "t_holz", .5, .75); stoff("ferne", (1., .66, .34), None, 1, .5, glueh=9.)
    HIMMEL.update(farbe=[.16, .22, .42], staerke=.055, nebel=[.010, .014, .026], dichte=.012, sonne=[-.5, .75, -.45], kraft=.06)
    h = lambda x, z: (.012 * math.sin(3.1 * x + 1) * math.sin(2.7 * z) + .008 * math.sin(7 * x + 5 * z)) * min(1, max(0, (6 - max(abs(x), abs(z))) / 1.5)) - .05 * max(0, 1 - math.hypot(x, z) / .45)
    flaeche([[(x, h(x, z), z) for x in np.linspace(-6.5, 6.5, 66)] for z in np.linspace(6.5, -6.5, 66)], "erde")
    for a, b, c, d in ((-70, 70, 70, 6.5), (-70, 70, -6.5, -70), (-70, -6.5, 6.5, -6.5), (6.5, 70, 6.5, -6.5)): flaeche([[(x, 0, z) for x in np.linspace(a, b, 10)] for z in np.linspace(c, d, 5)], "gras", eigen=f)
    # Feuerstelle
    for i in range(13): a = i / 13 * 2 * math.pi; stein((.47 * math.cos(a), .035, .47 * math.sin(a)), .095 + .025 * rs.rand(), "stein", rs)
    for i in range(34): a, q = rs.rand() * 6.28, .33 * math.sqrt(rs.rand()); stein((q * math.cos(a), -.02 + .03 * rs.rand(), q * math.sin(a)), .028 + .022 * rs.rand(), "glut" if i % 3 else "kohle", rs)
    for i in range(6): a = i / 6 * 6.28 + .3 * rs.rand(); stamm((.36 * math.cos(a), .02, .36 * math.sin(a)), (-.05 * math.cos(a), .26 + .05 * rs.rand(), -.05 * math.sin(a)), .034 + .012 * rs.rand(), rs, rinde="kohle", n=10)
    for z in (.40, .72): # Astgabeln für den Stock
        rohr([(.0, -.05, z), (.005, .33, z)], .013, "rinde", n=8); [rohr([(.005, .32, z), (s * .035, .375, z), (s * .05, .45, z)], .009, "rinde", n=7) for s in (-1, 1)]
    # Sitze: Stamm des Spielers, Stamm von Elias, Klotz für Nora, Klopfklotz
    stamm((-.95, .20, 1.42), (.95, .21, 1.40), .21, rs); stamm((-1.45, .22, -.85), (-1.42, .22, .60), .22, rs); stamm((1.18, .0, -.55), (1.18, .34, -.55), .21, rs); stamm((-.66, 0, .92), (-.66, .40, .92), .15, rs)
    for i in range(9): stamm((1.75 + .02 * rs.randn(), .07 + .125 * (i // 4), .55 + .14 * (i % 4) + .07 * (i // 4)), (2.25 + .02 * rs.randn(), .07 + .125 * (i // 4), .50 + .14 * (i % 4) + .07 * (i // 4)), .058 + .008 * rs.rand(), rs, n=12)
    # Auflieger des Teams
    kasten((9.4, 2.75, 2.5), (-.4, 2.25, -5.3), "plane_weiss", fase=.03); kasten((9.42, .10, 2.52), (-.4, 1.26, -5.3), "lack_rot", fase=.01); kasten((9.4, .10, .10), (-.4, .82, -4.12), "stahl_dunkel"); schild("ADLER MOTORSPORT", (-.4, 2.55, -4.035), 5.2, (.90, .90, .88), grund=(.10, .20, .42)); kasten((9.43, .34, 2.53), (-.4, 1.02, -5.3), "lack_marin", fase=.01)
    for i in range(3): rad((2.3 + i * 1.12, .50, -4.42), ry=math.pi / 2, r=.50, b=.30); 
    for x in (-3.6, -3.2): kasten((.10, .82, .10), (x, .41, -4.35), "stahl_dunkel"); kasten((.24, .03, .24), (x, .015, -4.35), "stahl_dunkel")
    # Bürocontainer mit hellem Fenster und Lampe über der Tür
    kasten((2.5, 2.6, 5.2), (-6.4, 1.35, .6), "blau", fase=.02); [kasten((.05, 2.4, .05), (-5.13, 1.35, -1.9 + i * .28), "blau") for i in range(19) if not 4 <= i <= 9 and not 11 <= i <= 14]; kasten((.03, .95, 1.40), (-5.135, 1.60, .0), "fenster", fase=0); [kasten((.05, .04, 1.5), (-5.12, y, .0), "weisslack") for y in (1.10, 2.10)]; [kasten((.05, 1.0, .04), (-5.12, 1.6, z), "weisslack") for z in (-.72, 0, .72)]; kasten((.05, 2.0, .92), (-5.13, 1.05, 1.62), "weisslack"); kasten((.10, .07, .20), (-5.08, 2.28, 1.62), "birne")
    # Zaun rechts, zwei Latten fehlen
    for i in range(34):
        z = 5.4 - i * .32
        if i in (13, 14): continue
        kasten((.025, 1.25 + .02 * rs.randn(), .20), (4.9, .70, z), "latte_rot" if i % 2 else "latte_weiss", rx=.02 * rs.randn(), fase=.003)
    for y in (.35, 1.05): kasten((.05, .08, 11.2), (4.94, y, -.05), "holz")
    # Lichterkette vom Auflieger zum Mast
    zyl(.03, 3.3, (3.9, 1.65, 2.4), "stahl_dunkel", n=10); k = [np.array((-3.8, 3.4, -4.02)) * (1 - t) + np.array((3.9, 3.25, 2.4)) * t - np.array((0, 1.5 * t * (1 - t), 0)) for t in np.linspace(0, 1, 17)]; rohr(k, .006, "schwarz", n=5)
    for p in k[1:-1]: zyl(.012, .05, (p[0], p[1] - .03, p[2]), "schwarz", n=8); stein((p[0], p[1] - .085, p[2]), .034, "birne", rs)
    # Kleinkram
    kasten((.42, .24, .30), (-.05, .13, 2.15), "rot", ry=.3, fase=.01); kiste((2.0, .15, -1.55), (.44, .28, .32), "holz_hell", rs, .4); [zyl(.030, .22, (1.88 + .12 * i, .33, -1.5 - .05 * i), "gruen", n=14) for i in range(3)]; [rad((3.1 + .02 * i, .15 + .30 * i, -2.6), achse="y", ry=i) for i in range(3)]
    for x, z, ry in ((-2.9, -2.4, .7), (-2.1, -2.9, .2)): kasten((.50, .03, .44), (x, .44, z), "blau", ry=ry); kasten((.50, .42, .03), (x - .21 * math.sin(ry), .70, z - .21 * math.cos(ry)), "blau", ry=ry, rx=.12); [rohr([(x + math.cos(ry) * s * .24, .0, z - math.sin(ry) * s * .24), (x + math.cos(ry) * s * .24 + .02, .45, z - math.sin(ry) * s * .24)], .011, "stahl", n=6, weich=False) for s in (-1, 1)]
    for i in range(46): x = -60 + rs.rand() * 120; stein((x, 1.5 + rs.rand() ** 2 * 9, -58 - rs.rand() * 6), .10 + .10 * rs.rand(), "ferne", rs, eigen=f) # Lichter der Stadt
    baeume = []
    for i in range(170):
        a, q = rs.rand() * 6.28, 13 + 34 * rs.rand(); x, z = q * math.cos(a), q * math.sin(a)
        if (z > -9 or abs(x) > 16) and all((x - b[0]) ** 2 + (z - b[1]) ** 2 > 2.4 ** 2 for b in baeume): baeume.append([round(x, 2), round(z, 2), round(rs.rand() * 6.28, 2), round(.8 + rs.rand() * .6, 2), int(rs.rand() < .3), round(rs.rand(), 2)])
    EXTRA["baeume"] = baeume
    lampe((0, .42, 0), 150, (1., .46, .15), radius=.16, haupt=True); lampe((-4.6, 2.2, 1.62), 16, (1., .80, .55), radius=.1); lampe((-4.7, 1.6, 0), 16, (1., .72, .40), radius=.5); [lampe(tuple(k[i] - np.array((0, .16, 0))), 7, (1., .76, .44), radius=.05) for i in (3, 8, 13)]
    anker("feuer", (0, .12, 0)); anker("gabel", (0, .395, 0)); anker("klotz", (-.66, .40, .92)); anker("latte", (.62, .03, .98)); anker("elias", (-1.42, 0, -.18)); anker("nora", (1.18, 0, -.55))


# ------------------------------------------------------------ Bewegliche Dinge (kein gebackenes Licht)
def dinge():
    e = "kuehler"; kasten((.66, .34, .045), (0, 0, 0), "schwarz", eigen=e); [kasten((.60, .006, .050), (0, -.15 + i * .025, 0), "stahl_dunkel", eigen=e, fase=0) for i in range(13)]; [kasten((.04, .36, .06), (s * .33, 0, 0), "alu", eigen=e, fase=.008) for s in (-1, 1)]; zyl(.022, .07, (.27, .12, .05), "alu", achse="z", eigen=e, n=14); zyl(.022, .07, (-.27, -.12, .05), "alu", achse="z", eigen=e, n=14); [kasten((.07, .03, .006), (s * .36, y, 0), "alu", eigen=e) for s in (-1, 1) for y in (-.13, .13)]; schild("ADLER", (0, 0, -.027), .16, (.9, .2, .08), eigen=e, ry=math.pi)
    e = "ratsche"; kasten((.020, .014, .20), (0, 0, .13), "chrom", eigen=e, fase=.004); zyl(.013, .11, (0, 0, .21), "schwarz", achse="z", eigen=e, n=14); zyl(.021, .022, (0, 0, 0), "chrom", eigen=e, n=20); zyl(.0125, .045, (0, -.03, 0), "chrom", eigen=e, n=14)
    e = "schraube"; zyl(.0095, .009, (0, .0045, 0), "chrom", eigen=e, n=6, fase=.001); zyl(.014, .002, (0, 0, 0), "stahl", eigen=e, n=16, fase=0); zyl(.005, .030, (0, -.015, 0), "stahl", eigen=e, n=10, fase=0)
    e = "handlampe"; zyl(.017, .15, (0, 0, .045), "schwarz", achse="z", eigen=e, n=18); zyl(.026, .045, (0, 0, -.045), "rot", achse="z", eigen=e, n=22, r2=.021); zyl(.022, .004, (0, 0, -.068), "birne", achse="z", eigen=e, n=20, fase=0); kasten((.010, .006, .022), (0, .019, .02), "rot", eigen=e)
    e = "pedal"; kasten((.030, .30, .014), (0, .15, 0), "alu", eigen=e); kasten((.085, .075, .012), (0, .31, 0), "riffel", eigen=e); zyl(.014, .07, (0, 0, 0), "stahl", achse="x", eigen=e, n=12)
    e = "becher"; drehform([(0, 0), (.034, 0), (.040, .092), (.037, .092), (.031, .008), (0, .008)], (0, 0, 0), "weisslack", eigen=e, n=24); drehform([(0, .070), (.0365, .070)], (0, 0, 0), "oel", eigen=e, n=24); rohr([(.037, .075, 0), (.062, .070, 0), (.064, .035, 0), (.036, .022, 0)], .0055, "weisslack", eigen=e, n=8)
    e = "lappen"; rs = np.random.RandomState(3); flaeche([[(x * .11, .010 + .012 * math.sin(x * 5 + y * 3) + .010 * math.cos(y * 6), y * .09) for x in np.linspace(-1, 1, 12)] for y in np.linspace(-1, 1, 10)], "lappen", .004, eigen=e)
    e = "zugschalter"; zyl(.0018, .42, (0, .21, 0), "schwarz", eigen=e, n=6, fase=0); zyl(.013, .045, (0, -.02, 0), "rot", eigen=e, n=14, r2=.007)
    e = "schluessel"; kasten((.016, .007, .17), (0, 0, 0), "chrom", eigen=e); zyl(.019, .010, (0, 0, -.09), "chrom", eigen=e, n=8); zyl(.019, .010, (0, 0, .09), "chrom", eigen=e, n=8)
    e = "schnur"; zyl(.0016, 1.86, (0, .93, 0), "schwarz", eigen=e, n=6, fase=0); zyl(.013, .045, (0, -.02, 0), "rot", eigen=e, n=14, r2=.007)
    e = "lenkrad" # liegt in der x-y-Ebene, Vorderseite +z
    rohr([(.155 * math.cos(a) * (1 if math.sin(a) > -.75 else 1.), max(-.118, .150 * math.sin(a)), 0) for a in np.linspace(0, 2 * math.pi, 49)], .0155, "wildleder", eigen=e, n=12, weich=False); [kasten((.13, .034, .010), (s * .085, .012, -.004), "stahl_dunkel", eigen=e) for s in (-1, 1)]; kasten((.034, .10, .010), (0, -.065, -.004), "stahl_dunkel", eigen=e); kasten((.115, .085, .022), (0, .012, 0), "schwarz", eigen=e, fase=.006); zyl(.030, .05, (0, .012, -.03), "alu", achse="z", eigen=e, n=20)
    [zyl(.0075, .012, (s * .088, .030 - i * .034, .004), c, achse="z", eigen=e, n=14) for (s, i, c) in [(-1, 0, "griff_rot"), (-1, 1, "griff_blau"), (1, 0, "griff_gelb"), (1, 1, "lampe_gruen")]]; kasten((.050, .012, .036), (0, .150, 0), "griff_gelb", eigen=e, fase=.004)
    e = "flasche"; drehform([(0, 0), (.032, 0), (.034, .006), (.034, .10), (.014, .125), (.014, .14), (0, .14)], (0, 0, 0), "klar", eigen=e, n=24); drehform([(0, .002), (.031, .003), (.031, .055), (0, .055)], (0, 0, 0), "bremsoel", eigen=e, n=24)
    e = "nippel"; zyl(.0065, .024, (0, .012, 0), "chrom", eigen=e, n=6); zyl(.004, .014, (0, .030, 0), "chrom", eigen=e, n=12)
    e = "ringschluessel"; drehform([(.0085, -.004), (.0145, -.004), (.0145, .004), (.0085, .004), (.0085, -.004)], (0, 0, 0), "chrom", eigen=e, n=20); kasten((.150, .006, .011), (.088, 0, 0), "chrom", eigen=e, fase=.002); kasten((.026, .007, .024), (.170, 0, 0), "chrom", eigen=e, fase=.003)
    e = "karton"; kasten((.40, .28, .32), (0, 0, 0), "pappe", eigen=e, fase=.004); kasten((.405, .003, .055), (0, .1405, 0), "band", eigen=e, fase=0); [kasten((.002, .06, .055), (s * .2015, .112, 0), "band", eigen=e, fase=0) for s in (-1, 1)]; schild("NICHT WERFEN", (0, 0, .1625), .22, (.12, .10, .08), eigen=e, grund=(.72, .62, .48), font="BarlowCondensed-SemiBold")
    e = "zettel"; schild("PRAKTIKANT", (0, 0, .001), .19, (.10, .10, .13), eigen=e, grund=(.90, .87, .74), font="BarlowCondensed-SemiBold"); schild("PRAKTIKANT", (0, 0, 0), .19, (.90, .87, .74), eigen=e, ry=math.pi, grund=(.90, .87, .74))
    for z in (13, 17, 19): schild(str(z), (0, .001, 0), .05, (.92, .92, .90), eigen=f"nr{z}", rx=-math.pi / 2, grund=(.10, .11, .13))
    schild("PLATZ 7 UND 8\nNORDWALD", (0, 0, 0), .46, (.95, .85, .3), eigen="platzschild", grund=(.05, .06, .09))
    e = "kissen"; bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=18, y_segments=18, size=.19); oben = bm.verts[:]
    for v in oben: q = max(0, (1 - (v.co.x / .19) ** 4) * (1 - (v.co.y / .19) ** 4)); v.co.z = .046 * q ** .5 + .004 * math.sin(v.co.x * 60) * q * math.cos(v.co.y * 41); v.co.x *= 1 - .07 * (1 - abs(v.co.y / .19) ** 2); v.co.y *= 1 - .07 * (1 - abs(v.co.x / .19) ** 2)
    kopie = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:]); [setattr(v.co, "z", -v.co.z) for v in kopie["geom"] if isinstance(v, bmesh.types.BMVert)]; bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0004); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); objekt(bm, "karo", eigen=e, glatt=True)
    e = "hauptschalter" # Achse y, zeigt aus der Tafel heraus
    zyl(.024, .012, (0, .006, 0), "stahl_dunkel", eigen=e, n=24); zyl(.011, .022, (0, .020, 0), "rot", eigen=e, n=16); kasten((.052, .016, .013), (.012, .030, 0), "rot", eigen=e, fase=.004)
    e = "schloss" # Gurtschloss, Vorderseite +y
    zyl(.036, .020, (0, 0, 0), "stahl_dunkel", eigen=e, n=28); zyl(.027, .008, (0, .013, 0), "alu", eigen=e, n=24); kasten((.058, .008, .015), (0, .020, 0), "rot", eigen=e, fase=.003)
    e = "gurte" # um das Schloss herum, Sitz des Fahrers bei +z
    for s in (-1, 1): flaeche([[(s * (.015 + .075 * v) + q, .46 * v, .02 + .085 * math.sin(v * 2.0) + .06 * v) for q in (-.022, .022)] for v in np.linspace(.04, 1, 12)], "gurt", .003, eigen=e); flaeche([[(s * (.03 + .19 * v), -.015 - .07 * v + q, .02 + .15 * v * v) for q in (-.022, .022)] for v in np.linspace(0, 1, 8)], "gurt", .003, eigen=e); kasten((.050, .030, .008), (s * .045, .20, .055), "chrom", eigen=e, fase=.002)
    flaeche([[(q, -.02 - .10 * v, .02 + .05 * v) for q in (-.020, .020)] for v in np.linspace(0, 1, 4)], "gurt", .003, eigen=e)
    e = "spiegel"; kasten((.17, .09, .05), (0, 0, 0), "lack_rot", eigen=e, fase=.018); kasten((.15, .072, .004), (0, 0, .026), "chrom", eigen=e, fase=0); rohr([(-.07, -.03, -.01), (-.12, -.06, -.02), (-.15, -.06, -.03)], .008, "schwarz", eigen=e, n=8)
    e = "scheinwerfer"; drehform([(0, 0), (.05, .01), (.085, .05), (.095, .085), (.090, .087), (.080, .055), (.046, .018), (0, .010)], (0, 0, 0), "chrom", eigen=e, n=28); drehform([(.093, .080), (.070, .098), (.035, .106), (.034, .102), (.068, .094), (.090, .078)], (0, 0, 0), "klar", eigen=e, n=11); rohr([(0, 0, 0), (.02, -.05, 0), (.07, -.07, .02), (.10, -.04, .05)], .005, "gelb", eigen=e, n=6)
    e = "blech"; rs2 = np.random.RandomState(9); flaeche([[(x + .012 * math.sin(z * 40), .05 * math.cos(x * 5) + .012 * math.sin(x * 23 + z * 17), z + .02 * math.sin(x * 19) * (abs(z) > .12)) for x in np.linspace(-.24, .24, 13)] for z in np.linspace(-.14, .14, 8)], "lack_marin", .003, eigen=e); schild("ADL", (.02, .064, 0), .24, (.90, .90, .88), rx=-math.pi / 2, grund=(.10, .20, .42), eigen=e)
    e = "blech_er"; flaeche([[(x + .015 * math.sin(z * 33 + 1), .035 * math.sin(x * 9) + .010 * math.sin(x * 29 - z * 15), z + .025 * math.sin(x * 23 + 2) * (abs(z) > .1)) for x in np.linspace(-.17, .17, 11)] for z in np.linspace(-.12, .12, 8)], "lack_marin", .003, eigen=e); schild("ER", (0, .048, 0), .15, (.90, .90, .88), rx=-math.pi / 2, grund=(.10, .20, .42), eigen=e)
    e = "leitblech"; flaeche([[(x, .02 * math.sin(x * 14) + .06 * (z / .1) ** 2 * (x > 0), z * (1 - .5 * abs(x) / .3)) for x in np.linspace(-.28, .28, 12)] for z in np.linspace(-.1, .1, 6)], "schwarz", .004, eigen=e)
    e = "funkgeraet"; kasten((.055, .115, .030), (0, 0, 0), "schwarz", eigen=e, fase=.006); zyl(.006, .13, (.018, .115, 0), "schwarz", eigen=e, n=10); kasten((.040, .035, .003), (0, .025, .016), "stahl_dunkel", eigen=e, fase=0); kasten((.010, .035, .012), (-.030, .02, 0), "griff_gelb", eigen=e)
    e = "stock" # z = Achse, Teig bei 0, Griff bei +0.9 mit Seitenast zum Drehen
    rohr([(0, 0, -.14), (.004, .003, .2), (-.003, -.002, .55), (0, 0, .96)], .0095, "rinde", eigen=e, n=10); rohr([(0, 0, .90), (.045, 0, .905), (.085, 0, .93), (.092, 0, 1.0)], .008, "rinde", eigen=e, n=8)
    e = "teig"; bm_ = [(.0195 + .009 * math.sin(i * .95) ** 2, -.10 + .20 * i / 30) for i in range(31)]; drehform([(.001, -.112)] + bm_ + [(.001, .112)], (0, 0, 0), "teig", achse="z", n=20, eigen=e)
    e = "latte"; kasten((.62, .025, .17), (0, 0, 0), "latte_rot", eigen=e, fase=.003); kasten((.16, .026, .171), (-.22, 0, 0), "latte_weiss", eigen=e, fase=.003); [zyl(.004, .03, (.24, .004, s * .05), "stahl", eigen=e, n=8) for s in (-1, 1)]
    e = "steuer"; K = [(.205 * math.cos(a), .205 * math.sin(a), 0) for a in np.linspace(0, 2 * math.pi, 41)]; rohr(K, .0145, "schwarz", eigen=e, n=12, weich=False); [rohr([(0, 0, -.03), (.12 * math.cos(a), .12 * math.sin(a), -.018), (.20 * math.cos(a), .20 * math.sin(a), 0)], .012, "schwarz", eigen=e, n=8) for a in (0, math.pi, -math.pi / 2)]; drehform([(0, .004), (.058, 0), (.066, -.02), (.050, -.05), (0, -.05)], (0, 0, 0), "schwarz", achse="z", eigen=e)
    e = "knebel"; zyl(.012, .115, (0, 0, 0), "holz_hell", achse="z", eigen=e, n=16); rohr([(0, 0, -.004), (0, .016, -.010), (0, .018, -.03)], .0045, "band", eigen=e, n=6) # Griff am Ende der Schnur
    e = "wischerblatt"; rohr([(0, 0, .012), (0, .20, .035), (0, .46, .022)], .008, "schwarz", eigen=e, n=8); kasten((.012, .56, .014), (0, .46, .008), "gummi", eigen=e, fase=.003); zyl(.020, .03, (0, 0, .01), "schwarz", achse="z", eigen=e, n=14) # Drehpunkt unten, +z vom Glas weg
    e = "handy"; kasten((.072, .009, .150), (0, 0, 0), "schwarz", eigen=e, fase=.003); kasten((.064, .001, .138), (0, .0048, 0), "schirm", eigen=e, fase=0)


# ------------------------------------------------------------ Licht backen und schreiben
def verbinde(objs, name):
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in objs]; bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1: bpy.ops.object.join()
    o = objs[0]; o.name = name; o.data.name = name; return o


def entrauscht(px, n):
    """Blenders Rauschfilter auf ein fertiges Bild anwenden"""
    sc = bpy.context.scene; i = bpy.data.images.new("roh", n, n, float_buffer=True, is_data=True); i.pixels.foreach_set(px.astype(np.float32).ravel()); sc.use_nodes = True; nt = sc.node_tree; nt.nodes.clear(); a = nt.nodes.new("CompositorNodeImage"); a.image = i; d = nt.nodes.new("CompositorNodeDenoise"); d.use_hdr = True; v = nt.nodes.new("CompositorNodeOutputFile"); v.base_path = "/tmp/"; v.format.file_format = "OPEN_EXR"; v.format.color_depth = "32"; v.file_slots[0].path = "ortfilter"; nt.links.new(a.outputs[0], d.inputs[0]); nt.links.new(d.outputs[0], v.inputs[0]); c = nt.nodes.new("CompositorNodeComposite"); nt.links.new(d.outputs[0], c.inputs[0])
    kam = bpy.data.objects.new("k", bpy.data.cameras.new("k")); sc.collection.objects.link(kam); alt = sc.camera; sc.camera = kam; sc.render.resolution_x = sc.render.resolution_y = n; sc.render.resolution_percentage = 100; s = sc.cycles.samples; sc.cycles.samples = 1; versteckt = [o for o in sc.objects if o.type == "MESH" and not o.hide_render]
    for o in versteckt: o.hide_render = True
    bpy.ops.render.render(); sc.cycles.samples = s; [setattr(o, "hide_render", False) for o in versteckt]; sc.use_nodes = False; bpy.data.objects.remove(kam); sc.camera = alt
    e = bpy.data.images.load(f"/tmp/ortfilter{sc.frame_current:04d}.exr"); r = np.empty(n * n * 4, np.float32); e.pixels.foreach_get(r); bpy.data.images.remove(e); return r.reshape(n, n, 4)


def backe(o, n, proben):
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = proben; sc.cycles.use_denoising = False; sc.cycles.max_bounces = 8; sc.cycles.diffuse_bounces = 6; sc.cycles.sample_clamp_indirect = 4; w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (*[x * HIMMEL.get("staerke", 0) for x in HIMMEL.get("farbe", (0, 0, 0))], 1)
    img = bpy.data.images.new("licht", n, n, float_buffer=True, is_data=True)
    for m in o.data.materials: nt = m.node_tree; t = nt.nodes.new("ShaderNodeTexImage"); t.image = img; nt.nodes.active = t
    o.data.uv_layers.active = o.data.uv_layers["Licht"]; bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o; r = {}
    def lauf(ausser, pf, s): # Lampen wählen und backen
        for l in LICHT: l["o"].hide_render = ausser(l)
        sc.cycles.samples = s; bpy.ops.object.bake(type="DIFFUSE", pass_filter=pf, margin=6, use_clear=True); a = np.empty(n * n * 4, np.float32); img.pixels.foreach_get(a); return a.reshape(n, n, 4).copy()
    haupt = lauf(lambda l: not l["haupt"], {"DIRECT"}, max(16, proben // 3)) if any(l["haupt"] for l in LICHT) else None
    if haupt is not None: # selbstleuchtende Flächen gehören nicht ins Hauptlicht
        glut = lauf(lambda l: True, {"DIRECT"}, max(16, proben // 3)); haupt[..., :3] = np.maximum(0, haupt[..., :3] - glut[..., :3])
    alles = lauf(lambda l: False, {"DIRECT", "INDIRECT"}, proben)
    if haupt is not None: alles[..., :3] = np.maximum(0, alles[..., :3] - haupt[..., :3])
    return entrauscht(alles, n), None if haupt is None else entrauscht(haupt, n)


def spatz():
    """Noras Zeichnung auf hellem Gewebeband, t_spatz.jpg: zwei Vögel, der große ist Elias"""
    from PIL import Image, ImageDraw, ImageFilter
    rs = np.random.RandomState(8); w, h = 640, 400; g = rauschen(640, 90, rs, 3)[:h, :w]; faden = .04 * np.sin(np.arange(w) * 1.3)[None] + .04 * np.sin(np.arange(h) * 1.3)[:, None]; i = Image.fromarray((np.clip(np.array([.87, .84, .74]) * (.90 + .1 * g + faden * .5)[..., None], 0, 1) * 255).astype(np.uint8)); d = ImageDraw.Draw(i)
    k = lambda cx, cy, a, b, v=0, z=6.4: [(cx + a * math.cos(t), cy + b * math.sin(t)) for t in np.linspace(v, z, 26)]; sw = (28, 28, 40)
    def vogel(ox, oy, m, dreh, br, fuell):
        def strich(P, c, b): # zittriger Filzstift
            Q = []; P = [(ox + x * m * dreh, oy + y * m) for x, y in P]
            for (x0, y0), (x1, y1) in zip(P, P[1:]):
                for t in np.linspace(0, 1, 14): Q.append((x0 + (x1 - x0) * t + rs.randn() * 1.1, y0 + (y1 - y0) * t + rs.randn() * 1.1))
            for x, y in Q: r = b * (.9 + .2 * rs.rand()); d.ellipse((x - r, y - r, x + r, y + r), c)
        for q in range(26): x = -110 + q * 8.5; e = 70 * math.sqrt(max(0, 1 - (x / 118) ** 2)); strich([(x, -e * .8), (x + 14, e * .8)], fuell, 2.6) if e > 8 else None
        strich(k(0, 0, 122, 78), br, 4.6); strich(k(132, -65, 50, 46, .3, 6.8), br, 4.6); strich([(178, -75), (228, -57), (174, -43)], (222, 130, 20), 4.6); strich(k(142, -75, 7, 7), sw, 4.6); strich([(-118, -15), (-204, -65), (-188, -19), (-216, -1), (-116, 21)], br, 4.6); strich([(-50, -15), (0, 47), (52, -15), (0, -1), (-50, -15)], br, 4.6)
        for x in (-20, 30): strich([(x, 77), (x - 4, 131)], (222, 130, 20), 4); strich([(x - 26, 137), (x - 4, 131), (x + 18, 139)], (222, 130, 20), 4)
        return strich
    vogel(182, 210, .80, 1, (112, 66, 38), (150, 98, 60)); s = vogel(492, 248, .56, -1, (60, 74, 110), (110, 128, 168)); s([(270, -300), (298, -330), (326, -300), (270, -232), (212, -300), (242, -330), (270, -300)], (200, 40, 50), 4.6)
    i.filter(ImageFilter.GaussianBlur(.7)).save(OUT + "t_spatz.jpg", quality=92)


def schreibe(name, a):
    from PIL import Image
    s = float(max(np.percentile(a[..., :3].max(-1), 99.7), 1e-4)); q = np.sqrt(np.clip(a[..., :3] / s, 0, 1)); Image.fromarray((q[::-1] * 255 + .5).astype(np.uint8)).save(OUT + name, quality=93, method=5); return s


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True); ort = ARG["ort"]
    if not os.path.exists(OUT + "t_ziegel.jpg") or "tex" in ARG: texturen(); spatz()
    grundstoffe(); stoff("kruemmer", (.30, .22, .17), "t_schmutz", .3, .4, .8); stoff("lack_marin", (.006, .034, .14), "t_schmutz", 1.2, .30); stoff("lack_hell", (.70, .70, .67), "t_schmutz", 1.2, .30); stoff("lack_rot", (.60, .10, .04), "t_schmutz", 1.2, .32); stoff("wildleder", (.035, .035, .038), "t_schmutz", .06, .95); stoff("band", (.55, .42, .26), "t_schmutz", .3, .45); stoff("karo", (1, 1, 1), "t_karo", .16, .95); stoff("klar", (.75, .78, .72), None, 1, .15); stoff("bremsoel", (.55, .32, .08), None, 1, .2); stoff("lappen", (.45, .10, .07), "t_schmutz", .2, .95); stoff("teig", (.74, .58, .36), "t_schmutz", .06, .85); [stoff(n, c, x, k, .85) for n, c, x, k in (("rinde", (.30, .21, .14), "t_schmutz", .16), ("latte_rot", (.50, .08, .05), "t_holz", .5), ("latte_weiss", (.70, .69, .65), "t_holz", .5)) if ort == "dinge"]; stoff("gurt", (.50, .05, .04), "t_schmutz", .05, .8); stoff("reifen_weiss", (.55, .55, .53), "t_schmutz", .5, .8)
    globals()[ort](); info = dict(anker=ANKER, stoffe=STOFF, licht=[{k: v for k, v in l.items() if k != "o"} for l in LICHT], **EXTRA, **({"himmel": HIMMEL} if HIMMEL else {})); ex = []
    if TEILE:
        o = verbinde(TEILE, "ort"); ex.append(o); print("ORT", ort, len(o.data.polygons), "Flächen", flush=True); n = int(ARG.get("groesse", 2048)); o.data.uv_layers.new(name="Licht"); o.data.uv_layers.active = o.data.uv_layers["Licht"]; bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=.0012, area_weight=0., correct_aspect=False); bpy.ops.object.mode_set(mode="OBJECT")
        if "nobake" not in ARG:
            a, h = backe(o, n, int(ARG.get("proben", 96))); info["staerke"] = schreibe(ort + "_licht.webp", a); info["mittel"] = [float(x) for x in a[..., :3][a[..., :3].max(-1) > 1e-5].mean(0)]
            if h is not None: info["haupt"] = schreibe(ort + "_haupt.webp", h)
        elif os.path.exists(OUT + ort + ".json"): info = {**json.load(open(OUT + ort + ".json")), **info}
    for k, v in BEWEGT.items(): ex.append(verbinde(v, k))
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in ex]; [setattr(o.data.uv_layers, "active_index", 0) for o in ex]
    bpy.ops.export_scene.gltf(filepath=OUT + ort + ".glb", export_format="GLB", use_selection=True, export_image_format="NONE", export_animations=False, export_yup=True, export_tangents=False); json.dump(info, open(OUT + ort + ".json", "w"), indent=1); print("FERTIG", ort, os.path.getsize(OUT + ort + ".glb") // 1024, "KB", {k: info.get(k) for k in ("staerke", "haupt", "mittel")}, flush=True)
