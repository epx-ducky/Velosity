"""Erzeugt Strecke, Gelände, Bauten, Baumplätze und Ground-Lightmap aus data/tracks/<name>.json.

Aufruf (Projektordner):  blender -b --factory-startup --python tools/build_track.py -- --strecke=<name> [--nobake] [--proben=0.33] [--ziel=<ordner>]
Ergebnis: assets/generated/<name>/{track.glb,track.json,groundlight.webp}
Koordinaten hier: x Ost, y Nord, z oben. d = Querabstand zur Mittellinie, rechts positiv.
"""
import bpy, json, math, os, sys
import numpy as np
from types import SimpleNamespace
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kulissen, kartbahn
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
rng = np.random.default_rng(7)

# --------------------------------------------------------------- Streckenplan
TID = next((a.split("=")[1] for a in sys.argv if a.startswith("--strecke=")), "monte_velora")
INFO = json.load(open(next(p for p in (os.path.join(ROOT, f"data/{o}/{TID}.json") for o in ("tracks", "story")) if os.path.exists(p)))); OUT = os.path.join(ROOT, "assets/generated", TID)
OUT = next((a.split("=")[1] for a in sys.argv if a.startswith("--ziel=")), OUT)
# x, y, Höhe, Radius, Name, Auslauf außen (Breite, Typ: 1 Kies, 2 Asphalt)
CORNERS = [(k["x"], k["y"], k["z"], k["radius"], k["name"], k["auslauf"], {"kies": 1, "asphalt": 2}[k["typ"]]) for k in INFO["kurven"]]
NAMES = [c[4] for c in CORNERS]
HALF = INFO["breite"] / 2  # halbe Fahrbahnbreite
WALL = INFO["wand"]        # Standardabstand der Leitplanke
BAND = HALF + 1.6          # ab hier Auslauf
DS = INFO.get("schritt", 2.0)   # Abstand der Querschnitte
KART = INFO.get("art") == "kart"  # kleine Bahn ohne Boxengasse, Bauten aus tools/kartbahn.py
M_ = INFO.get("massstab", 1.0)     # Längen von Übergängen und Randsteinen
SUN_AZ, SUN_EL = math.radians(INFO["sonne"][0]), math.radians(INFO["sonne"][1])
SUN = np.array([math.cos(SUN_EL) * math.cos(SUN_AZ), math.cos(SUN_EL) * math.sin(SUN_AZ), math.sin(SUN_EL)])


def smooth(a, sigma):
    """Periodische Gauß-Glättung, sigma in Metern."""
    n = len(a); r = int(4 * sigma / DS) + 1
    k = np.exp(-0.5 * (np.arange(-r, r + 1) * DS / sigma) ** 2); k /= k.sum()
    idx = (np.arange(n)[:, None] + np.arange(-r, r + 1)) % n
    return np.tensordot(a[idx], k, axes=([1], [0]))


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def centreline():
    V = np.array([c[:2] for c in CORNERS], float); n = len(V); pts = []
    for i, c in enumerate(CORNERS):
        u = V[i - 1] - V[i]; w = V[(i + 1) % n] - V[i]
        lu, lw = np.linalg.norm(u), np.linalg.norm(w); u /= lu; w /= lw
        half = math.acos(np.clip(u @ w, -1, 1)) / 2; t = c[3] / math.tan(half)
        assert t < 0.72 * min(lu, lw), f"Radius in {c[4]} passt nicht"
        a, b = V[i] + u * t, V[i] + w * t
        m = V[i] + (u + w) / np.linalg.norm(u + w) * c[3] / math.sin(half)
        a0 = math.atan2(*(a - m)[::-1]); da = (math.atan2(*(b - m)[::-1]) - a0 + math.pi) % (2 * math.pi) - math.pi
        for f in np.linspace(0, 1, 40): pts.append(m + c[3] * np.array([math.cos(a0 + da * f), math.sin(a0 + da * f)]))
    p = np.array(pts)
    def resample(p):
        q = np.vstack([p, p[:1]]); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
        m = round(s[-1] / DS); t = np.arange(m) * s[-1] / m
        return np.c_[np.interp(t, s, q[:, 0]), np.interp(t, s, q[:, 1])], s[-1]
    p, _ = resample(p); p = smooth(p, 9.0 * M_)       # weiche Übergangsbögen
    return resample(p)


C, LENGTH = centreline(); N = len(C); S = np.arange(N) * LENGTH / N
T = np.roll(C, -1, 0) - np.roll(C, 1, 0); T /= np.linalg.norm(T, axis=1)[:, None]
R = np.c_[T[:, 1], -T[:, 0]]
KAPPA = smooth(np.einsum('ij,ij->i', np.roll(C, -1, 0) - 2 * C + np.roll(C, 1, 0), R) / DS ** 2, 5 * max(M_, .5))  # + = Rechtskurve
APEX = [int(np.argmin(np.hypot(*(C - np.array(c[:2])).T))) for c in CORNERS]
_o = np.argsort(APEX); _as = S[np.array(APEX)[_o]]; _az = np.array([CORNERS[i][2] for i in _o], float)
Z = smooth(np.interp(S, np.r_[_as[-1] - LENGTH, _as, _as[0] + LENGTH], np.r_[_az[-1], _az, _az[0]]), 55 * M_)
_b = INFO.get("neigung", 0.07); BANK = np.clip(smooth(KAPPA, 14 * M_) * 3.2, -_b, _b)      # Rechtskurve: rechte Seite tiefer


def sidx(s): return int(round(s / LENGTH * N)) % N
def near_s(x, y): return S[int(np.argmin(np.hypot(C[:, 0] - x, C[:, 1] - y)))]
def srange(s0, s1): return np.arange(math.floor(s0 / DS), math.ceil(s1 / DS) + 1) % N


# Arcs: zusammenhängender Bereich um den Scheitel mit nennenswerter Krümmung
ARC = []
for c, a in zip(CORNERS, APEX):
    sg = np.sign(KAPPA[a]); lo = hi = a; lim = 0.35 * abs(KAPPA[a])
    while KAPPA[lo % N] * sg > lim: lo -= 1
    while KAPPA[hi % N] * sg > lim: hi += 1
    ARC.append((lo, hi, int(sg)))

# Boxenbereich (rechts der Geraden)
S_START = near_s(*INFO["start"]); PIT0, PIT1 = S_START - 330, S_START + 330
GAR0, GAR1 = S_START - 150, S_START + 170; PIT_ISLAND = (HALF + 3.6, HALF + 4.4); PIT_WALL = HALF + 20.0


def window(s0, s1, ramp):
    m = (S0 := (s0 + s1) / 2); d = np.abs((S - m + LENGTH / 2) % LENGTH - LENGTH / 2)
    return 1 - sstep((s1 - s0) / 2, (s1 - s0) / 2 + ramp, d)


W = {1: np.full(N, WALL), -1: np.full(N, WALL)}
BA = {1: np.full(N, BAND), -1: np.full(N, BAND)}; BB = {k: BA[k].copy() for k in BA}; BT = {1: np.zeros(N, int), -1: np.zeros(N, int)}
KERB = {1: np.zeros(N), -1: np.zeros(N)}
for c, (lo, hi, sg) in zip(CORNERS, ARC):
    o = -sg; w = window(lo * DS - 5 * M_, hi * DS + 35 * M_, 55 * M_)
    W[o] = np.maximum(W[o], WALL + (c[5] - WALL) * w)
    g = window(lo * DS + 5 * M_, hi * DS + 30 * M_, 45 * M_); on = g > 0.02
    BT[o][on] = c[6]; BB[o] = np.where(on, np.maximum(BB[o], BAND + (c[5] - (WALL - 1.5)) * g), BB[o])
    KERB[sg] = np.maximum(KERB[sg], window(lo * DS - 2 * M_, hi * DS + 2 * M_, 7 * M_))
    KERB[o] = np.maximum(KERB[o], np.maximum(window(hi * DS - 6 * M_, hi * DS + 42 * M_, 7 * M_), window(lo * DS - 34 * M_, lo * DS - 8 * M_, 7 * M_)))
pit = np.zeros(N) if KART else window(PIT0, PIT1, 110)
W[1] = np.maximum(W[1], WALL + (PIT_WALL - WALL) * pit)
on = pit > 0.0; BT[1][on] = 2; BB[1] = np.where(on, np.maximum(BB[1], np.where(pit > .02, W[1], 0)), BB[1])
KERB[1] *= pit < 0.02
for k in W:   # innen nie über den Kurvenmittelpunkt hinaus
    rad = 1 / np.maximum(smooth(np.maximum(KAPPA * k, 0), 4), 1e-4)
    W[k] = smooth(np.minimum(W[k], np.maximum(0.72 * rad, min(HALF + 2.6, WALL))), 5); BB[k] = np.clip(BB[k], BA[k], W[k])
    KERB[k][KERB[k] < .05] = 0
