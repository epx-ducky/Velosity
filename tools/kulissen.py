"""Umgebung je Strecke für tools/build_track.py: Hafen, Nadelwald, Bergpass. b = Namensraum des Streckenbauers.
relief() formt das Gelände, build() stellt die Bauten auf."""
import math
import numpy as np

V = lambda *a: np.array(a, float)


# ------------------------------------------------------------------ Gelände
def relief(b, kind, x, y, z, a, road, base, i, d):
    """x, y, z: Geländepunkte, a: Abstand hinter der Streckenkante, road: Streckenhöhe daneben"""
    if kind == "hafen":
        s = sea(b, x, y, a); land = np.maximum(z, np.minimum(road, 3.0) - 1.2 + 0 * z); inland = np.maximum(b.fbm(x, y, 1 / 700, 4, 21) - .30, 0) * 330 * b.sstep(700, 2400, a)
        return (land + inland) * (1 - s) - 7.0 * s
    if kind == "wald":
        roll = (b.fbm(x, y, 1 / 330, 4, 22) - .45) * 46 * b.sstep(20, 260, a); return z + roll + np.maximum(b.fbm(x, y, 1 / 1700, 4, 24) - .38, 0) * 420 * b.sstep(900, 3200, a)
    if kind == "pass":   # Grate aus gefaltetem Rauschen, talseitig fällt es ab
        n = 1 - np.abs(2 * b.fbm(x, y, 1 / 560, 5, 25) - 1); n2 = 1 - np.abs(2 * b.fbm(x, y, 1 / 1900, 5, 26) - 1); near = (b.fbm(x, y, 1 / 95, 4, 27) - .42) * 34 * b.sstep(5, 60, a)
        H = np.where(d > 0, slopes(b)[1][i], slopes(b)[-1][i]); step = np.where(H > 0, b.sstep(9, 22, a), b.sstep(3, 48, a)) * b.sstep(170, 60, a)
        return z + near * np.where(H > 0, b.sstep(20, 60, a), 1) + H * step + (n - .62) * 150 * b.sstep(50, 420, a) + np.maximum(n2 - .55, 0) * 1500 * b.sstep(500, 2600, a)
    return z


_slopes = {}
def slopes(b):
    """Felswände (plus) und Abhänge (minus) neben der Strecke in Metern, je Seite und Querschnitt; aus "felsen" der Streckendatei"""
    if not _slopes:
        for k in (1, -1): _slopes[k] = np.zeros(b.N)
        for f in b.INFO.get("felsen", []):
            s = b.S[b.APEX[b.NAMES.index(f["nach"])]] + f["ab"]; w = b.window(s, s + f["laenge"], 22) * f["hoehe"]; _slopes[f["seite"]] = np.where(np.abs(w) > np.abs(_slopes[f["seite"]]), w, _slopes[f["seite"]])
    return _slopes


def sea(b, x, y, a):
    """1 = Wasser. Der Hafen liegt im Norden, Osten und Südosten, mindestens 26 m neben der Strecke"""
    x0, x1, y0, y1 = b.C[:, 0].min(), b.C[:, 0].max(), b.C[:, 1].min(), b.C[:, 1].max(); w = (b.fbm(x, y, 1 / 160, 3, 23) - .5) * 40
    out = np.maximum(np.maximum(y - y1 - 88 + w, x - x1 - 55 + w), np.minimum(y0 - 55 - y + w, x + 120)); return b.sstep(0, 9, out) * b.sstep(26, 34, a)


def covered(b, s):
    t = b.INFO.get("tunnel")
    if not t: return False
    s0, s1 = tunnel_s(b, t); return (s - s0 + 8) % b.LENGTH < s1 - s0 + 16


def tunnel_s(b, t): e = b.ARC[b.NAMES.index(t["nach"])][1] * b.DS + t["ab"]; return e, e + t["laenge"]


# -------------------------------------------------------------------- Bauten
def free(b, x, y, gap):
    """Abstand zur Streckenkante größer als gap"""
    i, d, _ = b.nearest(np.array([x]), np.array([y])); return abs(d[0]) - max(b.E[1][i[0]], b.E[-1][i[0]]) > gap
def ground_z(b, x, y): return float(b.height(np.array([x * 1.]), np.array([y * 1.]))[0])
def turned(a): return np.array([[math.cos(a), math.sin(a), 0], [-math.sin(a), math.cos(a), 0], [0, 0, 1]])


def facade(b, c, ax, hw, hd, h, tint, seed):
    """Haus mit Fensterfassade (Material city), Sockel, Gesims und Dachaufbau"""
    m = b.B("city", key=f"{int(c[0] // 500)}_{int(c[1] // 500)}"); u, v, up = ax; Z = up * h
    for n, t, w, d in ((u, v, hd, hw), (-u, -v, hd, hw), (v, -u, hw, hd), (-v, u, hw, hd)):
        p = [c + n * d - t * w, c + n * d + t * w, c + n * d + t * w + Z, c + n * d - t * w + Z]; k = np.array([[-w, 0], [w, 0], [w, h], [-w, h]]) + 40 * seed
        m.add(p, b.Q if np.cross(p[1] - p[0], p[2] - p[0]) @ n > 0 else b.Q[:, ::-1], uv=k, uv2=np.tile([seed, h], (4, 1)), c=tint)
    b.quad(m, [c + Z + u * i * hw + v * j * hd for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))], (.05, .05, .055), face=(0, 0, 1))
    q = b.B("prop", key=f"haus{int(c[0] // 500)}_{int(c[1] // 500)}"); b.box(q, c + Z + up * .25, ax, (hw + .45, hd + .45, .35), tuple(np.array(tint) * 1.3))
    if h < 45: b.box(q, c + up * 3.9, ax, (hw + .22, hd + .22, .16), tuple(np.array(tint) * 1.5)); b.box(q, c + Z + up * 1.6 + u * hw * (seed - .5), ax, (min(2.2, hw * .4), min(2, hd * .4), 1.4), (.20, .20, .21))


