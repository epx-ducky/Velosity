"""Prüft die Streckenentwürfe in data/tracks/*.json und zeichnet docs/tracks/<datei>.svg.
Aufruf: python3 tools/check_tracks.py   (braucht numpy)
Mittellinie wie in tools/build_track.py: Eckpunkte mit Radius, im Uhrzeigersinn, x Ost, y Nord, z Höhe in Metern.
Geprüft: Radien passen, Strecke kommt sich nicht zu nah, Steigung, Startgerade lang genug für die Box. Rundenzeit ist gerechnet, nicht gefahren."""
import glob, json, math, os, sys
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); DS = 2.0


def smooth(a, sigma):
    r = int(4 * sigma / DS) + 1; k = np.exp(-.5 * (np.arange(-r, r + 1) * DS / sigma) ** 2); k /= k.sum(); n = len(a)
    return np.tensordot(a[(np.arange(n)[:, None] + np.arange(-r, r + 1)) % n], k, axes=([1], [0]))


def resample(p):
    q = np.vstack([p, p[:1]]); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]; m = round(s[-1] / DS); t = np.arange(m) * s[-1] / m
    return np.c_[np.interp(t, s, q[:, 0]), np.interp(t, s, q[:, 1])], s[-1]


def centreline(K):
    V = np.array([(c["x"], c["y"]) for c in K], float); pts = []
    for i, c in enumerate(K):
        u, w = V[i - 1] - V[i], V[(i + 1) % len(V)] - V[i]; lu, lw = np.linalg.norm(u), np.linalg.norm(w); u /= lu; w /= lw; r = c["radius"]
        half = math.acos(np.clip(u @ w, -1, 1)) / 2; t = r / math.tan(half); assert t < .72 * min(lu, lw), f"Radius in {c['name']} passt nicht ({t:.0f} von {min(lu, lw):.0f} m)"
        a, b = V[i] + u * t, V[i] + w * t; m = V[i] + (u + w) / np.linalg.norm(u + w) * r / math.sin(half)
        a0 = math.atan2(*(a - m)[::-1]); da = (math.atan2(*(b - m)[::-1]) - a0 + math.pi) % (2 * math.pi) - math.pi
        pts += [m + r * np.array([math.cos(a0 + da * f), math.sin(a0 + da * f)]) for f in np.linspace(0, 1, 40)]
    return resample(smooth(resample(np.array(pts))[0], 9.))


def line(C, R, lim):  # Ideallinie: kleinste Krümmung innerhalb der Fahrbahn
    st = 4; c, r = C[::st], R[::st]; n = len(c); i = np.arange(n); D = np.zeros((n, n)); D[i, i] = -2; D[i, (i + 1) % n] = 1; D[i, i - 1] = 1
    A = np.vstack([D * r[:, 0], D * r[:, 1]]); H = A.T @ A; g = A.T @ np.r_[D @ c[:, 0], D @ c[:, 1]]; L = 16.5; x = y = np.zeros(n); t = 1
    for _ in range(4000): xn = np.clip(y - (H @ y + g) / L, -lim, lim); tn = (1 + math.sqrt(1 + 4 * t * t)) / 2; y = xn + (t - 1) / tn * (xn - x); x, t = xn, tn
    return smooth(np.interp(np.arange(len(C)), np.r_[i * st, n * st], np.r_[x, x[0]]), 5)


def lap(P, Z):  # Grip, Leistung und Bremsen wie scripts/track.gd und data/drivetrain.json
    n = len(P); a, b, c = np.roll(P, 5, 0), P, np.roll(P, -5, 0); u, w = b - a, c - b; ds = np.linalg.norm(np.roll(P, -1, 0) - P, axis=1)
    k = np.abs(np.arctan2(u[:, 0] * w[:, 1] - u[:, 1] * w[:, 0], (u * w).sum(1))) / (np.linalg.norm(c - a, axis=1) / 2); v = np.clip(np.sqrt(17 / np.maximum(k - .0046, 17 / 8800)), 8, 93.); g = 9.81 * (np.roll(Z, -1) - Z) / ds
    for _ in range(2):
        for q in range(n - 1, -1, -1): e = v[(q + 1) % n]; v[q] = min(v[q], math.sqrt(e * e + 2 * ds[q] * (16 + .004 * e * e + g[q])))
    for _ in range(2):
        for q in range(n): e = v[q]; v[(q + 1) % n] = min(v[(q + 1) % n], math.sqrt(max(e * e + 2 * ds[q] * (min(12, 850 / e) - .0011 * e * e - g[q]), 1)))
    return float((ds / v).sum()), v


