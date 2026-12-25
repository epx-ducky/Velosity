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
    LICHT.append(dict(o=o, haupt=haupt, at=list(at), watt=watt, farbe=list(farbe), ziel=list(ziel) if ziel else None, winkel=winkel, **({"art": art} if art else {}))); return o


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


# ------------------------------------------------------------ Rolfs Halle an der Kartbahn, Abend, das Tor steht offen. Darin Antons Rennwagen
def loft(zs, form, st, a0=None, n=26, dick=.004):
    """Haut eines Wagenkörpers aus zwei Hälften. form(z) = (halbe Breite, unten, oben, Eckigkeit), a0(z) = ab diesem Winkel, davor ist die Öffnung"""
    for s in (-1, 1):
        r = []
        for z in zs:
            b, u, o, p = form(z); m, h = (u + o) / 2, (o - u) / 2; e = 2 / p; r.append([(s * b * abs(math.sin(a)) ** e, m + h * math.copysign(abs(math.cos(a)) ** e, math.cos(a)), z) for a in np.linspace(a0(z) if a0 else 0, math.pi, n)])
        flaeche(r, st, dick)


def zwischen(z, T): return [float(np.interp(z, [t[0] for t in T], [t[k] for t in T])) for k in range(1, len(T[0]))]


def antons_wagen():
    """Rennwagen Ende der Achtziger, Nase bei z = -2.25, Sitz bei z = .25"""
    F = [(-2.25, .075, .17, .235, 2.6), (-1.9, .15, .15, .32, 2.8), (-1.35, .205, .10, .435, 3.), (-.75, .255, .075, .535, 3.2), (-.3, .29, .07, .60, 3.4), (.2, .305, .07, .625, 3.4), (.62, .30, .07, .66, 3.2), (.95, .24, .08, .74, 2.6), (1.35, .165, .10, .62, 2.4), (1.85, .10, .16, .42, 2.4)]
    form = lambda z: zwischen(z, F); offen = lambda z: 0 if not -.30 < z < .56 else .86 * max(0, 1 - ((z - .13) / .43) ** 4) ** .5
    loft(np.concatenate([np.linspace(-2.25, -.32, 26), np.linspace(-.30, .56, 34), np.linspace(.60, 1.85, 20)]), form, "creme", offen)
    kasten((.14, .055, .02), (0, .20, -2.245), "creme", fase=.009)
    for s in (-1, 1): # Seitenkästen, Kühleröffnung, grünes Band
        S = [(-.32, .16, .10, .40, 5.), (-.1, .19, .08, .47, 5.), (.6, .20, .08, .47, 5.), (1.15, .16, .09, .38, 4.), (1.5, .07, .10, .24, 3.)]; g = []
        for z in np.linspace(-.32, 1.5, 24): b, u, o, p = zwischen(z, S); m, h = (u + o) / 2, (o - u) / 2; x0 = np.interp(z, [-.32, .6, 1.5], [.48, .48, .22]); g.append([(s * (x0 + b * math.copysign(abs(math.sin(a)) ** (2 / p), math.sin(a))), m + h * math.copysign(abs(math.cos(a)) ** (2 / p), math.cos(a)), z) for a in np.linspace(0, 2 * math.pi, 33)])
        flaeche(g, "renngruen", .004); kasten((.27, .25, .012), (s * .48, .25, -.300), "schwarz", fase=0); [kasten((.26, .004, .02), (s * .48, .15 + i * .022, -.31), "stahl_dunkel", fase=0) for i in range(10)]
        # Fahrwerk, Räder, Spiegel
        for z, x, r, b, y in ((-1.35, .86, .315, .30, .315), (1.42, .83, .33, .42, .33)):
            rad((s * x, y, z), r=r, b=b, felge="gold"); [rohr([(s * .16, y + dy, z + dz), (s * (x - .14), y + dy * .7, z)], .011, "stahl_dunkel", n=8, weich=False) for dy in (-.10, .10) for dz in (-.22, .20)]; rohr([(s * .14, y + .12, z), (s * (x - .16), y - .08, z)], .010, "stahl", n=8, weich=False); zyl(.13, .05, (s * (x - .16), y, z), "stahl_dunkel", achse="x", n=28)
        rohr([(s * .27, .60, -.26), (s * .37, .68, -.28)], .008, "schwarz", n=6); kasten((.13, .055, .05), (s * .42, .70, -.28), "creme", fase=.015, ry=-s * .12); kasten((.115, .042, .003), (s * .418, .70, -.253), "glas_nacht", fase=0, ry=-s * .12)
        # Flügel
        kasten((.012, .20, .46), (s * .76, .15, -2.12), "renngruen", fase=.003); kasten((.014, .50, .50), (s * .50, .75, 1.98), "renngruen", fase=.004)
        rohr([(s * .15, .30, -.55), (s * .15, .38, -.40), (s * .10, .50, -.32)], .004, "schwarz", n=5)
        zyl(.034, .30, (s * .20, .34, 1.72), "kruemmer", achse="z", n=16); [rohr([(s * .13, .46, .92 + i * .10), (s * .24, .44, .95 + i * .11), (s * .22, .34, 1.35 + i * .06), (s * .20, .34, 1.60)], .015, "kruemmer", n=8) for i in range(4)]
    fl = lambda b, z0, t, y, an, st, d=.022: flaeche([[(x, y + math.sin(an) * k * t + d * math.sin(math.pi * k ** .6) * 1.2, z0 + k * t) for k in np.linspace(0, 1, 10)] for x in np.linspace(-b, b, 5)], st, .010)
    fl(.76, -2.30, .26, .11, .10, "creme"); fl(.76, -2.06, .13, .145, .45, "renngruen"); fl(.50, 1.80, .26, .86, .18, "creme"); fl(.50, 2.05, .16, .92, .65, "renngruen"); fl(.42, 1.90, .16, .52, .3, "schwarz"); kasten((.05, .52, .20), (0, .60, 1.93), "stahl_dunkel", fase=.006)
    kasten((1.35, .02, 1.9), (0, .055, .55), "schwarz", fase=.004); kasten((.55, .10, .35), (0, .17, 1.75), "stahl_dunkel", fase=.02)
    # Überrollbügel, Lufthutze, Cockpit
    rohr([(-.17, .60, .64), (-.13, .86, .66), (0, .93, .665), (.13, .86, .66), (.17, .60, .64)], .019, "stahl", n=12); kasten((.24, .20, .07), (0, .74, .585), "schwarz", fase=.03)
    flaeche([[(.250 * math.sin(a), .035 + .030 * (1 - abs(a) / 1.5) + form(-.32)[2], -.30 - .10 * math.cos(a) + .14 * (1 - math.cos(a)) * .9) if k else (.262 * math.sin(a), form(-.32)[2] - .06 * (abs(a) / 1.5) ** 2 - .01, -.33 - .10 * math.cos(a) + .14 * (1 - math.cos(a)) * .9) for a in np.linspace(-1.35, 1.35, 22)] for k in (0, 1)], "glas_nacht", .003)
    kasten((.46, .03, 1.5), (0, .09, -.20), "schwarz", fase=0); [kasten((.02, .40, 1.05), (s * .265, .28, .05), "alu_alt", fase=.004) for s in (-1, 1)]; kasten((.40, .62, .06), (0, .38, .54), "sitzleder", rx=-.30, fase=.025); kasten((.38, .06, .42), (0, .12, .28), "sitzleder", rx=.10, fase=.025); [kasten((.05, .52, .008), (s * .085, .40, .490), "gurt", rx=-.30, fase=.002) for s in (-1, 1)]
    kasten((.46, .16, .012), (0, .515, -.215), "schwarz", rx=-.22, fase=.004); [zyl(.007, .012, (s * .20, .47 + i * .035, -.206), ("griff_rot", "griff_gelb", "chrom")[i], achse="z", n=12) for s in (-1, 1) for i in range(3)]; [rohr([(s * .16, .50, -.24), (s * .20, .36, -.34), (s * .22, .20, -.20)], .006, ("rot", "gelb")[s > 0], n=6) for s in (-1, 1)]
    zyl(.012, .20, (0, .452, -.17), "stahl", achse="z", n=12, rx=.12); zyl(.007, .13, (.235, .43, .02), "chrom", n=10); drehform([(0, -.017), (.014, -.010), (.016, .004), (0, .018)], (.235, .505, .02), "holz_hell"); [kasten((.055, .10, .012), (x, .17, -.98), "alu_alt", fase=.003) for x in (-.11, 0, .11)]
    schild("8", (0, .447, -1.33), .15, (.03, .10, .06), rx=-1.40, grund=(.86, .81, .69), font="BarlowCondensed-SemiBold"); [schild("A. SEIDEL", (s * .309, .50, -.22), .26, (.03, .10, .06), ry=s * math.pi / 2, grund=(.86, .81, .69), font="BarlowCondensed-SemiBold") for s in (-1, 1)]; [schild("8", (s * .686, .28, .35), .16, (.90, .86, .72), ry=s * math.pi / 2, grund=(.10, .22, .15), font="BarlowCondensed-SemiBold") for s in (-1, 1)]; schild("HOLLER ÖFEN", (0, .935, 1.925), .62, (.03, .10, .06), rx=-1.25, grund=(.86, .81, .69), font="BarlowCondensed-SemiBold")
    anker("sitz", (0, .80, .30)); anker("lenkrad", (0, .465, -.075)); anker("brett", (0, .522, -.207)); anker("name", (-.31, .50, -.22))