def gable(b, c, a, hw, hd, h, wall, roof, key, over=.8):
    """Holz- oder Steinhaus mit Satteldach, First entlang der ersten Achse"""
    ax = turned(a); u, v, up = ax; q = b.B("prop", key=key); b.box(q, c + up * (h / 2 - 1), ax, (hw, hd, h / 2 + 1), wall); r = hd * .75; top = up * (h + r)
    for s in (-1, 1): b.quad(q, [c + u * e * hw + v * f * hd + up * (h + (0 if f else r)) for e, f in ((s, -1), (s, 1), (s, 0), (s, 0))], wall, face=u * s)
    for s in (-1, 1):
        e = hd + over; low = h - over * r / hd; o = [c + u * -(hw + over) + v * s * e + up * low, c + u * (hw + over) + v * s * e + up * low, c + u * (hw + over) + top, c - u * (hw + over) + top]
        for z, f in ((.28, 1), (0, -1)): b.quad(q, [p + up * z for p in o], roof if f > 0 else (.14, .09, .05), face=v * s * f + up * .6 * f)
    g = b.B("glow", key=key)
    for s in (-1, 1):
        for k in np.arange(-hw + 1.6, hw - 1, 2.6): b.box(q, c + v * s * hd + u * k + up * 1.9, ax, (.62, .05, .75), (.55, .52, .46)); b.box(g, c + v * s * (hd + .03) + u * k + up * 1.9, ax, (.5, .04, .62), (.55, .33, .13))
    b.box(q, c + u * hw * .5 + top - up * .2, ax, (.45, .45, 1.1), (.25, .22, .20)); b.EXCL.append((c[0], c[1], max(hw, hd) + 5))


