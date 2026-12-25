"""Bauten der Kartbahn Brandner (Story, Kapitel 1) für tools/build_track.py: Reifenstapel, Strohballen, Rolfs Halle, Kiosk, Lichterketten.
b = Namensraum des Streckenbauers. Rechts der Startgeraden liegt der Platz mit Halle und Kiosk, Meter ab der Startlinie."""
import math
import numpy as np

import kulissen

YARD = (-46, 40, 27)  # von, bis, Tiefe des Platzes rechts der Geraden
RUST, TIN, WOOD, PLANK, BARK, WHITE, RED, TYRE, STRAW, CONC = (.30, .12, .06), (.40, .43, .42), (.34, .21, .11), (.46, .33, .20), (.12, .075, .045), (.80, .78, .72), (.62, .07, .04), (.022, .022, .024), (.55, .40, .15), (.36, .35, .33)


def widen(b): b.E[1] = np.maximum(b.E[1], b.W[1] + YARD[2] * b.window(b.S_START + YARD[0] - 8, b.S_START + YARD[1] + 8, 12))


def lathe(b, q, c, prof, col, n=10):
    """Drehkörper um die Hochachse, prof = [(Radius, Höhe)]"""
    a = np.arange(n) * 2 * math.pi / n; m = len(prof); v = np.array([c + [r * math.cos(t), r * math.sin(t), h] for r, h in prof for t in a]); f = [[k * n + j, k * n + (j + 1) % n, (k + 1) * n + (j + 1) % n, (k + 1) * n + j] for k in range(m - 1) for j in range(n)]
    q.add(v, f, c=col); top = v[-n:]; q.add(np.vstack([top, top.mean(0)[None] - [0, 0, .12]]), [[j, (j + 1) % n, n] for j in range(n)], c=tuple(np.array(col) * .4))