E = {k: W[k].copy() for k in W}       # ebene Fläche hinter der Wand (Tribünen, Fahrerlager)


def surf(i, d): return Z[i] - BANK[i] * np.clip(d, -12, 12)
def pos(i, d, h=0.0): return np.array([C[i, 0] + R[i, 0] * d, C[i, 1] + R[i, 1] * d, surf(i, d) + h])


# ------------------------------------------------------------- Netz-Sammler
class Batch:
    def __init__(s): s.v, s.f, s.uv, s.uv2, s.c, s.n, s.k = [], [], [], [], [], [], 0
    def add(s, v, f, uv=None, uv2=None, c=(1, 1, 1), n=None):
        v = np.asarray(v, float); m = len(v)
        s.v.append(v); s.f.append(np.asarray(f, int) + s.k); s.k += m
        s.uv.append(np.zeros((m, 2)) if uv is None else np.asarray(uv, float))
        s.uv2.append(np.zeros((m, 2)) if uv2 is None else np.asarray(uv2, float))
        s.c.append(np.broadcast_to(np.asarray(c, float), (m, 3)).copy())
        s.n.append(np.full((m, 3), np.nan) if n is None else np.broadcast_to(n, (m, 3)))


BATCH = {}
CHUNK = 330.0
def B(mat, i=None, key=None):
    k = (mat, key if key is not None else f"{int(S[i % N] // CHUNK):02d}")
    return BATCH.setdefault(k, Batch())


Q = np.array([[0, 1, 2, 3]])
def quad(b, p, c=(1, 1, 1), uv=((0, 0), (1, 0), (1, 1), (0, 1)), face=None):
    """face: Richtung, in die die Vorderseite zeigen soll"""
    p = np.asarray(p, float); f = Q
    if face is not None and np.cross(p[1] - p[0], p[2] - p[0]) @ np.asarray(face) < 0: f = Q[:, ::-1]
    b.add(p, f, uv=uv, c=c)


def box(b, c, ax, half, col):
    c = np.asarray(c, float); ax = np.asarray(ax, float) * np.asarray(half)[:, None]
    for k in range(3):
        for sg in (-1, 1):
            u, v, n = ax[(k + 1) % 3], ax[(k + 2) % 3], ax[k] * sg
            quad(b, [c + n - u - v, c + n + u - v, c + n + u + v, c + n - u + v], col, face=n)


def beam(b, p0, p1, t, col, t2=None):
    p0, p1 = np.asarray(p0, float), np.asarray(p1, float); y = p1 - p0; L = np.linalg.norm(y); y /= L
    x = np.cross(y, [0, 0, 1.0]); x = np.array([1.0, 0, 0]) if np.linalg.norm(x) < 1e-3 else x / np.linalg.norm(x)
    box(b, (p0 + p1) / 2, [x, y, np.cross(x, y)], [t / 2, L / 2, (t2 or t) / 2], col)


def axes(i): return np.array([[R[i, 0], R[i, 1], 0], [T[i, 0], T[i, 1], 0], [0, 0, 1]])


def extrude(mat, s0, s1, prof, col, side=1, step=2, closed=False, uvs=None, dfun=None, flat=True):
    """Profil [(d, h)] entlang der Strecke ziehen; d zählt von der Mittellinie nach außen."""
    ids = list(range(math.floor(s0 / DS), math.ceil(s1 / DS) + 1, step)); prof = [tuple(p) for p in prof]
    seg = list(zip(prof, prof[1:] + prof[:1] if closed else prof[1:]))
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in seg)
    for q, (pa, pb) in enumerate(seg):
        for i0, i1 in zip(ids, ids[1:]):
            a, b = i0 % N, i1 % N; oa = dfun(a) if dfun else 0; ob = dfun(b) if dfun else 0
            P = [pos(a, side * (pa[0] + oa), pa[1]), pos(b, side * (pa[0] + ob), pa[1]),
                 pos(b, side * (pb[0] + ob), pb[1]), pos(a, side * (pb[0] + oa), pb[1])]
            nd, nh = (pb[1] - pa[1], -(pb[0] - pa[0]))
            if closed: sg = 1 if area > 0 else -1; nd, nh = nd * sg, nh * sg
            elif -0.7 * nd + 0.7 * nh < 0: nd, nh = -nd, -nh
            face = np.r_[R[a] * side * nd, nh]
            uv = None
            if uvs: tl, off = uvs; uv = [((i0 * DS + off) / tl, 0), ((i1 * DS + off) / tl, 0), ((i1 * DS + off) / tl, 1), ((i0 * DS + off) / tl, 1)]
            quad(B(mat, a), P, col[q % len(col)] if isinstance(col, list) else col, uv=uv or ((0, 0), (1, 0), (1, 1), (0, 1)), face=face)
    if closed:
        for e, sg in ((ids[0], -1), (ids[-1], 1)):
            i = e % N; o = dfun(i) if dfun else 0
            v = np.array([pos(i, side * (p[0] + o), p[1]) for p in prof]); f = np.arange(len(v))[None]
            c = np.cross(v[1] - v[0], v[2] - v[1])
            nrm = sum(np.cross(v[k], v[(k + 1) % len(v)]) for k in range(len(v)))
            if nrm @ np.r_[T[i], 0] * sg < 0: f = f[:, ::-1]
            tri = np.array([[f[0, 0], f[0, k], f[0, k + 1]] for k in range(1, len(v) - 1)])
            B(mat, i).add(v, tri, c=col[0] if isinstance(col, list) else col)


# ---------------------------------------------------------------- Ideallinie
def racing_line():
    st = 4; c = C[::st]; r = R[::st]; n = len(c); lim = HALF - (.95 if KART else 1.45)
    D = np.zeros((n, n)); i = np.arange(n); D[i, i] = -2; D[i, (i + 1) % n] = 1; D[i, (i - 1) % n] = 1
    A = np.vstack([D * r[:, 0], D * r[:, 1]]); b = np.r_[D @ c[:, 0], D @ c[:, 1]]
    H = A.T @ A; g0 = A.T @ b; Lp = np.linalg.eigvalsh(H)[-1]; x = np.zeros(n); y = x; t = 1
    for _ in range(9000):
        xn = np.clip(y - (H @ y + g0) / Lp, -lim, lim); tn = (1 + math.sqrt(1 + 4 * t * t)) / 2
        y = xn + (t - 1) / tn * (xn - x); x, t = xn, tn
    return smooth(np.interp(np.arange(N), np.r_[np.arange(n) * st, n * st], np.r_[x, x[0]]), 5)


LINE = racing_line()