def harbour(b):
    r = np.random.default_rng(41); O = 9000; w = b.B("water", key="meer"); g = np.r_[-O, -4000, np.arange(-1800, 2000, 200), 4000, O]
    for x0, x1 in zip(g, g[1:]):
        for y0, y1 in zip(g, g[1:]): b.quad(w, [(x0, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0)], uv=((0, 0), (1, 0), (1, 1), (0, 1)), face=(0, 0, 1))
    put = []; tints = [(.34, .28, .22), (.30, .30, .31), (.40, .34, .27), (.36, .22, .17), (.24, .27, .30), (.42, .39, .34)]
    def wet(x, y, m=0): i, d, _ = b.nearest(np.array([x]), np.array([y])); return sea(b, np.array([x]), np.array([y]), np.array([abs(d[0]) - max(b.E[1][i[0]], b.E[-1][i[0]])]))[0] > .01
    # Häuserzeile direkt an der Straße
    for k in (-1, 1):
        s = 0.0
        while s < b.LENGTH:
            hw = r.uniform(7, 13); hd = r.uniform(6, 9); i = b.sidx(s + hw); s += 2 * hw + r.choice([.6, .6, 5, 14]); d = b.E[k][i] + 6 + hd + r.uniform(0, 3); c = b.pos(i, k * d); ax = np.array([np.r_[b.T[i], 0], np.r_[b.R[i], 0], (0, 0, 1)])
            pts = [c + ax[0] * e * hw + ax[1] * f * hd for e in (-1, 0, 1) for f in (-1, 1)]
            if abs((s - b.S_START + b.LENGTH / 2) % b.LENGTH - b.LENGTH / 2) < 330 or any(wet(p[0], p[1]) or not free(b, p[0], p[1], 4) for p in pts) or any(math.hypot(c[0] - p[0], c[1] - p[1]) < (hw + p[2]) * .82 for p in put): continue
            h = r.choice([9.8, 13.2, 16.6, 20, 23.4]); c[2] = min(b.Z[i], ground_z(b, c[0], c[1]) + 1) - 2.0; put.append((c[0], c[1], hw)); facade(b, c, ax, hw, hd, h + 2, tints[r.integers(6)], r.random())
            if r.random() < .30:      # Leuchtreklame quer zur Straße
                col = [(1, .05, .25), (.05, .55, 1), (1, .45, .05), (.1, 1, .55), (.8, .1, 1)][r.integers(5)]; p = c - ax[1] * k * (hd + .9) + ax[2] * r.uniform(7, 9.5) + ax[0] * hw * r.uniform(-.6, .6); q = b.B("glow", i)
                b.box(b.B("prop", i), p, ax, (.12, .72, 1.75), b.DARK)
                for z in (-1.7, 1.7): b.box(q, p + ax[2] * z, ax, (.15, .74, .05), col)
                for y in (-.7, .7): b.box(q, p + ax[1] * y, ax, (.15, .05, 1.7), col)
                for z in (-1.0, -.35, .3, .95): b.box(q, p + ax[2] * z, ax, (.14, r.uniform(.2, .5), .13), col)
    # Hochhäuser im Westen und Stadt im Inneren
    for _ in range(26000):
        x, y = r.uniform(-1900, 900), r.uniform(-1300, 700); i, d, _b = b.nearest(np.array([x]), np.array([y])); gap = abs(d[0]) - max(b.E[1][i[0]], b.E[-1][i[0]])
        if gap < 30 or wet(x, y) or any(math.hypot(x - p[0], y - p[1]) < p[2] + 11 for p in put): continue
        tall = x < -250 and gap > 90 and r.random() < .55; hw = r.uniform(10, 17) if tall else r.uniform(8, 18); hd = r.uniform(9, 15); h = r.uniform(45, 165) if tall else r.uniform(10, 26); a = r.integers(0, 4) * .35; z = ground_z(b, x, y) - 3
        put.append((x, y, hw * 1.2)); facade(b, V(x, y, z), turned(a), hw, hd, h, tints[r.integers(6)], r.random())
        if len(put) > 1150: break
    # Kai mit Containern, Portalkränen, Schiffen, Booten und Leuchtturm
    CT = [(.45, .06, .04), (.05, .14, .34), (.50, .25, .03), (.06, .26, .14), (.35, .35, .36), (.30, .04, .12)]; x1, y0, y1 = b.C[:, 0].max(), b.C[:, 1].min(), b.C[:, 1].max(); I = np.eye(3)
    def boxes(q, o, ax, nx, ny, nz, p=.85):
        for i in range(nx):
            for j in range(ny):
                for k in range(r.integers(1, nz + 1)):
                    if r.random() < p: b.box(q, o + ax[0] * (i - nx / 2 + .5) * 12.6 + ax[1] * (j - ny / 2 + .5) * 2.7 + ax[2] * (1.35 + k * 2.65), ax, (6.05, 1.22, 1.29), CT[r.integers(6)])
    for x, y, n in ((-430, y1 + 62, 7), (560, y0 - 20, 6), (330, y0 - 30, 6), (640, 240, 5), (690, -20, 4)):
        if free(b, x, y, 26) and not wet(x, y): boxes(b.B("prop", key="fracht"), V(x, y, ground_z(b, x, y)), turned(.1), n, 5, 4)
    def ship(c, a, L, cargo):
        ax = turned(a); q = b.B("prop", key="schiffe"); g = b.B("glow", key="schiffe"); H = L * .055; W = L * .075; hull = [(-L / 2, W * .8), (-L * .42, W), (L * .30, W), (L * .42, W * .62), (L / 2, .3)]; col = CT[r.integers(4)]
        for s in (-1, 1):
            for (xa, wa), (xb, wb) in zip(hull, hull[1:]):
                for z0, z1, cc in ((-2, 1.2, (.30, .03, .02)), (1.2, H, col)): b.quad(q, [c + ax[0] * xa + ax[1] * s * wa * (.86 if z0 < 0 else 1) + ax[2] * z0, c + ax[0] * xb + ax[1] * s * wb * (.86 if z0 < 0 else 1) + ax[2] * z0, c + ax[0] * xb + ax[1] * s * wb + ax[2] * z1, c + ax[0] * xa + ax[1] * s * wa + ax[2] * z1], cc, face=ax[1] * s)
        b.quad(q, [c - ax[0] * L / 2 + ax[1] * s * W * .8 + ax[2] * z for s, z in ((-1, -2), (1, -2), (1, H), (-1, H))], col, face=-ax[0]); b.box(q, c - ax[0] * L * .06 + ax[2] * H, ax, (L * .42, W * .97, .2), (.22, .10, .08))
        t = c - ax[0] * L * .38 + ax[2] * H; b.box(q, t + ax[2] * 7, ax, (L * .05, W * .85, 7), b.WHITE); b.box(q, t + ax[2] * 15, ax, (L * .035, W * 1.0, 1.4), (.05, .05, .06))
        for z in (3, 6, 9, 12):
            for y in np.arange(-W * .7, W * .75, 2.4): b.box(g, t + ax[0] * L * .051 + ax[1] * y + ax[2] * z, ax, (.05, .5, .45), (.75, .55, .30))
        if cargo: boxes(q, c + ax[0] * L * .06 + ax[2] * H, ax, int(L * .62 / 12.6), int(W * 1.8 / 2.7), 5, .93)
    ship(V(120, y1 + 330, 0), .06, 230, True); ship(V(x1 + 330, 60, 0), 1.35, 190, True); ship(V(-560, y1 + 420, 0), 3.3, 150, False); ship(V(420, y0 - 300, 0), 2.9, 170, True)
    for x, y, a in ((60, y1 + 205, 1.57), (180, y1 + 205, 1.57), (x1 + 190, -20, 0), (x1 + 190, 130, 0)):   # Portalkräne auf Stelzen
        ax = turned(a); c = V(x, y, 0); q = b.B("prop", key="kran"); RR = (.50, .07, .04)
        for s in (-1, 1):
            for e in (-1, 1): b.beam(q, c + ax[1] * s * 9 + ax[0] * e * 13 - ax[2] * 6, c + ax[1] * s * 8 + ax[0] * e * 11 + ax[2] * 40, 1.5, RR)
            b.beam(q, c + ax[1] * s * 8 - ax[0] * 11 + ax[2] * 16, c + ax[1] * s * 8 + ax[0] * 11 + ax[2] * 16, 1.1, RR); b.beam(q, c + ax[1] * s * 4 - ax[0] * 24 + ax[2] * 41, c + ax[1] * s * 4 + ax[0] * 58 + ax[2] * 41, 1.7, RR); b.beam(q, c + ax[1] * s * 4 + ax[2] * 62, c + ax[1] * s * 4 + ax[0] * 48 + ax[2] * 42, .5, RR); b.beam(q, c + ax[1] * s * 4 - ax[0] * 4 + ax[2] * 41, c + ax[1] * s * 4 + ax[2] * 62, 1.1, RR)
        for k in range(-20, 58, 8): b.beam(q, c + ax[1] * -4 + ax[0] * k + ax[2] * 41, c + ax[1] * 4 + ax[0] * (k + 6) + ax[2] * 41, .5, RR)
        b.box(q, c + ax[2] * 45, ax, (5, 5, 3), b.WHITE)
        for p in (c + ax[2] * 63, c + ax[0] * 58 + ax[2] * 42.5): b.box(b.B("glow", key="kran"), p, I, (.5, .5, .5), (1, .02, .01))
    for _ in range(46):          # Segelboote und Jachten vor der Promenade
        x, y, a = r.uniform(-650, 480), y1 + r.uniform(128, 190), r.normal(1.57, .08); ax = turned(a); c = V(x, y, 0); q = b.B("prop", key="boote"); L = r.uniform(5, 9); col = [b.WHITE, b.WHITE, (.04, .07, .16), (.45, .05, .04)][r.integers(4)]
        if not wet(x, y): continue
        for s in (-1, 1):
            b.quad(q, [c - ax[0] * L + ax[1] * s * 1.4 - ax[2] * .3, c + ax[0] * L * .3 + ax[1] * s * 1.5 - ax[2] * .3, c + ax[0] * L * .3 + ax[1] * s * 1.8 + ax[2] * 1.2, c - ax[0] * L + ax[1] * s * 1.6 + ax[2] * 1.2], col, face=ax[1] * s); b.quad(q, [c + ax[0] * L * .3 + ax[1] * s * 1.5 - ax[2] * .3, c + ax[0] * L - ax[2] * .3, c + ax[0] * L * 1.12 + ax[2] * 1.5, c + ax[0] * L * .3 + ax[1] * s * 1.8 + ax[2] * 1.2], col, face=ax[1] * s + ax[0] * .3)
        b.box(q, c - ax[0] * L * .35 + ax[2] * 1.15, ax, (L * .65, 1.55, .08), (.40, .28, .16)); b.box(q, c - ax[0] * L * .1 + ax[2] * 1.6, ax, (L * .3, 1.0, .45), b.WHITE); b.beam(q, c + ax[0] * L * .1 + ax[2], c + ax[0] * L * .1 + ax[2] * L * 1.9, .14, b.STEEL); b.box(b.B("glow", key="boote"), c + ax[0] * L * .1 + ax[2] * L * 1.92, I, (.10, .10, .10), (1, .8, .5))
    c = V(x1 + 98, -70, 0); q = b.B("prop", key="turm"); m = 20      # Leuchtturm auf der Mole
    b.box(q, c, I, (13, 13, 3.2), b.CONC)
    for k in range(9):
        for j in range(m):
            a0, a1 = 2 * math.pi * j / m, 2 * math.pi * (j + 1) / m; r0, r1 = 4.2 - k * .22, 4.2 - (k + 1) * .22; b.quad(q, [c + V(r0 * math.cos(a0), r0 * math.sin(a0), 3 + k * 3.4), c + V(r0 * math.cos(a1), r0 * math.sin(a1), 3 + k * 3.4), c + V(r1 * math.cos(a1), r1 * math.sin(a1), 6.4 + k * 3.4), c + V(r1 * math.cos(a0), r1 * math.sin(a0), 6.4 + k * 3.4)], b.WHITE if k % 2 else (.50, .04, .03), face=(math.cos(a0), math.sin(a0), 0))
    b.box(q, c + V(0, 0, 33.8), I, (3.1, 3.1, .25), b.DARK); b.box(b.B("glow", key="turm"), c + V(0, 0, 35.4), I, (1.2, 1.2, 1.3), (1, .85, .55)); b.box(q, c + V(0, 0, 37.4), I, (1.9, 1.9, .5), (.50, .04, .03))
    # Tunnel
    t = b.INFO.get("tunnel")
    if t:
        s0, s1 = tunnel_s(b, t); H = 6.4; wl = lambda k: (lambda i: b.W[k][i])
        for k in (1, -1): b.extrude("prop", s0, s1, [(.5, -.5), (1.3, -.5), (1.3, H + .9), (.5, H + .9)], b.CONC, k, 2, True, dfun=wl(k)); b.extrude("glow", s0 + 2, s1 - 2, [(.40, 4.6), (.40, 4.75)], (1.0, .72, .42), k, 2, dfun=wl(k)); b.extrude("prop", s0, s1, [(.47, 1.0), (.47, 1.5)], b.RED, k, 2, dfun=wl(k))
        for a in range(int(s0 / b.DS), int(s1 / b.DS)):
            i, j = a % b.N, (a + 1) % b.N; d = [(-b.W[-1][q] - 1.3, b.W[1][q] + 1.3) for q in (i, j)]
            for h, f in ((H, -1), (H + .9, 1)): b.quad(b.B("prop", i), [b.pos(i, d[0][0], h), b.pos(i, d[0][1], h), b.pos(j, d[1][1], h), b.pos(j, d[1][0], h)], b.CONC, face=(0, 0, f))
        for q_, s in enumerate(np.arange(s0 + 4, s1 - 3, 11)):
            i = b.sidx(s); ax = b.axes(i); p = b.pos(i, 0, H - .15); b.box(b.B("prop", i), p, ax, (1.5, .3, .08), b.DARK); b.quad(b.B("lamp", i), [p - ax[2] * .1 + ax[0] * u * 1.4 + ax[1] * v * .22 for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))], uv=((0, 0), (1, 0), (1, 1), (0, 1)), face=(0, 0, -1)); b.MASTS.append((*(p - ax[2] * .2), b.S[i], .01 if q_ % 2 else -.01))
        for s, sg in ((s0, -1), (s1, 1)):       # Portale mit Licht davor
            i = b.sidx(s + sg * 9); p = b.pos(i, 0, H + 1.2); ax = b.axes(i); b.box(b.B("prop", i), p + ax[2] * .2, ax, (1.5, .3, .08), b.DARK); b.beam(b.B("prop", i), p + ax[2] * .25, p + ax[2] * .25 - ax[1] * sg * 9, .16, b.DARK); b.quad(b.B("lamp", i), [p + ax[2] * .1 + ax[0] * u * 1.4 + ax[1] * v * .22 for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))], uv=((0, 0), (1, 0), (1, 1), (0, 1)), face=(0, 0, -1)); b.MASTS.append((*p, b.S[i], .01 * sg))
            i = b.sidx(s); ax = b.axes(i); a, e = -b.W[-1][i] - 6, b.W[1][i] + 6; b.box(b.B("prop", i), (b.pos(i, a, H + 1.6) + b.pos(i, e, H + 1.6)) / 2 + ax[1] * sg * .4, ax, ((e - a) / 2, .5, 1.6), b.WHITE); u = b.ad_uv(5)
            for k in (-1, 0, 1): b.quad(b.B("ads", i), [b.pos(i, k * 7.2 + w_, H + z) + ax[1] * sg * .93 for w_, z in ((-3.4 * -sg, .4), (3.4 * -sg, .4), (3.4 * -sg, 2.7), (-3.4 * -sg, 2.7))], uv=u, face=ax[1] * sg)


