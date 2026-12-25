"""Köpfe der Figuren ohne Helm für die Story: Rolf (Schirmmütze, Bart, Brille) und Ruth (kurze graue Haare).
Aufruf (Projektordner):  python tools/build_heads.py   (Python 3.11 mit bpy==4.5.18, numpy, scikit-image)
Ergebnis: assets/generated/heads.glb mit Knoten rolf und ruth. Ursprung = Halsansatz (Knochen kopf), x rechts, y vorn, z oben, Meter.
Jeder Kopf ist eine geschlossene Fläche aus weich verschmolzenen Formen, Farben liegen auf den Eckpunkten, Alpha = Rauheit."""
import bpy, os
import numpy as np
from skimage.measure import marching_cubes

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = os.path.join(ROOT, "assets/generated")
V = lambda *a: np.array(a, float)
def ell(p, c, r): q = (p - c) / r; k = np.linalg.norm(q, axis=-1); return (k - 1) * k / np.maximum(np.linalg.norm(q / r, axis=-1), 1e-6)
def cap(p, a, b, ra, rb): ab = b - a; t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1); return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - ra - (rb - ra) * t
def smin(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def smax(a, b, k): return -smin(-a, -b, k)
def mir(p): return np.concatenate([np.abs(p[..., :1]), p[..., 1:]], -1)
def noise(p, f, seed=0):
    g = np.random.default_rng(seed).random((32, 32, 32)); q = p * f; i = np.floor(q).astype(int); u = q - i; u = u * u * (3 - 2 * u); r = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1): r = r + g[(i[..., 0] + a) % 32, (i[..., 1] + b) % 32, (i[..., 2] + c) % 32] * np.abs(1 - a - u[..., 0]) * np.abs(1 - b - u[..., 1]) * np.abs(1 - c - u[..., 2])
    return r


EYE = V(.032, .083, .172); MOUTH = V(0, .098, .098)


def skin(p, who):
    q = mir(p); old = 1.0 if who == "rolf" else .55; wide = 1.0 if who == "rolf" else .93
    d = ell(p, V(0, -.012, .200), V(.076, .096, .092)); d = smin(d, ell(p, V(0, .030, .140), V(.060 * wide, .060, .085)), .035)      # Schädel, Gesicht
    d = smin(d, ell(p, V(0, .060, .075), V(.034 * wide, .034, .024)), .028); d = smin(d, cap(q, V(.054 * wide, -.005, .105), V(.020, .062, .072), .016, .014), .022)      # Kinn, Kiefer
    d = smin(d, cap(p, V(0, -.018, -.06), V(0, -.010, .10), .058 * wide, .052 * wide), .022)      # Hals
    d = smin(d, ell(q, V(.040, .058, .138), V(.021, .020, .018)), .020)      # Wangenknochen
    d = smin(d, cap(q, V(.012, .090, .190), V(.046, .070, .190), .0085, .008), .012)      # Brauenbogen
    d = smax(d, -ell(q, EYE + V(0, .012, 0), V(.019, .017, .0125)), .010)      # Augenhöhle
    d = smin(d, cap(p, V(0, .094, .180), V(0, .117, .140), .0075, .0115), .010); d = smin(d, ell(q, V(.0115, .103, .134), V(.0085, .011, .008)), .006)      # Nase
    d = smax(d, -ell(q, V(.0065, .109, .1265), V(.0035, .006, .004)), .002)
    d = smin(d, ell(p, V(0, .083, .100), V(.028, .018, .022)), .014); d = smin(d, ell(p, MOUTH + V(0, .001, .006), V(.023, .0085, .0048)), .005); d = smin(d, ell(p, MOUTH + V(0, .000, -.0055), V(.020, .0085, .0060)), .005)
    d = smax(d, -cap(q, MOUTH + V(0, .010, 0), MOUTH + V(.023, .000, -.001), .0014, .0012), .002)
    d = d + .0016 * old * np.exp(-((np.linalg.norm((q - V(.036, .085, .118)) * V(1.0, .4, .55), axis=-1) - .012) / .0022) ** 2)      # Nasolabialfalte
    ear = smax(ell(q, V(.078, -.010, .160), V(.010, .020, .031)), -ell(q, V(.086, -.005, .163), V(.008, .011, .019)), .005); d = smin(d, ear, .007)
    ey = np.linalg.norm(q - EYE, axis=-1) - .0118; lid = np.maximum(np.linalg.norm(q - EYE, axis=-1) - .0135, -(np.abs(q[..., 2] - EYE[2] + .0005) - (.0052 if who == "rolf" else .0060) + 9 * np.maximum(np.abs(q[..., 0] - EYE[0]) - .004, 0) ** 1.0 * .04))
    d = smin(d, lid, .004); f = noise(p, 60, 2) - .5; d = d - .0007 * f * old - .0010 * old * np.sin(p[..., 2] * 900 + 3 * np.abs(p[..., 0]) * 40) * np.exp(-((p[..., 2] - .215) / .012) ** 2) * (p[..., 1] > .05)
    return d, ey


