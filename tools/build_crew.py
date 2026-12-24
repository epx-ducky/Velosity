"""Mechaniker und Werkzeug für die Boxengasse, ganz aus Formeln, keine fremden Modelle.
Aufruf (Projektordner):  blender -b --factory-startup --python tools/build_crew.py
Ergebnis: assets/generated/{crew.glb,crew_col.png,crew_nor.png,crew_orm.png}
Der Körper ist eine geschlossene Fläche aus weich verschmolzenen Formen (Abstandsfunktion), nicht aus Einzelteilen.
Hier: x rechts, y vorn, z oben, Meter, Mann steht mit leicht abgespreizten Armen. crew_col Alpha = Teamfarbe."""
import bpy, math, os, subprocess
import numpy as np
import openvdb

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = os.path.join(ROOT, "assets/generated"); TMP = os.path.join(ROOT, ".tools/crew"); os.makedirs(TMP, exist_ok=True)
RES = 2048
V = lambda *a: np.array(a, float)
nrm = lambda a: a / np.linalg.norm(a)
ARM = nrm(V(.62, 0, -.78)); SH = V(.185, 0, 1.425); EL = SH + ARM * .285; WR = EL + ARM * .255; HD = WR + ARM * .10
HIP = V(.095, 0, .93); KN = V(.125, .015, .50); AN = V(.135, -.015, .095); TOE = V(.15, .165, .035)
JOINTS = {"huefte": (V(0, 0, .97), V(0, 0, 1.12), None), "brust": (V(0, 0, 1.12), V(0, 0, 1.47), "huefte"), "kopf": (V(0, 0, 1.47), V(0, .02, 1.74), "brust")}
for s, k in ((-1, "l"), (1, "r")):
    m = V(s, 1, 1)
    for n, a, b, p in (("oberarm", SH, EL, "brust"), ("unterarm", EL, WR, "oberarm_" + k), ("hand", WR, HD, "unterarm_" + k), ("schenkel", HIP, KN, "huefte"), ("wade", KN, AN, "schenkel_" + k), ("fuss", AN, TOE, "wade_" + k)): JOINTS[f"{n}_{k}"] = (a * m, b * m, p)


def seg(p, a, b):
    ab = b - a; t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1); return np.linalg.norm(p - a - t[..., None] * ab, axis=-1), t
def cone(p, a, b, ra, rb): d, t = seg(p, a, b); return d - ra - (rb - ra) * t
def ell(p, c, r): q = (p - c) / r; k = np.linalg.norm(q, axis=-1); return (k - 1) * min(r)
def smin(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def rbox(p, c, r, e): q = np.abs(p - c) - (np.array(r) - e); return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - e
def bump(x, c, w): return np.exp(-((x - c) / w) ** 2)
def noise(p, f, seed=0):   # weiches Rauschen
    g = np.random.default_rng(seed).random((32, 32, 32)); q = p * f; i = np.floor(q).astype(int); u = q - i; u = u * u * (3 - 2 * u); r = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1): r = r + g[(i[..., 0] + a) % 32, (i[..., 1] + b) % 32, (i[..., 2] + c) % 32] * np.abs(1 - a - u[..., 0]) * np.abs(1 - b - u[..., 1]) * np.abs(1 - c - u[..., 2])
    return r
def mir(p): return p * V(0, 1, 1) + np.abs(p[..., :1]) * V(1, 0, 0)


def folds(p):
    """Falten: Stauchfalten an Ellbogen, Knie, Hüfte und Bund, Zugfalten dazwischen. Meter, + = nach außen."""
    q = mir(p); n = noise(p, 9., 1) - .5; n2 = noise(p, 21., 2) - .5; h = 0
    da, ta = seg(q, SH, WR); la = ta * np.linalg.norm(WR - SH); arm = np.clip((.10 - da) / .04, 0, 1) * (ta > 0) * np.clip((q[..., 0] - .20) / .05, 0, 1)
    side = np.arctan2(q[..., 1], (q - SH) @ V(.78, 0, .62))
    h = h + arm * np.sin(la * 150 + 7 * n + 1.3 * np.sin(side)) * (.0045 * bump(la, .285, .075) + .0040 * bump(la, .50, .05) + .0022 * bump(la, .07, .06))
    dl, tl = seg(q, HIP, AN); z = q[..., 2]; leg = np.clip((.14 - dl) / .05, 0, 1) * np.clip((.90 - z) / .06, 0, 1); a2 = np.arctan2(q[..., 1], q[..., 0] - .12)
    h = h + leg * np.sin(z * 105 + 8 * n + 1.6 * np.sin(a2)) * (.0050 * bump(z, .50, .085) + .0055 * bump(z, .16, .06) + .0030 * bump(z, .82, .06))
    tor = np.clip((.21 - np.abs(p[..., 0])) / .05, 0, 1) * (z > .86)
    h = h + tor * np.sin(z * 95 + 9 * n + 2 * np.abs(p[..., 0]) * 9) * (.0045 * bump(z, 1.09, .05) + .0045 * bump(z, .94, .04)) + tor * .004 * n * bump(z, 1.25, .15)
    return h + .010 * n * .5 + .0045 * n2


