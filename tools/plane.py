"""Rechnet, wie die Plane von Antons Wagen rutscht (Halle, Kapitel 4): ein Tuch aus Punkten, das über den Wagen fällt und nach vorn gezogen wird.
Schreibt assets/generated/orte/plane.res.bin: Kopf (Spalten, Zeilen, Bilder), dann je Bild alle Punkte als 3 x int16 (Millimeter / 2).
Aufruf: python3 tools/plane.py"""
import numpy as np, os, sys
NX, NZ, BILDER = 45, 65, 48; BX, LZ = 3.5, 5.3
rs = np.random.RandomState(4)
# Der Wagen als abgerundete Kästen: Mitte, halbe Größe, Rundung
K = [((0, .28, -1.4), (.17, .16, .95), .05), ((0, .34, .1), (.28, .27, .8), .05), ((0, .42, 1.0), (.18, .28, .7), .08), ((0, .75, .64), (.12, .20, .06), .06), ((-.48, .27, .5), (.19, .18, .85), .06), ((.48, .27, .5), (.19, .18, .85), .06), ((0, .90, 2.0), (.50, .10, .18), .03), ((-.5, .75, 1.98), (.02, .25, .25), .02), ((.5, .75, 1.98), (.02, .25, .25), .02), ((0, .13, -2.1), (.76, .06, .2), .03), ((-.76, .15, -2.12), (.03, .12, .25), .02), ((.76, .15, -2.12), (.03, .12, .25), .02)] + [((s * .86, .315, -1.35), (.15, .26, .26), .08) for s in (-1, 1)] + [((s * .83, .33, 1.42), (.21, .27, .27), .08) for s in (-1, 1)] + [((s * .42, .68, -.28), (.07, .04, .03), .02) for s in (-1, 1)]
def abstand(P):
    d = np.full(len(P), 9.)
    for m, h, r in K: q = np.abs(P - m) - (np.array(h) - r * .5); d = np.minimum(d, np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r)
    return d
def raus(P, dick=.018):
    d = abstand(P); i = np.where(d < dick)[0]
    if len(i):
        Q = P[i]; e = .004; g = np.stack([abstand(Q + np.eye(3)[k] * e) - abstand(Q - np.eye(3)[k] * e) for k in range(3)], 1); g /= np.linalg.norm(g, axis=1, keepdims=True) + 1e-9; P[i] = Q + g * (dick - d[i])[:, None]
    return i
