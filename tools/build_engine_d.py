"""Motorsound aus Körnern echter Aufnahmen, ohne gerechnete Töne. D (GTO) klang zu dumpf und ist nicht mehr im Spiel, E nutzt denselben Weg. Aufruf: python3 tools/build_engine_d.py [e] (braucht numpy, ffmpeg)
D: Ferrari-V12 aus .tools/audio/gto.ogg (CC BY 4.0) -> assets/audio/engine_d.{wav,json}, docs/audio/motor-d.mp3
E: gekaufte Ocular-Sounds aus private_audio/src_*.wav -> private_audio/engine_e.{wav,json}, motor-e.mp3 (bleibt lokal, nie veröffentlichen)
Ein Korn = einige Arbeitsspiele, auf gleichbleibende Drehzahl gezogen, beginnt immer in derselben Zündphase. CarSound setzt sie im Spiel genauso zusammen wie play() hier."""
import json, os, subprocess, sys, wave
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); SR = 44100; rng = np.random.default_rng(11)
E = "e" in sys.argv[1:]; IDLE, LIM = 4000., 9600.
rms = lambda x: float(np.sqrt(np.mean(x ** 2)))
# main = Zündlinie bei Ordnung 3 (Drehzahl / 20 Hz), per = Zündlinien je Arbeitsspiel, n = Arbeitsspiele je Korn. Zeiten in s der Aufnahme.
CFG = dict(name="e", src="private_audio/src_od1.wav", out="private_audio", mp3="private_audio/motor-e.mp3", per=4, n=6, lo=3600, hi=9400,
           orders=[(3, 1), (6, .8), (1.5, .4), (4.5, .3), (3.75, -.4), (2.25, -.2)],
           last=[(6.3, 8.82), (9.02, 9.74), (9.86, 11.55), (11.72, 12.0)], schub=[(4.78, 6.08)],
           pops=[("private_audio/src_ld1.wav", (6.18, 7.26, 7.38, 9.41, 10.13)), ("private_audio/src_ld2.wav", (3.99, 4.09, 4.34, 5.71, 7.33, 8.17))], pop_hp=300,
           eq=[(40, -12), (90, 2), (400, 2), (900, 0), (9000, 0), (16000, -5)]) if E else dict(
           name="d", src=".tools/audio/gto.ogg", out="assets/audio", mp3="docs/audio/motor-d.mp3", per=6, n=4, lo=3000, hi=8200,
           orders=[(3, 1), (6, 1), (9, .6), (12, .6), (1.5, .25), (4.5, .3), (4, -.3), (5, -.3), (7, -.3), (2, -.3)],
           last=[(16.8, 23.05), (23.95, 25.05), (28.95, 34.25), (38.25, 40.35), (41.95, 47.3), (50.25, 51.9), (53.05, 58.2)],
           schub=[(4.75, 8.0), (23.1, 23.9), (25.15, 28.8), (34.4, 36.0), (40.45, 41.85), (49.0, 50.15), (58.3, 59.6)],
           pops=[(".tools/audio/gto.ogg", (2.62, 5.39, 5.54, 5.89, 6.09, 6.20, 6.97))], pop_hp=900,
           eq=[(40, -12), (90, 3), (420, 5), (800, 1), (1500, 0), (2600, 3), (5000, 2), (9000, 0), (16000, -5)])


def read(p, sr=SR): return np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(ROOT, p), "-ac", "1", "-ar", str(sr), "-f", "f32le", "-"], capture_output=True, check=True).stdout, "f4").astype(float)
def filt(x, g):
    n = len(x) + SR // 10; f = np.fft.rfftfreq(n, 1 / SR); return np.fft.irfft(np.fft.rfft(x, n) * g(f), n)[:len(x)]
def eq(x, pts): return filt(x, lambda f: 10 ** (np.interp(np.log2(np.maximum(f, 10)), np.log2([p[0] for p in pts]), [p[1] for p in pts]) / 20))