def body(p):
    q = mir(p)
    d = ell(p, V(0, .005, 1.29), V(.178, .118, .235)); d = smin(d, ell(p, V(0, .035, 1.34), V(.15, .10, .12)), .05); d = smin(d, ell(p, V(0, 0, .99), V(.162, .125, .15)), .10)
    d = smin(d, cone(q, V(.04, -.01, 1.46), V(.175, 0, 1.425), .062, .072), .06); d = smin(d, cone(p, V(0, 0, 1.40), V(0, .005, 1.53), .062, .058), .04)
    a = smin(cone(q, SH, EL, .066, .053), cone(q, EL, WR + ARM * .005, .053, .040), .03); a = smin(a, ell(q, SH + V(.005, 0, -.005), V(.075, .075, .08)), .04)
    l = smin(cone(q, HIP, KN, .098, .070), cone(q, KN, AN + V(0, 0, .02), .068, .056), .04); l = smin(l, ell(q, V(.125, -.035, .37), V(.055, .06, .13)), .05); l = smin(l, ell(q, V(.09, -.06, .93), V(.095, .085, .10)), .05)
    d = smin(smin(d, l, .045), a, .045); d = d - folds(p) * .8
    d = d - .006 * np.clip(1 - np.abs(p[..., 2] - 1.055) / .026, 0, .35) / .35 * (np.abs(p[..., 0]) < .22)      # Gurt
    d = d - .010 * np.clip((.055 - np.linalg.norm((q - KN - V(0, .06, 0)) * V(1, .5, .8), axis=-1)) / .02, 0, 1)              # Knieschoner
    return np.maximum(d, -(p[..., 2] - .085))


def glove(p):
    d = np.maximum(cone(p, WR - ARM * .045, WR + ARM * .02, .050, .042), -((p - WR) @ ARM + .045)); X = nrm(np.cross(ARM, V(0, 1, 0))); f = V(0, 1, 0)   # Handrücken zeigt nach X
    if X[0] < 0: X = -X
    loc = lambda a, b, c: WR + ARM * a + f * b + X * c
    d = smin(d, rbox(np.stack([(p - WR) @ ARM, (p - WR) @ f, (p - WR) @ X], -1), V(.055, 0, .0), (.048, .044, .021), .018), .025)
    for i, y in enumerate((-.033, -.011, .011, .033)):     # Finger, halb zur Faust gekrümmt
        l = (.030, .034, .036, .033)[i]; a, b, c, e = loc(.092, y, .003), loc(.092 + l, y, -.010), loc(.092 + l * 1.05, y, -.042), loc(.092 + l * .35, y, -.058)
        g = np.minimum(np.minimum(cone(p, a, b, .0125, .0118), cone(p, b, c, .0118, .0112)), cone(p, c, e, .0112, .0100)); d = smin(d, g, .008)
    g = np.minimum(cone(p, loc(.020, .036, -.010), loc(.060, .060, -.030), .0165, .0135), cone(p, loc(.060, .060, -.030), loc(.092, .045, -.052), .0135, .0115)); return smin(d, g, .012) - .0015 * (noise(p, 60., 4) - .5) * 2