def rocks(b, n, near, far, size, col, seed, key="fels"):
    r = np.random.default_rng(seed); D = np.array([(x, y, z) for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1) if (x, y, z) != (0, 0, 0)], float); D /= np.linalg.norm(D, axis=1)[:, None]
    from mathutils import Vector
    import bmesh
    for _ in range(n):
        i = r.integers(b.N); k = r.choice([-1, 1]); d = b.E[k][i] + near + (far - near) * r.random() ** 1.7; x, y = b.C[i] + b.R[i] * d * k
        if not free(b, x, y, near * .8): continue
        if slopes(b)[k][i] > 1 and d - b.E[k][i] < 24: continue      # hängt sonst in der Felswand
        s = size * r.uniform(.35, 1) ** 1.6; pts = D * r.uniform(.62, 1.05, (26, 1)) * V(s * r.uniform(.8, 1.4), s * r.uniform(.8, 1.3), s * r.uniform(.6, 1)); bm = bmesh.new(); [bm.verts.new(Vector(p)) for p in pts]; bmesh.ops.convex_hull(bm, input=bm.verts); z = [ground_z(b, x + math.cos(a) * s * .8, y + math.sin(a) * s * .8) for a in np.arange(8) * .785]; c = V(x, y, min(ground_z(b, x, y), min(z) + s * .35) + s * .15); g = b.B("prop", key=f"{key}{int(x // 500)}_{int(y // 500)}"); t = tuple(np.array(col) * r.uniform(.75, 1.15))
        if not free(b, x, y, s * 1.35 + .8) or max(z) - min(z) > 1.7 * s or s > 1.5 and np.ptp([ground_z(b, x + math.cos(a) * (s + 8), y + math.sin(a) * (s + 8)) for a in np.arange(8) * .785]) > .7 * (s + 8): bm.free(); continue      # ragt sonst durch die Planke oder schwebt an der Kante; das Geländenetz ist mit 11 m gröber als ground_z, große Felsen brauchen darum ringsum flachen Boden
        for f in bm.faces: p = [c + np.array(v.co) for v in f.verts]; b.quad(g, p + [p[2]] if len(p) == 3 else p, t, face=np.array(f.normal))
        bm.free(); b.EXCL.append((x, y, s + 1))