idx = lambda i, j: j * NX + i
I, J = np.meshgrid(np.arange(NX), np.arange(NZ)); I, J = I.ravel(), J.ravel(); u, v = I / (NX - 1), J / (NZ - 1)
P = np.stack([(u - .5) * BX, 1.12 + .02 * rs.randn(NX * NZ), -2.55 + v * LZ], 1); alt = P.copy(); W = BX / (NX - 1); H = LZ / (NZ - 1); G = []
def paar(di, dj, laenge, k):
    for t in range(2):
        for w in range(2 if di and dj else 1):
            m = (I + di >= 0) & (I + di < NX) & (J + dj < NZ) & (((I // max(1, abs(di))) % 2 == t) if di and not dj else ((J // max(1, dj)) % 2 == t)) & ((I % 2 == w) if di and dj else True); a = np.where(m)[0]; G.append((a, a + di + dj * NX, laenge, k))
paar(1, 0, W, 1.); paar(0, 1, H, 1.); paar(1, 1, np.hypot(W, H), .35); paar(-1, 1, np.hypot(W, H), .35); paar(2, 0, 2 * W, .12); paar(0, 2, 2 * H, .12)
boden = .006 + .05 * (.5 + .5 * np.sin(v * 41 + 3 * u)) * (.4 + .6 * np.sin(u * 19) ** 2) # Lagen am Boden liegen nicht ineinander
F = []; DT = 1 / 60.; SUB = 3; ruhe, zieh, aus = 150, 330, 70; n = ruhe + zieh + aus
haende = np.array([[-.55, .80, -2.70], [.55, .84, -2.70]])
for t in range(n):
    z = np.clip((t - ruhe) / zieh, 0, 1); an = ruhe <= t < ruhe + zieh; dt = DT / SUB
    for _ in range(SUB):
        geschw = (P - alt) * .985; alt = P.copy(); P = P + geschw; P[:, 1] -= 9.8 * dt * dt
        if an: # zwei Paar Hände holen das Tuch ein: Was an ihnen vorbeikommt, wird gehoben und nach vorn gezogen
            hebe = np.clip((t - ruhe) / 40, 0, 1)
            for h in haende:
                spalte = np.exp(-((u - .5) * BX * .62 - h[0]) ** 2 / .035); nah = np.exp(-((P[:, 2] - h[2]) / .20) ** 2) * spalte * hebe; P[:, 1] += np.clip(h[1] - P[:, 1], 0, .02) * nah; P[:, 0] += (h[0] - P[:, 0]) * .05 * nah; P[:, 2] -= nah * .011 * (1 + .5 * np.sin(t * .105))
            auf = (P[:, 2] > -2.4) & (P[:, 1] > .08); P[auf, 2] -= .00020; P[auf, 1] += .00045 * np.clip((P[auf, 2] + 2.4) / 1.5, 0, 1) # der Zug hebt das Tuch leicht über Bügel und Flügel
            vor = P[:, 2] < -2.78; P[vor, 1] -= .0025
        for _ in range(9):
            for a, b, l, k in G:
                d = P[b] - P[a]; L = np.linalg.norm(d, axis=1, keepdims=True) + 1e-9; c = d * ((L - l) / L) * .5 * k
                P[a] += c; P[b] -= c
        c = raus(P); alt[c] += (P[c] - alt[c]) * (.55 if t < ruhe else .02)
        b = P[:, 1] < boden; P[b, 1] = boden[b]; alt[b] += (P[b] - alt[b]) * np.array([.7, 1, .7]); w = P[:, 2] < -3.12; P[w, 2] = -3.12
        s = P - alt; L = np.linalg.norm(s, axis=1, keepdims=True); P = alt + s * np.minimum(1, .05 / (L + 1e-9))
    if t >= ruhe - 1: F.append(P.copy())
F = np.array(F); w = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(F, axis=0), axis=2).mean(1) + 2e-4)]); F = F[np.searchsorted(w, np.linspace(0, w[-1], BILDER) - 1e-9).clip(0, len(F) - 1)] # gleich viel Weg je Bild
aus_ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/generated/orte/plane.bin"); open(aus_, "wb").write(np.array([NX, NZ, BILDER], np.int32).tobytes() + np.clip(F * 2000, -32000, 32000).astype(np.int16).tobytes())
print("FERTIG plane", os.path.getsize(aus_) // 1024, "KB, hinten zuletzt bei z", F[-1].reshape(NZ, NX, 3)[-1, :, 2].mean().round(2), "höchster Punkt", F[-1][:, 1].max().round(2))
if "--bild" in sys.argv:
    from PIL import Image, ImageDraw
    B = Image.new("RGB", (1500, 900), (30, 30, 34))
    for k, q in enumerate(np.linspace(0, BILDER - 1, 6).astype(int)): # schräg von vorn, hinten zuerst gemalt
        g = F[q].reshape(NZ, NX, 3); a = .6; X = g[..., 0] * np.cos(a) - g[..., 2] * np.sin(a); T = g[..., 0] * np.sin(a) + g[..., 2] * np.cos(a); Y = g[..., 1] * .85 + T * .5; b = Image.new("RGB", (500, 450), (30, 30, 34)); d = ImageDraw.Draw(b); V = []
        for j in range(NZ - 1):
            for i in range(NX - 1):
                e = [(j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i)]; m = np.cross(g[e[1]] - g[e[0]], g[e[3]] - g[e[0]]); m /= np.linalg.norm(m) + 1e-9; V.append((-T[j, i], [(250 + 72 * X[c], 230 - 72 * Y[c]) for c in e], int(60 + 180 * abs(m @ np.array([.3, .6, -.74])))))
        for _, e, h in sorted(V, key=lambda x: x[0]): d.polygon(e, (int(h * .8), h, int(h * .8)))
        B.paste(b, (k % 3 * 500, k // 3 * 450))
    B.save("/tmp/b/plane.jpg")