def boot(p):
    d = cone(p, AN + V(0, -.005, .10), AN + V(0, -.005, -.02), .062, .050); d = smin(d, cone(p, AN + V(0, -.025, -.045), AN + V(.004, .06, -.045), .046, .043), .04); d = smin(d, cone(p, AN + V(.004, .05, -.048), TOE + V(0, -.01, .008), .046, .036), .04)
    d = np.maximum(np.maximum(d, p[..., 2] - .205), -(p[..., 2] - .012)); s = np.maximum(d - .006, np.abs(p[..., 2] - .014) - .014); return np.minimum(d, s)


HC = V(0, .012, 1.655)
def helmet(p):
    q = p - HC; d = ell(p, HC + V(0, -.008, .012), V(.128, .152, .142)); d = smin(d, rbox(p, HC + V(0, .065, -.085), (.082, .070, .052), .045), .05); d = np.maximum(d, -(p[..., 2] - 1.515))
    d = np.maximum(d, -ell(p, V(0, 0, 1.50), V(.085, .10, .06))); vis = visor(p); d = d + .007 * np.clip(-vis / .010, 0, 1)      # Visier liegt etwas tiefer
    d = np.minimum(d, rbox(p, HC + V(0, -.02, .148), (.020, .085, .008), .006)); e = np.linalg.norm((mir(q) - V(.125, -.02, -.02)) * V(1, 1, 1), axis=-1) - .034; return smin(d, np.maximum(e, np.abs(mir(q)[..., 0] - .125) - .020), .008)    # Hörschutz mit Funk
def visor(p): q = p - HC; a = np.arctan2(np.abs(q[..., 0]), q[..., 1]); return np.maximum(np.maximum(np.abs(q[..., 2] - .012) - .048 * np.clip(1.25 - a * .35, .4, 1.), (a - 1.42) * .12), -q[..., 1] - .02)


def part(f, lo, hi, vox, faces, name):
    lo, hi = np.array(lo), np.array(hi); n = np.ceil((hi - lo) / vox).astype(int); g = np.stack(np.meshgrid(*[lo[i] + np.arange(n[i]) * vox for i in range(3)], indexing="ij"), -1); a = np.concatenate([f(g[i:i + 24]) for i in range(0, n[0], 24)]).astype("f")
    G = openvdb.FloatGrid(1.0); G.copyFromArray(a); pts, tri, quad = G.convertToPolygons(0.0, 0.0); pts = pts * vox + lo; f_ = [q[::-1].tolist() for q in quad] + [t[::-1].tolist() for t in tri]
    me = bpy.data.meshes.new(name); me.from_pydata(pts.tolist(), [], f_); me.validate(); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o
    e = pts[f_[0]]; c = np.cross(e[1] - e[0], e[2] - e[0]); m = e.mean(0)[None]; out = float(f(m + nrm(c) * .004)[0] - f(m)[0]); 
    if out < 0: me.flip_normals()
    d = o.modifiers.new("d", "DECIMATE"); d.ratio = min(1., faces / max(sum(len(q) - 2 for q in f_), 1)); bpy.ops.object.modifier_apply(modifier="d"); print(name, len(f_), "->", len(me.polygons)); return o


def mirror(o):
    me = o.data.copy(); v = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", v); v[::3] *= -1; me.vertices.foreach_set("co", v); me.flip_normals(); n = bpy.data.objects.new(o.name + "l", me); bpy.context.scene.collection.objects.link(n); return n


def image(name, a, srgb=False):
    im = bpy.data.images.get(name) or bpy.data.images.new(name, a.shape[1], a.shape[0], alpha=True, float_buffer=not srgb); im.colorspace_settings.name = "sRGB" if srgb else "Non-Color"; im.pixels.foreach_set(a.astype("f").ravel()); im.update(); return im
def pixels(im): a = np.empty(im.size[0] * im.size[1] * 4, "f"); im.pixels.foreach_get(a); return a.reshape(im.size[1], im.size[0], 4)
def save(name, a): im = bpy.data.images.new("s_" + name, a.shape[1], a.shape[0], alpha=True); im.alpha_mode = "CHANNEL_PACKED"; im.colorspace_settings.name = "Non-Color"; im.pixels.foreach_set(a.astype("f").ravel()); im.filepath_raw = os.path.join(OUT, name); im.file_format = "PNG"; im.save()