def field(p, who):
    q = mir(p); d, ey = skin(p, who); n = noise(p, 45, 3) - .5; n2 = noise(p * V(1, 1, .35), 210, 4) - .5; parts = [(d, "haut"), (ey, "auge")]
    if who == "rolf":
        jaw = np.minimum(d - .0075, np.inf); area = smax(p[..., 2] - .117, -(p[..., 1] - .008 + .30 * (p[..., 2] - .10)), .010); area = smax(area, -(np.linalg.norm((p - MOUTH) * V(.62, .3, 1.55), axis=-1) - .0135), .004)
        side = np.maximum(np.maximum(p[..., 2] - .175, .062 - q[..., 0]), np.abs(p[..., 1] - .022) - .013); beard = smax(smin(area, side, .010), jaw, .004) + .0026 * n2 + .003 * n; parts.append((beard, "bart"))
        parts.append((smax(ell(p, MOUTH + V(0, .003, .0165), V(.034, .013, .0085)), d - .009, .003) + .0022 * n2, "bart"))
        hair = smax(smax(d - .006, p[..., 2] - .215, .004), p[..., 1] - .000, .006); hair = smax(hair, .108 - p[..., 2], .006); parts.append((hair + .0026 * n2, "bart"))
        dome = ell(p, V(0, -.012, .212), V(.087, .106, .092)); dome = smax(dome, .212 - p[..., 2] - .05 * p[..., 1], .004); dome = dome - .0012 * np.exp(-(np.abs(np.sin(np.arctan2(p[..., 0], p[..., 1] + .012) * 3)) / .05) ** 2); brim = np.maximum(ell(p * V(1, 1, 1), V(0, .090, .214), V(.074, .080, .100)), np.abs(p[..., 2] - .222 + 4.2 * p[..., 0] ** 2 + .22 * (p[..., 1] - .08)) - .0024); brim = smax(brim, .070 - p[..., 1], .004); parts += [(smin(dome, brim, .005), "muetze")]
        rim = np.abs(np.linalg.norm((q - EYE - V(.001, 0, -.003)) * V(1, 0, 1.18), axis=-1) - .0205); g = np.sqrt(rim ** 2 + (p[..., 1] - EYE[1] - .020 + .10 * np.maximum(q[..., 0] - .03, 0)) ** 2) - .0013; g = np.minimum(g, cap(q, V(.052, .0995, .172), V(.080, -.005, .175), .0013, .0013)); g = np.minimum(g, cap(p, V(-.013, .104, .176), V(.013, .104, .176), .0013, .0013)); parts.append((g, "brille"))
    else:
        top = smax(d - .014, -(p[..., 2] - .150 + 1.5 * np.maximum(p[..., 1] - .030, 0) ** 1.0 - .9 * np.maximum(-p[..., 1], 0)), .010); top = smax(top, -(ell(p, V(0, .100, .165), V(.064, .060, .062))), .008); fringe = cap(p, V(-.050, .070, .232), V(.045, .078, .214), .018, .014); top = smin(top, fringe, .012)
        parts.append((top + .0040 * n2 + .005 * n + .0016 * np.sin(p[..., 0] * 420 + p[..., 2] * 160), "grau"))
    brow = cap(q, V(.016, .0985, .1935), V(.047, .078, .1945), .0036, .0022); parts.append((brow + .0014 * n2, "bart" if who == "rolf" else "grau")); return parts