def track(x8, orders, lo, hi, hop=80):
    """Drehzahl über die Zeit bei 8 kHz: Pfad mit der stärksten Ordnungssumme im Spektrogramm."""
    N, Z, fs = 1024, 8192, 8000; x8 = np.pad(x8, N // 2); n = (len(x8) - N) // hop; w = np.hanning(N)
    S = np.log(np.abs(np.fft.rfft(np.stack([x8[i * hop:i * hop + N] * w for i in range(n)]), Z)) + 1e-4); S -= np.stack([np.convolve(s, np.ones(161) / 161, "same") for s in S])
    R = np.geomspace(lo, hi, 420) / 60; C = np.zeros((n, len(R)))
    for k, g in orders: b = R * k * Z / fs; i = b.astype(int); C += g * (S[:, i] * (1 - b + i) + S[:, i + 1] * (b - i))
    P = np.zeros((n, len(R)), int); idx = np.arange(len(R)); A = C[0]
    for t in range(1, n):
        c = np.stack([np.where((idx - j >= 0) & (idx - j < len(R)), A[np.clip(idx - j, 0, len(R) - 1)] - .05 * j * j, -1e9) for j in range(-7, 8)]); a = c.argmax(0); P[t] = idx - (a - 7); A = c.max(0) + C[t]
    p = [int(A.argmax())]
    for t in range(n - 1, 0, -1): p.append(P[t][p[-1]])
    return np.arange(n) * hop / fs, np.convolve(np.pad(R[np.array(p[::-1])] * 60, 5, "edge"), np.hanning(13)[1:-1] / np.hanning(13).sum(), "valid")


def phase(x, t, r):
    """Genaue Phase der Zündlinie (Ordnung 3): Spur grob, dann Restphase aus der Aufnahme selbst."""
    q = np.arange(len(x)) / SR; ph = np.cumsum(np.interp(q, t, r) / 20 / SR); z = x * np.exp(-2j * np.pi * ph); k = np.hanning(int(.022 * SR)); k /= k.sum(); m = len(z) + len(k)
    d = np.fft.ifft(np.fft.fft(z, m) * np.fft.fft(k, m))[len(k) // 2:][:len(z)]; return ph + np.unwrap(np.angle(d)) / 2 / np.pi


# ---------------------------------------------------------------- Körner schneiden
P, NC = CFG["per"], CFG["n"]; raw = read(CFG["src"]); x = eq(raw, CFG["eq"]); t, r = track(read(CFG["src"], 8000), CFG["orders"], CFG["lo"], CFG["hi"]); ph = phase(raw, t, r); G = {}
for kind in ("last", "schub"):
    G[kind] = []
    for a, b in CFG[kind]:
        i0, i1 = int(a * SR), min(int(b * SR), len(x) - 1); k = int(np.ceil(ph[i0])) + P
        while k + (NC + 2) * P < ph[i1]:
            s = np.searchsorted(ph[i0:i1], [k, k + (NC + 1) * P]) + i0; f = (NC + 1) * P / ((s[1] - s[0]) / SR); rpm = f * 20; want = float(np.interp((s[0] + s[1]) / 2 / SR, t, r)); mono = np.diff(ph[s[0]:s[1]]).min() > 0
            if abs(rpm / want - 1) < .03 and mono: G[kind].append(dict(k=k, rpm=rpm, i0=i0, i1=i1))
            k += P * (1 if E else 2)
def cut(g, off=0, rho=1., env=None):
    """Korn mit je einem Arbeitsspiel Rand auf feste Drehzahl g.rpm*rho bringen. env hält die Klangfarbe (Resonanzen) der Aufnahme beim Hochstimmen fest."""
    spc = P * 20 / (g["rpm"] * rho) * SR; n = int((NC + 3) * spc) + 2; seg = slice(g["i0"], g["i1"]); y = np.interp(np.interp(g["k"] + off - P + np.arange(n) / spc * P, ph[seg], np.arange(g["i0"], g["i1"])), np.arange(len(x)), x)
    if env is not None: y = filt(y, lambda f: np.clip(env(f) / env(f / rho), .2, 5))
    return y, spc
def unit(g, off=0):  # ein mittleres Arbeitsspiel, zum Vergleich der Zündfolge
    y, spc = cut(g, off); u = np.interp(np.arange(4 * 240) / 240 * spc + spc, np.arange(len(y)), y).reshape(4, 240).mean(0); return u / (rms(u) + 1e-9)
for kind in G: # Arbeitsspiel ausrichten: jede Zündung sieht anders aus, gleiche sollen auf gleiche fallen
    ref = None
    for g in sorted(G[kind], key=lambda g: g["rpm"]):
        u = unit(g); c = [1. if ref is None else float(np.dot(np.roll(u, -o * 240 // P), ref)) / 240 for o in range(P)]; o = int(np.argmax(c)); g["k"] += o if g["k"] + o + (NC + 2) * P < ph[g["i1"] - 1] else o - P; u = np.roll(u, -o * 240 // P); ref = u if ref is None else .85 * ref + .15 * u
real = {k: (len(v), round(min(g["rpm"] for g in v)), round(max(g["rpm"] for g in v))) for k, v in G.items()}; print("Körner aus der Aufnahme (Zahl, von, bis U/min)", real)

out = []; index = []; units = []; pos = 0
def put(y):
    global pos; a = pos; y = np.r_[y, np.zeros(8)]; out.append(y); pos += len(y); return a
for kid, kind in enumerate(("last", "schub")):
    gs = G[kind]; top = sorted(gs, key=lambda g: -g["rpm"])[:max(20, len(gs) // 2)]; acc = np.zeros(4097)
    for g in top: y, _ = cut(g); acc += np.abs(np.fft.rfft(y * np.hanning(len(y)), 8192)) ** 2 / rms(y) ** 2
    w = np.hanning(int(420 / (SR / 8192)) * 2 + 1); sm = np.convolve(np.pad(acc, len(w) // 2, "reflect"), w / w.sum(), "valid") ** .5; env = lambda f, sm=sm: np.interp(f, np.arange(4097) * SR / 8192, sm)
    jobs = [(g, 1.) for g in gs]; R = np.array([g["rpm"] for g in gs])
    for c in np.geomspace(3950, 9750, 24): # Lücken: nächstliegende Körner mit festgehaltener Klangfarbe nachstimmen
        have = int((np.abs(np.log(R / c)) < .03).sum())
        for j in np.argsort(np.abs(np.log(R / c)))[have:max(have, 16)] if have < 12 else []: jobs.append((gs[j], c * rng.uniform(.985, 1.015) / R[j]))
    mean = np.mean([rms(cut(g)[0]) for g in gs])
    for g, rho in jobs:
        y, spc = cut(g, rho=rho, env=env if abs(rho - 1) > .001 else None); a = int(spc); y = y[a:a + int((NC + 1) * spc) + 3]; y *= (.17 if kid == 0 else .10) * (rms(y) / mean) ** .3 / rms(y); m = np.abs(y).max(); y = y if m < .8 else np.tanh(y / m) / np.tanh(1) * .8
        index.append([put(y), round(g["rpm"] * rho, 1), round(spc - 0., 4), kid, int(g["k"] // P), round(rho, 3)]); units.append(unit(g))
U = np.array(units); RR = np.log([i[1] for i in index]); K = np.array([i[3] for i in index]); src = np.array([i[4] for i in index]); follow = []
for j, u in enumerate(U): # passende Nachfolger: ähnliche Drehzahl und Zündfolge, damit auch die Nebenlinien glatt durchlaufen
    ok = np.flatnonzero((np.abs(RR - RR[j]) < .05) & (K == K[j]) & (src != src[j])); follow.append([int(a) for a in ok[np.argsort(-np.einsum("ij,j", U[ok], u))][:14]])
pops = []
for p, ts in CFG["pops"]: # echtes Knallen aus der Aufnahme
    z = filt(read(p), lambda f: 1 / np.sqrt(1 + (CFG["pop_hp"] / np.maximum(f, 1)) ** 6))
    for s in ts: i = int((s - .012) * SR); m = int(.13 * SR); y = z[i:i + m].copy(); c = int(np.abs(y[:int(.05 * SR)]).argmax()); y = np.r_[y[max(0, c - 130):]]; y *= np.exp(-np.arange(len(y)) / SR * 32); y[:60] *= np.linspace(0, 1, 60); y[-200:] *= np.linspace(1, 0, 200); pops.append([put(y / np.abs(y).max() * .7), len(y)])
data = np.concatenate(out).astype("f4"); os.makedirs(os.path.join(ROOT, CFG["out"]), exist_ok=True); base = os.path.join(ROOT, CFG["out"], "engine_" + CFG["name"])
if E: subprocess.run(["git", "-C", ROOT, "check-ignore", "-q", "private_audio/engine_e.wav"], check=True)
with wave.open(base + ".wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((data * 32767).round().astype("<i2").tobytes())
json.dump(dict(rate=SR, per=P, cycles=NC, grains=index, follow=follow, pops=pops), open(base + ".json", "w"), separators=(",", ":"))


# ---------------------------------------------------------------- Abspielen (gleiche Regeln wie scripts/grain_engine.gd)
IDX = np.array([i[:6] for i in index], float); FADE = lambda u: np.clip(u, 0, 1) ** .75
def play(rpm, on):
    n = len(rpm); C = np.cumsum(rpm / 20 / P / SR); y = np.zeros(n + SR); last = []; used = []; i = 0; j = -1
    while i < n:
        k = int(not on[i]); fit = lambda c, d: [a for a in c if IDX[a, 4] not in last and abs(IDX[a, 1] / rpm[i] - 1) < d]
        c = fit(follow[j], .03) if j >= 0 and IDX[j, 3] == k else []
        if len(c) < 3: c = np.flatnonzero(IDX[:, 3] == k); c = fit(c[np.argsort(np.abs(np.log(IDX[c, 1] / rpm[i])))][:16], .06)
        j = int(rng.choice(c)); last = (last + [IDX[j, 4]])[-5:]; used.append((i, j, rpm[i] / IDX[j, 1]))
        m = int(rng.integers(2, NC + 1)); e = np.searchsorted(C, C[i] + np.arange(1, m + 1)); e = e[e < n]
        stop = next((int(b) for b in e if on[b] != on[i]), int(e[-1]) if len(e) == m else n) # Gaswechsel: am nächsten Arbeitsspiel umschalten
        z = min(n, int(np.searchsorted(C, C[min(stop, n - 1)] + 1))); q = C[i:z] - C[i]; body = C[min(stop, n - 1)] - C[i]; p = q * IDX[j, 2]; a = p.astype(int); v = data[int(IDX[j, 0]) + a] * (1 - p + a) + data[int(IDX[j, 0]) + a + 1] * (p - a)
        y[i:z] += v * (FADE(q) if i else 1) * FADE(1 - (q - body)) * rng.uniform(.93, 1.07); i = stop
    return y[:n], used


# ---------------------------------------------------------------- Hörprobe: dieselbe Fahrt wie motor-b2 (tools/build_engine_b.py)
src = open(os.path.join(ROOT, "tools/build_engine_b.py")).read(); a = src.index("IDLE, RED, LIM"); sim = src[a:src.index("wob = np.interp")].replace("n = T * SR", f"n = T * {SR}").replace("arange(n) / SR", f"arange(n) / {SR}"); ns = {"np": np}; exec(sim, ns)
rpm, ld, spd, ups, downs, lims = (ns[k] for k in ("rpm", "ld", "spd", "ups", "downs", "lims")); n = len(rpm); wt = np.arange(0, 26.2, .05); rpm = rpm * (1 + np.interp(np.arange(n) / SR, wt, rng.normal(0, .0025, len(wt))))
on = ld > .4
for s in lims: on[int(s * SR):int((s + .055) * SR)] = np.arange(int((s + .055) * SR) - int(s * SR)) > .03 * SR  # Begrenzer: 30 ms aus, 25 ms an
y, used = play(rpm, on); y *= np.where(on, .8 + .2 * ld, 1.) * (.75 + .45 * (rpm - IDLE) / (LIM - IDLE))
def pop(s, amp):
    a, m = pops[int(rng.integers(len(pops)))]; i = int(s * SR); z = data[a:a + m][:n - i]; y[i:i + len(z)] += z * amp
for s in ups: pop(s + .015, .16)
for s in downs: pop(s + .03, .14)
for s in 13.05 + np.cumsum(rng.exponential(.16, 9)): pop(s, rng.uniform(.06, .2))
wind = eq(rng.standard_normal(n), [(60, -12), (300, 0), (2000, -12), (9000, -26)]); far = eq(y, [(100, -4), (800, 0), (5000, -8), (12000, -24)]); y = y + wind / rms(wind) * .02 * (spd / 95) ** 1.6; st = []
for ds in ((.0113, .0291, .0537), (.0149, .0247, .0613)): # kurze Rückwürfe des Cockpits
    z = y.copy()
    for g_, d in zip((.22, .14, .08), ds): m = int(d * SR); z[m:] += g_ * far[:-m]
    st.append(z)
y2 = np.stack(st, 1); y2 *= 10 ** (-15 / 20) / rms(y2); y2 = np.tanh(y2 * 1.05) * .88; f = SR // 2; y2[:900] *= np.linspace(0, 1, 900)[:, None]; y2[-f:] *= np.linspace(1, 0, f)[:, None]
def lufs(args, inp=None):
    s = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", *args, "-af", "ebur128", "-f", "null", "-"], input=inp, capture_output=True).stderr.decode("utf8", "replace"); return float(s.rsplit("I:", 1)[1].split("LUFS")[0])
RAW = ["-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-"]; goal = lufs(["-i", os.path.join(ROOT, "docs/audio/motor-b2.mp3")]); y2 *= 10 ** ((goal - lufs(RAW, y2.astype("<f4").tobytes())) / 20); pk = np.abs(y2).max()
if pk > .95: y2 = np.where(np.abs(y2) > .7, np.sign(y2) * (.7 + .25 * np.tanh((np.abs(y2) - .7) / .25)), y2)
subprocess.run(["ffmpeg", "-v", "error", "-y", *RAW, "-b:a", "224k", "-metadata", f"title=Velosity Motor {CFG['name'].upper()}", os.path.join(ROOT, CFG["mp3"])], input=y2.astype("<f4").tobytes(), check=True)

ratio = np.array([max(u[2], 1 / u[2]) for u in used]); ids = [IDX[u[1], 4] for u in used]
print(f"Bank {len(data) / SR:.1f} s, {len(index)} Körner, davon {sum(i[5] != 1 for i in index)} nachgestimmt (bis {IDX[:, 5].max():.2f}), Knaller {len(pops)}, Rohspitze {pk:.2f}, LUFS {goal} / {lufs(['-i', os.path.join(ROOT, CFG['mp3'])])}")
print(f"Probe: {len(used)} Körner, Nachstimmung beim Abspielen Mittel {100 * (ratio.mean() - 1):.1f} %, 99 % unter {100 * (np.percentile(ratio, 99) - 1):.1f} %, größte {100 * (ratio.max() - 1):.1f} %")
assert all(a != b for a, b in zip(ids, ids[1:])) and np.percentile(ratio, 99) < 1.06 and np.abs(y2).max() < .96; print("MOTOR", CFG["name"].upper(), "OK")