def lettering(text, w, h):     # Schriftzug als Maske
    p = os.path.join(TMP, "t.png"); font = os.path.join(ROOT, "assets/fonts/BarlowCondensed-BoldItalic.ttf"); subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", f"color=black:s={w}x{h}", "-vf", f"drawtext=fontfile='{font}':text='{text}':fontcolor=white:fontsize={int(h * .95)}:x=(w-tw)/2:y=(h-th)/2", "-frames:v", "1", p], check=True, cwd=TMP)
    im = bpy.data.images.load(p); a = pixels(im)[..., 0].copy(); bpy.data.images.remove(im); return a
def stamp(m, u, v):            # u, v von 0 bis 1 auf dem Schriftzug
    ok = (u > 0) & (u < 1) & (v > 0) & (v < 1); return np.where(ok, m[np.clip((v * m.shape[0]).astype(int), 0, m.shape[0] - 1), np.clip((u * m.shape[1]).astype(int), 0, m.shape[1] - 1)], 0)


def paint(P, kind):
    """Farbe, Teammaske, Rauheit und Höhe je Texel aus der Lage am Körper"""
    q = mir(P); x, y, z = P[..., 0], P[..., 1], P[..., 2]; st = lambda a, w=.0008: np.clip(.5 - a / w, 0, 1); col = np.full(P.shape, .022); team = np.zeros(x.shape); rough = np.full(x.shape, .86); h = np.zeros(x.shape)
    W = lettering("NIMBORA", 900, 200); W2 = lettering("VELOSITY", 900, 200); la = np.clip((q - SH) @ ARM, 0, 1); arm = (np.abs(x) > .205) & (z > .95) & (seg(q, SH, WR)[0] < .10); a2 = (q - SH) @ V(.78, 0, .62)
    s = kind == 0; weave = np.sin((x + z) * 2600) * np.sin((x - z + y) * 2600) * .00004 + (noise(P, 300., 5) - .5) * .00015; h = h + np.where(s, weave + folds(P) * .55, 0)
    lines = []; tor = s & ~arm & (z > 1.06); leg = s & (z < .95) & ~arm
    t = tor & (z > 1.30 - .35 * np.abs(x) + .04 * (y < 0)); team = np.where(t, 1, team); lines.append((np.abs(z - 1.30 + .35 * np.abs(x) - .04 * (y < 0)), tor))                      # Schulterpasse in Teamfarbe
    team = np.where(arm & s & (a2 > .018), 1, team); lines.append((np.abs(a2 - .018), arm & s)); out = np.abs(np.arctan2(y, q[..., 0] - .115)); stripe = leg & (out < .42) & (q[..., 0] > .10); team = np.where(stripe, 1, team); lines.append((np.abs(out - .42) * .07, leg & (q[..., 0] > .10)))
    wht = leg & (np.abs(out - .50) < .035) & (q[..., 0] > .10); col = np.where(wht[..., None], .55, col); wh2 = tor & (np.abs(z - 1.285 + .35 * np.abs(x) - .04 * (y < 0)) < .006); col = np.where(wh2[..., None], .55, col)
    belt = s & (np.abs(z - 1.055) < .022) & ~arm; col = np.where(belt[..., None], .010, col); team = np.where(belt, 0, team); h = h + np.where(belt, np.sin(z * 2400) * .0002, 0); buck = belt & (y > 0) & (np.abs(x) < .026) & (np.abs(z - 1.055) < .017); col = np.where(buck[..., None], .45, col); rough = np.where(buck, .3, rough); h = h + np.where(buck, .003, 0) - .001 * np.exp(-((np.abs(z - 1.055) - .022) / .0015) ** 2) * (s & ~arm)
    zip_ = tor & (y > 0) & (np.abs(x) < .006); col = np.where(zip_[..., None], np.where(np.sin(z * 1500) > 0, .20, .03)[..., None], col); team = np.where(zip_, 0, team); lines.append((np.abs(np.abs(x) - .014), tor & (y > 0)))
    pad = s & (np.linalg.norm((q - KN - V(0, .06, 0)) * V(1, .5, .8), axis=-1) < .058); col = np.where(pad[..., None], .012, col); team = np.where(pad, 0, team); rough = np.where(pad, .6, rough); h = h + np.where(pad, .0012 * (np.abs(np.sin(z * 190)) > .35), 0)
    pock = leg & (np.abs(z - .70) < .075) & (out > .55) & (y > -.02) & (q[..., 0] < .17); pe = np.maximum(np.abs(z - .70) - .075, 0); lines.append((np.abs(np.abs(z - .70) - .075), leg & (y > .03))); h = h + np.where(pock, .0012, 0)
    for c in (.09, .47): lines.append((np.abs(la - c), arm & s))
    lines += [(np.abs(y + .004), leg & (np.abs(q[..., 0] - .02) < .12) & (q[..., 0] < .10)), (np.abs(z - .22), leg), (np.abs(q[..., 0] - .135), tor & (z < 1.3) & (np.abs(y) > .02)), (np.abs(z - 1.475), s & ~arm & (z > 1.44))]
    for d, m in lines:    # Naht: Rille, daneben Steppstich
        h = h - np.where(m, .0011 * np.exp(-(d / .0011) ** 2), 0); sti = m & (np.abs(d - .0042) < .0008) & (np.sin((x * 1.1 + y * 1.3 + z * 1.6) * 900) > -.2); h = h + np.where(sti, .0005, 0); col = np.where((sti & (team < .5))[..., None], .10, col); col = np.where((m & (d < .0009))[..., None], col * .5, col)
    back = tor & (y < 0); m = stamp(W, .5 + x / .27, (z - 1.335) / .062); col = np.where((back & (m > .4))[..., None], .72, col); team = np.where(back & (m > .4), 0, team)
    m = stamp(W2, .5 + x / .20, (z - 1.21) / .046); col = np.where((back & (m > .4))[..., None], .60, col); m = stamp(W, .5 - (x - .078) / .105, (z - 1.335) / .025); col = np.where((tor & (y > 0) & (m > .4))[..., None], .72, col); team = np.where(tor & (y > 0) & (m > .4), 0, team)
    g = kind == 1; ga = (q - WR) @ ARM; X = nrm(np.cross(ARM, V(0, 1, 0))); X = X * np.sign(X[0]); gx = (q - WR) @ X; col = np.where(g[..., None], .030, col); team = np.where(g & (gx > .012) & (ga > .012) & (ga < .085), 1, team); rough = np.where(g, .72, rough)
    cuff = g & (np.abs(ga + .012) < .010); col = np.where(cuff[..., None], .30, col); kn = g & (gx > .004) & (np.abs(ga - .096) < .012); col = np.where(kn[..., None], .008, col); team = np.where(kn, 0, team); rough = np.where(kn, .45, rough); h = h + np.where(kn, .0015, 0) + np.where(g, (noise(P, 170., 6) - .5) * .0007, 0) + np.where(g & (gx < -.005), .0005 * (np.sin(ga * 900) * np.sin(y * 900) > 0), 0)
    b = kind == 2; col = np.where(b[..., None], .016, col); sole = b & (z < .030); col = np.where(sole[..., None], .14, col); team = np.where(b & (np.abs(y - .02 - (z - .06) * .3) < .012) & (z > .035) & (z < .12), 1, team); rough = np.where(b, .48, rough); rough = np.where(sole, .85, rough); lace = b & (y > .045) & (np.abs(x) > .09) & (z > .07) & (np.sin(z * 520 + y * 200) > .55); col = np.where(lace[..., None], .35, col); h = h + np.where(lace, .001, 0) + np.where(sole, .0012 * (np.sin(y * 420) > 0), 0) + np.where(b, (noise(P, 120., 7) - .5) * .0008, 0)
    k = kind == 3; r = P - HC; vis = visor(P); v_ = k & (vis < 0); hz = r[..., 2]; team = np.where(k, 1, team); ear = k & (np.linalg.norm(q - HC - V(.13, -.02, -.02), axis=-1) < .044); band = k & (np.abs(np.abs(x) - .036) < .008) & (hz > .02) & ~v_; col = np.where(band[..., None], .70, col); team = np.where(band | ear, 0, team); col = np.where(ear[..., None], .012, col)
    chin = k & (hz < -.075); col = np.where(chin[..., None], .012, col); team = np.where(chin, 0, team); rim = k & (vis >= 0) & (vis < .006); col = np.where(rim[..., None], .008, col); team = np.where(rim | v_, 0, team); col = np.where(v_[..., None], V(.006, .008, .012), col); rough = np.where(k, .22, rough); rough = np.where(v_, .05, rough); rough = np.where(rim | ear, .6, rough); h = h - np.where(k, .0015 * np.exp(-(vis / .002) ** 2), 0)
    for i in range(5): h = h - np.where(k & (y - HC[1] < .0) & (np.abs(np.abs(x) - .068) < .012), .002 * np.exp(-((hz - .03 - i * .012) / .0025) ** 2), 0)
    dirt = np.clip((noise(P, 14., 8) * .6 + noise(P, 45., 9) * .4 - .48) * 3.2, 0, 1) * np.where(s & (z < .6), 1, .55) * (kind < 3); col = col * (1 - .5 * dirt[..., None]) + V(.030, .026, .022) * .5 * dirt[..., None]; return col, team * (1 - .22 * dirt), rough, h