def forest(b):
    r = np.random.default_rng(42); LOG, BARK, ROOF = (.42, .27, .15), (.12, .075, .045), (.10, .13, .09)
    # Holzstapel, Hochsitze, Zaun, Hütten
    for _ in range(70):
        i = r.integers(b.N); k = r.choice([-1, 1]); c = b.pos(i, k * (b.E[k][i] + r.uniform(5, 13))); x, y = c[:2]
        if not free(b, x, y, 4) or b.pit[i] > .01: continue
        c[2] = ground_z(b, x, y); ax = b.axes(i); q = b.B("prop", i); m = r.integers(4, 7); b.EXCL.append((x, y, 6))
        for lay in range(4):
            for j in range(m - lay): p = c + ax[0] * ((j - (m - lay - 1) / 2) * .52) + ax[2] * (.28 + lay * .45); b.beam(q, p - ax[1] * 2.6, p + ax[1] * 2.6, .46, BARK); b.box(q, p - ax[1] * 2.62, ax, (.19, .02, .19), LOG); b.box(q, p + ax[1] * 2.62, ax, (.19, .02, .19), LOG)
    for i in (r.integers(b.N) for _ in range(16)):
        k = r.choice([-1, 1]); c = b.pos(i, k * (b.E[k][i] + r.uniform(12, 24))); x, y = c[:2]
        if not free(b, x, y, 9): continue
        c[2] = ground_z(b, x, y); ax = b.axes(i); q = b.B("prop", i); b.EXCL.append((x, y, 5))
        for u in (-1, 1):
            for v in (-1, 1): b.beam(q, c + ax[0] * u * 1.5 + ax[1] * v * 1.5 - ax[2], c + ax[0] * u * .9 + ax[1] * v * .9 + ax[2] * 5, .18, BARK)
        b.box(q, c + ax[2] * 5.6, ax, (1.1, 1.1, .7), LOG); b.box(q, c + ax[2] * 7.3, ax, (1.4, 1.4, .10), ROOF)
        for u in (-1, 1):
            for v in (-1, 1): b.beam(q, c + ax[0] * u + ax[1] * v + ax[2] * 6.2, c + ax[0] * u + ax[1] * v + ax[2] * 7.3, .12, BARK)
        for z in np.arange(.3, 5, .45): b.beam(q, c - ax[0] * k * 1.3 + ax[1] * -.35 + ax[2] * z, c - ax[0] * k * 1.3 + ax[1] * .35 + ax[2] * z, .07, LOG)
    n = 0
    for _ in range(900):
        i = r.integers(b.N); k = r.choice([-1, 1]); d = b.E[k][i] + r.uniform(16, 60); x, y = b.C[i] + b.R[i] * d * k
        if not free(b, x, y, 14) or any(math.hypot(x - e[0], y - e[1]) < e[2] + 16 for e in b.EXCL): continue
        gable(b, V(x, y, ground_z(b, x, y)), math.atan2(b.T[i][1], b.T[i][0]) + r.uniform(-.4, .4), r.uniform(4.5, 7.5), r.uniform(3.2, 4.4), r.uniform(2.8, 3.6), (.27, .16, .085), ROOF if n % 3 else (.26, .09, .06), "huetten"); n += 1
        if n >= 26: break
    for k in (-1, 1):       # Holzzaun hinter der Leitplanke
        for a in range(0, b.N, 2):
            i, j = a % b.N, (a + 2) % b.N
            if b.pit[i] > .01 and k == 1 or (a // 40) % 3 == 0: continue
            d0, d1 = k * (b.W[k][i] + 2.4), k * (b.W[k][j] + 2.4)
            if b.E[k][i] > b.W[k][i] + 1: continue
            b.beam(b.B("prop", i), b.pos(i, d0, -.6), b.pos(i, d0, 1.15), .13, BARK)
            for h in (.45, .95): b.beam(b.B("prop", i), b.pos(i, d0, h), b.pos(j, d1, h), .09, LOG)
    rocks(b, 260, 3, 60, 2.2, (.21, .21, .19), 44)


def blocks(u, v):
    """Zellen mit eigener Tiefe: -0,5 bis 0,5, dazwischen Kanten"""
    out = 0; tot = 0
    for size, amp in ((8.5, 1.0), (3.9, .45)):
        q = np.random.default_rng(65).random((64, 64, 3)); x, y = u / size, v / (size * .8); i, j = np.floor(x).astype(int), np.floor(y).astype(int); best = np.full(np.shape(x), 9.); val = np.zeros(np.shape(x))
        for a in (-1, 0, 1):
            for c in (-1, 0, 1): e = q[(i + a) % 64, (j + c) % 64]; d = np.hypot(i + a + e[..., 0] - x, j + c + e[..., 1] - y); m = d < best; best = np.where(m, d, best); val = np.where(m, e[..., 2], val)
        out = out + amp * (val - .5 - .35 * (best - .4)); tot += amp
    return out / tot


def cliffs(b):
    """Felswände als feines Netz direkt hinter der Planke, oben schließen sie ans Gelände an"""
    wf = b.INFO.get("wasserfall"); sw = b.S[b.APEX[b.NAMES.index(wf["nach"])]] + wf["ab"] if wf else -1e6
    for k in (1, -1):
        H = slopes(b)[k]; on = H > 1.5; ids = np.nonzero(on & ~np.roll(on, 1))[0]
        for i0 in ids:
            m = 0
            while on[(i0 + m) % b.N]: m += 1
            q = np.arange(m) + i0; w = q % b.N; rows = 15; s = q * b.DS; V_ = np.empty((m, rows + 2, 3))
            for r in range(rows):
                t = r / (rows - 1); h = H[w] * t * (.86 + .28 * b.fbm(s, s * 0 + 5, 1 / 17, 3, 61)); n = .55 * (b.fbm(s, h + 900 * (k + 2), 1 / 15, 4, 62) - .5) + .45 * blocks(s + h * .35, h - s * .12 + 900 * (k + 2)); led = b.fbm(s * .2, h, 1 / 3.2, 2, 63) - .5      # Blöcke mit Kanten, schräge Schichten
                a = 2.4 + 5.5 * t ** 1.3 + (n * 9.0 + led * 1.8) * (1 - .93 * np.exp(-((s - sw + b.LENGTH / 2) % b.LENGTH - b.LENGTH / 2) ** 4 / 7 ** 4) * (wf is not None and k == wf["seite"])) * np.minimum(H[w] / 14, 1) * (.35 + .65 * math.sin(math.pi * min(t * .9 + .08, 1))); d = k * (b.E[k][w] + np.maximum(a, 1.2)); V_[:, r, :2] = b.C[w] + b.R[w] * d[:, None]; V_[:, r, 2] = b.Z[w] - 1.9 + h * 1.0 + 1.9 * t      # glatt hinter dem Wasserfall
            for r, a in ((rows, 15.0), (rows + 1, 27.0)):
                d = k * (b.E[k][w] + a); V_[:, r, :2] = b.C[w] + b.R[w] * d[:, None]; g = b.height(V_[:, r, 0], V_[:, r, 1]); V_[:, r, 2] = np.maximum(g + .6, V_[:, rows - 1, 2] + .4) if r == rows else g - 1.5
            id_ = np.arange(m * (rows + 2)).reshape(m, rows + 2); f = np.stack([id_[:-1, :-1], id_[1:, :-1], id_[1:, 1:], id_[:-1, 1:]], -1).reshape(-1, 4); v = V_.reshape(-1, 3); e0 = V_[m // 2 + 1, 5] - V_[m // 2, 5]; e1 = V_[m // 2, 6] - V_[m // 2, 5]
            if np.cross(e0, e1) @ np.r_[-k * b.R[w[m // 2]], .3] < 0: f = f[:, ::-1]
            g = v[f.ravel()]; b.B("grass", key=f"fels{k + 1}_{i0}").add(g, np.arange(len(g)).reshape(-1, 4), uv=g[:, :2])      # eigene Ecken je Fläche: harte Kanten


def arch(b, t):
    """Felsentor: Bogen aus Naturstein über der Fahrbahn"""
    s0 = b.S[b.APEX[b.NAMES.index(t["nach"])]] + t["ab"]; m = int(t["laenge"] / b.DS) + 1; na = 28; q = b.sidx(s0) + np.arange(m); w = q % b.N; ang = np.linspace(-.12, math.pi + .12, na); P = {}
    for name, grow in (("in", 0.), ("out", 1.)):
        G = np.empty((m, na, 3))
        for j, g in enumerate(ang):
            side = 1 if math.cos(g) > 0 else -1; wall = b.W[side][w] + 1.6; n = b.fbm(q * 2.0 + 40 * grow, 0 * q + 9 * g + 70, 1 / 6, 4, 64) - .5; rad = 1 + grow * (.62 + .25 * math.sin(g)) ; ends = np.abs(np.linspace(-1, 1, m)) ** 3
            d = math.cos(g) * (wall + ends * (1.8 if not grow else -2.5)) * rad + side * np.maximum(n, -.12 if not grow else -1) * 4 * (1 + grow); h = np.sign(math.sin(g)) * abs(math.sin(g)) ** .75 * (10.5 + ends * (1.4 if not grow else -2.)) * (1 + .75 * grow) + (np.maximum(n, 0) if not grow else n) * 5 * (1 + grow) * max(math.sin(g), 0)
            G[:, j, :2] = b.C[w] + b.R[w] * d[:, None]; G[:, j, 2] = b.Z[w] - .3 + h
        P[name] = G
    A = np.concatenate([P["in"], P["out"][:, ::-1]], 1); c = 2 * na; id_ = np.arange(m * c).reshape(m, c); f = np.stack([id_[:-1], id_[1:], np.roll(id_, -1, 1)[1:], np.roll(id_, -1, 1)[:-1]], -1).reshape(-1, 4); v = A.reshape(-1, 3)
    j = na // 2; e = np.cross(A[1, j] - A[0, j], A[0, j + 1] - A[0, j])
    if e[2] > 0: f = f[:, ::-1]      # Decke innen zeigt nach unten
    cap = [[id_[r, x], id_[r, x + 1], id_[r, c - 2 - x], id_[r, c - 1 - x]] for r in (0, m - 1) for x in range(na - 1)]
    for r, F in ((0, cap[:na - 1]), (m - 1, cap[na - 1:])):
        p = v[np.array(F[na // 2])]; n = np.cross(p[1] - p[0], p[2] - p[0]) @ np.r_[b.T[w[r]] * (1 if r else -1), 0]; F = np.array(F) if n > 0 else np.array(F)[:, ::-1]; u, inv = np.unique(F, return_inverse=True); b.B("grass", key=f"fels_tor{r}").add(v[u], inv.reshape(F.shape), uv=v[u, :2])
    b.B("grass", key="fels_tor").add(v, f, uv=v[:, :2]); mid = v.mean(0); b.EXCL.append((mid[0], mid[1], 34))


def fall(b, t):
    """Wasserfall über eine Felswand, Gischt am Fuß"""
    k = t["seite"]; i = b.sidx(b.S[b.APEX[b.NAMES.index(t["nach"])]] + t["ab"]); H = slopes(b)[k][i]; q = b.B("fall", key="wasser"); hw = t["breite"] / 2; s = i * b.DS; T = H * (.86 + .28 * float(b.fbm(np.array([s]), np.array([5.]), 1 / 17, 3, 61)[0]))      # Oberkante der Wand wie in cliffs()
    for lay, (w, off) in enumerate(((hw, 0), (hw * .62, .5))):
        P = [(9.4, T - .9), (7.7, T + .35), (6.0 - off, T - .5), (3.4 - off, H * .72), (2.0 - off, H * .35), (1.6 - off, -1.6)]; L = 0
        for (a0, h0), (a1, h1) in zip(P, P[1:]):
            l2 = L + math.hypot(a1 - a0, h1 - h0); p = [b.pos(i, k * (b.E[k][i] + a), h) + np.r_[b.T[i] * e * w, 0] for a, h, e in ((a0, h0, -1), (a0, h0, 1), (a1, h1, 1), (a1, h1, -1))]
            b.quad(q, p, (1, 1, 1), uv=((lay * .37, L), (lay * .37 + 1, L), (lay * .37 + 1, l2), (lay * .37, l2)), face=np.r_[-k * b.R[i], .3]); L = l2


def mountain(b):
    r = np.random.default_rng(43); n = 0; STONE, WOODW, SLATE = (.40, .37, .33), (.24, .14, .075), (.13, .125, .13); cx, cy = b.CORNERS[0][:2]
    def village(x0, y0, rad, m):
        got = 0
        for _ in range(1500):
            x, y = x0 + r.normal(0, rad), y0 + r.normal(0, rad)
            if not free(b, x, y, 13) or any(math.hypot(x - e[0], y - e[1]) < e[2] + 7 for e in b.EXCL): continue
            gable(b, V(x, y, ground_z(b, x, y)), r.integers(0, 4) * 1.57 + r.uniform(-.2, .2), r.uniform(5, 8.5), r.uniform(4, 5.5), r.uniform(4.5, 7.5), STONE if r.random() < .5 else (.58, .54, .47) if r.random() < .5 else WOODW, SLATE if r.random() < .7 else (.27, .12, .08), f"dorf{int(x0)}", 1.1); got += 1
            if got >= m: return
    village(cx + 40, cy + 60, 95, 34); village(-820, 470, 80, 16); village(330, 330, 60, 10)
    ch = [(x, y) for x, y in ((cx + 95, cy + 25), (cx + 120, cy - 40), (cx + 90, cy + 95)) if free(b, x, y, 14)]
    if ch:                 # Kirche mit spitzem Turm
        x, y = ch[0]; c = V(x, y, ground_z(b, x, y)); gable(b, c, .3, 10, 5, 8, (.60, .57, .50), SLATE, "kirche"); ax = turned(.3); t = c - ax[0] * 12.5; q = b.B("prop", key="kirche"); b.box(q, t + ax[2] * 9, ax, (2.8, 2.8, 11), (.60, .57, .50)); top = t + ax[2] * 34
        for s in range(4): e = [(-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1)]; p, w = e[s], e[s + 1]; b.quad(q, [t + ax[0] * p[0] * 3.2 + ax[1] * p[1] * 3.2 + ax[2] * 20, t + ax[0] * w[0] * 3.2 + ax[1] * w[1] * 3.2 + ax[2] * 20, top, top], SLATE, face=ax[0] * (p[0] + w[0]) + ax[1] * (p[1] + w[1]) + ax[2])
        for s in (-1, 1): b.box(b.B("glow", key="kirche"), t + ax[1] * s * 2.83 + ax[2] * 16, ax, (.7, .04, 1.2), (.9, .55, .2))
    cliffs(b)
    if "felsentor" in b.INFO: arch(b, b.INFO["felsentor"])
    if "wasserfall" in b.INFO: fall(b, b.INFO["wasserfall"])
    q = np.argmax(b.Z); k = 1 if b.KAPPA[q] < 0 else -1; c = b.pos(q, k * (b.E[k][q] + 16)); c[2] = ground_z(b, c[0], c[1]); g = b.B("prop", key="kreuz"); b.beam(g, c - V(0, 0, 1), c + V(0, 0, 9), .4, WOODW); b.beam(g, c + V(-2.2, 0, 6.6), c + V(2.2, 0, 6.6), .35, WOODW); b.EXCL.append((c[0], c[1], 6))   # Gipfelkreuz
    for a in range(0, b.N, 12):      # Schneestangen
        for k in (-1, 1):
            if b.pit[a] > .01 and k == 1 or b.E[k][a] > b.W[k][a] + 1: continue
            d = k * (b.W[k][a] + .75)
            for z, col in ((0, (.62, .03, .02)), (.9, b.WHITE), (1.8, (.62, .03, .02))): b.beam(b.B("prop", a), b.pos(a, d, z), b.pos(a, d, z + .9), .07, col)
    rocks(b, 520, 2.5, 90, 4.6, (.23, .205, .18), 45); rocks(b, 120, 14, 160, 11, (.22, .195, .17), 46, "block")


def build(b, kind): {"hafen": harbour, "wald": forest, "pass": mountain}[kind](b)