COL = {"haut": (.52, .30, .21, .55), "auge": (.72, .70, .66, .12), "bart": (.40, .37, .33, .92), "grau": (.33, .31, .30, .80), "muetze": (.045, .075, .115, .90), "brille": (.03, .03, .03, .30)}


def head(who):
    H = .0016; ax = [np.arange(-.115, .1151, H), np.arange(-.140, .185, H), np.arange(-.055, .335, H)]; out = np.empty([len(a) for a in ax], 'f'); gy, gz = np.meshgrid(ax[1], ax[2], indexing='ij')
    for i in range(0, len(ax[0]), 8): x = ax[0][i:i + 8]; p = np.stack([np.broadcast_to(x[:, None, None], (len(x), *gy.shape)), np.broadcast_to(gy, (len(x), *gy.shape)), np.broadcast_to(gz, (len(x), *gz.shape))], -1); out[i:i + 8] = np.minimum.reduce([d for d, _ in field(p, who)])
    out[:, :, 0] = 1; v, f, _, _ = marching_cubes(out, 0, spacing=(H,) * 3); v += [a[0] for a in ax]
    me = bpy.data.meshes.new(who); me.from_pydata(v.tolist(), [], f[:, ::-1].tolist()); o = bpy.data.objects.new(who, me); bpy.context.scene.collection.objects.link(o)
    m = o.modifiers.new("d", 'DECIMATE'); m.ratio = 26000 / len(f); dg = bpy.context.evaluated_depsgraph_get(); me2 = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); o.data = me2; me2.shade_smooth()
    p = np.array([q.co[:] for q in me2.vertices]); parts = field(p, who); ds = np.array([d for d, _ in parts]); k = ds.argmin(0); col = np.array([COL[parts[a][1]] for a in k]); q = mir(p); kind = np.array([parts[a][1] for a in k])
    skin_ = kind == "haut"; n = noise(p, 30, 7)[:, None]; col[:, :3] *= .86 + .28 * n
    red = np.exp(-(np.linalg.norm((q - V(.036, .085, .135)), axis=1) / .024) ** 2) + 1.1 * np.exp(-(np.linalg.norm(p - V(0, .115, .140), axis=1) / .014) ** 2) + .7 * np.exp(-(np.linalg.norm(q - V(.080, -.01, .16), axis=1) / .03) ** 2); col[skin_, :3] *= 1 + red[skin_, None] * V(.16, -.20, -.24)
    lip = np.exp(-(np.linalg.norm((p - MOUTH) * V(.45, .5, 1.25), axis=1) / .0105) ** 4); col[skin_, :3] *= 1 - lip[skin_, None] * V(.12, .42, .38); under = np.exp(-(np.linalg.norm((q - EYE - V(0, .004, -.014)) * V(.7, 1, 1.4), axis=1) / .012) ** 2); col[skin_, :3] *= 1 - .30 * under[skin_, None]
    eye = kind == "auge"; r = np.linalg.norm((q - EYE)[:, [0, 2]] - V(-.001, 0), axis=1); col[eye & (r < .0062), :3] = (.10, .17, .22) if who == "rolf" else (.12, .08, .05); col[eye & (r < .0028), :3] = .004
    for i in np.nonzero(kind == "muetze")[0]:
        if abs(p[i, 0]) < .030 and .232 < p[i, 2] < .262 and p[i, 1] > .06: col[i, :3] = (.45, .40, .30)      # aufgenähtes Schild
    a = me2.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", col.astype('f').ravel()); me2.color_attributes.active_color = a; me2.materials.append(bpy.data.materials.new("kopf")); print(who, len(me2.polygons)); return o


bpy.ops.wm.read_factory_settings(use_empty=True); [head(w) for w in ("rolf", "ruth")]
bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "heads.glb"), use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False); print("FERTIG")