def bake(o, kind, img, m, **kw):
    nt = m.node_tree; n = nt.nodes.get("ziel") or nt.nodes.new("ShaderNodeTexImage"); n.name = "ziel"; n.image = img; nt.nodes.active = n; bpy.ops.object.bake(type=kind, margin=8, **kw); return pixels(img)


def tools():
    """Schlagschrauber mit Schlauch und Wagenheber, Ursprung am Griff; je Fläche eine Farbe."""
    def mesh(name, parts):
        v, f, c = [], [], []
        for pts, faces, colr in parts: k = len(v); v += [list(map(float, p)) for p in pts]; f += [[i + k for i in q] for q in faces]; c += [colr] * len(pts)
        me = bpy.data.meshes.new(name); me.from_pydata(v, [], f); me.validate(); a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.array([(*q, 1) for q in c], "f").ravel()); me.color_attributes.active_color = a
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o; bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.ops.object.shade_smooth_by_angle(angle=.7); b = bpy.data.materials.new("werkzeug"); me.materials.append(b); return o
    def tube(path, rad, colr, seg_=16, cap=True):
        P = np.array(path, float); T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]; u = nrm(np.cross(T[0], V(.3, .2, .9))); rs = np.broadcast_to(rad, len(P)); v = []
        for p, t, r in zip(P, T, rs): u = nrm(u - t * (u @ t)); w = np.cross(t, u); v += [p + r * (u * math.cos(a) + w * math.sin(a)) for a in np.arange(seg_) * 2 * math.pi / seg_]
        f = [[i * seg_ + j, i * seg_ + (j + 1) % seg_, (i + 1) * seg_ + (j + 1) % seg_, (i + 1) * seg_ + j] for i in range(len(P) - 1) for j in range(seg_)]; f += [list(range(seg_))[::-1], [(len(P) - 1) * seg_ + j for j in range(seg_)]] if cap else []; return v, f, colr
    def box(c, r, colr): v = [V(*c) + V(*r) * V(a, b, d) for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)]; return v, [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]], colr
    lathe = lambda a, b, prof, colr: tube([V(*a) + (V(*b) - V(*a)) * t for t, _ in prof], [r for _, r in prof], colr, 24)
    AL, BK, RD, ST = (.42, .43, .45), (.018, .018, .020), (.55, .03, .02), (.30, .31, .33)
    gun = [lathe((0, -.13, .10), (0, .16, .10), [(0, .030), (.04, .046), (.30, .050), (.32, .054), (.40, .054), (.42, .050), (.72, .050), (.80, .042), (1, .036)], AL), lathe((0, .16, .10), (0, .30, .10), [(0, .030), (.1, .036), (.35, .036), (.4, .048), (.97, .050), (1, .046)], ST), lathe((0, .218, .10), (0, .236, .10), [(0, .052), (1, .052)], RD),
           tube([(0, -.02, .07), (0, -.012, .02), (0, -.004, -.05), (0, .0, -.075)], [.024, .020, .021, .024], BK), box((0, .032, .035), (.007, .008, .018), RD), box((0, -.05, .158), (.012, .06, .010), BK)]
    t = np.linspace(0, 1, 46)[:, None]; B = np.array([(0, 0, -.075), (0, -.02, -.42), (.10, -.35, -.62), (.45, -1.2, -.55)]); hose = (1 - t) ** 3 * B[0] + 3 * t * (1 - t) ** 2 * B[1] + 3 * t * t * (1 - t) * B[2] + t ** 3 * B[3]; gun += [tube(hose, .0125, (.60, .42, .03), 10), tube([B[0] + V(0, 0, .01), B[0] - V(0, 0, .04)], .018, ST)]; mesh("schrauber", gun)
    # Wagenheber: Ursprung am Boden unter dem Griff, Gabel zeigt nach vorn (+y)
    J = [tube([(s * .16, 1.02, .10), (s * .16, .80, .09), (s * .05, .45, .30), (s * .035, .02, .98)], .017, RD, 12) for s in (-1, 1)] + [tube([(-.19, .02, 1.0), (-.06, .0, 1.0), (.06, .0, 1.0), (.19, .02, 1.0)], .016, BK, 12), tube([(-.20, .78, .075), (.20, .78, .075)], .014, ST, 12), box((0, 1.04, .125), (.20, .035, .012), AL), box((0, 1.04, .142), (.19, .033, .006), BK), tube([(-.05, .45, .30), (.05, .45, .30)], .014, RD, 12), tube([(-.12, .66, .17), (.12, .66, .17)], .012, RD, 12)]
    J += [lathe((s * .215 - .02, .78, .075), (s * .215 + .02, .78, .075), [(0, .060), (.15, .072), (.85, .072), (1, .060)], BK) for s in (-1, 1)]; mesh("heber", J)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True); objs = [part(body, (-.62, -.20, .05), (.62, .24, 1.57), .007, 7000, "anzug")]
    for f, lo, hi, vx, n, nm in ((glove, WR - V(.09, .09, .16), WR + V(.15, .10, .08), .0035, 1500, "handschuh"), (boot, V(.05, -.12, 0), V(.23, .24, .22), .005, 700, "schuh")): o = part(f, lo, hi, vx, n, nm); objs += [o, mirror(o)]
    objs.append(part(helmet, (-.19, -.19, 1.48), (.19, .20, 1.83), .0045, 2400, "helm")); kinds = [0, 1, 1, 2, 2, 3]
    for o, k in zip(objs, kinds): o.data.attributes.new("art", "INT", "FACE").data.foreach_set("value", [k] * len(o.data.polygons))
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in objs]; bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); o = bpy.context.object; o.name = "mechaniker"; me = o.data; bpy.ops.object.shade_smooth()
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=.003, area_weight=.2); bpy.ops.object.mode_set(mode="OBJECT")
    v = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", v); v = v.reshape(-1, 3); sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 1; sc.render.bake.use_selected_to_active = False
    m = bpy.data.materials.new("mechaniker"); m.use_nodes = True; me.materials.clear(); me.materials.append(m); nt = m.node_tree; bs = nt.nodes["Principled BSDF"]
    # Lage je Texel: als Farbe ausgeben, Bereich auf 0..1
    em = nt.nodes.new("ShaderNodeEmission"); ge = nt.nodes.new("ShaderNodeNewGeometry"); nt.links.new(ge.outputs["Position"], em.inputs[0]); at = nt.nodes.new("ShaderNodeAttribute"); at.attribute_name = "art"; out = nt.nodes["Material Output"]; ad = nt.nodes.new("ShaderNodeVectorMath"); ad.inputs[1].default_value = (2, 2, 2); nt.links.new(ge.outputs["Position"], ad.inputs[0]); nt.links.new(ad.outputs[0], em.inputs[0]); nt.links.new(em.outputs[0], out.inputs[0])
    P = bake(o, "EMIT", image("lage", np.zeros((RES, RES, 4))), m)[..., :3].astype(float); used = P.sum(-1) > .1; P = P - 2; nt.links.new(at.outputs["Fac"], em.inputs[0]); K = np.round(bake(o, "EMIT", image("art", np.zeros((RES, RES, 4))), m)[..., 0]).astype(int)
    col, team, rough, h = [np.zeros((RES, RES) + s) for s in ((3,), (), (), ())]
    for a in range(0, RES, 256): col[a:a + 256], team[a:a + 256], rough[a:a + 256], h[a:a + 256] = paint(P[a:a + 256], K[a:a + 256])
    nt.links.new(bs.outputs[0], out.inputs[0]); hi = image("hoehe", np.dstack([h * 50 + .5] * 3 + [np.ones_like(h)])); ti = nt.nodes.new("ShaderNodeTexImage"); ti.image = hi; ti.interpolation = "Cubic"; bu = nt.nodes.new("ShaderNodeBump"); bu.inputs["Distance"].default_value = .02; bu.inputs["Strength"].default_value = 1; nt.links.new(ti.outputs[0], bu.inputs["Height"]); nt.links.new(bu.outputs[0], bs.inputs["Normal"])
    N = bake(o, "NORMAL", image("norm", np.zeros((RES, RES, 4))), m, normal_space="TANGENT").copy(); sc.cycles.samples = 48; ao = bake(o, "AO", image("ao", np.zeros((RES, RES, 4))), m)[..., 0].copy()
    srgb = lambda a: np.where(a < .0031308, a * 12.92, 1.055 * np.maximum(a, 1e-6) ** (1 / 2.4) - .055); save("crew_col.png", np.dstack([np.clip(srgb(np.clip(col, 0, 1)), 0, 1), np.clip(team, 0, 1)])); N[..., 3] = 1; save("crew_nor.png", N); q = lambda a: a.reshape(RES // 2, 2, RES // 2, 2).mean((1, 3)); save("crew_orm.png", np.dstack([q(ao), q(rough), np.zeros((RES // 2,) * 2), np.ones((RES // 2,) * 2)]))
    # Skelett und Gewichte
    ar = bpy.data.armatures.new("skelett"); ao_ = bpy.data.objects.new("skelett", ar); sc.collection.objects.link(ao_); bpy.context.view_layer.objects.active = ao_; bpy.ops.object.mode_set(mode="EDIT")
    for n, (a, b, p) in JOINTS.items():
        e = ar.edit_bones.new(n); e.head = a; e.tail = b
        if p: e.parent = ar.edit_bones[p]
    bpy.ops.object.mode_set(mode="OBJECT"); art = np.zeros(len(v), int); fa = np.empty(len(me.polygons), int); me.attributes["art"].data.foreach_get("value", fa)
    for f, k in zip(me.polygons, fa): art[list(f.vertices)] = k
    names = list(JOINTS); D = np.stack([seg(v, JOINTS[n][0], JOINTS[n][1])[0] for n in names], 1); rad = {"huefte": .11, "brust": .13, "schenkel": .08, "wade": .055, "oberarm": .055, "unterarm": .045, "hand": .03, "fuss": .04, "kopf": .06}
    D = np.maximum(D / np.array([rad[n.split("_")[0]] for n in names]), .25); wt = 1 / D ** 5
    for j, n in enumerate(names):
        s = -1 if n.endswith("_l") else 1 if n.endswith("_r") else 0
        if s: wt[:, j] *= np.clip(.5 + v[:, 0] * s / .05, 0, 1)
        if n.startswith(("oberarm", "unterarm", "hand")): wt[:, j] *= np.clip((np.abs(v[:, 0]) - .13) / .07, 0, 1) * np.clip((v[:, 2] - .85) / .05, 0, 1)
        if n.startswith("schenkel"): wt[:, j] *= np.clip((1.02 - v[:, 2]) / .14, 0, 1)
        if n == "kopf": wt[:, j] *= np.clip((v[:, 2] - 1.46) / .06, 0, 1)
        if n == "fuss_l" or n == "fuss_r": wt[:, j] *= np.clip((.20 - v[:, 2]) / .08, 0, 1)
    for k, n in ((1, "hand"), (3, "kopf")):
        for s in ("",) if k == 3 else ("_l", "_r"): g = (art == k) & ((v[:, 0] > 0) == (s == "_r") if s else True); wt[g] = 0; wt[g, names.index(n + s)] = 1
    ix = np.argsort(-wt, 1)[:, :4]; w4 = np.take_along_axis(wt, ix, 1); w4 /= w4.sum(1)[:, None]; gr = [o.vertex_groups.new(name=n) for n in names]
    for i in range(len(v)):
        for j, w in zip(ix[i], w4[i]):
            if w > .01: gr[j].add([i], float(w), "REPLACE")
    o.parent = ao_; md = o.modifiers.new("s", "ARMATURE"); md.object = ao_; nt.nodes.clear(); tools(); bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "crew.glb"), use_selection=True, export_yup=True, export_tangents=True, export_image_format="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False, export_rest_position_armature=True); print("DREIECKE", sum(len(f.vertices) - 2 for f in me.polygons), "FERTIG")


main()