bad = 0
for p in sorted(glob.glob(os.path.join(ROOT, "data/tracks/*.json"))):
    d = json.load(open(p)); K = d["kurven"]; C, L = centreline(K); n = len(C); S = np.arange(n) * L / n; T = np.roll(C, -1, 0) - np.roll(C, 1, 0); T /= np.linalg.norm(T, axis=1)[:, None]; R = np.c_[T[:, 1], -T[:, 0]]
    ap = np.array([np.argmin(np.hypot(*(C - (c["x"], c["y"])).T)) for c in K]); o = np.argsort(ap); s = S[ap[o]]; z = np.array([K[i]["z"] for i in o], float); Z = smooth(np.interp(S, np.r_[s[-1] - L, s, s[0] + L], np.r_[z[-1], z, z[0]]), 55)
    half = d["breite"] / 2; X = line(C, R, half - 1.45); t, v = lap(C + R * X[:, None], Z)
    k = 4; c = C[::k]; dist = np.linalg.norm(c[:, None] - c[None], axis=2); sep = np.abs(S[::k][:, None] - S[::k][None]); sep = np.minimum(sep, L - sep); near = dist[sep > 130].min()
    grade = np.abs((np.roll(Z, -10) - Z) / (10 * DS)).max() * 100; area = .5 * np.sum(C[:, 0] * np.roll(C[:, 1], -1) - np.roll(C[:, 0], -1) * C[:, 1])
    kap = np.abs(np.cross(np.c_[T, np.zeros(n)], np.c_[np.roll(T, -1, 0), np.zeros(n)])[:, 2]) / DS; st = kap < 1 / 1500; run = best = 0
    for q in np.r_[st, st]: run = run + DS if q else 0; best = max(best, run)
    startok = 0; i0 = int(np.argmin(np.hypot(*(C - d["start"]).T))); a = b = 0
    while st[(i0 + a) % n] and a < n: a += 1
    while st[(i0 - b) % n] and b < n: b += 1
    errs = [m for ok, m in [(near > 2 * d["wand"] + 6, f"Abschnitte zu nah: {near:.0f} m"), (grade < 12, f"Steigung {grade:.1f} %"), (area < 0, "nicht im Uhrzeigersinn"), (min(a, b) * DS > 330, f"Startgerade zu kurz für die Box ({b * DS:.0f} m davor, {a * DS:.0f} m danach)")] if not ok]; bad += bool(errs)
    print(f"{d['name']}: {L:.0f} m, {len(K)} Kurven, Höhe {Z.min():.0f} bis {Z.max():.0f} m, Steigung bis {grade:.1f} %, engster Abstand {near:.0f} m, Gerade {best:.0f} m, Runde {int(t // 60)}:{t % 60:04.1f}, Spitze {v.max() * 3.6:.0f}, langsamste {v.min() * 3.6:.0f} km/h", "FEHLER " + "; ".join(errs) if errs else "OK")
    lo, hi = C.min(0) - 90, C.max(0) + 90; pt = lambda q: f"{q[0] - lo[0]:.1f},{hi[1] - q[1]:.1f}"; path = "M" + " L".join(pt(q) for q in C[::2]) + "Z"; e = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {hi[0] - lo[0]:.0f} {hi[1] - lo[1]:.0f}" font-family="sans-serif"><path d="{path}" fill="none" stroke="#0b0d12" stroke-width="30" stroke-linejoin="round"/><path d="{path}" fill="none" stroke="{d["farbe"]}" stroke-width="15" stroke-linejoin="round"/>'
    q, r = C[i0], R[i0]; e += f'<path d="M{pt(q - r * 24)} L{pt(q + r * 24)}" stroke="#fff" stroke-width="8"/>'
    for j, (cc, i) in enumerate(zip(K, ap)):
        u = C[i] - (C[(i - 25) % n] + C[(i + 25) % n]) / 2; u = u / (np.linalg.norm(u) + 1e-9); w = C[i] + u * 46; e += f'<text x="{pt(w).split(",")[0]}" y="{float(pt(w).split(",")[1]) + 10}" fill="#fff" font-size="30" text-anchor="middle">{j + 1}</text>'
    open(os.path.join(ROOT, "docs/tracks", os.path.basename(p)[:-5] + ".svg"), "w").write(e + "</svg>\n")
sys.exit(bool(bad))