def halle():
    rs = np.random.RandomState(41); X, V, H, HH = 4.0, -4.6, 4.2, 3.6; f = "fern"
    HIMMEL.update(farbe=[.56, .68, 1.], staerke=.75, nebel=[1.05, .74, .50], dichte=.0035, sonne=[-.25, .30, -.9], kraft=.10)
    stoff("creme", (.66, .58, .42), "t_schmutz", 1.1, .34); stoff("renngruen", (.018, .075, .042), "t_schmutz", 1.1, .30); stoff("gold", (.46, .32, .11), "t_schmutz", .4, .4, .7); stoff("alu_alt", (.50, .50, .48), "t_schmutz", .4, .45, .8); stoff("sitzleder", (.09, .055, .035), "t_schmutz", .2, .7); stoff("tor", (.34, .37, .35), "t_schmutz", 1.3, .6); stoff("ziegel_weiss", (1.25, 1.18, 1.05), "t_ziegel", 1.25, .85); stoff("kies", (.55, .47, .38), "gravel_floor_02", 1.6, .95); stoff("gras", (.50, .48, .30), "leafy_grass", 2.2, .95); stoff("ferne", (.20, .17, .15), "t_schmutz", 8., 1.); stoff("latte_rot", (.50, .08, .05), "t_holz", .5, .85); stoff("latte_weiss", (.70, .69, .65), "t_holz", .5, .85); stoff("asphalt_alt", (.22, .20, .19), "concrete_floor_02", 1.6, .9); stoff("helm_rot", (.55, .05, .03), "t_schmutz", .4, .3)
    kasten((2 * X, .1, H - V), (0, -.05, (H + V) / 2), "beton", fase=0); kasten((2 * X, HH, .2), (0, HH / 2, H + .1), "ziegel_weiss", fase=0); kasten((.2, HH, H - V), (X + .1, HH / 2, (H + V) / 2), "ziegel_weiss", fase=0)
    for z0, z1 in ((V, -1.6), (-.2, 1.2), (2.6, H)): kasten((.2, HH, z1 - z0), (-X - .1, HH / 2, (z0 + z1) / 2), "ziegel_weiss", fase=0)
    for z in (-.9, 1.9): kasten((.2, 1.25, 1.4), (-X - .1, .625, z), "ziegel_weiss", fase=0); kasten((.2, HH - 2.45, 1.4), (-X - .1, (HH + 2.45) / 2, z), "ziegel_weiss", fase=0); [kasten((.05, 1.2, .045), (-X - .08, 1.85, z + d), "weisslack", fase=0) for d in (-.68, -.23, .23, .68)]; [kasten((.05, .045, 1.4), (-X - .08, y, z), "weisslack", fase=0) for y in (1.27, 1.85, 2.43)]; kasten((.24, .03, 1.5), (-X + .02, 1.255, z), "holz")
    # Dach aus Wellblech auf Holzbindern
    flaeche([[(x, HH + .55 - .14 * abs(x) + .018 * math.sin(z * 40), z) for x in (-X - .2, -2, 0, 2, X + .2)] for z in np.linspace(V, H, 190)], "tor")
    for z in np.linspace(V + .5, H - .5, 5): kasten((2 * X, .16, .10), (0, HH - .02, z), "holz", fase=.006); [kasten((X + .1, .13, .08), (s * X / 2, HH + .22, z), "holz", rz=-s * .139, fase=.006) for s in (-1, 1)]; kasten((.09, .5, .09), (0, HH + .22, z), "holz")
    for z in (V - .1, H + .1): flaeche([[(x, y, z) for y in (HH - .01, HH + .57 - .14 * abs(x))] for x in np.linspace(-X - .2, X + .2, 9)], "ziegel_weiss", .1)
    # Tor: rechte Hälfte zu, linke offen und nach außen geschlagen
    [kasten((X - 1.7, HH, .2), (s * (1.7 + (X - 1.7) / 2), HH / 2, V - .1), "ziegel_weiss", fase=0) for s in (-1, 1)]; kasten((3.4, HH - 2.8, .2), (0, (HH + 2.8) / 2, V - .1), "ziegel_weiss", fase=0)
    def fluegel(g, st="tor"): flaeche([[g(u, .03 + v * 2.74, .012 * math.sin(u * 60)) for v in (0, .5, 1)] for u in np.linspace(0, 1.0, 100)], st, .003)
    q = lambda u, y, d: (1.7 - u * .95, y, V - .02 + d); fluegel(q); [kasten((.95, .10, .03), (1.225, y, V + .03), "holz") for y in (.35, 1.4, 2.45)]; kasten((.05, .22, .05), (.80, 1.15, V + .05), "stahl")
    w = -2.1; q2 = lambda u, y, d: (-1.7 + 1.6 * u * math.cos(w) + d * math.sin(w), y, V - .12 + 1.6 * u * math.sin(w)); fluegel(q2)
    antons_wagen()
    # Rückwand: Werkbank, zwei Helmhaken, nur an einem hängt einer. Rechts Reifenregal, Kart auf Böcken
    kasten((3.0, .06, .7), (-1.6, .88, H - .36), "holz", fase=.008); [kasten((.08, .86, .08), (x, .43, H - .36 + d), "holz") for x in (-3.0, -1.6, -.2) for d in (-.28, .28)]; kasten((2.9, .03, .6), (-1.6, .25, H - .36), "holz"); [kiste((-2.7 + i * .62, .40, H - .36), (.46, .26, .40), ("holz_hell", "blau", "pappe", "holz_hell")[i], rs, .05 * rs.randn()) for i in range(4)]
    werkzeugwand((-X + .012, 1.75, .5), 1.1, .7, 1, rs)
    kasten((.17, .17, .11), (-2.6, .995, H - .4), "blau"); kasten((.05, .09, .15), (-2.45, 1.05, H - .5), "stahl"); [zyl(.045, .13, (-1.9 + .13 * i, .975, H - .28 - .04 * (i % 2)), ("rot", "gelb", "gruen", "stahl")[i % 4], n=18) for i in range(4)]; flaeche([[(-1.1 + .3 * u + .02 * math.sin(7 * v), .915 + .02 * math.sin(u * 9 + v * 5) ** 2, H - .5 + .22 * v) for u in np.linspace(0, 1, 14)] for v in np.linspace(0, 1, 10)], "stoff_braun")
    kasten((1.5, .16, .03), (1.4, 1.86, H - .015), "holz", fase=.004)
    for x, n in ((1.05, "ROLF"), (1.75, "ANTON")): rohr([(x, 1.86, H - .03), (x, 1.85, H - .13), (x, 1.89, H - .15)], .008, "stahl", n=8); schild(n, (x, 1.98, H - .008), .22, (.10, .09, .08), grund=(.80, .74, .58), font="BarlowCondensed-SemiBold", ry=math.pi)
    drehform([(.118, -.13), (.133, -.09), (.140, 0), (.130, .06), (.098, .108), (.05, .130), (0, .136)], (1.05, 1.70, H - .19), "helm_rot", n=36); flaeche([[(1.05 + .143 * math.sin(a), 1.665 + .075 * k, H - .19 - .143 * math.cos(a)) for a in np.linspace(-1.15, 1.15, 16)] for k in (0, 1)], "schwarz", .002)
    for x in (2.2, 3.7): [kasten((.05, 2.0, .05), (x, 1.0, 1.9 + d), "stahl_dunkel") for d in (-.3, .3)]
    for y in (.35, 1.0, 1.65): [zyl(.018, 1.5, (2.95, y, 1.9 + d), "stahl_dunkel", achse="x", n=8) for d in (-.2, .2)]; [rad((2.4 + i * .30, y + .24, 1.9), r=.25, b=.20) for i in range(4) if rs.rand() < .85]
    [rad((-3.45, .075 + .15 * i, -2.6), r=.14, b=.15, achse="y", ry=i) for i in range(3)]; [rad((-3.05, .075 + .15 * i, -3.0), r=.14, b=.15, achse="y", ry=i * 2) for i in range(2)]
    kasten((.6, .9, .45), (3.6, .45, -1.4), "gruen", fase=.01); kasten((.5, .35, .02), (3.6, .62, -1.63), "schwarz"); zyl(.30, .9, (3.55, .45, -2.5), "blau", n=28); zyl(.29, .9, (3.55, .45, -3.2), "rot", n=28); kasten((.05, 1.4, .30), (3.93, 1.9, -.4), "holz"); [zyl(.010, .10, (3.88, 2.3 - .25 * i, -.4), "stahl", achse="x", n=8) for i in range(4)]; rohr([(3.85, 2.3, -.4), (3.80, 1.7, -.55), (3.80, 1.3, -.4), (3.80, 1.7, -.25), (3.85, 2.3, -.4)], .014, "gummi", n=8)
    # Lampe über dem Wagen, aus. Draußen Hof, Reifenstapel, Zaun, die Kartbahn
    zyl(.004, .7, (0, HH - .4, .4), "schwarz", n=6); drehform([(.02, .10), (.05, .09), (.17, 0), (.165, 0), (.045, .08)], (0, 2.78, .4), "gruen", n=28)
    flaeche([[(x, -.02, z) for x in np.linspace(-9, 9, 12)] for z in np.linspace(V - .01, -11, 9)], "kies"); [flaeche([[(x, y, z) for x in np.linspace(-70, 70, 12)] for z in np.linspace(a, b, 5)], st, eigen=f) for a, b, y, st in ((-10.9, -14.5, -.03, "gras"), (-14.5, -21, -.03, "asphalt_alt"), (-21, -90, -.03, "gras"))]
    for i in range(30): [zyl(.25, .185, (-7.5 + .52 * i, .10 + .19 * k, -11.4), ("latte_weiss", "latte_rot")[(i // 2) % 2] if k == 1 else "gummi", eigen=f, n=14, fase=.03) for k in range(3)]
    for i in range(26): kasten((.9, .7, .04), (-24 + 1.9 * i, .35, -22), ("latte_rot", "latte_weiss")[i % 2], eigen=f, fase=0)
    flaeche([[(x, (5 + 3.5 * math.sin(x * .05 + 1) + 1.2 * math.sin(x * .17)) * k - .5, -80 - 10 * k) for x in np.linspace(-90, 90, 60)] for k in (0, 1)], "ferne", eigen=f)
    b = []
    for i in range(46): x, z = -40 + 80 * rs.rand(), -26 - 30 * rs.rand(); b.append([round(x, 2), round(z, 2), round(rs.rand() * 6.28, 2), round(.8 + rs.rand() * .5, 2), int(rs.rand() < .6), round(rs.rand(), 2)])
    EXTRA["baeume"] = b
    lampe((-1.5, 2.9, -8.6), 6200, (1., .66, .36), ziel=(.15, .5, .2), winkel=62, radius=.10, haupt=True); lampe((-5.2, 2.3, .5), 190, (.80, .88, 1.), radius=.7)
    anker("spieler", (-.62, 0, -3.10)); anker("rolf", (.72, 0, -3.05)); anker("reifen", (-3.05, .30, -3.0)); anker("tor", (.80, 1.2, V + .1))


# ------------------------------------------------------------ Fahrerzimmer am Passo Tormenta, Abend. Hinter der dünnen Wand links wohnt Elias
def zimmer():
    rs = np.random.RandomState(51); X, V, H, HH = 1.32, -1.55, 1.45, 2.32; f = "fern"
    HIMMEL.update(farbe=[.42, .50, .85], staerke=.30, nebel=[.62, .34, .30], dichte=.002, sonne=[-.5, .5, -.6], kraft=.04)
    stoff("wand", (.66, .65, .61), "t_schmutz", 3.4, .75); stoff("wand_marin", (.030, .055, .12), "t_schmutz", 1.2, .6); stoff("leiste", (.60, .20, .04), None, 1, .5); stoff("teppich", (.075, .08, .095), "t_schmutz", .35, .98); stoff("tisch", (.42, .36, .30), "t_holz", .8, .5); stoff("polster", (.055, .065, .10), "t_schmutz", .3, .9); stoff("panel", (1., .90, .74), None, 1, .5, glueh=3.2); stoff("berg", (.10, .09, .13), "t_schmutz", 6., 1.); stoff("handtuch", (.66, .64, .58), "t_schmutz", .2, .95); stoff("spind", (.33, .35, .38), "t_schmutz", .9, .5); stoff("anzug", (.018, .035, .085), "t_schmutz", .25, .9)
    kasten((2 * X, .1, H - V), (0, -.05, (H + V) / 2), "teppich", fase=0); kasten((2 * X, .1, H - V), (0, HH + .05, (H + V) / 2), "wand", fase=0)
    for s in (-1, 1): kasten((.04, HH, H - V), (s * (X + .02), HH / 2, (H + V) / 2), "wand", fase=0); kasten((.012, .90, H - V), (s * (X - .004), .45, (H + V) / 2), "wand_marin", fase=0); kasten((.016, .022, H - V), (s * (X - .006), .91, (H + V) / 2), "leiste", fase=0)
    for z in np.arange(V + .60, H, .60): kasten((.006, HH, .010), (-X + .002, HH / 2, z), "schwarz", fase=0) # Fugen der dünnen Trennwand
    kasten((2 * X, HH, .04), (0, HH / 2, H + .02), "wand", fase=0)
    # Stirnwand: Fenster links, Tür rechts
    F0, F1, FU, FO, T0, T1, TO = -1.12, -.28, 1.18, 1.86, .28, 1.08, 2.04
    for x0, x1, y0, y1 in ((-X, F0, 0, HH), (F0, F1, 0, FU), (F0, F1, FO, HH), (F1, T0, 0, HH), (T0, T1, TO, HH), (T1, X, 0, HH)): kasten((x1 - x0, y1 - y0, .05), ((x0 + x1) / 2, (y0 + y1) / 2, V - .025), "wand", fase=0)
    for y in (FU, FO): kasten((F1 - F0 + .06, .03, .08), ((F0 + F1) / 2, y, V - .02), "weisslack", fase=.004)
    for x in (F0, F1): kasten((.03, FO - FU, .08), (x, (FU + FO) / 2, V - .02), "weisslack", fase=.004)
    for x in (T0, T1): kasten((.05, TO, .09), (x, TO / 2, V - .02), "spind", fase=.004)
    kasten((T1 - T0 + .05, .05, .09), ((T0 + T1) / 2, TO + .02, V - .02), "spind", fase=.004)
    # Gang hinter der Tür
    kasten((2.05, .1, 1.3), (.96, -.05, V - .70), "teppich", fase=0); kasten((2.05, .1, 1.3), (.96, HH + .05, V - .70), "wand", fase=0); kasten((2.05, HH, .05), (.96, HH / 2, V - 1.33), "wand", fase=0); [kasten((.05, HH, 1.3), (x, HH / 2, V - .70), "wand_marin", fase=0) for x in (-.05, 1.98)]; schild("ADLER MOTORSPORT", (.75, 1.62, V - 1.298), 1.1, (.90, .90, .88), grund=(.10, .20, .42))
    # Bank des Spielers, Tisch davor, Hocker
    kasten((.62, .07, 1.0), (-.92, .43, .42), "polster", fase=.025); kasten((.60, .40, .98), (-.92, .20, .42), "spind", fase=.006); kasten((.60, .45, .07), (-.92, .72, .92), "polster", rx=-.08, fase=.025)
    kasten((.66, .03, .50), (-.96, .74, -.62), "tisch", fase=.006); [kasten((.03, .72, .03), (x, .36, z), "stahl_dunkel") for x in (-1.24, -.68) for z in (-.84, -.41)]
    drehform([(0, .46), (.17, .455), (.185, .44), (.18, .42), (0, .415)], (.40, 0, -.42), "polster", n=32); zyl(.022, .42, (.40, .21, -.42), "chrom", n=14); drehform([(0, .035), (.16, .012), (.17, 0), (0, 0)], (.40, 0, -.42), "stahl_dunkel", n=32)
    # Rechte Wand: Spind, Haken mit Anzug und Handtuch, Ablage. Hinten Regal
    kasten((.42, 1.95, .55), (X - .22, .98, 1.10), "spind", fase=.006); kasten((.008, 1.85, .50), (X - .435, .98, 1.10), "spind", fase=.003); kasten((.02, .12, .015), (X - .445, 1.05, .90), "chrom"); schild("SPATZ", (X - .441, 1.62, 1.10), .24, (.90, .90, .88), ry=-math.pi / 2, grund=(.10, .20, .42), font="BarlowCondensed-SemiBold")
    kasten((.03, .07, .90), (X - .015, 1.78, .25), "tisch", fase=.004); [rohr([(X - .02, 1.78, z), (X - .08, 1.77, z), (X - .10, 1.81, z)], .006, "chrom", n=8) for z in (-.08, .22, .52)]
    A = lambda u, v: (X - .06 - .035 * math.sin(v * math.pi) - .018 * math.sin(u * 11 + v * 3), 1.80 - v * 1.25, .22 + (u - .5) * (.20 + .26 * min(1, v * 5) - .06 * v) + .01 * math.sin(v * 9)); flaeche([[A(u, v) for u in np.linspace(0, 1, 26)] for v in np.linspace(0, 1, 34)], "anzug", .012); flaeche([[(A(u, v)[0] - .012, A(u, v)[1], A(u, v)[2]) for u in np.linspace(.02, .98, 22)] for v in np.linspace(.24, .27, 3)], "leiste", .002)
    flaeche([[(X - .055 - .02 * math.sin(u * 9 + v), 1.80 - v * .75, .52 + (u - .5) * .22) for u in np.linspace(0, 1, 16)] for v in np.linspace(0, 1, 14)], "handtuch", .008)
    kasten((1.5, .025, .28), (-.45, 1.75, H - .15), "tisch", fase=.004); [kasten((.34, .09, .24), (-.95 + .02 * i, 1.81 + .092 * i, H - .15), "handtuch", ry=.05 * i, fase=.03) for i in range(3)]; [zyl(.032, .20, (-.45 + .08 * i, 1.865, H - .13 - .03 * (i % 2)), "klar", n=16) for i in range(4)]
    kasten((.30, .19, .02), (.02, 1.55, V + .012), "schwarz", fase=.004); kasten((.28, .17, .003), (.02, 1.55, V + .023), "glas_nacht", fase=0) # Bildschirm, aus
    kasten((.62, .025, .30), (.4, HH - .010, -.25), "weisslack", fase=.004); kasten((.56, .012, .24), (.4, HH - .022, -.25), "panel", fase=0); kasten((.40, .012, .16), (.8, HH - .010, V - .7), "panel", fase=0)
    # Draußen der Pass im letzten Licht
    for k, (z, h0, m) in enumerate(((-60, 14, .11), (-100, 32, .07))): flaeche([[(x, (h0 + h0 * .45 * math.sin(x * m + k * 2) + h0 * .18 * math.sin(x * m * 3.1 + 1) + h0 * .06 * math.sin(x * m * 9)) * v - 3, z) for x in np.linspace(-120, 90, 90)] for v in (0, 1)], "berg", eigen=f)
    for i in range(14): stein((-26 + 34 * rs.rand(), 1 + 5 * rs.rand(), -57), .10 + .08 * rs.rand(), "birne", rs, eigen=f)
    lampe((.4, HH - .07, -.25), 34, (1., .88, .70), radius=.16, haupt=True); lampe((.8, HH - .10, V - .7), 20, (1., .92, .80), radius=.15); lampe((-.7, 1.5, V - .4), 7, (1., .55, .38), radius=.3)
    anker("spieler", (-.86, 1.20, .30)); anker("wand", (-X, 1.16, -.12)); anker("helm", (-.98, .755, -.60)); anker("flasche", (-.72, .755, -.52)); anker("elias", (.40, 0, -.42)); anker("tuer", (T0 + .025, 0, V - .025)); anker("gang", (.68, 0, V - .75)); anker("bild", (-1.303, 1.52, -.80)); anker("lappen", (-.74, .757, -.76))


# ------------------------------------------------------------ Box am Monte Velora, Nacht. Zwei Plätze, vorn die Boxengasse und gegenüber die Tribüne
def box():
    rs = np.random.RandomState(61); X, V, H, HH = 5.2, -3.7, 3.7, 3.3; f = "fern"
    HIMMEL.update(farbe=[.55, .62, .80], staerke=.30, nebel=[.012, .016, .032], dichte=.004, sonne=[.2, .7, -.6], kraft=.10)
    stoff("boden", (.42, .43, .45), "t_schmutz", 2.4, .22); stoff("fuge", (.12, .12, .13), None, 1, .5); stoff("decke", (.40, .41, .43), "t_schmutz", 3.0, .8); stoff("wand", (.60, .61, .62), "t_schmutz", 3.4, .55); stoff("wand_marin", (.018, .042, .13), "t_schmutz", 2., .35); stoff("leiste", (.68, .20, .03), None, 1, .35); stoff("panel", (.96, .98, 1.), None, 1, .5, glueh=9.); stoff("asphalt_alt", (.16, .16, .17), "concrete_floor_02", 1.6, .55); stoff("flut", (.90, .95, 1.), None, 1, .5, glueh=60.); stoff("menge", (1.5, 1.5, 1.5), "t_menge", 9., 1.); stoff("schirm_blau", (.04, .20, .50), None, 1, .3, glueh=1.6); stoff("schirm_gruen", (.08, .45, .20), None, 1, .3, glueh=1.4); stoff("heizdecke", (.020, .030, .060), "t_schmutz", .3, .8); stoff("beton_hell", (.45, .45, .46), "concrete_floor_02", 2.4, .8)
    kasten((2 * X, .1, H - V), (0, -.05, (H + V) / 2), "boden", fase=0); [kasten((.012, .002, H - V), (x, .0006, (H + V) / 2), "fuge", fase=0) for x in np.arange(-4.5, 5, 1.5)]; [kasten((2 * X, .002, .012), (0, .0006, z), "fuge", fase=0) for z in np.arange(-3, 3.6, 1.5)]
    for s in (-1, 1): [kasten((.012 if q else .07, .003, 6.1), (s * 2.35 + d, .001, -.3), "leiste", fase=0) for q, d in ((0, -1.25), (0, 1.25))]
    kasten((2 * X, .1, H - V), (0, HH + .05, (H + V) / 2), "decke", fase=0); [kasten((2 * X, .12, .10), (0, HH - .06, z), "stahl_dunkel", fase=.005) for z in (-2.6, -.9, .8, 2.5)]; [rohr([(x, HH - .16, V), (x, HH - .16, H)], .045, "alu", n=10) for x in (-4.4, 4.4)]
    for s in (-1, 1): kasten((.1, HH, H - V), (s * (X + .05), HH / 2, (H + V) / 2), "wand", fase=0); kasten((.02, 1.05, H - V), (s * (X - .01), .525, (H + V) / 2), "wand_marin", fase=0); kasten((.026, .05, H - V), (s * (X - .013), 1.075, (H + V) / 2), "leiste", fase=0); schild("ADLER", (s * (X - .012), 2.15, .1), 2.6, (.90, .90, .88), ry=-s * math.pi / 2, grund=(.10, .20, .42))
    kasten((2 * X, HH, .1), (0, HH / 2, H + .05), "wand_marin", fase=0); kasten((2 * X, .05, .02), (0, 1.075, H - .01), "leiste", fase=0); schild("ADLER MOTORSPORT", (0, 2.55, H - .012), 4.2, (.90, .90, .88), ry=math.pi, grund=(.10, .20, .42))
    # Lichtgerüst über beiden Plätzen
    for s in (-1, 1):
        for dx in (-1.15, 1.15): kasten((.16, .06, 5.0), (s * 2.35 + dx, 2.86, -.4), "alu", fase=.01); kasten((.11, .010, 4.8), (s * 2.35 + dx, 2.825, -.4), "panel", fase=0)
        for z in (-2.7, 1.9): kasten((2.4, .07, .09), (s * 2.35, 2.90, z), "alu", fase=.008); [zyl(.010, .40, (s * 2.35 + d, 3.1, z), "stahl", n=8) for d in (-1, 1)]
        schild("VARGA" if s > 0 else "SPATZ", (s * 2.35, 2.62, -2.75), .95, (.90, .90, .88), ry=0, grund=(.10, .20, .42)); rohr([(s * 2.35, 2.86, 1.6), (s * 2.2, 2.2, 1.9), (s * 2.35, 1.1, 2.2), (s * 2.35, .35, 2.45)], .016, "schwarz", n=8)
    # Rückwand: Schränke, Bildschirme, Reifen in Heizdecken
    for x in (-3.6, -2.4, 2.4, 3.6): kasten((1.1, .92, .55), (x, .47, H - .30), "wand_marin", fase=.01); kasten((1.14, .04, .60), (x, .95, H - .30), "alu", fase=.006); [(kasten((1.02, .19, .012), (x, .16 + .21 * i, H - .58), "blau", fase=.004), kasten((.40, .016, .02), (x, .22 + .21 * i, H - .592), "chrom")) for i in range(4)]
    for i, x in enumerate((-.95, 0, .95)): kasten((.86, .52, .05), (x, 1.70, H - .10), "schwarz", fase=.008); kasten((.80, .46, .004), (x, 1.70, H - .128), "schwarz", fase=0); [kasten((.70 * rs.uniform(.3, 1), .018, .003), (x + .02, 1.88 - .045 * k, H - .131), ("schirm_blau", "schirm_gruen", "schirm_blau", "leiste")[int(rs.rand() * 4)], fase=0) for k in range(9)]
    kasten((3.0, .05, .55), (0, .92, H - .32), "alu", fase=.006); kasten((2.9, .86, .06), (0, .45, H - .10), "wand_marin"); [kasten((.42, .025, .15), (x, .955, H - .38), "schwarz", fase=.005) for x in (-.95, 0, .95)]
    for s in (-1, 1): [zyl(.36, .40, (s * (X - .55), .21 + .42 * i, 1.6), "heizdecke", n=36, fase=.03) for i in range(3)]; [kasten((.05, .10, .02), (s * (X - .92), .25 + .42 * i, 1.6), "lampe_rot", fase=0) for i in range(3)]; [zyl(.36, .40, (s * (X - .55), .21 + .42 * i, .75), "heizdecke", n=36, fase=.03) for i in range(3)]; zyl(.11, .55, (s * (X - .25), .28, -1.6), "rot", n=20); zyl(.03, .1, (s * (X - .25), .60, -1.6), "schwarz", n=10)
    for s in (-1, 1): kasten((.5, .10, 1.0), (s * 4.55, .08, -2.6), "stahl_dunkel", fase=.02); rohr([(s * 4.55, .12, -2.2), (s * 4.55, .9, -1.9)], .018, "alu", n=8) # Wagenheber
    # Wagen in der Mitte mit Lenkrad, Helm und Handschuhen
    kasten((.86, .04, .50), (0, .92, .55), "alu", fase=.01); kasten((.80, .72, .44), (0, .52, .55), "wand_marin", fase=.012); [(kasten((.74, .15, .012), (0, .26 + .18 * i, .775), "blau", fase=.004), kasten((.30, .014, .018), (0, .31 + .18 * i, .788), "chrom")) for i in range(4)]; [zyl(.055, .04, (x, .06, z), "gummi", achse="x", n=18) for x in (-.36, .36) for z in (.37, .73)]; kasten((.88, .012, .52), (0, .943, .55), "gummi", fase=.004)
    # Vorn: Sturz, Boxengasse, Kommandostand, Strecke, Tribüne, Flutlicht
    kasten((2 * X + .4, .75, .25), (0, HH - .30, V - .10), "wand_marin", fase=.01); [kasten((.30, HH, .30), (x, HH / 2, V - .10), "wand", fase=.01) for x in (-X - .05, X + .05)]; schild("MONTE VELORA", (0, HH - .28, V - .235), 2.6, (.90, .90, .88), ry=math.pi, grund=(.03, .03, .04))
    for a, b, y, st in ((V, -9.2, -.012, "asphalt_alt"), (-9.8, -13, -.012, "beton_hell"), (-13, -27, -.012, "asphalt_alt")): flaeche([[(x, y, z) for x in np.linspace(-60, 60, 16)] for z in np.linspace(a, b, 5)], st, eigen=f)
    kasten((120, .004, .12), (0, -.008, -5.4), "wand", fase=0, eigen=f); kasten((120, 1.05, .30), (0, .50, -9.5), "beton_hell", fase=.03, eigen=f); kasten((120, .10, .32), (0, 1.06, -9.5), "leiste", fase=0, eigen=f)
    for x0 in (-9., 0., 9.): kasten((2.8, .10, 1.2), (x0, 2.45, -9.9), "wand_marin", eigen=f); [kasten((.06, 1.5, .06), (x0 + d, 1.75, -10.3), "alu", eigen=f) for d in (-1.3, 1.3)]; [(kasten((.60, .38, .04), (x0 - .95 + .64 * i, 1.75, -9.75), "schwarz", eigen=f), kasten((.54, .32, .01), (x0 - .95 + .64 * i, 1.75, -9.725), ("schirm_blau", "schirm_gruen")[i % 2], eigen=f, fase=0)) for i in range(4)]
    kasten((120, 1.1, .3), (0, .53, -27.2), "beton_hell", eigen=f); [kasten((120, .55, 1.0), (0, 1.8 + .62 * i, -31 - 1.0 * i), "beton_hell", fase=0, eigen=f) for i in range(14)]; flaeche([[(x, 2.15 + .62 * i + d, -30.55 - 1.0 * i) for x in np.linspace(-58, 58, 30)] for i in range(14) for d in (0, .62)], "menge", eigen=f)
    kasten((120, .4, 15), (0, 14.5, -38), "stahl_dunkel", eigen=f, rx=.06); [kasten((.35, 14, .35), (x, 7, -45.5), "stahl_dunkel", eigen=f) for x in range(-55, 56, 11)]; [kasten((3.0, .16, .3), (x, 13.6, -30.8), "flut", eigen=f, fase=0) for x in range(-48, 49, 12)]
    for x in (-38, -14, 16, 40): zyl(.22, 24, (x, 12, -29), "stahl_dunkel", n=10, eigen=f); [kasten((.55, .45, .1), (x - 1.4 + .7 * (i % 5), 23.3 + .7 * (i // 5), -28.8), "flut", eigen=f, rx=.5) for i in range(10)]
    [lampe((s * 2.35, 2.72, -.4), 210, (.96, .98, 1.), ziel=(s * 2.35, 0, -.4), winkel=165, radius=.45, haupt=True) for s in (-1, 1)]; lampe((0, 2.9, 2.2), 60, (1., .95, .88), radius=.5); lampe((0, 7., -9.), 900, (.80, .88, 1.), radius=.8)
    anker("spieler", (0, 0, 1.25)); anker("wagen_l", (-2.35, 0, -.35)); anker("wagen_r", (2.35, 0, -.35)); anker("tisch", (0, .950, .55))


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
    rs = np.random.RandomState(31); f = "fern"; stoff("erde", (.40, .33, .26), "gravel_floor_02", 1.3, .95, nor=1.4); stoff("gras", (.45, .50, .40), "leafy_grass", 2.4, .95); stoff("rinde", (.62, .47, .33), "t_schmutz", .16, .95, nor=2.); stoff("schnitt", (.62, .45, .27), "t_holz", .5, .8); stoff("kohle", (.022, .020, .019), "t_schmutz", .12, .95, nor=3.); stoff("glut", (1., .22, .03), "t_schmutz", .10, .9, glueh=2.4); stoff("stein", (.36, .35, .34), "concrete_floor_02", .6, .9); stoff("fenster", (1., .62, .27), None, 1, .4, glueh=1.3); stoff("plane_weiss", (.66, .66, .64), "t_schmutz", 2.2, .5); stoff("latte_rot", (.50, .08, .05), "t_holz", .5, .75); stoff("latte_weiss", (.70, .69, .65), "t_holz", .5, .75); stoff("ferne", (1., .66, .34), None, 1, .5, glueh=9.)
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


# ------------------------------------------------------------ Der Platz an Rolfs Kartbahn, Sommerabend. Blick -z auf die Zielgerade, Fahrtrichtung +x
def klappstuhl(at, ry, st="stuhl_gruen"):
    """Alter Klappstuhl mit Holzlatten, Lehne bei +z"""
    c, s = math.cos(ry), math.sin(ry); P = lambda x, y, z: (at[0] + c * x + s * z, at[1] + y, at[2] - s * x + c * z)
    [kasten((.40, .016, .072), P(0, .450 + .004 * i, -.17 + .088 * i), st, ry=ry, rx=-.03, fase=.004) for i in range(5)]; [kasten((.40, .078, .014), P(0, .70 + .10 * i, .235 + .030 * i), st, ry=ry, rx=.28, fase=.004) for i in range(2)]
    for x in (-.205, .205): rohr([P(x, .012, -.24), P(x, .44, .13), P(x, .86, .285)], .0095, "stahl_dunkel", n=8, weich=False); rohr([P(x * .92, .012, .26), P(x * .92, .435, -.20)], .0095, "stahl_dunkel", n=8, weich=False)
    for y, z in ((.012, -.24), (.012, .26), (.20, -.075)): rohr([P(-.205, y, z), P(.205, y, z)], .0085, "stahl_dunkel", n=8)


def kartplatz():
    rs = np.random.RandomState(71); f = "fern"
    HIMMEL.update(farbe=[.86, .62, .52], staerke=.50, nebel=[1.05, .50, .19], dichte=.0050, sonne=[-.80, .27, .42], kraft=.10, bild="augustabend")
    stoff("sand", (.62, .52, .40), "gravel_floor_02", 1.5, .95, nor=1.3); stoff("gras", (.62, .62, .42), "leafy_grass", 2.4, .95); stoff("asphalt", (.36, .35, .35), "asphalt_track", 2.6, .75); stoff("weiss_alt", (.62, .61, .57), "t_schmutz", .6, .8); stoff("schwarz_alt", (.05, .05, .05), "t_schmutz", .6, .8); stoff("rinde", (.36, .40, .42), "t_holz", .5, .95); stoff("latte_rot", (.50, .08, .05), "t_holz", .5, .85); stoff("latte_weiss", (.70, .69, .65), "t_holz", .5, .85)
    stoff("stroh", (.92, .92, .92), "t_stroh", .55, .95); stoff("schnur_rot", (.30, .10, .04), None, 1, .8); stoff("blech", (.40, .43, .42), "t_schmutz", 1.6, .5); stoff("rost", (.30, .12, .06), "t_schmutz", 1.2, .8); stoff("kiosk", (.60, .56, .44), "t_schmutz", 1.4, .8); stoff("fenster", (1., .72, .36), None, 1, .4, glueh=2.4); stoff("lampion", (1., .66, .30), None, 1, .5, glueh=6.); stoff("stuhl_gruen", (.10, .27, .17), "t_holz", .4, .55); stoff("ferne", (.13, .14, .13), None, 1, 1.); stoff("bank", (.62, .70, .72), "t_holz", .7, .8); stoff("bank_gruen", (.05, .17, .09), "t_schmutz", .5, .5)
    h = lambda x, z: (.010 * math.sin(2.3 * x + 1) * math.sin(1.9 * z) + .006 * math.sin(6 * x + 5 * z)) * min(1, max(0, (z + 1.5) / .5), max(0, (7 - z) / 1.), max(0, (9 - abs(x)) / 1.))
    flaeche([[(x, h(x, z), z) for x in np.linspace(-9, 9, 73)] for z in np.linspace(7, -1.5, 40)], "sand"); flaeche([[(x, .012 * math.sin(x * 3 + z * 7), z) for x in np.linspace(-9, 9, 60)] for z in np.linspace(-1.5, -2.7, 7)], "gras"); flaeche([[(x, .0, z) for x in np.linspace(-9, 9, 10)] for z in np.linspace(-2.7, -10.7, 6)], "asphalt")
    for a, b in ((-75, -9), (9, 75)):
        for z0, z1, st in ((30, -1.5, "sand" if a > 0 else "gras"), (-1.5, -2.7, "gras"), (-2.7, -10.7, "asphalt")): flaeche([[(x, 0, z) for x in np.linspace(a, b, 8)] for z in np.linspace(z0, z1, 6)], st, eigen=f)
    flaeche([[(x, 0, z) for x in np.linspace(-9, 9, 5)] for z in (30, 18, 7)], "gras", eigen=f); flaeche([[(x, .5 * max(0, (-z - 15) / 12), z) for x in np.linspace(-75, 75, 24)] for z in (-10.7, -15, -27, -45, -80)], "gras", eigen=f)
    [kasten((.42, .004, .5), (-2.42 + .42 * r, .001, -2.95 - k * .5), "weiss_alt" if (r + k) % 2 else "schwarz_alt", fase=0) for r in range(3) for k in range(15)] # Ziellinie
    [kasten((18, .003, .10), (0, .001, z), "weiss_alt", fase=0) for z in (-2.85, -10.55)]
    # Bogen über der Linie
    [zyl(.12, 4.6, (-2.0, 2.3, z), "rinde", n=14) for z in (-2.05, -11.7)]; kasten((.18, .20, 9.9), (-2.0, 4.45, -6.87), "rinde", fase=.02); [(kasten((.05, .95, 7.2), (-2.0, 3.75, -6.87), "latte_rot", fase=.01), schild("KARTBAHN BRANDNER", (-2.0 + s * .030, 3.75, -6.87), 5.6, (.86, .84, .76), ry=s * math.pi / 2, grund=(.42, .06, .04))) for s in (-1, 1)]
    # Geländer zum Platz mit zwei Durchgängen, Strohballen davor
    for x in np.arange(-9, 8.9, 2.):
        if -5 <= x < -3 or 3 <= x < 5: continue
        zyl(.05, .92, (x, .45, -1.75), "rinde", n=10); zyl(.05, .92, (x + 2, .45, -1.75), "rinde", n=10); kasten((2.05, .12, .035), (x + 1, .47, -1.71), "bank", rz=.006 * rs.randn(), fase=.006); kasten((2.06, .045, .13), (x + 1, .92, -1.75), "bank", rz=.004 * rs.randn(), fase=.008)
    def halme(x, z, ry, e): # Strohballen, nicht ganz gerade
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.); bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=5, use_grid_fill=True)
        for v in bm.verts:
            c = v.co; k = [1 - .045 * max(0, abs(c[(a + 1) % 3]) * 2) ** 6 * max(0, abs(c[(a + 2) % 3]) * 2) ** 6 for a in range(3)]; g = 1 - .045 * math.exp(-((abs(c.x) * .94 - .22) / .035) ** 2); c.x *= .94 * k[0]; c.y *= .48 * k[1] * g; c.z *= .46 * k[2] * g; v.co = c + Vector(rs.randn(3)) * .0045
        bm.transform(Matrix.Translation(B((x, .232, z))) @ dreh(ry)); objekt(bm, "stroh", eigen=e, glatt=True)
    ballen = lambda x, z, ry, e=None: (halme(x, z, ry, e), [kasten((.016, .452, .472), (x + d * math.cos(ry), .23, z - d * math.sin(ry)), "schnur_rot", ry=ry, fase=.03, eigen=e) for d in (-.22, .22)])
    [ballen(x, -2.22, .06 * rs.randn()) for x in np.arange(-8.4, 8.6, 1.03) if not (-5.5 < x < -2.5 or 2.5 < x < 5.5)]; [ballen(x, -11.15, .08 * rs.randn(), f if abs(x) > 9 else None) for x in np.arange(-30, 31, 1.03) if int(x / 7) % 3]
    for x in np.arange(-60, 61, 2.4): kasten((.11, 1.3, .11), (x, .6, -12.5), "rinde", eigen=f); [kasten((2.4, .13, .04), (x + 1.2, y, -12.45), "bank", eigen=f, rz=.008 * rs.randn()) for y in (.45, .95)]
    for x0 in (-13.5, 11.5): # Reifenstapel am Ende der Geraden
        for i in range(7): [zyl(.27, .20, (x0 + .56 * i * (1 if x0 > 0 else -1), .10 + .205 * k, -11.3), ("latte_weiss", "latte_rot", "gummi")[(i // 2 + k) % 3], eigen=f, n=16, fase=.04) for k in range(3)]
    # Klappstühle, dazwischen eine Kiste
    klappstuhl((-.36, 0, .22), .04); klappstuhl((.64, 0, .16), -.10); kiste((.15, .165, .02), (.40, .33, .32), "holz_hell", rs, .05)
    # Kiosk links
    kasten((5.2, 2.5, 3.0), (-8.8, 1.25, 6.2), "kiosk", ry=.0, fase=.02); kasten((5.9, .16, 3.9), (-8.8, 2.58, 6.2), "rost", fase=.02); kasten((3.6, 1.0, .04), (-8.8, 1.62, 4.69), "fenster", fase=0); [kasten((.07, 1.1, .08), (-8.8 + d, 1.62, 4.66), "weisslack") for d in (-1.85, -.6, .6, 1.85)]; kasten((4.2, .06, .55), (-8.8, 1.06, 4.45), "bank"); schild("LIMO  POMMES  EIS", (-8.8, 2.33, 4.68), 3.0, (.90, .86, .74), grund=(.42, .06, .04), ry=math.pi)
    for k in range(12): x0 = -11.1 + k * 4.6 / 12; flaeche([[(x0 + u * 4.6 / 12, 2.50 - .42 * v, 4.68 - 1.4 * v) for u in (0, 1)] for v in (0, .5, 1)], "latte_rot" if k % 2 else "latte_weiss", .012)
    for x, z in ((-5.6, 2.2), (6.6, 2.6)): # Bierbänke
        kasten((2.2, .04, .52), (x, .74, z), "bank", ry=.1, fase=.005); [kasten((2.2, .035, .25), (x + .062 * k, .45, z + .62 * k), "bank", ry=.1, fase=.005) for k in (-1, 1)]; [kasten((.05, .72 if k == 0 else .43, .4 if k == 0 else .2), (x + e + .062 * k, .36 if k == 0 else .215, z + .62 * k - .1 * e), "bank_gruen", ry=.1) for e in (-.8, .8) for k in (-1, 0, 1)]
    # Rolfs Halle rechts, das Tor ist zu
    X0, X1, Z0 = 9.5, 24, 5.; tor = (12.2, 16.8); welle = lambda x0, x1, z, y0, y1, st: flaeche([[(x, y, z + .022 * math.sin(x * 26)) for x in np.linspace(x0, x1, int((x1 - x0) * 26))] for y in (y1, y0)], st, eigen=f)
    welle(X0, tor[0], Z0, 0, 4.2, "blech"); welle(tor[1], X1, Z0, 0, 4.2, "blech"); welle(tor[0], tor[1], Z0, 3.3, 4.2, "blech"); [kasten((tor[1] - tor[0], .30, .05), ((tor[0] + tor[1]) / 2, .17 + .33 * i, Z0 + .10), "stahl_dunkel", eigen=f, fase=.02) for i in range(10)]; [kasten((.16, 3.4, .20), (x, 1.7, Z0), "latte_rot", eigen=f) for x in tor]
    flaeche([[(X0 + .022 * math.sin(z * 26), y, z) for z in np.linspace(Z0, Z0 + 11, 286)] for y in (4.2, 0)], "blech", eigen=f); flaeche([[(X0, 4.2 + (1.7 if k == 1 else 0), Z0 + 5.5 * k) for k in (0, 1, 2)], [(X0, 4.2, Z0 + 5.5 * k) for k in (0, 1, 2)]], "blech", eigen=f)
    for k in (0, 1): flaeche([[(x, 4.05 + 1.85 * (v if k == 0 else 1 - v) + .02 * math.sin(x * 20), Z0 - .6 + 6.1 * (k + v)) for v in (0, 1)] for x in np.linspace(X0 - .5, X1 + .5, 300)], "rost", eigen=f)
    schild("BRANDNER", (14.5, 3.75, Z0 - .05), 3.0, (.80, .77, .68), ry=math.pi, grund=(.30, .32, .31), eigen=f)
    for i in range(6): [zyl(.27, .20, (10.2 + .6 * (i % 3), .10 + .205 * k, 4.1 - .6 * (i // 3)), "gummi", eigen=f, n=16, fase=.04) for k in range(3 - i % 2)]
    # Lichterketten
    M = [(-7.2, 4.3, -1.5), (-1.8, 4.6, 5.8), (6.4, 4.3, -1.5), (9.4, 4.0, 5.2)]; [zyl(.06, m[1], (m[0], m[1] / 2, m[2]), "rinde", n=10) for m in M[:3]]
    for a, b in ((0, 1), (1, 2), (2, 3)):
        p, q = np.array(M[a]), np.array(M[b]); k = [p + (q - p) * t - np.array((0, 2.4 * t * (1 - t), 0)) for t in np.linspace(0, 1, 14)]; rohr(k, .007, "schwarz", n=5)
        for u in k[1:-1]: zyl(.013, .05, (u[0], u[1] - .03, u[2]), "schwarz", n=8); stein((u[0], u[1] - .085, u[2]), .034, "lampion", rs)
    flaeche([[(x, (7 + 5 * math.sin(x * .045 + 1) + 1.6 * math.sin(x * .16)) * k - .5, -95 - 8 * k) for x in np.linspace(-130, 130, 70)] for k in (1, 0)], "ferne", eigen=f)
    b = []
    for i in range(420):
        a, q = rs.rand() * 6.283, 17 + 42 * rs.rand() ** 1.3; x, z = q * math.cos(a), q * math.sin(a)
        if (z < -15.5 or z > 17 and not -4 < x < 3 or abs(x) > 34 and not -13 < z < 0 and z < 12 or x < -17 and z > 2.5 and x < -24) and all((x - c[0]) ** 2 + (z - c[1]) ** 2 > 2.3 ** 2 for c in b) and not (-1.15 < math.atan2(z, -x) < 0 and 0): b.append([round(x, 2), round(z, 2), round(rs.rand() * 6.28, 2), round(.8 + rs.rand() * .6, 2), int(rs.rand() < .5), round(rs.rand(), 2)])
    EXTRA["baeume"] = b; gr = []
    for i in range(900): x = rs.rand() * 24 - 12; z = -1.55 - 1.05 * rs.rand() if i % 3 else -11.7 - 2.5 * rs.rand(); gr.append([round(x, 2), round(z, 2), round(.08 + .15 * rs.rand(), 2)])
    EXTRA["gras"] = gr
    so = np.array(HIMMEL["sonne"]); so = so / np.linalg.norm(so); lampe(tuple(so * 80), 7.6e5, (1., .52, .19), ziel=(0, 0, 0), winkel=44, radius=.7, haupt=True, art="sonne")
    anker("spieler", (-.36, 0, .20)); anker("stuhl", (.64, .47, .14)); anker("kiste", (.15, .335, .02)); anker("nora", (1.95, 0, -1.30))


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
    e = "kartreifen"; rad((0, 0, 0), r=.14, b=.15, eigen=e, achse="y")
    e = "altlenkrad"; K = [(.138 * math.cos(a), .138 * math.sin(a), 0) for a in np.linspace(0, 2 * math.pi, 41)]; rohr(K, .0135, "wildleder", eigen=e, n=12, weich=False); [kasten((.115, .022, .004), (.07 * math.cos(a), .07 * math.sin(a), -.004), "alu", eigen=e, rz=a) for a in (0, math.pi, -math.pi / 2)]; drehform([(0, .006), (.028, .004), (.032, -.012), (0, -.012)], (0, 0, 0), "schwarz", achse="z", eigen=e)
    e = "klemmbrett"; kasten((.235, .006, .32), (0, 0, 0), "holz", eigen=e, fase=.002); kasten((.09, .012, .03), (0, .008, -.145), "chrom", eigen=e, fase=.003)
    e = "stift"; zyl(.0045, .135, (0, 0, 0), "blau", achse="z", eigen=e, n=10); zyl(.0046, .02, (0, 0, .058), "chrom", achse="z", eigen=e, n=10); zyl(.0040, .014, (0, 0, -.074), "chrom", achse="z", eigen=e, n=10, r2=.001)
    for e, st in (("helm", "helm_orange"), ("helm_elias", "helm_marin")): # Ursprung = unterer Rand, Gesicht nach -z
        def H_(a, t, d=0.): # a = Winkel um y ab vorn, t = 0 unten bis 1 oben
            y = -.105 + .245 * math.sin(t * math.pi / 2); r = max(0, 1 - (max(0, y + .01) / .152) ** 2) ** .5; k = .5 + .5 * math.cos(a); u = max(0, -y - .01) / .10; return ((.123 + d) * r * math.sin(a) * (1 - .10 * u), y + .108, -((.150 + d) * r * math.cos(a) + .030 * k ** 3 * min(1, u * 1.6)) + .008)
        A, T = np.linspace(-math.pi, math.pi, 73), np.concatenate([np.linspace(0, .16, 5), np.linspace(.17, .52, 9), np.linspace(.55, 1, 16)]); auf = lambda a, t: abs(a) < 1.25 and .165 < t < .53
        for a0, a1, t0, t1 in ((0, 72, 0, 5), (0, 72, 12, 29)): flaeche([[H_(A[i], T[j]) for i in range(a0, a1 + 1)] for j in range(t0, t1 + 1)], st, .008, eigen=e)
        for z in (-1, 1): flaeche([[H_(z * a, t) for a in np.linspace(1.22, math.pi, 24)] for t in np.linspace(T[5], T[12], 6)], st, .008, eigen=e)
        flaeche([[H_(a, t, .003) for a in np.linspace(-1.32, 1.32, 40)] for t in np.linspace(T[4], T[13], 8)], "visier", .002, eigen=e); [zyl(.013, .012, tuple(np.array(H_(z * 1.40, .36)) * (1.03, 1, 1)), "schwarz", achse="x", eigen=e, n=18) for z in (-1, 1)]
        flaeche([[H_(a, t, .0015) for a in np.linspace(-math.pi, math.pi, 60)] for t in (.66, .74)], "leiste" if e == "helm_elias" else "streifen_hell", .001, eigen=e); flaeche([[H_(a, t, -.012) for a in np.linspace(-math.pi, math.pi, 40)] for t in (0., .10)], "schwarz", .010, eigen=e)
        if e == "helm_elias": # Schrammen vom Asphalt
            rk = np.random.RandomState(6)
            for i in range(26): a, t = .7 + .5 * rk.randn(), .60 + .12 * rk.randn(); flaeche([[H_(a + u * (.10 + .25 * rk.rand()) , t + v * .006 + u * .05, .0016) for u in np.linspace(0, 1, 6)] for v in (0, 1)], "schramme", .0006, eigen=e)
    e = "tuer"; kasten((.75, 1.98, .035), (.375, 1.0, 0), "spind", eigen=e, fase=.004); [(rohr([(.68, 1.02, z * .018), (.68, 1.02, z * .055), (.58, 1.02, z * .06)], .009, "chrom", eigen=e, n=10), kasten((.045, .16, .006), (.68, 1.02, z * .020), "chrom", eigen=e, fase=.002)) for z in (-1, 1)]
    e = "wasser"; drehform([(0, 0), (.031, .002), (.033, .012), (.033, .070), (.030, .080), (.033, .090), (.033, .150), (.026, .178), (.013, .195), (.013, .206), (0, .206)], (0, 0, 0), "wasser", eigen=e, n=28); drehform([(.0335, .095), (.0338, .096), (.0338, .148), (.0335, .149)], (0, 0, 0), "etikett", eigen=e, n=28)
    e = "deckel"; drehform([(0, .016), (.0145, .016), (.0155, .013), (.0155, 0), (.0135, 0)], (0, 0, 0), "griff_blau", eigen=e, n=24); [kasten((.0012, .012, .0015), (.0156 * math.cos(a), .007, .0156 * math.sin(a)), "griff_blau", eigen=e, fase=0) for a in np.linspace(0, 6.28, 20, endpoint=False)]
    e = "handschuhe" # zwei Rennhandschuhe, flach übereinander, Finger nach -z
    for q, (ox, oy, oz, w) in enumerate(((-.035, .012, 0, .18), (.045, .034, -.012, -.42))):
        c_, s_ = math.cos(w), math.sin(w); P = lambda x, y, z: (ox + c_ * x + s_ * z, oy + y, oz - s_ * x + c_ * z); m = -1 if q else 1
        ring = lambda z, b, h, x0=0., y0=0.: [P(x0 + b * math.copysign(abs(math.cos(a)) ** .75, math.cos(a)), y0 + h * math.copysign(abs(math.sin(a)) ** .75, math.sin(a)), z) for a in np.linspace(0, 2 * math.pi, 25)]
        flaeche([ring(z, b, h) for z, b, h in ((.150, .036, .013), (.149, .040, .015), (.105, .037, .013), (.080, .033, .011), (.060, .040, .012), (.020, .046, .013), (-.020, .046, .012), (-.040, .043, .010), (-.048, .036, .004))], "handschuh", eigen=e)
        for k, (x, l) in enumerate(((-.034, .062), (-.0115, .072), (.0115, .068), (.034, .052))): rohr([P(m * x, .001 * k, -.030), P(m * x * 1.10, .003, -.045 - l * .5), P(m * x * 1.14, -.003, -.045 - l)], .0108, "handschuh", eigen=e, n=12); drehform([(.0108, 0), (.0085, .006), (0, .010)], P(m * x * 1.14, -.003, -.045 - l), "handschuh", n=12, eigen=e)
        rohr([P(m * -.036, 0, .030), P(m * -.058, .002, .004), P(m * -.066, -.002, -.026)], .0118, "handschuh", eigen=e, n=12); kasten((.050, .004, .022), P(0, .0145, .118), "leiste", eigen=e, fase=.0015)
    e = "thermos"; drehform([(0, 0), (.040, 0), (.043, .006), (.043, .205), (.034, .225), (.030, .232), (0, .232)], (0, 0, 0), "gruen", eigen=e, n=32); [drehform([(.0432, y), (.0438, y + .001), (.0438, y + .011), (.0432, y + .012)], (0, 0, 0), "chrom", eigen=e, n=32) for y in (.012, .192)]
    e = "thermosdeckel"; drehform([(0, .058), (.030, .058), (.034, .052), (.035, 0), (.032, 0), (.031, .050), (0, .052)], (0, 0, 0), "alu", eigen=e, n=32)
    e = "stoppuhr" # Zifferblatt nach +y, Krone nach -z
    drehform([(0, -.007), (.022, -.007), (.0275, -.003), (.0275, .004), (.0255, .0065), (.0240, .0065), (.0240, .0045)], (0, 0, 0), "chrom", eigen=e, n=48); zyl(.0045, .010, (0, 0, -.031), "chrom", achse="z", eigen=e, n=14); zyl(.0068, .006, (0, 0, -.037), "stahl", achse="z", eigen=e, n=20, fase=.001); rohr([(.010 * math.cos(a), 0, -.038 - .010 * math.sin(a)) for a in np.linspace(-.5, math.pi + .5, 14)], .0011, "chrom", eigen=e, n=6)
    e = "armband"; drehform([(.0345, -.009), (.0360, -.009), (.0360, .009), (.0345, .009), (.0345, -.009)], (0, 0, 0), "etikett", eigen=e, n=36); kasten((.020, .020, .004), (0, 0, .037), "griff_blau", eigen=e, fase=.002)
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
    leer = i.copy(); vogel(182, 210, .80, 1, (112, 66, 38), (150, 98, 60)); s = vogel(492, 248, .56, -1, (60, 74, 110), (110, 128, 168)); s([(270, -300), (298, -330), (326, -300), (270, -232), (212, -300), (242, -330), (270, -300)], (200, 40, 50), 4.6)
    i.filter(ImageFilter.GaussianBlur(.7)).save(OUT + "t_spatz.jpg", quality=92)
    i = leer; d = ImageDraw.Draw(i); vogel(178, 225, .64, 1, (112, 66, 38), (150, 98, 60)); vogel(462, 225, .64, -1, (60, 74, 110), (110, 128, 168)); i.filter(ImageFilter.GaussianBlur(.7)).save(OUT + "t_spatz2.jpg", quality=92) # zehn Jahre später: gleich groß


def menge():
    """Zuschauer bei Nacht: Köpfe und Jacken in Reihen, hier und da ein Handylicht. t_menge.jpg"""
    from PIL import Image, ImageDraw, ImageFilter
    rs = np.random.RandomState(14); i = Image.new("RGB", (1024, 1024), (14, 15, 19)); d = ImageDraw.Draw(i)
    for z in range(16):
        for k in range(46):
            if rs.rand() < .07: continue
            x, y = (k + .5 * (z % 2) + .2 * rs.randn()) * 22.3, z * 64 + 14 + 6 * rs.rand(); c = np.array([(150, 40, 30), (30, 50, 120), (170, 170, 165), (60, 60, 66), (190, 110, 30), (40, 90, 60)][rs.randint(6)]) * rs.uniform(.25, .8); h = np.array((190, 140, 110)) * rs.uniform(.3, .85); d.rounded_rectangle((x - 10, y + 15, x + 10, y + 56), 6, tuple(c.astype(int))); d.ellipse((x - 6, y, x + 6, y + 16), tuple(h.astype(int)))
            if rs.rand() < .05: d.rectangle((x + 4, y + 16, x + 8, y + 22), (235, 240, 255))
    i.filter(ImageFilter.GaussianBlur(.8)).save(OUT + "t_menge.jpg", quality=88)


def zifferblatt():
    """t_uhr.jpg: Zifferblatt von Rolfs Stoppuhr, 60 Sekunden, kleiner Kreis für die Minuten"""
    from PIL import Image, ImageDraw, ImageFont, ImageFilter
    n = 1024; m = n / 2; i = Image.new("RGB", (n, n), (232, 226, 206)); d = ImageDraw.Draw(i); F = lambda g: ImageFont.truetype(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/fonts/BarlowCondensed-SemiBold.ttf"), g); sw = (28, 27, 26)
    for k in range(300): a = k / 300 * 2 * math.pi; l, b = (.13, 11) if k % 25 == 0 else (.085, 6) if k % 5 == 0 else (.045, 3); d.line((m + m * .95 * math.sin(a), m - m * .95 * math.cos(a), m + m * (.95 - l) * math.sin(a), m - m * (.95 - l) * math.cos(a)), sw, b)
    for k in range(12): a = k / 12 * 2 * math.pi; t = str(k * 5 or 60); q = d.textbbox((0, 0), t, font=F(118)); d.text((m + m * .68 * math.sin(a) - (q[0] + q[2]) / 2, m - m * .68 * math.cos(a) - (q[1] + q[3]) / 2), t, (170, 30, 20) if k == 0 else sw, font=F(118))
    d.ellipse((m - 92, m + 78, m + 92, m + 262), None, sw, 4); [d.line((m + 90 * math.sin(a), m + 170 - 90 * math.cos(a), m + 74 * math.sin(a), m + 170 - 74 * math.cos(a)), sw, 4) for a in np.arange(15) / 15 * 2 * math.pi]
    rs = np.random.RandomState(2); a = np.asarray(i).astype(np.float32) * (.90 + .10 * rauschen(n, 6, rs, 5)[..., None]); Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.7)).resize((512, 512), Image.LANCZOS).save(OUT + "t_uhr.jpg", quality=93)


def strohbild():
    """t_stroh.jpg: gepresste Halme, kreuz und quer"""
    from PIL import Image, ImageDraw
    n = 1024; rs = np.random.RandomState(6); i = Image.new("RGB", (n, n), (70, 52, 26)); d = ImageDraw.Draw(i)
    for k in range(9000):
        x, y, a, l = rs.rand() * n, rs.rand() * n, rs.randn() * .45 + (math.pi / 2 if rs.rand() < .12 else 0), 30 + 90 * rs.rand(); q = .45 + .55 * k / 9000 * rs.uniform(.75, 1.); f = tuple(int(c * q * w) for c, w in zip((214, 184, 118), rs.uniform(.93, 1.05, 3))); b = 3 + int(rs.rand() * 4)
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                p = (x + ox, y + oy, x + ox + l * math.cos(a), y + oy + l * math.sin(a))
                if -130 < p[0] < n + 130 and -130 < p[1] < n + 130: d.line(p, f, b)
    i.resize((512, 512), Image.LANCZOS).save(OUT + "t_stroh.jpg", quality=90)


def blaetter():
    """Papier und Tafeln aus „Unter der Plane“: t_brett.jpg (Instrumente mit Namensband), t_vertrag.jpg, t_name.jpg (Unterschrift, schwarz auf weiß)"""
    from PIL import Image, ImageDraw, ImageFont, ImageFilter
    rs = np.random.RandomState(12); F = lambda n, g: ImageFont.truetype(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/fonts/BarlowCondensed-" + n + ".ttf"), g)
    def koernig(i, k): a = np.asarray(i).astype(np.float32); return Image.fromarray(np.clip(a * (1 - k * rauschen(max(i.size), 60, rs, 4)[:i.size[1], :i.size[0], None]), 0, 255).astype(np.uint8))
    w, h = 1440, 472; i = Image.new("RGB", (w, h), (26, 26, 28)); d = ImageDraw.Draw(i); hell = (225, 220, 200)
    def uhr(x, y, r, bis, schritt, wert, rot, text):
        d.ellipse((x - r - 10, y - r - 10, x + r + 10, y + r + 10), (120, 118, 112)); d.ellipse((x - r, y - r, x + r, y + r), (12, 12, 13)); W = lambda v: math.radians(135 + 270 * v / bis)
        for v in np.arange(0, bis + .01, schritt / 2):
            c, s, g = math.cos(W(v)), math.sin(W(v)), abs(v / schritt - round(v / schritt)) < .01; q = .80 if g else .87; d.line((x + c * r * q, y + s * r * q, x + c * r * .95, y + s * r * .95), (200, 40, 25) if v >= rot else hell, max(2, int(r * (.035 if g else .02))))
            if g: f = F("SemiBold", int(r * .24)); t = str(int(round(v))); b = d.textbbox((0, 0), t, font=f); d.text((x + c * r * .60 - b[2] / 2, y + s * r * .60 - (b[1] + b[3]) / 2), t, hell, font=f)
        f = F("Medium", int(r * .17)); b = d.textbbox((0, 0), text, font=f); d.text((x - b[2] / 2, y + r * .62), text, (150, 146, 132), font=f); c, s = math.cos(W(wert)), math.sin(W(wert)); d.polygon([(x - s * r * .04, y + c * r * .04), (x + c * r * .82, y + s * r * .82), (x + s * r * .04, y - c * r * .04), (x - c * r * .15, y - s * r * .15)], (225, 70, 30)); d.ellipse((x - r * .09, y - r * .09, x + r * .09, y + r * .09), (50, 50, 52))
    uhr(720, 215, 185, 12, 2, 0, 10.5, "x 1000 U/min"); uhr(300, 180, 118, 120, 40, 0, 105, "WASSER °C"); uhr(1140, 180, 118, 8, 2, 0, 99, "ÖL bar")
    d.rectangle((140, 372, 462, 440), (20, 44, 120)); f = F("SemiBold", 56); d.text((172, 372), "A. SEIDEL", (235, 235, 235), font=f); [d.ellipse((x, 390, x + 34, 424), c) for x, c in ((1010, (150, 25, 18)), (1090, (170, 120, 20)), (1170, (40, 90, 45)))]; d.text((1240, 380), "ZÜND.", hell, font=F("Medium", 40)); koernig(i, .35).save(OUT + "t_brett.jpg", quality=92)
    # Handschrift: Linien aus Punkten, weich verbunden
    def schrift(d, P, ox, oy, m, c, b):
        for z in P:
            z = np.array(z, float); t = np.linspace(0, len(z) - 1, len(z) * 16); k = np.arange(len(z)); g = np.exp(-(t[:, None] - k) ** 2 / .32); q = (g @ z) / g.sum(1, keepdims=True)
            for (x0, y0), (x1, y1) in zip(q, q[1:]): d.line((ox + x0 * m, oy - y0 * m, ox + x1 * m, oy - y1 * m), c, b)
    ELIAS = [[(9, 17), (3, 19), (0, 15), (4, 11), (8, 11), (2, 9), (-1, 4), (4, 0), (12, 2), (18, 10), (20, 19), (17, 20), (16, 8), (19, 1), (23, 5), (25, 8), (25, 2), (29, 2), (34, 8), (30, 8), (29, 3), (33, 1), (36, 8), (36, 2), (41, 2), (45, 8), (42, 3), (47, 1), (52, 3)], [(24, 13), (25, 14)], [(56, 18), (60, 1), (67, 19), (66, 12)], [(75, 7), (70, 8), (69, 2), (75, 3), (76, 8), (77, 2), (82, 2), (83, 8), (88, 7), (89, 3), (95, 7), (90, 7), (90, 2), (95, 3), (96, 8), (94, -9), (88, -8), (98, 1), (104, 7), (100, 7), (100, 2), (105, 3), (106, 7), (108, 1), (130, 5)]]
    SPATZ = [[(15, 20), (8, 23), (3, 17), (10, 11), (14, 4), (7, -1), (0, 3)], [(20, 9), (17, -13), (20, 6), (26, 9), (28, 3), (23, -1), (20, 2)], [(39, 7), (33, 9), (31, 2), (37, 1), (40, 8), (41, 0), (47, 5), (52, 22), (49, 4), (52, 0), (58, 3), (59, 9), (68, 9), (59, 0), (69, 1), (84, 6), (100, 4)], [(44, 13), (62, 14)]]
    n = Image.new("RGB", (920, 272), (255, 255, 255)); schrift(ImageDraw.Draw(n), SPATZ, 100, 185, 7.2, (0, 0, 0), 9); n.filter(ImageFilter.GaussianBlur(1.2)).save(OUT + "t_name.jpg", quality=92)
    w, h = 1050, 1350; i = Image.new("RGB", (w, h), (238, 235, 226)); d = ImageDraw.Draw(i); sw = (32, 32, 38); d.text((90, 80), "ADLER MOTORSPORT", (20, 40, 95), font=F("BoldItalic", 84)); d.line((90, 190, 960, 190), (205, 90, 25), 6); d.text((90, 220), "Fahrervertrag Formel 1", sw, font=F("SemiBold", 64)); y = 330
    for t in ("1. Das Team stellt zwei Autos. Beide sind gleich.", "2. Beide Fahrer bekommen dieselben Teile am selben Tag.", "3. Geld gibt es, wenn welches da ist.", "4. Kaffee gibt es keinen.", "5. Wer fährt, fährt für sich und den anderen.", "6. Kündigen kann man jederzeit. Man muss es Ruth", "    aber ins Gesicht sagen."): d.text((90, y), t, sw, font=F("Medium", 44)); y += 66
    for y, n_ in ((980, "Fahrer 1"), (1205, "Fahrer 2")): d.line((330, y + 52, 960, y + 52), sw, 3); d.text((90, y), n_, sw, font=F("Medium", 46))
    schrift(d, ELIAS, 400, 1015, 3.7, (18, 34, 110), 6); koernig(i, .10).filter(ImageFilter.GaussianBlur(.5)).save(OUT + "t_vertrag.jpg", quality=92)
    i = Image.new("RGB", (w, h), (238, 235, 226)); d = ImageDraw.Draw(i); d.text((90, 80), "ADLER MOTORSPORT", (20, 40, 95), font=F("BoldItalic", 84)); d.line((90, 190, 960, 190), (205, 90, 25), 6); d.text((90, 220), "Fahrervertrag Formel 1", sw, font=F("SemiBold", 64)); y = 330 # nach dem Finale: ein Auto, eine Zeile
    for t in ("1. Das Team stellt ein Auto.", "2. Das andere bleibt, wo es ist.", "3. Geld gibt es jetzt.", "4. Kaffee auch.", "5. Wer nicht mehr fahren will, muss nicht.", "6. Kündigen kann man jederzeit. Man muss es Ruth", "    aber ins Gesicht sagen."): d.text((90, y), t, sw, font=F("Medium", 44)); y += 66
    d.line((330, 1112, 960, 1112), sw, 3); d.text((90, 1060), "Fahrer", sw, font=F("Medium", 46)); koernig(i, .10).filter(ImageFilter.GaussianBlur(.5)).save(OUT + "t_vertrag2.jpg", quality=92)
    i = Image.new("RGB", (w, h), (238, 235, 226)); d = ImageDraw.Draw(i); d.text((90, 80), "ADLER MOTORSPORT", (20, 40, 95), font=F("BoldItalic", 84)); d.line((90, 190, 960, 190), (205, 90, 25), 6); d.text((90, 225), "Nach dem Unfall", sw, font=F("SemiBold", 64)); y = 350
    for t, u in (("Fahrer", "Elias Varga"), ("Strecke", "Passo Tormenta, Kurve 7"), ("Auto", "Totalschaden"), ("Kopf", "hart")): d.text((90, y), t, (90, 90, 96), font=F("Medium", 50)); d.text((330, y), u, sw, font=F("Medium", 50)); y += 82
    d.text((90, 800), "Kann der Fahrer fahren?", sw, font=F("SemiBold", 68))
    for x, t in ((285, "JA"), (765, "NEIN")): d.rectangle((x - 80, 975, x + 80, 1135), None, sw, 6); q = d.textbbox((0, 0), t, font=F("SemiBold", 84)); d.text((x - q[2] / 2, 1160), t, sw, font=F("SemiBold", 84))
    koernig(i, .10).filter(ImageFilter.GaussianBlur(.5)).save(OUT + "t_fahrtauglich.jpg", quality=92); i = Image.new("RGBA", (256, 256), (18, 34, 110, 0)); d = ImageDraw.Draw(i); schrift(d, [[(2, 3), (12, 13), (23, 25)], [(3, 24), (13, 12), (24, 2)]], 24, 226, 8, (18, 34, 110, 255), 17); i.save(OUT + "t_kreuz.png")


def schreibe(name, a):
    from PIL import Image
    s = float(max(np.percentile(a[..., :3].max(-1), 99.7), 1e-4)); q = np.sqrt(np.clip(a[..., :3] / s, 0, 1)); Image.fromarray((q[::-1] * 255 + .5).astype(np.uint8)).save(OUT + name, quality=93, method=5); return s


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True); ort = ARG["ort"]
    if not os.path.exists(OUT + "t_ziegel.jpg") or "tex" in ARG: texturen(); spatz(); blaetter(); menge(); zifferblatt(); strohbild()
    grundstoffe(); stoff("kruemmer", (.30, .22, .17), "t_schmutz", .3, .4, .8); stoff("lack_marin", (.006, .034, .14), "t_schmutz", 1.2, .30); stoff("lack_hell", (.70, .70, .67), "t_schmutz", 1.2, .30); stoff("lack_rot", (.60, .10, .04), "t_schmutz", 1.2, .32); stoff("handschuh", (.13, .13, .14), "t_schmutz", .2, .9); stoff("wildleder", (.035, .035, .038), "t_schmutz", .06, .95); stoff("band", (.55, .42, .26), "t_schmutz", .3, .45); stoff("karo", (1, 1, 1), "t_karo", .16, .95); stoff("klar", (.75, .78, .72), None, 1, .15); stoff("bremsoel", (.55, .32, .08), None, 1, .2); stoff("lappen", (.45, .10, .07), "t_schmutz", .2, .95); stoff("teig", (.74, .58, .36), "t_schmutz", .06, .85); [stoff(n, c, None, 1, g) for n, c, g in (("helm_orange", (.72, .20, .03), .22), ("helm_marin", (.012, .035, .12), .22), ("visier", (.012, .014, .018), .07), ("streifen_hell", (.72, .72, .68), .25), ("leiste", (.60, .20, .04), .3), ("schramme", (.52, .52, .50), .9), ("wasser", (.42, .55, .62), .08), ("etikett", (.80, .82, .84), .6), ("spind", (.33, .35, .38), .5)) if ort == "dinge"]; [stoff(n, c, x, k, .85) for n, c, x, k in (("rinde", (.30, .21, .14), "t_schmutz", .16), ("latte_rot", (.50, .08, .05), "t_holz", .5), ("latte_weiss", (.70, .69, .65), "t_holz", .5)) if ort == "dinge"]; stoff("gurt", (.50, .05, .04), "t_schmutz", .05, .8); stoff("reifen_weiss", (.55, .55, .53), "t_schmutz", .5, .8)
    globals()[ort](); info = dict(anker=ANKER, stoffe=STOFF, licht=[{k: v for k, v in l.items() if k != "o"} for l in LICHT], **EXTRA, **({"himmel": HIMMEL} if HIMMEL else {})); ex = []
    if TEILE:
        o = verbinde(TEILE, "ort"); ex.append(o); print("ORT", ort, len(o.data.polygons), "Flächen", flush=True); n = int(ARG.get("groesse", 2048)); o.data.uv_layers.new(name="Licht"); o.data.uv_layers.active = o.data.uv_layers["Licht"]; bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=.0012, area_weight=0., correct_aspect=False); bpy.ops.object.mode_set(mode="OBJECT")
        if "nobake" not in ARG:
            a, h = backe(o, n, int(ARG.get("proben", 96))); info["staerke"] = schreibe(ort + "_licht.webp", a); info["mittel"] = [float(x) for x in a[..., :3][a[..., :3].max(-1) > 1e-5].mean(0)]
            if h is not None: info["haupt"] = schreibe(ort + "_haupt.webp", h)
        if ort == "feuer": info["mindest"] = [.12, .085, .060] # so viel sieht das Auge im Dunkeln noch
        elif os.path.exists(OUT + ort + ".json"): info = {**json.load(open(OUT + ort + ".json")), **info}
    for k, v in BEWEGT.items(): ex.append(verbinde(v, k))
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in ex]; [setattr(o.data.uv_layers, "active_index", 0) for o in ex]
    bpy.ops.export_scene.gltf(filepath=OUT + ort + ".glb", export_format="GLB", use_selection=True, export_image_format="NONE", export_animations=False, export_yup=True, export_tangents=False); json.dump(info, open(OUT + ort + ".json", "w"), indent=1); print("FERTIG", ort, os.path.getsize(OUT + ort + ".glb") // 1024, "KB", {k: info.get(k) for k in ("staerke", "haupt", "mittel")}, flush=True)