def tyres(b, q, c, k):
    for lay in range(3 if k % 5 else 2):
        col = TYRE if (k // 3) % 3 else (WHITE if lay % 2 else RED); z = lay * .21
        lathe(b, q, c + [0, 0, z], [(.22, .0), (.285, .03), (.30, .10), (.285, .18), (.20, .21)], col)


def bale(b, i, d, tilt=0.0):
    ax = b.axes(i); t = np.array([[math.cos(tilt), math.sin(tilt), 0], [-math.sin(tilt), math.cos(tilt), 0], [0, 0, 1]]); ax = np.array([ax[0] * t[0, 0] + ax[1] * t[0, 1], ax[0] * t[1, 0] + ax[1] * t[1, 1], ax[2]]); c = b.pos(i, d, .22); q = b.B("prop", i); b.box(q, c, ax, (.24, .47, .24), STRAW)
    for s in (-.22, .22): b.box(q, c + ax[1] * s, ax, (.247, .012, .247), (.30, .10, .03))


def borders(b):
    """Außen in Kurven Reifen, sonst Strohballen und Holzzaun dahinter"""
    hot = {1: np.zeros(b.N, bool), -1: np.zeros(b.N, bool)}
    for lo, hi, sg in b.ARC: hot[-sg] |= b.window(lo * b.DS - 2, hi * b.DS + 16, 1) > .5
    r = np.random.default_rng(5); yard = lambda i: (b.S[i] - b.S_START - YARD[0] + b.LENGTH) % b.LENGTH < YARD[1] - YARD[0]
    for k in (1, -1):
        s = 0.0; n = 0
        while s < b.LENGTH - .5:
            i = b.sidx(s); w = b.W[k][i]; bend = 1 + b.KAPPA[i] * -k * w
            if hot[k][i]: tyres(b, b.B("prop", i), b.pos(i, k * (w + .32)) + [*(b.T[i] * (s - b.S[i]) * bend), 0], n); s += .60 / max(bend, .4)
            elif (s % 30) < 13 and not yard(i): bale(b, i, k * (w + .3), r.normal(0, .05)); s += 1.02 / max(bend, .4)
            else: s += 1.0
            n += 1
        for a in range(0, b.N - 1, 3):
            i, j = a, (a + 3) % b.N
            if k == 1 and yard(i): continue
            d0, d1 = k * (b.W[k][i] + 1.15), k * (b.W[k][j] + 1.15); q = b.B("prop", i); b.beam(q, b.pos(i, d0, -.5), b.pos(i, d0, 1.02), .11, BARK)
            for h in (.42, .88): b.beam(q, b.pos(i, d0, h), b.pos(j, d1, h), .045, PLANK, .13)


class Yard:
    """Örtliche Achsen des Platzes: x entlang der Fahrtrichtung ab der Startlinie, y von der Leitplanke weg"""
    def __init__(s, b): s.b = b; i = b.sidx(b.S_START); s.i = i; s.ax = b.axes(i); s.ax = np.array([s.ax[1], s.ax[0], s.ax[2]]); s.o = b.pos(i, b.W[1][i]); s.q = b.B("prop", key="platz"); s.g = b.B("glow", key="platz")
    def at(s, x, y, z=0.0): return s.o + s.ax[0] * x + s.ax[1] * y + s.ax[2] * z
    def box(s, x, y, z, half, col, glow=False): s.b.box(s.g if glow else s.q, s.at(x, y, z), s.ax, half, col)
    def beam(s, p, q, t, col, t2=None): s.b.beam(s.q, s.at(*p), s.at(*q), t, col, t2)
    def quad(s, pts, col, face): s.b.quad(s.q, [s.at(*p) for p in pts], col, face=s.ax.T @ np.array(face, float))


def ribbed(y, x0, x1, yy, z0, z1, col, face, along=0):
    """Trapezblech aus schmalen, abwechselnd versetzten Streifen"""
    n = max(2, int((x1 - x0) / .28)); e = np.linspace(x0, x1, n * 2 + 1); r = np.random.default_rng(int(abs(x0 * 31 + yy * 17)) + 3)
    P = lambda u, v, z: (u, v, z) if along == 0 else (v, u, z)
    for k in range(n * 2):
        o = .035 * face; a, c = (0, o) if k % 2 == 0 else (o, 0); t = tuple(np.array(col) * r.uniform(.88, 1.06)); F = (0, face, 0) if along == 0 else (face, 0, 0)
        y.quad([P(e[k], yy + a, z0), P(e[k + 1], yy + c, z0), P(e[k + 1], yy + c, z1), P(e[k], yy + a, z1)], t, F)


def hall(b, y):
    """Rolfs Halle: Blech, offenes Rolltor, dahinter Werkbank und der Wagen unter der Plane"""
    X0, X1, Y0, Y1, H = -34, -10, 12, 24.5, 4.3; D0, D1 = -27.5, -21.5
    for x0, x1 in ((X0, D0), (D1, X1)): ribbed(y, x0, x1, Y0, .5, H, TIN, -1); y.box((x0 + x1) / 2, Y0 + .1, .25, ((x1 - x0) / 2, .14, .27), CONC)
    ribbed(y, D0, D1, Y0, 3.4, H, TIN, -1); ribbed(y, X0, X1, Y1, 0, H, TIN, 1)
    for x, f in ((X0, -1), (X1, 1)): ribbed(y, Y0, Y1, x, 0, H, TIN, f, 1); y.quad([(x, Y0, H), (x, Y1, H), (x, (Y0 + Y1) / 2, H + 1.7), (x, (Y0 + Y1) / 2, H + 1.7)], TIN, (f, 0, 0))
    m = (Y0 + Y1) / 2      # Dach, innen Boden und Wände
    for a, c, f in ((Y0 - .7, m, -1), (m, Y1 + .7, 1)):
        za, zc = (H - .15, H + 1.8) if f < 0 else (H + 1.8, H - .15); n = 34; e = np.linspace(X0 - .5, X1 + .5, n + 1)
        for k in range(n): y.quad([(e[k], a, za), (e[k + 1], a, za), (e[k + 1], c, zc), (e[k], c, zc)], tuple(np.array(RUST) * (1.0 if k % 2 else .78)), (0, f * .3, 1))
        y.quad([(X0, a, za - .12), (X1, a, za - .12), (X1, c, zc - .12), (X0, c, zc - .12)], (.10, .10, .10), (0, -f * .3, -1))
    y.quad([(X0, Y0, .03), (X1, Y0, .03), (X1, Y1, .03), (X0, Y1, .03)], (.20, .195, .185), (0, 0, 1))
    for x, f in ((X0 + .12, 1), (X1 - .12, -1)): y.quad([(x, Y0, 0), (x, Y1, 0), (x, Y1, H), (x, Y0, H)], (.24, .23, .21), (f, 0, 0))
    y.quad([(X0, Y1 - .15, 0), (X1, Y1 - .15, 0), (X1, Y1 - .15, H), (X0, Y1 - .15, H)], (.26, .24, .21), (0, -1, 0))
    y.box((D0 + D1) / 2, Y0 + .18, 3.55, ((D1 - D0) / 2, .2, .2), (.12, .12, .13))      # aufgerolltes Tor
    for x in (D0, D1): y.box(x, Y0 + .05, 1.75, (.09, .12, 1.75), RED)
    y.box(-24.5, Y1 - .8, .82, (4.2, .42, .05), WOOD)      # Werkbank, Regal, Lampe
    for x in (-28.4, -24.5, -20.6): y.box(x, Y1 - .8, .4, (.05, .36, .4), (.1, .1, .1))
    for z in (1.7, 2.3): y.box(-24.5, Y1 - .4, z, (4.0, .2, .03), WOOD)
    r = np.random.default_rng(9)
    for k in range(26): x = -28.3 + k * .3; y.box(x, Y1 - .4, 1.83 + .6 * (k % 2), (.09, .1, r.uniform(.06, .13)), [(.5, .05, .03), (.05, .16, .35), (.5, .42, .05), (.3, .3, .3)][r.integers(4)])
    for x in (-28, -21): y.box(x, m - 1, 3.6, (.75, .09, .04), (3.0, 2.3, 1.35), True)
    n, k_ = 26, 14; L, Wd = 4.4, 1.5; g = np.zeros((n + 1, k_ + 1, 3)); rr = np.random.default_rng(4)      # Rennwagen unter der Plane
    for a in range(n + 1):
        u = a / n * 2 - 1; hh = .30 + .30 * math.exp(-((u - .15) / .42) ** 2) + .34 * math.exp(-((u + .86) / .10) ** 2) + .13 * math.exp(-((abs(u) - .68) / .15) ** 2); w = .78 + .22 * (abs(u) > .5) * min(1, (abs(u) - .5) / .12) if abs(u) < .97 else .8
        for c in range(k_ + 1): v = c / k_ * 2 - 1; edge = max(0, abs(v) - .72) / .28; z = hh * (1 - .28 * abs(v) ** 2) * (1 - edge ** 1.6) * (min(1, (1 - abs(u)) / .05) ** .5 if abs(u) > .95 else 1); g[a, c] = (-17 + u * L / 2 * 1.02, m + .3 + v * Wd * w * (.70 + .08 * edge) + .02 * math.sin(a * 2.1 + c), .04 + max(z, 0) + .018 * math.sin(a * 1.7) * math.sin(c * 1.9) * (z > .1))
    v = np.array([y.at(*p) for p in g.reshape(-1, 3)]); f = [[a * (k_ + 1) + c, (a + 1) * (k_ + 1) + c, (a + 1) * (k_ + 1) + c + 1, a * (k_ + 1) + c + 1] for a in range(n) for c in range(k_)]
    if np.cross(v[f[180][1]] - v[f[180][0]], v[f[180][2]] - v[f[180][0]])[2] < 0: f = [q[::-1] for q in f]
    y.q.add(v, f, c=(.33, .32, .27))
    for x in (-32, -12.3): y.box(x, Y0 - .06, 2.35, (.75, .05, .5), (.09, .10, .11)); y.box(x, Y0 - .10, 2.35, (.66, .02, .42), (.62, .42, .17), True)
    for k in range(9): tyres(b, y.q, y.at(-9.3 + (k % 3) * .66, 13 + (k // 3) * .66), k * 7 + 1)
    for x, z in ((-35.2, 0), (-35.2, .9), (-36, 0)): lathe(b, y.q, y.at(x, 14.2, z), [(.29, 0), (.30, .02), (.29, .3), (.30, .31), (.29, .6), (.30, .87), (.27, .88)], (.05, .16, .30) if z == 0 else RUST, 14)


def kiosk(b, y):
    X, Y = 16, 13; y.box(X, Y + 1.5, 1.25, (2.6, 1.5, 1.25), (.50, .47, .38)); y.box(X, Y + 1.5, 2.62, (2.95, 1.9, .10), RUST); y.box(X, Y - .04, 1.65, (1.9, .06, .55), (.05, .05, .05)); y.box(X, Y - .02, 1.65, (1.8, .05, .5), (1.1, .78, .36), True); y.box(X, Y - .3, 1.05, (2.1, .32, .04), WOOD)
    for k in range(12): x0 = X - 2.3 + k * 4.6 / 12; y.quad([(x0, Y, 2.5), (x0 + 4.6 / 12, Y, 2.5), (x0 + 4.6 / 12, Y - 1.5, 2.05), (x0, Y - 1.5, 2.05)], RED if k % 2 else WHITE, (0, -.3, 1)); y.quad([(x0, Y, 2.47), (x0 + 4.6 / 12, Y, 2.47), (x0 + 4.6 / 12, Y - 1.5, 2.02), (x0, Y - 1.5, 2.02)], RED if k % 2 else WHITE, (0, .3, -1)); y.box(x0 + .19, Y - 1.5, 1.95, (.19, .01, .09), RED if k % 2 else WHITE)
    for x, yy in ((8.2, 10.8), (22, 9.5), (11.5, 15.8)):      # Bierbänke
        y.box(x, yy, .74, (1.1, .27, .025), PLANK)
        for o in (-.62, .62): y.box(x, yy + o, .45, (1.1, .13, .02), PLANK)
        for e in (-.85, .85):
            y.box(x + e, yy, .36, (.03, .22, .36), (.05, .18, .09))
            for o in (-.62, .62): y.box(x + e, yy + o, .22, (.03, .1, .22), (.05, .18, .09))
    for x, yy, c in ((8.2, 10.8, RED), (22, 9.5, (.05, .22, .30))):      # Sonnenschirme
        y.beam((x, yy, 0), (x, yy, 2.5), .05, WHITE); p = [(x + 1.6 * math.cos(a), yy + 1.6 * math.sin(a), 2.05) for a in np.arange(9) * math.pi / 4]
        for k in range(8): y.quad([p[k], p[k + 1], (x, yy, 2.62), (x, yy, 2.62)], c if k % 2 else WHITE, (0, 0, 1)); y.quad([p[k], p[k + 1], (x, yy, 2.6), (x, yy, 2.6)], c if k % 2 else WHITE, (0, 0, -1))


def lights(b, y):
    """Lichterketten über dem Platz, zwischen Masten durchhängend"""
    P = [(-8, 1.6, 4.6), (4, 9.5, 4.8), (13, 1.6, 4.6), (24, 8.0, 4.8), (33, 1.6, 4.6), (-10, 11.8, 4.4)]
    for p in P[:5]: y.beam((p[0], p[1], 0), p, .12, BARK)
    for a, c in ((0, 1), (1, 2), (2, 3), (3, 4), (5, 0), (5, 1)):
        p, q = np.array(P[a]), np.array(P[c]); m = max(4, int(np.linalg.norm(q - p) / .9)); w = [p + (q - p) * t - [0, 0, .7 * 4 * t * (1 - t)] for t in np.linspace(0, 1, m + 1)]
        for u, v in zip(w, w[1:]): y.beam(u, v, .015, (.02, .02, .02))
        for u in w[1:-1]: y.box(u[0], u[1], u[2] - .07, (.035, .035, .05), (2.6, 1.55, .55), True)


def start(b):
    """Bemalte Startlinie, Startplätze, Holzbogen darüber"""
    n = b.N; i = b.sidx(b.S_START)
    def paint(i, d0, d1, y0, y1, c=(.75, .75, .72)):
        ax = b.axes(i % n); g = (b.Z[(i + 1) % n] - b.Z[i % n - 1]) / (2 * b.DS); b.quad(b.B("paint", i % n), [b.pos(i % n, d, .012) + ax[1] * y + ax[2] * g * y for d, y in ((d0, y0), (d1, y0), (d1, y1), (d0, y1))], c, face=(0, 0, 1))
    for r in range(3):
        for k in range(16): paint(i, -4 + k * .5, -3.5 + k * .5, r * .4, r * .4 + .4, (.75, .75, .72) if (r + k) % 2 else (.012, .012, .012))
    for g in range(8): d = 1.7 if g % 2 else -1.7; j = b.sidx(b.S_START - 3 - g * 3); paint(j, d - .75, d + .75, 0, .09); paint(j, d - .75, d - .66, -.8, 0); paint(j, d + .66, d + .75, -.8, 0)
    q = b.B("prop", i); w0, w1 = -(b.W[-1][i] + .9), b.W[1][i] + .9
    for d in (w0, w1): b.beam(q, b.pos(i, d, -.5), b.pos(i, d, 4.5), .24, BARK)
    b.beam(q, b.pos(i, w0, 4.35), b.pos(i, w1, 4.35), .20, BARK); b.box(q, (b.pos(i, w0, 3.72) + b.pos(i, w1, 3.72)) / 2, b.axes(i), ((w1 - w0) / 2 - .6, .05, .55), (.52, .06, .035))


def yard_rail(b, y):
    """Holzgeländer zwischen Bahn und Platz, daran lehnt Rolf"""
    for x in np.arange(YARD[0], YARD[1], 2.0):
        if -7 < x + 1 < -3: continue      # Durchgang
        y.beam((x, .55, -.3), (x, .55, 1.02), .10, BARK)
        for z in (.5, .98): y.beam((x, .55, z), (x + 2, .55, z), .045 if z < .9 else .09, PLANK, .13 if z < .9 else .05)
    for k, x in enumerate(np.arange(YARD[0] + 1, YARD[1] - 1, 1.03)):
        if not -7 < x < -3 and k % 11 < 7: b.box(y.q, y.at(x, .02, .22), y.ax, (.47, .24, .24), STRAW)


def props(b):
    y = Yard(b); X0, X1, D = YARD; y.quad([(X0, .7, .02), (X1, .7, .02), (X1, D - 1, .02), (X0, D - 1, .02)], (.25, .20, .13), (0, 0, 1))
    borders(b); hall(b, y); kiosk(b, y); lights(b, y); start(b); yard_rail(b, y); r = np.random.default_rng(12)
    for k in range(5): x = -44 + k * 2.0; b.EXCL.append((*y.at(x, 12)[:2], 5))
    y.box(33, 17, 1.3, (3.0, 1.22, 1.3), (.06, .17, .20)); y.box(33, 15.74, 1.3, (2.9, .03, 1.2), (.045, .13, .155))      # alter Container
    for x, c in ((-42, (.55, .53, .48)), ):      # Rolfs Transporter
        y.box(x, 16, 1.25, (1.0, 2.2, .85), c); y.box(x, 13.2, .95, (.98, .75, .5), c); y.box(x, 13.45, 1.68, (.9, .55, .32), (.05, .06, .07))
        for u in (-.95, .95):
            for v in (13.3, 17.2): y.box(x + u, v, .36, (.12, .36, .36), TYRE)
    for _ in range(26):      # Reifen und Kisten am Rand
        x, yy = r.uniform(X0 + 1, X1 - 1), r.uniform(D - 4, D - 2)
        if r.random() < .6: tyres(b, y.q, y.at(x, yy), int(r.integers(99)) * 3 + 3)
        else: y.box(x, yy, .25, (.35, .25, .25), WOOD)
    kulissen.rocks(b, 40, 4, 60, 1.2, (.21, .21, .19), 44)
    r2 = np.random.default_rng(42); LOG = (.42, .27, .15)
    for _ in range(14):
        i = r2.integers(b.N); k = r2.choice([-1, 1]); c = b.pos(i, k * (b.E[k][i] + r2.uniform(5, 13))); x, yy = c[:2]
        if not kulissen.free(b, x, yy, 4): continue
        c[2] = kulissen.ground_z(b, x, yy); ax = b.axes(i); q = b.B("prop", i); b.EXCL.append((x, yy, 6))
        for lay in range(3):
            for j in range(5 - lay): p = c + ax[0] * ((j - (4 - lay) / 2) * .42) + ax[2] * (.22 + lay * .37); b.beam(q, p - ax[1] * 1.6, p + ax[1] * 1.6, .38, BARK); b.box(q, p - ax[1] * 1.62, ax, (.15, .02, .15), LOG); b.box(q, p + ax[1] * 1.62, ax, (.15, .02, .15), LOG)