# ------------------------------------------------------- Fahrbahn, Auslauf, Kerbs
def corridor():
    nrm = np.c_[R[:, 0] * BANK, R[:, 1] * BANK, np.ones(N)]
    grad = (np.roll(Z, -1) - np.roll(Z, 1)) / (2 * DS); nrm[:, :2] -= T * grad[:, None]
    nrm /= np.linalg.norm(nrm, axis=1)[:, None]
    def strip(mat, d0, d1, h0=0.0, h1=0.0, mask=None, c=(1, 1, 1), flip=False):
        d0, d1, h0, h1 = (np.broadcast_to(np.asarray(a, float), N) for a in (d0, d1, h0, h1))
        for ch in range(int(LENGTH // CHUNK) + 1):
            ids = np.nonzero(S // CHUNK == ch)[0]; ids = np.r_[ids, ids[-1] + 1]; w = ids % N; m = len(ids)
            v = np.empty((m * 2, 3)); uv = np.empty((m * 2, 2)); uv2 = np.empty((m * 2, 2)); cc = np.empty((m * 2, 3))
            for k, (d, h) in enumerate(((d0, h0), (d1, h1))):
                v[k::2, :2] = C[w] + R[w] * d[w][:, None]; v[k::2, 2] = Z[w] - BANK[w] * np.clip(d[w], -12, 12) + h[w]
                uv[k::2] = np.c_[d[w], ids * LENGTH / N]; uv2[k::2] = np.c_[LINE[w], np.full(m, ch)]; cc[k::2] = c[w] if np.ndim(c) == 2 else c
            q = np.arange(m - 1)[:, None] * 2 + np.array([[0, 1, 3, 2]])
            keep = (np.abs(d1[w] - d0[w])[:-1] > .01) | (np.abs(d1[w] - d0[w])[1:] > .01)
            if mask is not None: keep &= mask[w][:-1] & mask[w][1:]
            q = q[keep]
            if len(q): B(mat, key=f"{ch:02d}").add(v, q if not flip else q[:, ::-1], uv, uv2, cc, np.repeat(nrm[w], 2, 0))
    strip("asphalt", -HALF, HALF)
    for k in (1, -1):
        def st(mat, a, b, h0=0., h1=0., mask=None, c=(1, 1, 1)):
            a, b = np.broadcast_to(a, N) * k, np.broadcast_to(b, N) * k
            m_ = np.clip(np.full(N, 12.0), np.minimum(a * k, b * k), np.maximum(a * k, b * k)) * k      # Knick der Querneigung bei 12 m
            hm = h0 + (h1 - h0) * np.divide(m_ - a, b - a, out=np.zeros(N), where=np.abs(b - a) > 1e-6)
            for a_, b_, g0, g1 in ((a, m_, h0, hm), (m_, b, hm, h1)): strip(mat, *((a_, b_, g0, g1) if k > 0 else (b_, a_, g1, g0)), mask=mask, c=c)
        tar = BT[k] == 2; lo = np.minimum(BA[k], W[k])
        # Bereich direkt neben der Fahrbahn: Asphalt bei Typ 2, sonst Gras
        near = np.where(tar, HALF, lo); tarb = np.where(tar, BB[k], HALF)
        st("asphalt", HALF, tarb, c=(0, 1, 1))
        st("grass", tarb, np.where(tar, tarb, lo), c=(.0, 1, 1))
        st("gravel", np.where(tar, 0, lo), np.where(tar, 0, BB[k]))
        st("grass", BB[k], W[k] + .6, c=np.c_[np.zeros(N), KERB[k] * (BT[k] == 0), np.ones(N)])
        st("asphalt" if k > 0 else "grass", W[k] + .6, E[k] + .6)
        rad = 1 / np.maximum(smooth(np.maximum(KAPPA * k, 0), 4), 1e-4); far = E[k] + .6 + np.clip(rad - E[k], 1, 11)
        st("grass", E[k] + .6, far, 0, -3.2)
        w = KERB[k] * 1.45; m = KERB[k] > 0
        st("kerb", HALF, HALF + w * .75, .004, .055 * KERB[k], mask=m)
        st("kerb", HALF + w * .75, HALF + w, .055 * KERB[k], -.03, mask=m)


# ---------------------------------------------------------------- Bauten
STEEL, WHITE, DARK, RED, BLUE, SAND, CONC = (.55, .57, .6), (.85, .85, .83), (.06, .065, .075), (.75, .05, .04), (.03, .16, .5), (.5, .42, .32), (.42, .42, .41)
HOUSE, ROOF = (tuple(INFO.get(k, WHITE)) for k in ("wandfarbe", "dachfarbe"))
ACC = (.95, .24, .05); WOOD = (.36, .22, .11)
EXCL = []            # (x, y, r): hier keine Bäume
STANDS = []
MASTS = []           # Lampenmitte x, y, z, Streckenmeter, Querabstand


def ad_uv(k):        # 2 Spalten, 8 Zeilen; Zeilen 0..3 Werbung
    c, r = k % 2, k // 2; return ((c * .5, 1 - (r + 1) / 8), (c * .5 + .5, 1 - (r + 1) / 8), (c * .5 + .5, 1 - r / 8), (c * .5, 1 - r / 8))
def num_uv(k): return ((k * .25, .375), (k * .25 + .25, .375), (k * .25 + .25, .5), (k * .25, .5))


def board(i, d, h, w, ht, uv, side, toward_driver=False, back=True):
    """Tafel; toward_driver: quer zur Strecke, sonst parallel zur Wand"""
    ax = axes(i); c = pos(i, d, h); u = ax[0] if toward_driver else ax[1] * side; n = -ax[1] if toward_driver else -ax[0] * side
    P = [c - u * w / 2, c + u * w / 2, c + u * w / 2 + ax[2] * ht, c - u * w / 2 + ax[2] * ht]
    quad(B("ads", i), P, uv=uv, face=n)
    if back: quad(B("prop", i), [p - n * .05 for p in P], DARK, face=-n)


def stand(s0, s1, side, rows=16, roof=True, d0=5.0, col=BLUE):
    STANDS.append((s0, s1, side)); base = lambda i: W[side][i] + d0
    prof = [(0, -1.5), (0, 1.6)]
    for r in range(rows): prof += [(r * .85, 1.6 + r * .46), ((r + 1) * .85, 1.6 + r * .46)]
    top = 1.6 + rows * .46; depth = rows * .85
    extrude("prop", s0, s1, prof, [CONC, CONC] + [col, CONC] * rows, side, 4, dfun=base)
    extrude("prop", s0, s1, [(depth, -1.5), (depth + .4, -1.5), (depth + .4, top + 1.4), (depth, top + 1.4)], HOUSE, side, 4, True, dfun=base)
    for r in range(rows):
        extrude("crowd", s0 + 1, s1 - 1, [(r * .85 + .45, 1.6 + r * .46), (r * .85 + .55, 2.62 + r * .46)], (1, 1, 1), side, 5, dfun=base, uvs=(20.0, r * 7.31))
    if roof:
        extrude("prop", s0 - 1, s1 + 1, [(-1.5, top + 5.6), (depth + 1, top + 3.6), (depth + 1, top + 3.95), (-1.5, top + 6.1)], [HOUSE, HOUSE, ROOF, ACC], side, 4, True, dfun=base)
        for q in range(math.ceil(s0 / DS), int(s1 / DS), 8):
            i = q % N; o = base(i)
            beam(B("prop", i), pos(i, side * (o + depth + .2), top), pos(i, side * (o + depth + .2), top + 3.8), .35, STEEL)
            beam(B("prop", i), pos(i, side * (o + depth), top + 1), pos(i, side * (o + 2), top + 5.4), .22, STEEL)
    for i0 in (s0, s1):     # Seitenwände
        i = sidx(i0); o = base(i); sg = -1 if i0 == s0 else 1
        P = [pos(i, side * o, -1.5), pos(i, side * (o + depth), -1.5), pos(i, side * (o + depth), top), pos(i, side * o, 1.6)]
        quad(B("prop", i), P, HOUSE, face=np.r_[T[i] * sg, 0])


def widen(s0, s1, side, w): E[side] = np.maximum(E[side], W[side] + w * window(s0 - 4, s1 + 4, 25))


def corner_s(k, off=0): lo, hi, sg = ARC[k]; return lo * DS + off, hi * DS + off, -sg


def plan_stands():
    L = []; COL = {"blau": BLUE, "rot": RED, "akzent": ACC, "holz": WOOD}
    for t in INFO["tribuenen"]:
        if "kurve" in t: a, b, o = corner_s(NAMES.index(t["kurve"])); at = lambda q: {"a": a, "b": b}[q[0]] + float(q[1:])
        else: o = t["seite"]; at = lambda q: S_START + q
        L.append((at(t["von"]), at(t["bis"]), o, t["reihen"], t["dach"], COL[t["farbe"]]))
    return L


def city():
    """Beleuchtete Stadt am Horizont, Kräne und Lichterketten (nur Nachtprofil)."""
    r = np.random.default_rng(31); put = []
    def house(x, y, hw, hd, h, a, tint):
        z = float(height(np.array([x]), np.array([y]))[0]) - 4; b = B("city", key=f"{int(x // 700)}_{int(y // 700)}"); u, v = np.array([math.cos(a), math.sin(a), 0]), np.array([-math.sin(a), math.cos(a), 0]); c = np.array([x, y, z]); s = r.random(); Z_ = np.array([0, 0, h])
        for n_, t_, w, d in ((u, v, hd, hw), (-u, -v, hd, hw), (v, -u, hw, hd), (-v, u, hw, hd)):
            p = [c + n_ * d - t_ * w, c + n_ * d + t_ * w, c + n_ * d + t_ * w + Z_, c + n_ * d - t_ * w + Z_]; k = np.array([[-w, 0], [w, 0], [w, h], [-w, h]]) + 40 * s
            b.add(p, Q if np.cross(p[1] - p[0], p[2] - p[0]) @ n_ > 0 else Q[:, ::-1], uv=k, uv2=np.tile([s, h], (4, 1)), c=tint)
        quad(b, [c + Z_ + u * i * hw + v * j * hd for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))], (.05, .05, .055), face=(0, 0, 1))
    for _ in range(6000):
        a, q = r.uniform(0, 6.283), r.uniform(0, 1) ** .7 * 1500 + 250; x, y = -60 + 1.35 * q * math.cos(a), 0 + q * math.sin(a); i, d, _b = nearest(np.array([x]), np.array([y])); gap = abs(d[0]) - max(E[1][i[0]], E[-1][i[0]])
        if gap < 55 or any(math.hypot(x - p[0], y - p[1]) < p[2] + 16 for p in put): continue
        tall = gap > 260 and fbm(np.array([x]), np.array([y]), 1 / 420, 2, 41)[0] > .5; w = r.uniform(9, 17) if tall else r.uniform(7, 22)
        h = r.uniform(40, 175) if tall else r.uniform(6, 13) if gap < 160 else r.uniform(9, 32)
        if not tall and r.random() < .45: continue
        put.append((x, y, w * 1.4)); house(x, y, w, r.uniform(7, 16), h, r.integers(0, 4) * .4, [(.30, .27, .23), (.22, .24, .27), (.35, .33, .30), (.13, .15, .18)][r.integers(4)])
        if len(put) > 430: break
    b = B("prop", key="crane"); g = B("glow", key="crane")
    for x, y, h, a in ((330, 200, 58, .4), (-60, 120, 66, 2.2), (-250, 560, 62, 5.6), (930, 260, 70, 3.3), (560, -420, 60, 1.2), (-960, -120, 64, .2)):
        z = float(height(np.array([x * 1.]), np.array([y * 1.]))[0]) - 3; c = np.array([x, y, z]); t = c + [0, 0, h]; u = np.array([math.cos(a), math.sin(a), 0]); YEL = (.55, .36, .03)
        for q in range(4): o = np.array([(-1) ** (q // 2), (-1) ** (q % 2), 0]) * .9; beam(b, c + o, t + o, .22, YEL)
        for k in np.arange(0, h, 3.6): beam(b, c + [-.9, -.9, k], c + [.9, -.9, k + 3.6], .12, YEL); beam(b, c + [.9, .9, k], c + [-.9, .9, k + 3.6], .12, YEL)
        for o in (-.8, .8): beam(b, t - u * 15 + [0, 0, o], t + u * 46 + [0, 0, o * (1 if o < 0 else .8)], .25, YEL)
        for k in np.arange(-15, 45, 3.): beam(b, t + u * k + [0, 0, -.8], t + u * (k + 3) + [0, 0, .7], .12, YEL)
        beam(b, t, t + [0, 0, 8], .5, YEL); beam(b, t + [0, 0, 8], t + u * 30, .1, STEEL); beam(b, t + [0, 0, 8], t - u * 14, .1, STEEL); box(b, t - u * 13 - [0, 0, 2], np.eye(3), (1.5, 1.5, 1.6), CONC)
        for p in (t + [0, 0, 8.6], t + u * 46, t - u * 15): box(g, p, np.eye(3), (.45, .45, .45), (1, .02, .01))


def palms():
    if INFO["kulisse"] not in ("wueste", "hafen"): return np.zeros((0, 6))
    r = np.random.default_rng(8); out = []
    for _ in range(5200):
        q = r.integers(N); k = r.choice([-1, 1]); d = E[k][q] + r.uniform(5, 46) ** 1.0; x, y = C[q] + R[q] * d * k; i, dd, _b = nearest(np.array([x]), np.array([y]))
        if abs(dd[0]) < max(E[1][i[0]], E[-1][i[0]]) + 4 or fbm(np.array([x]), np.array([y]), 1 / 70, 2, 51)[0] < .56 or any(math.hypot(x - p[0], y - p[1]) < 5 for p in out): continue
        out.append((x, y, float(height(np.array([x]), np.array([y]))[0]) - .2, r.uniform(0, 6.28), r.uniform(.8, 1.25), int(r.integers(2))))
        if len(out) >= 420: break
    return np.array(out)


def props():
    n = N
    if KART: kartbahn.props(SimpleNamespace(**globals())); return
    # Leitplanken (drei Holme) beidseitig, außer vor den Garagen
    arm = [(0, 1.05), (-.1, .96), (0, .84), (-.1, .7), (0, .58), (-.1, .44), (0, .3), (.02, -.4)]
    gar = lambda s: (s - GAR0 + 6) % LENGTH < GAR1 - GAR0 + 12
    for k in (1, -1):
        for a in range(0, n - 1, 2):
            if k == 1 and gar(a * DS): continue
            if INFO.get("mauer"): extrude("prop", a * DS, a * DS + 4, [(.45, -.4), (.40, .95), (.02, .95), (-.06, -.4)], [CONC, WHITE, RED if (a // 6) % 2 else WHITE] if a % 60 < 24 else CONC, k, 2, dfun=lambda i, k=k: W[k][i]); continue
            extrude("prop", a * DS, a * DS + 4, arm, STEEL, k, 2, dfun=lambda i, k=k: W[k][i])
    # Fangzaun hinter der Wand: Geraden-Tribünen und Kurvenaußenseiten
    fen = {1: np.zeros(n, bool), -1: np.zeros(n, bool)}
    fen[-1] |= window(S_START - 420, S_START + 420, 1) > .5
    for lo, hi, sg in ARC: fen[-sg] |= window(lo * DS - 40, hi * DS + 70, 1) > .5
    for s0, s1, sd, *_ in PLAN: fen[sd] |= window(s0 - 20, s1 + 20, 1) > .5
    if INFO.get("mauer"): fen[-1][:] = True; fen[1] |= ~np.array([gar(q) for q in S]); tun = np.array([kulissen.covered(SimpleNamespace(**globals()), q) for q in S]); fen[1][tun] = False; fen[-1][tun] = False
    for k in (1, -1):
        for a in range(0, n, 2):
            if not fen[k][a]: continue
            i, j = a, (a + 2) % n; w0, w1 = W[k][i] + .5, W[k][j] + .5; s0 = a * DS
            for (h0, d0), (h1, d1), v0, v1 in (((.9, 0), (3.6, 0), 0, 1), ((3.6, 0), (4.4, -.7), 1, 1.35)):
                quad(B("fence", i), [pos(i, k * (w0 + d0), h0), pos(j, k * (w1 + d0), h0), pos(j, k * (w1 + d1), h1), pos(i, k * (w0 + d1), h1)],
                     uv=[(s0 / 2, v0 * 1.35), (s0 / 2 + 2, v0 * 1.35), (s0 / 2 + 2, v1 * 1.35), (s0 / 2, v1 * 1.35)])
            beam(B("prop", i), pos(i, k * (w0 + .06), -.3), pos(i, k * (w0 + .06), 3.65), .09, STEEL)
            beam(B("prop", i), pos(i, k * (w0 + .06), 3.6), pos(i, k * (w0 - .7), 4.4), .07, STEEL)
    # Werbebanden an der Wand
    for a in range(0, n, 5):
        for k in (1, -1):
            s = a * DS
            if k == 1 and (s - PIT0 + 60) % LENGTH < PIT1 - PIT0 + 120: continue
            if KAPPA[(a + 2) % n] * k > .008: continue      # gerade Tafel würde in die Innenwand schneiden
            if (a // 5) % 9 > 5: continue
            i = (a + 2) % n; j = (a + 4) % n; i0 = a % n
            u = ad_uv((a // 45 * 3 + (k > 0) * 2) % 8)
            P = [pos(i0, k * (W[k][i0] - .16), .12), pos(j, k * (W[k][j] - .16), .12), pos(j, k * (W[k][j] - .16), 1.08), pos(i0, k * (W[k][i0] - .16), 1.08)]
            if k > 0: u = (u[1], u[0], u[3], u[2])
            # links steht der Fahrer rechts davon: Text läuft in Fahrtrichtung
            quad(B("ads", i), P, uv=u if k < 0 else u, face=np.r_[-k * R[i], 0])
    # Tecpro-Blöcke an den harten Bremszonen
    for q in map(NAMES.index, INFO["puffer"]):
        lo, hi, sg = ARC[q]; o = -sg; cnt = 0
        for a in range(lo - 4, hi + 14):
            i = a % n; ax = axes(i); c = pos(i, o * (W[o][i] - .75), .55)
            box(B("prop", i), c, ax, (.5, DS / 2 * (1 + abs(KAPPA[i]) * W[o][i]) * .97, .6), (RED, WHITE, BLUE)[(cnt // 3) % 3]); cnt += 1
    # Bremstafeln
    for q in map(NAMES.index, INFO["bremstafeln"]):
        lo = ARC[q][0]
        for m, dist in enumerate((150, 100, 50)):
            i = int(lo - dist / DS) % n
            for k in (1, -1):
                d = k * min(W[k][i] - 1.4, HALF + 3.2)
                if k == 1 and pit[i] > .02: d = HALF + 2.4
                board(i, d, 1.0, 1.6, .8, num_uv(m), k, True)
                beam(B("prop", i), pos(i, d, 0) + np.r_[T[i] * .08, 0], pos(i, d, 1.1) + np.r_[T[i] * .08, 0], .08, STEEL)
    # Boxenmauer, Boxengebäude, Rennleitung
    extrude("prop", PIT0 + 60, PIT1 - 60, [(PIT_ISLAND[0], -.2), (PIT_ISLAND[1], -.2), (PIT_ISLAND[1], 1.15), (PIT_ISLAND[0], 1.15)], [WHITE, WHITE, ACC, WHITE], 1, 4, True)
    for q in range(int(GAR0 / DS), int(GAR1 / DS), 10):     # Kommandostände
        i = q % n; ax = axes(i); box(B("prop", i), pos(i, PIT_ISLAND[1] + .7, 2.35), ax, (.75, 2.6, .06), DARK)
        beam(B("prop", i), pos(i, PIT_ISLAND[1] + .2, 1.1), pos(i, PIT_ISLAND[1] + .2, 2.35), .1, STEEL)
    F = W[1][sidx(S_START)] + .6
    # Garagenzeile: Front besteht aus Pfeilern und Sturz, dahinter die Halle
    P0, P1 = GAR0, GAR1; H1, H2 = 4.6, 9.4
    extrude("prop", P0, P1, [(F + 13, -2), (F + 14, -2), (F + 14, H2), (F + 13, H2)], HOUSE, 1, 8, True)
    extrude("prop", P0, P1, [(F, 3.6), (F + .3, 3.6), (F + .3, H1), (F, H1)], [WHITE, WHITE, WHITE, WHITE], 1, 8, True)
    extrude("prop", P0, P1, [(F - 2.2, H1), (F + 13.5, H1), (F + 13.5, H1 + .35), (F - 2.2, H1 + .35)], [CONC, HOUSE, HOUSE, ACC], 1, 8, True)
    extrude("glass", P0 + 2, P1 - 2, [(F + 1.4, H1 + .35), (F + 1.1, H2)], (1, 1, 1), 1, 4)
    extrude("prop", P0 - 1, P1 + 1, [(F - 3.0, H2 + .7), (F + 14.5, H2), (F + 14.5, H2 + .5), (F - 3.0, H2 + 1.1)], [HOUSE, HOUSE, ROOF, ACC], 1, 8, True)
    extrude("prop", P0, P1, [(F + .3, .03), (F + 13, .03)], (.33, .34, .35), 1, 8)
    TEAM = [(.02, .3, .32), (.6, .04, .05), (.85, .4, .03), (.05, .1, .42), (.3, .3, .32), (.03, .32, .14), (.4, .05, .35), (.75, .65, .05)]
    for g, q in enumerate(range(int(P0 / DS), int(P1 / DS) + 1, 8)):
        i = q % n; ax = axes(i); box(B("prop", i), pos(i, F + 6.5, 1.7), ax, (6.5, .22, 2.3), HOUSE)
        if q + 8 <= int(P1 / DS):
            j = (q + 4) % n; axj = axes(j); tc = TEAM[(g // 2) % 8]
            quad(B("prop", j), [pos(j, F + 9, .03) - axj[1] * 7.6, pos(j, F + 9, .03) + axj[1] * 7.6, pos(j, F + 9, 3.6) + axj[1] * 7.6, pos(j, F + 9, 3.6) - axj[1] * 7.6], tc, face=-axj[0])
            box(B("prop", j), pos(j, F + .1, 4.1), axj, (.25, 7.2, .42), tc)
            box(B("prop", j), pos(j, F + 8, .75) + axj[1] * 4, axj, (.5, 1.6, .7), DARK)
            box(B("prop", j), pos(j, F + 3.2, 3.5), axj, (2.2, 2.6, .05), (3, 3, 2.8))
        beam(B("prop", i), pos(i, F - 2, H1), pos(i, F - 2.4, H2 + .8), .16, STEEL)
    for e in (GAR0 - .5, GAR1 + .5):
        i = sidx(e); box(B("prop", i), pos(i, F + 7, H2 / 2 - 1), axes(i), (7, .4, H2 / 2 + 1), HOUSE)
    i = sidx(GAR1 + 16); ax = axes(i)            # Turm der Rennleitung
    box(B("prop", i), pos(i, F + 8, 8), ax, (4.5, 5, 10), HOUSE); box(B("glass", i), pos(i, F + 7.5, 20), ax, (6, 6.5, 2.0), (1, 1, 1))
    box(B("prop", i), pos(i, F + 7.5, 22.4), ax, (7, 7.5, .4), ACC); box(B("prop", i), pos(i, F + 7.5, 17.8), ax, (6.6, 7, .25), WHITE)
    beam(B("prop", i), pos(i, F + 8, 22), pos(i, F + 8, 34), .3, STEEL)
    # Fahrerlager: Trucks und Motorhomes
    for q in range(int(GAR0 / DS) + 4, int(GAR1 / DS) - 4, 5):
        i = q % n; ax = axes(i); c = TEAM[(q // 10) % 8]
        box(B("prop", i), pos(i, F + 31, 2.3), ax, (7, 1.3, 1.8), c); box(B("prop", i), pos(i, F + 39.5, 1.7), ax, (1.2, 1.2, 1.5), WHITE)
        if q % 2 == 0: box(B("prop", i), pos(i, F + 52, 2.5), ax, (6, 4, 2.8), WHITE); box(B("prop", i), pos(i, F + 52, 5.5), ax, (6.6, 4.5, .2), c)
    # Startbrücke mit Ampel
    def gantry(s, h, txt, lights=False):
        i = sidx(s); ax = axes(i); a, b = -(W[-1][i] + 1.2), (PIT_ISLAND[1] + .8 if pit[i] > .5 else W[1][i] + 1.2)
        for d in (a, b):
            for t in (-1.2, 1.2): beam(B("prop", i), pos(i, d, -1) + ax[1] * t, pos(i, d, h + 1.9) + ax[1] * t, .4, DARK)
        c = (pos(i, a, h) + pos(i, b, h)) / 2; c[2] = Z[i] + h; hw = (b - a) / 2
        for t in (-1.2, 1.2):
            for z in (0, 1.9): beam(B("prop", i), c - ax[0] * hw + ax[1] * t + ax[2] * z, c + ax[0] * hw + ax[1] * t + ax[2] * z, .25, DARK)
        nx = 5
        for k in range(nx):
            cc = c + ax[0] * (k - (nx - 1) / 2) * (2 * hw / nx); w = 2 * hw / nx * .485; u = ad_uv(txt[k % len(txt)])
            for sg in (-1, 1):
                p = cc + ax[1] * sg * 1.36; uu = u if sg < 0 else (u[1], u[0], u[3], u[2])
                quad(B("ads", i), [p - ax[0] * w - ax[2] * .1, p + ax[0] * w - ax[2] * .1, p + ax[0] * w + ax[2] * 2.0, p - ax[0] * w + ax[2] * 2.0], uv=uu, face=ax[1] * sg)
        box(B("prop", i), c + ax[2] * 2.0, ax, (hw, 1.35, .06), DARK); box(B("prop", i), c - ax[2] * .15, ax, (hw, 1.35, .04), DARK)
        if lights:
            for k in range(5):
                p = c + ax[0] * (k - 2) * .95 - ax[2] * 1.05 - ax[1] * 1.3
                box(B("prop", i), p, ax, (.36, .12, .8), DARK)
                for z in (-.35, .35): box(B("glow", i), p - ax[1] * .13 + ax[2] * z, ax, (.24, .02, .24), (1, .03, .02))
    gantry(S_START + 8, 6.6, [7, 0, 7, 1, 7], True)
    for g in INFO["bruecken"]: gantry(ARC[NAMES.index(g["kurve"])][1] * DS + g["nach"], 6.2, g["tafeln"])
    # Streckenposten
    for q, (lo, hi, sg) in enumerate(ARC):
        i = (lo - 12) % n; o = -sg; ax = axes(i); d = o * (W[o][i] + 3.2)
        if o == 1 and pit[i] > .02: continue
        box(B("prop", i), pos(i, d, 1.4), ax, (1.1, 1.4, 1.9), ACC); box(B("prop", i), pos(i, d, 3.4), ax, (1.5, 1.8, .1), WHITE)
        box(B("glow", i), pos(i, o * (W[o][i] + .3), 2.4) - ax[1] * .1, ax, (.5, .06, .35), (.05, 1, .15))
    # Flutlichtmasten rund um die Strecke, abwechselnd links und rechts
    M = INFO["masten"]; lat = bool(M) and M.get("art") == "laterne"; cnt = round(LENGTH / M["abstand"]) if M else 0
    for q in range(cnt):
        i = sidx(q * LENGTH / cnt); k = 1 if q % 2 else -1
        d = W[k][i] + (17.5 if k == 1 and gar(S[i]) else 2.4); hh = (22.0 if lat and abs((S[i] - S_START + LENGTH / 2) % LENGTH - LENGTH / 2) < 330 else M["hoehe"]) + min(max(d - 20, 0) * .25, 5); ax = axes(i); p = pos(i, k * d, -5)
        near = np.abs(nearest(p[:1], p[1:2])[1][0]); j = nearest(p[:1], p[1:2])[0][0]
        if near < W[1 if nearest(p[:1], p[1:2])[1][0] > 0 else -1][j] + 1.5: continue      # stünde auf einem anderen Streckenteil
        t = pos(i, k * d, hh); inw = -k * ax[0]; b = B("prop", i)
        box_near = abs((S[i] - S_START + LENGTH / 2) % LENGTH - LENGTH / 2) < 330      # Start und Ziel: hohe Masten über Tribüne und Box
        if lat and not box_near:     # Straßenlaterne: schlanker Mast mit Ausleger, Leuchte über der Mauer
            if kulissen.covered(SimpleNamespace(**globals()), S[i]): continue
            beam(b, pos(i, k * d, -1), t, .20, DARK); c = t + inw * 2.2 + ax[2] * .5; beam(b, t, c, .13, DARK); box(b, c, ax, (.62, .30, .10), DARK); dn = np.array([inw[0] * .25, inw[1] * .25, -.97])
            quad(B("lamp", i), [c - ax[2] * .11 + ax[0] * u * .52 + ax[1] * v * .22 for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))], uv=((0, 0), (1, 0), (1, 1), (0, 1)), face=(0, 0, -1)); MASTS.append((*(c - ax[2] * .15), S[i], k * d)); continue
        for u in (-1, 1):
            for v in (-1, 1): beam(b, p + ax[0] * u * .55 + ax[1] * v * .55, t + ax[0] * u * .22 + ax[1] * v * .22, .11, STEEL)
        for z in np.arange(1, hh, 1.9):
            w = .55 - .33 * (z + 5) / (hh + 5); sg = 1 if int(z / 1.9) % 2 else -1; c = pos(i, k * d, z)
            for n_, m_ in ((0, 1), (1, 0)):
                for e in (-1, 1): beam(b, c + ax[n_] * e * w - ax[m_] * w * sg, c + ax[n_] * e * w + ax[m_] * w * sg + ax[2] * 1.9, .05, STEEL)
        dn = np.array([inw[0] * .80, inw[1] * .80, -.60]); up = np.cross(ax[1], dn); up *= np.sign(up[2]); c = t + inw * .7 + ax[2] * .8
        box(b, c - dn * .16, [dn, ax[1], up], (.10, 2.3, 1.25), DARK); beam(b, t, c - dn * .2, .3, DARK)
        for y in np.linspace(-1.86, 1.86, 6):
            for z in (-.8, 0, .8): quad(B("lamp", i), [c + ax[1] * (y + a_ * .27) + up * (z + b_ * .31) for a_, b_ in ((-1, -1), (1, -1), (1, 1), (-1, 1))], uv=((0, 0), (1, 0), (1, 1), (0, 1)), face=dn)
        MASTS.append((*c, S[i], k * d))
    # Ziellinie und Startplätze
    def paint(i, d0, d1, y0, y1, c=WHITE):
        ax = axes(i); g = (Z[(i + 1) % n] - Z[i - 1]) / (2 * DS)
        quad(B("paint", i), [pos(i, d, .012) + ax[1] * y + ax[2] * g * y for d, y in ((d0, y0), (d1, y0), (d1, y1), (d0, y1))], c, face=(0, 0, 1))
    i = sidx(S_START)
    for r in range(3):
        for k in range(28): paint(i, -HALF + k * .5, -HALF + k * .5 + .5, r * .5, r * .5 + .5, WHITE if (r + k) % 2 else (.01, .01, .01))
    for g in range(20):
        i = sidx(S_START - 9 - g * 8); d = 3.1 if g % 2 else -3.1
        paint(i, d - 1.25, d + 1.25, 0, .16); paint(i, d - 1.25, d - 1.1, -1.4, 0); paint(i, d + 1.1, d + 1.25, -1.4, 0)
    for g in range(int(GAR0 / DS) + 4, int(GAR1 / DS) - 3, 8):
        i = g % n; paint(i, F - 7.0, F - 6.85, -5.5, 5.5, (.9, .7, .05)); paint(i, F - 7, F - 1.2, -5.5, -5.35, (.9, .7, .05)); paint(i, F - 7, F - 1.2, 5.35, 5.5, (.9, .7, .05))
    if INFO["kulisse"] != "wueste": kulissen.build(SimpleNamespace(**globals()), INFO["kulisse"]); return
    city()
    # Heißluftballons (nur Tag) und Riesenrad
    def balloon(c, r, cols):
        nu, nv = 24, 14; v = []; cc = []
        for a in range(nv + 1):
            t = a / nv; ph = t * math.pi; rr = r * math.sin(ph) ** .8 * (1 if t < .5 else 1 - .35 * (t - .5) * 2) + (.25 * r if a == nv else 0) * .4
            for b_ in range(nu + 1): v.append(c + np.array([rr * math.cos(b_ / nu * 2 * math.pi), rr * math.sin(b_ / nu * 2 * math.pi), r * math.cos(ph) * (1 if t < .5 else 1.35)])); cc.append(cols[(b_ // 2 + (a > 9)) % len(cols)])
        f = [[a * (nu + 1) + b_, (a + 1) * (nu + 1) + b_, (a + 1) * (nu + 1) + b_ + 1, a * (nu + 1) + b_ + 1] for a in range(nv) for b_ in range(nu)]
        b = B("prop", key="sky"); b.add(v, f, c=np.array(cc))
        box(b, c - np.array([0, 0, r * 1.75]), np.eye(3), (1, 1, .8), (.3, .16, .07))
        for x in (-.9, .9):
            for y in (-.9, .9): beam(b, c + np.array([x, y, -r * 1.7]), c + np.array([x * 2, y * 2, -r * 1.3]), .06, DARK)
    for x, y, z, r, cs in ((330, 660, 150, 12, (RED, WHITE)), (90, 820, 215, 13, (BLUE, (.9, .6, .05))), (960, 330, 180, 12, (ACC, DARK)), (-260, 40, 170, 12, ((.02, .4, .4), WHITE)), (1250, -150, 260, 14, ((.5, .05, .4), (.95, .7, .1)))):
        balloon(np.array([x, y, z], float), r, cs)
    c = np.array([-330.0, -190, 38]); b = B("prop", key="wheel"); r = 27; m = 24; EXCL.append((c[0], c[1], 45))
    pt = lambda a, rr, y: c + np.array([math.cos(a) * rr, y, math.sin(a) * rr])
    for k in range(m):
        a0, a1 = 2 * math.pi * k / m, 2 * math.pi * (k + 1) / m
        for y in (-1.4, 1.4): beam(b, pt(a0, r, y), pt(a1, r, y), .3, WHITE); beam(b, pt(a0, .5, y * .6), pt(a0, r, y), .1, STEEL)
        beam(b, pt(a0, r, -1.4), pt(a0, r, 1.4), .15, STEEL)
        if k % 2 == 0: box(b, pt(a0, r, 0) - np.array([0, 0, 1.6]), np.eye(3), (1.1, 1.0, 1.1), (ACC, WHITE, BLUE)[k // 2 % 3])
    for sx in (-1, 1):
        for y in (-3, 3): beam(b, c + np.array([0, y * .8, 0]), c + np.array([sx * 13, y * 1.8, -45]), .8, WHITE)
    beam(b, c + np.array([0, -3, 0]), c + np.array([0, 3, 0]), 1.6, STEEL)


# ---------------------------------------------------------------- Gelände
def fbm(x, y, f, octs=4, seed=0):
    g = np.random.default_rng(seed).random((64, 64)); out = 0; amp = 1; tot = 0
    for o in range(octs):
        u, v = x * f + 17.3 * o, y * f + 9.1 * o; i, j = np.floor(u).astype(int), np.floor(v).astype(int); a, b = u - i, v - j
        a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b); G = lambda p, q: g[p % 64, q % 64]
        out = out + amp * ((G(i, j) * (1 - a) + G(i + 1, j) * a) * (1 - b) + (G(i, j + 1) * (1 - a) + G(i + 1, j + 1) * a) * b); tot += amp; amp *= .5; f *= 2
    return out / tot


def nearest(x, y):
    x, y = np.ravel(x), np.ravel(y); idx = np.empty(len(x), int); base = np.empty(len(x)); c = C[::3]; z = Z[::3]
    for a in range(0, len(x), 4000):
        dx = x[a:a + 4000, None] - c[:, 0]; dy = y[a:a + 4000, None] - c[:, 1]; d2 = dx * dx + dy * dy
        idx[a:a + 4000] = d2.argmin(1) * 3; w = np.exp(-(d2 - d2.min(1)[:, None]) / (2 * 130 ** 2)); base[a:a + 4000] = (w * z).sum(1) / w.sum(1)
    best = idx.copy(); bd = np.full(len(x), 1e18)
    for o in (-2, -1, 0, 1, 2):
        j = (idx + o) % N; d = (x - C[j, 0]) ** 2 + (y - C[j, 1]) ** 2; m = d < bd; best[m] = j[m]; bd[m] = d[m]
    d = (x - C[best, 0]) * R[best, 0] + (y - C[best, 1]) * R[best, 1]
    return best, np.copysign(np.sqrt(bd), d), base


def height(x, y):
    sh = np.shape(x); i, d, base = nearest(x, y); x, y = np.ravel(x), np.ravel(y); e = np.where(d > 0, E[1][i], E[-1][i]); a = np.abs(d) - e
    GL = INFO["gelaende"]; hills = (fbm(x, y, 1 / 210, 4, 1) - .5) * GL["huegel"] * sstep(15, 170, a) + np.maximum(fbm(x, y, 1 / 620, 5, 2) - .32, 0) * GL["berge"] * sstep(120, 900, a)
    far = np.maximum(fbm(x, y, 1 / 1500, 6, 3) - .3, 0) * GL["fern"] * sstep(1300, 4200, a)
    t = sstep(2, 62, a)
    z = (Z[i] - BANK[i] * np.clip(d, -12, 12) - 1.7) * (1 - t) + (base + hills + far - .6) * t
    return kulissen.relief(SimpleNamespace(**globals()), INFO["kulisse"], x, y, z, a, Z[i], base, i, d).reshape(sh)


def terrain():
    def axis(a, b, st):
        core = np.arange(a, b + st, st); g = np.cumsum(st * (q := INFO["gelaende"].get("stufen", 1.17)) ** np.arange(1, int(28 * math.log(1.17) / math.log(q)) + 1)); g = g[g < 7000]
        return np.r_[core[0] - g[::-1], core, core[-1] + g]
    X, Y = axis(*INFO["gelaende"]["x"], 11.0), axis(*INFO["gelaende"]["y"], 11.0); gx, gy = np.meshgrid(X, Y, indexing='ij'); z = height(gx, gy)
    nx = -np.gradient(z, X, axis=0); ny = -np.gradient(z, Y, axis=1); nr = np.dstack([nx, ny, np.ones_like(z)]); nr /= np.linalg.norm(nr, axis=2)[..., None]
    st = 34
    for a in range(0, len(X) - 1, st):
        for b in range(0, len(Y) - 1, st):
            sl = np.s_[a:a + st + 1, b:b + st + 1]; m, k = z[sl].shape; v = np.dstack([gx[sl], gy[sl], z[sl]]).reshape(-1, 3)
            id_ = np.arange(m * k).reshape(m, k); f = np.stack([id_[:-1, :-1], id_[1:, :-1], id_[1:, 1:], id_[:-1, 1:]], -1).reshape(-1, 4)
            B("grass", key=f"t{a // st}_{b // st}").add(v, f, uv=v[:, :2], c=(1, 1, 1), n=nr[sl].reshape(-1, 3))


def trees():
    WD = INFO["wald"]; m = WD["zahl"]
    if not m: return np.zeros((0, 7))
    x = rng.uniform(*WD["x"], m); y = rng.uniform(*WD["y"], m); i, d, _ = nearest(x, y)
    a = np.abs(d) - np.where(d > 0, E[1][i], E[-1][i]); wood = fbm(x, y, 1 / 150, 3, 5)
    p = np.where(wood > .54, .62, .035) * sstep(1500, 500, a) + np.where((a < 45) & (wood > .42), .3, 0); GAP = WD.get("abstand", 6.5); rim = WD.get("abstand_nah", GAP)
    if "dichte" in WD: p = np.where(wood > WD.get("lichtung", .36), WD["dichte"], .02) * sstep(1600, 700, a)
    if "grenze" in WD: p = p * sstep(WD["grenze"] + 25, WD["grenze"] - 25, height(x, y))
    keep = (a > WD.get("rand", 13)) & (rng.random(len(x)) < p)
    if INFO.get("felsen"): sl = kulissen.slopes(SimpleNamespace(**globals())); keep &= (np.where(d > 0, sl[1][i], sl[-1][i]) < 1) | (a > 18)     # nicht in die Felswand
    for ex, ey, r in EXCL: keep &= np.hypot(x - ex, y - ey) > r
    x, y, wood = x[keep], y[keep], wood[keep]; need = np.where(a[keep] < 95, rim, GAP); cell = {}; sel = []
    for k in range(len(x)):          # Mindestabstand 6,5 m
        c = (int(x[k] // GAP), int(y[k] // GAP))
        if any(math.hypot(x[k] - x[j], y[k] - y[j]) < min(need[k], need[j]) for u in (-1, 0, 1) for w in (-1, 0, 1) for j in cell.get((c[0] + u, c[1] + w), ())): continue
        cell.setdefault(c, []).append(k); sel.append(k)
    x, y = x[sel], y[sel]; z = height(x, y); kind = (fbm(x, y, 1 / 260, 2, 9) + rng.normal(0, .07, len(x)) > WD.get("laub", .52)).astype(int)
    return np.c_[x, y, z - .15, rng.uniform(0, 6.283, len(x)), rng.uniform(.75, 1.35, len(x)), kind, rng.random(len(x))]


# ---------------------------------------------------------------- Ausgabe
def make_objects():
    objs = {}
    for (mat, key), b in sorted(BATCH.items()):
        v = np.vstack(b.v); uv, uv2, c, nn = map(np.vstack, (b.uv, b.uv2, b.c, b.n)); faces = [f.tolist() for F_ in b.f for f in F_]
        me = bpy.data.meshes.new(f"{mat}_{key}"); me.from_pydata(v.tolist(), [], faces); me.shade_smooth()
        li = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", li)
        for name, a in (("UVMap", uv), ("UV2", uv2)): me.uv_layers.new(name=name).data.foreach_set("uv", a[li].astype('f').ravel())
        auto = np.empty(len(v) * 3, 'f'); me.vertex_normals.foreach_get("vector", auto); auto = auto.reshape(-1, 3)
        nn = np.where(np.isnan(nn), auto, nn); me.normals_split_custom_set_from_vertices(nn.tolist())
        m = bpy.data.materials.get(mat) or bpy.data.materials.new(mat); me.materials.append(m)
        o = bpy.data.objects.new(me.name, me); bpy.context.scene.collection.objects.link(o); objs[(mat, key)] = (o, v, nn, faces, c)
    # Umgebungsverdeckung und Sonnenschatten je Eckpunkt für die Bauten
    V, F_ = [], []; k = 0
    for (mat, key), (o, v, nn, faces, c) in objs.items():
        if mat in ("fence", "crowd", "paint", "ads", "lamp", "city", "water", "fall"): continue
        V += v.tolist(); F_ += [[a + k for a in f] for f in faces]; k += len(v)
    bvh = BVHTree.FromPolygons(V, F_); g = rng.normal(size=(14, 3)); g /= np.linalg.norm(g, axis=1)[:, None]
    for (mat, key), (o, v, nn, faces, c) in objs.items():
        col = np.c_[c, np.ones(len(c))]
        if mat in ("prop", "crowd", "ads", "glass"):
            ctr = np.zeros_like(v); cnt = np.zeros(len(v))
            for f in faces: ctr[f] += v[f].mean(0); cnt[f] += 1
            p = v * .92 + ctr / np.maximum(cnt, 1)[:, None] * .08 + nn * .04      # leicht zur Flächenmitte
            ao = np.empty(len(v)); sun = np.empty(len(v))
            for q in range(len(v)):
                h = 0
                for r in g:
                    w = r + nn[q] * 1.05; hit = bvh.ray_cast(p[q].tolist(), w.tolist(), 14.0)[3]; h += 1 if hit is None else min(hit / 14, 1) ** .7
                ao[q] = h / len(g); sun[q] = bvh.ray_cast(p[q].tolist(), SUN.tolist(), 900)[0] is None
            col[:, 3] = ao
            li = np.empty(len(o.data.loops), int); o.data.loops.foreach_get("vertex_index", li)
            o.data.uv_layers["UV2"].data.foreach_set("uv", np.c_[sun, np.zeros(len(v))][li].astype('f').ravel())
        a = o.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", col.astype('f').ravel()); o.data.color_attributes.active_color = a
    return objs


PROBEN = float(next((a.split("=")[1] for a in sys.argv if a.startswith("--proben=")), 1))      # Anteil der Proben, 0.33 reicht ohne Grafikkarte


def bake(objs, TREES, rect, wpx):
    """Sonnenschatten (R) und Himmelssicht (G) der gesamten Bodenfläche von oben rendern."""
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; pr = bpy.context.preferences.addons['cycles'].preferences
    try: pr.compute_device_type = 'METAL'; pr.get_devices(); [setattr(d, 'use', True) for d in pr.devices]; sc.cycles.device = 'GPU'
    except Exception as e: print("CPU-Bake", e)
    sc.cycles.max_bounces = 8; sc.cycles.diffuse_bounces = 0; sc.cycles.use_denoising = True; sc.view_settings.view_transform = 'Raw'
    m = bpy.data.materials.new("bake"); m.use_nodes = True; nt = m.node_tree; bs = nt.nodes.new('ShaderNodeBsdfDiffuse'); bs.inputs[0].default_value = (1, 1, 1, 1)
    nt.links.new(bs.outputs[0], nt.nodes['Material Output'].inputs[0])
    ground = ("asphalt", "grass", "gravel", "kerb"); saved = {}
    for (mat, key), (o, *_) in objs.items():
        saved[o] = o.data.materials[0]; o.data.materials[0] = m
        if mat in ("paint", "fence", "crowd", "glow", "lamp", "city", "water", "fall"): o.hide_render = True
        elif mat not in ground: o.visible_camera = False
    # Baumattrappe: Stamm plus aufgelockerte Krone
    def blob(kind):
        r2 = np.random.default_rng(3); V = []; F_ = []
        for q in range(260):
            if kind: h = r2.uniform(.12, 1); rr = (1 - h) * 2.6 * math.sqrt(r2.random()); a = r2.uniform(0, 6.28); c = np.array([rr * math.cos(a), rr * math.sin(a), h * 13])
            else: u = r2.normal(size=3); u /= np.linalg.norm(u); c = u * r2.uniform(.5, 1) * np.array([3.4, 3.4, 3.0]) + np.array([0, 0, 6])
            e = r2.normal(size=(2, 3)); e /= np.linalg.norm(e, axis=1)[:, None]; k = len(V); s = .55; V += [c - e[0] * s, c + e[1] * s, c + e[0] * s, c - e[1] * s]; F_.append([k, k + 1, k + 2, k + 3])
        for a in range(4): k = len(V); p = [np.array([.2 * math.cos(b), .2 * math.sin(b), 0]) for b in (a * 1.57, a * 1.57 + 1.57)]; V += [p[0], p[1], p[1] + [0, 0, 5], p[0] + [0, 0, 5]]; F_.append([k, k + 1, k + 2, k + 3])
        me = bpy.data.meshes.new("t"); me.from_pydata([list(map(float, q)) for q in V], [], F_); me.materials.append(m); return me
    bl = [blob(0), blob(1)]
    for t in TREES:
        o = bpy.data.objects.new("t", bl[int(t[5])]); o.location = t[:3]; o.rotation_euler[2] = t[3]; o.scale = [t[4]] * 3; o.visible_camera = False; sc.collection.objects.link(o)
    cd = bpy.data.cameras.new("c"); cd.type = 'ORTHO'; cd.ortho_scale = rect[2]; cd.clip_end = 3000; co = bpy.data.objects.new("c", cd); co.location = (rect[0] + rect[2] / 2, rect[1] + rect[3] / 2, 1500); sc.collection.objects.link(co); sc.camera = co
    sc.render.resolution_x = wpx; sc.render.resolution_y = round(wpx * rect[3] / rect[2]); sc.render.resolution_percentage = 100; sc.render.image_settings.file_format = 'OPEN_EXR'
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; bg = w.node_tree.nodes['Background']
    ld = bpy.data.lights.new("s", 'SUN'); ld.angle = math.radians(1.1); ld.energy = math.pi; lo = bpy.data.objects.new("s", ld); sc.collection.objects.link(lo)
    from mathutils import Vector
    lo.rotation_euler = Vector(SUN).to_track_quat('Z', 'Y').to_euler(); res = []; tmp = os.path.join(ROOT, ".tools/bake")
    for name in ("sun", "open", "sky"):      # "open": Sonne ohne Schattenwurf, sun/open = reine Sichtbarkeit
        bg.inputs[0].default_value = (1, 1, 1, 1); bg.inputs[1].default_value = float(name == "sky"); lo.hide_render = name == "sky"
        ld.use_shadow = name == "sun"; sc.cycles.samples = max(1, round({"sun": 48, "open": 4, "sky": 96}[name] * PROBEN))
        sc.render.filepath = f"{tmp}_{name}.exr"; bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(sc.render.filepath); a = np.empty(im.size[0] * im.size[1] * 4, 'f'); im.pixels.foreach_get(a); res.append(a.reshape(im.size[1], im.size[0], 4)[..., 0]); print("BAKE", name, res[-1].mean(), np.percentile(res[-1], [1, 50, 99]))
    res = [np.where(res[1] > .02, res[0] / np.maximum(res[1], .02), 0), res[2]]; print('SICHTBARKEIT', np.percentile(res[0], [1, 25, 50, 75, 99]))
    h, wd = res[0].shape; yy, xx = np.mgrid[0:h, 0:wd]; px = rect[0] + xx / wd * rect[2]; py = rect[1] + yy / h * rect[3]
    macro = np.empty((h, wd), 'f')
    for a in range(0, h, 512): macro[a:a + 512] = fbm(px[a:a + 512], py[a:a + 512], 1 / 45, 5, 12)
    out = np.dstack([np.clip(res[0], 0, 1), np.clip(res[1], 0, 1), np.clip((macro - .5) * 1.8 + .5, 0, 1), np.ones((h, wd), 'f')]).astype('f')
    im = bpy.data.images.new("gl", wd, h); im.colorspace_settings.name = 'Non-Color'; im.pixels.foreach_set(out.ravel()); im.filepath_raw = os.path.join(OUT, "groundlight.webp"); im.file_format = 'WEBP'; im.save(quality=90)
    for o, mt in saved.items(): o.data.materials[0] = mt


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True); os.makedirs(OUT, exist_ok=True)
    print(f"LÄNGE {LENGTH:.0f} m, Höhe {Z.min():.1f}..{Z.max():.1f} m, max Steigung {np.abs(np.gradient(Z, DS)).max() * 100:.1f} %, min Radius {1 / np.abs(KAPPA).max():.1f} m")
    global PLAN
    PLAN = plan_stands()
    for s0, s1, sd, *_ in PLAN: widen(s0, s1, sd, 12 if KART else 30)
    if KART: kartbahn.widen(SimpleNamespace(**globals()))
    else: E[1] = np.maximum(E[1], W[1] + 62 * window(GAR0 - 10, GAR1 + 30, 25))
    far = np.hypot(C[:, None, 0] - C[None, :, 0], C[:, None, 1] - C[None, :, 1]); gap = np.abs((np.arange(N)[:, None] - np.arange(N) + N // 2) % N - N // 2) * DS
    e = np.maximum(E[1], E[-1]); print("kleinster Abstand zweier Streckenteile", far[gap > (45 if KART else 160)].min().round(1), "Reserve", (far - e[:, None] - e)[gap > (60 if KART else 220)].min().round(1))
    corridor(); props()
    for s0, s1, sd, rows, roof, col in PLAN: stand(s0, s1, sd, rows, roof, col=col)
    terrain(); TREES = trees(); PALMS = palms(); print("BÄUME", len(TREES))
    objs = make_objects()
    tris = {}
    for (mat, _), (o, v, n, f, c) in objs.items(): tris[mat] = tris.get(mat, 0) + sum(len(q) - 2 for q in f)
    print("DREIECKE", sum(tris.values()), tris, "NETZE", len(objs))
    rect = [C[:, 0].min() - 130, C[:, 1].min() - 130, np.ptp(C[:, 0]) + 260, np.ptp(C[:, 1]) + 260]
    if "--nobake" not in sys.argv: bake(objs, TREES, rect, INFO.get("karte", 8192))
    bpy.ops.object.select_all(action='DESELECT')
    for (o, *_) in objs.values(): o.hide_render = False; o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "track.glb"), use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False)
    MA = np.array(MASTS).reshape(-1, 5)
    r = lambda a, k=3: np.round(a, k).tolist(); g = lambda p: np.c_[p[:, 0], p[:, 2], -p[:, 1]]
    json.dump({"length": LENGTH, "n": N, "half": HALF, "pos": r(g(np.c_[C, Z]).ravel()), "right": r(np.c_[R[:, 0], -R[:, 1]].ravel(), 5), "bank": r(BANK, 5),
               "line": r(LINE), "wall_r": r(W[1]), "wall_l": r(W[-1]), "band_r": r(BB[1]), "band_l": r(BB[-1]), "type_r": BT[1].tolist(), "type_l": BT[-1].tolist(),
               "kerb_r": r(KERB[1], 2), "kerb_l": r(KERB[-1], 2), "start": S_START, "island": [0, 0, 0, 0] if KART else [PIT0 + 60, PIT1 - 60, *PIT_ISLAND],
               "corners": [{"name": c[4], "s": float(S[a % N])} for c, a in zip(CORNERS, APEX)],
               "sun": [SUN[0], SUN[2], -SUN[1]], "light_rect": [rect[0], -(rect[1] + rect[3]), rect[2], rect[3]],
               "masts": r(np.c_[MA[:, 0], MA[:, 2], -MA[:, 1], MA[:, 3:]].ravel(), 2),
               "lamp_gap": 2 * LENGTH / max(1, round(LENGTH / INFO["masten"]["abstand"])) if INFO["masten"] else 0, "gantry": [8, 5.55, 1.47],
               "palms": r(np.c_[PALMS[:, 0], PALMS[:, 2], -PALMS[:, 1], PALMS[:, 3:]].ravel(), 2), "trees": r(np.c_[TREES[:, 0], TREES[:, 2], -TREES[:, 1], TREES[:, 3:]].ravel(), 2)}, open(os.path.join(OUT, "track.json"), "w"))
    print("FERTIG")


main()
