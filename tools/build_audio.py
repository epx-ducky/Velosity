"""Motorloops je Drehzahl, Effekte und Hörprobe aus freien Aufnahmen (Quellen: CREDITS.md).
Aufruf (Projektordner, braucht ffmpeg):  /Applications/Blender.app/Contents/Resources/4.5/python/bin/python3.11 tools/build_audio.py
Lädt fehlende Aufnahmen nach .tools/audio, schreibt export/unreal/audio und docs/audio/motor-probe.mp3.
"""
import csv, os, shutil, subprocess, wave
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); RAW = os.path.join(ROOT, ".tools/audio"); OUT = os.path.join(ROOT, "export/unreal/audio"); GAME = os.path.join(ROOT, "assets/audio"); SR = 48000
FS = "https://cdn.freesound.org/previews/"
SRC = {"gto.ogg": "https://upload.wikimedia.org/wikipedia/commons/8/8a/Ferrari_250_GTO%2C_Engine_Sound.ogg", "fs_150337.mp3": FS + "150/150337_2214631-hq.mp3", "fs_71737.mp3": None, "fs_71738.mp3": None, "fs_726486.mp3": None, "fs_332058.mp3": None}
rng = np.random.default_rng(1)
os.makedirs(RAW, exist_ok=True); os.makedirs(OUT, exist_ok=True); os.makedirs(GAME, exist_ok=True); os.makedirs(os.path.join(ROOT, "docs/audio"), exist_ok=True)


def load(name):
    p = os.path.join(RAW, name)
    if not os.path.exists(p):
        if not SRC[name]: raise SystemExit(f"{name} fehlt: hq-Vorschau von freesound.org/s/{name[3:-4]} nach .tools/audio legen")
        subprocess.run(["curl", "-sfL", "-A", "VelosityBuild/1.0", "-o", p, SRC[name]], check=True)
    return np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout, "f4").astype(float)


def band(x, lo, hi):
    f = np.fft.rfftfreq(len(x), 1 / SR); g = np.ones(len(f))
    if lo: g *= 1 / np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** 6)
    if hi: g *= 1 / np.sqrt(1 + (f / hi) ** 6)
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def rms(x): return float(np.sqrt(np.mean(x ** 2)))
def db(x): return 20 * np.log10(max(x, 1e-9))


def save(name, x, level=None, peak=.89):
    if level: x = x * 10 ** (level / 20) / rms(x)
    m = np.abs(x).max()
    if m > peak: x = np.tanh(x / m * 1.1) / np.tanh(1.1) * peak if level else x * peak / m
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).round().astype("<i2").tobytes())
    if not name.startswith(("passby", "engine")) and name != "tyre_squeal_loop_b": shutil.copy(os.path.join(OUT, name + ".wav"), GAME)
    return x


def track_rpm(x):
    """Drehzahl eines V12 über die Zeit: 3. und 6. Motorordnung (Zündfolge) im Spektrogramm verfolgen."""
    d = np.convolve(x, np.hanning(13) / np.hanning(13).sum(), "same")[::6]; fs = SR / 6; N, H, Z = 1024, 160, 8192; n = (len(d) - N) // H; w = np.hanning(N)
    S = np.log(np.abs(np.fft.rfft(np.stack([d[i * H:i * H + N] * w for i in range(n)]), Z)) + 1e-4); S -= np.stack([np.convolve(s, np.ones(161) / 161, "same") for s in S])
    R = np.geomspace(3000, 8200, 420) / 60; E = np.zeros((n, len(R)))
    for k, g in [(3, 1), (6, 1), (9, .6), (12, .6), (1.5, .25), (4.5, .3), (4, -.3), (5, -.3), (7, -.3), (2, -.3)]:
        b = R * k * Z / fs; i = b.astype(int); E += g * (S[:, i] * (1 - b + i) + S[:, i + 1] * (b - i))
    C = E[0].copy(); P = np.zeros((n, len(R)), int); idx = np.arange(len(R))
    for t in range(1, n):
        c = np.stack([np.where((idx - j >= 0) & (idx - j < len(R)), C[np.clip(idx - j, 0, len(R) - 1)] - .03 * j * j, -1e9) for j in range(-9, 10)]); a = c.argmax(0); P[t] = idx - (a - 9); C = c.max(0) + E[t]
    p = [int(C.argmax())]
    for t in range(n - 1, 0, -1): p.append(P[t][p[-1]])
    r = R[np.array(p[::-1])] * 60; k = np.hanning(25); k /= k.sum(); return (np.arange(n) * H + N / 2) / fs, np.convolve(np.pad(r, 12, "edge"), k, "valid")


def loop(x, t, r, t0, t1, fade=.22):
    """Abschnitt auf konstante Drehzahl ziehen und auf ganze Arbeitsspiele (2 Umdrehungen) schließen."""
    a, b = int(t0 * SR), int(t1 * SR); rr = np.interp(np.arange(a, b) / SR, t, r); ph = np.cumsum(rr / 60 / SR); rpm = float(np.exp(np.mean(np.log(rr))))
    n = int(ph[-1] / (rpm / 60) * SR); y = np.interp(np.arange(n) / SR * rpm / 60, ph, x[a:b]); env = np.sqrt(np.convolve(y ** 2, np.ones(9600) / 9600, "same") + 1e-9); y = y / env * env.mean()
    cyc = 120 / rpm * SR; f = int(fade * SR); L = int(round(int((n - f - 400) / cyc) * cyc)); ref = y[:f]; off = max(range(-200, 201), key=lambda o: float(np.dot(ref, y[L + o:L + o + f]))); L += off
    u = np.linspace(0, 1, f); c = float(np.corrcoef(ref, y[L:L + f])[0, 1]); g = 1 / np.sqrt(u ** 2 + (1 - u) ** 2 + 2 * max(c, 0) * u * (1 - u)); z = y[:L].copy(); z[:f] = (ref * u + y[L:L + f] * (1 - u)) * g
    return rpm, z, c


def seamless(x, f):  # Rauschartige Loops mit gleicher Leistung überblenden
    n = len(x) - f; u = np.linspace(0, np.pi / 2, f); z = x[:n].copy(); z[:f] = x[:f] * np.sin(u) + x[n:] * np.cos(u); return z


def noise(n, lo, hi): return band(rng.standard_normal(n), lo, hi)


# ---------------------------------------------------------------- Motor
x = band(load("gto.ogg"), 45, None); t, r = track_rpm(x); rows = []; bank = {"last": [], "schub": []}
SEG = {"last": [(16.9, 18.9), (29.0, 31.0), (31.0, 32.3), (42.0, 44.2), (55.2, 56.4), (56.7, 58.0)], "schub": [(49.0, 51.4), (27.6, 28.9), (26.3, 27.6), (34.9, 36.6), (34.0, 35.0)]}
for kind, seg in SEG.items():
    for t0, t1 in seg:
        rpm, z, c = loop(x, t, r, t0, t1); name = f"engine_{kind}_{int(round(rpm, -1)):05d}"; z = save(name, z, -17 if kind == "last" else -20); bank[kind].append((rpm, z))
        step = abs(z[0] - z[-1]) / np.percentile(np.abs(np.diff(z)), 99.9); rows.append([name + ".wav", kind, round(rpm), round(len(z) / SR, 3), f"{t0}-{t1}", round(db(rms(z)), 1), round(db(np.abs(z).max()), 1), round(c, 2), round(float(step), 2)])
for k in bank: bank[k].sort(key=lambda a: a[0])

# ---------------------------------------------------------------- Effekte
def loudest(x, sec, guard=0.):
    n = int(sec * SR); e = np.convolve(x ** 2, np.ones(n), "valid"); g = int(guard * SR); return x[g + int(e[g:].argmax()):][:n]


FX = {}
FX["tyre_squeal_loop"] = save("tyre_squeal_loop", seamless(loudest(band(load("fs_71737.mp3"), 250, None), 2.2), int(.3 * SR)), -18)
FX["tyre_squeal_loop_b"] = save("tyre_squeal_loop_b", seamless(loudest(band(load("fs_71738.mp3"), 250, None), 2.2), int(.3 * SR)), -18)
def oneshot(x, sec): i = int(np.argmax(np.abs(x) > .1 * np.abs(x).max())); y = x[max(0, i - 200):][:int(sec * SR)].copy(); m = min(len(y) // 3, int(.25 * SR)); y[-m:] *= np.linspace(1, 0, m); y[:96] *= np.linspace(0, 1, 96); return y
thud = lambda n, f: np.sin(2 * np.pi * np.cumsum(f * np.exp(-np.arange(n) / SR * 9) + 34) / SR) * np.exp(-np.arange(n) / SR * 11)
a = oneshot(load("fs_332058.mp3"), .9); a /= np.abs(a).max(); FX["impact_light"] = save("impact_light", a)
b = oneshot(load("fs_726486.mp3"), 1.6); b /= np.abs(b).max(); m = max(len(a), len(b)); FX["impact_heavy"] = save("impact_heavy", np.pad(b, (0, m - len(b))) * .8 + np.pad(a, (0, m - len(a))) * .7 + thud(m, 90) * .8)
n = 4 * SR; w = noise(n, 120, 1500) + .5 * noise(n, 1500, 7000); FX["wind_loop"] = save("wind_loop", seamless(w, SR // 2), -20)
# Kerb: 24 Rippen je Sekunde, bei schnellerer Fahrt höher stimmen
n = int(1.5 * SR); k = np.zeros(n); hit = int(.035 * SR); e = np.exp(-np.arange(hit) / SR * 130)
for i in range(36): p = int(i * SR / 24); s = (noise(hit, 60, 900) * .9 + np.sin(2 * np.pi * 78 * np.arange(hit) / SR)) * e * rng.uniform(.8, 1.1); q = (p + np.arange(hit)) % n; k[q] += s
FX["kerb_loop"] = save("kerb_loop", k, -18)
n = int(.16 * SR); FX["crackle"] = save("crackle", noise(n, 180, 5000) * np.exp(-np.arange(n) / SR * 55) + .8 * thud(n, 160))
# Echte F1-V8 (2012) an der Strecke, mit Publikum im Hintergrund: Vorbeifahrten für Gegner und Fernsehkamera
f1 = band(load("fs_150337.mp3"), 90, None); e = np.convolve(f1 ** 2, np.ones(SR // 5) / (SR // 5), "same"); used = []
while len(used) < 3:
    p = int(e[3 * SR:-3 * SR].argmax()) + 3 * SR; e[max(0, p - 6 * SR):p + 6 * SR] = 0; used.append(p); y = f1[p - 2 * SR:p + int(2.5 * SR)].copy(); f = SR // 2; y[:f] *= np.linspace(0, 1, f) ** 2; y[-f:] *= np.linspace(1, 0, f) ** 2; save(f"passby_f1_v8_{len(used)}", y)
with open(os.path.join(OUT, "engine_loops.csv"), "w", newline="") as fh: c = csv.writer(fh); c.writerow(["datei", "zustand", "drehzahl_1_min", "laenge_s", "quelle_s", "rms_dbfs", "spitze_dbfs", "naht_korrelation", "naht_sprung"]); c.writerows(rows)

# ---------------------------------------------------------------- Hörprobe: 30 s Fahrt, gleiche Regeln wie später im Spiel
IDLE, TOP = 4000., 9600.; G = [21, 32, 43, 54, 64, 74, 84, 95]; T = 30; n = T * SR; dt = .002; v, gear, cut = 0., 0, 0.; log = []; blips = []; pops = []
for i in range(int(T / dt)):
    s = i * dt; full = s < 1.2 or 1.8 < s < 13.2 or 16.6 < s < 23.4 or s > 26.4; brake = 13.2 < s < 15.4 or 23.4 < s < 24.9; corner = 14.6 < s < 17.4 or 24.5 < s < 26.8; launch = s < 1.8
    if launch: rpm = IDLE + (4200 * np.sin(min(s, 1.2) * 5.2) ** 2 if s < 1.2 else 2800)
    else:
        v = max(17., v + dt * ((min(12, 760 / max(v, 1)) - .0011 * v * v) * full * (cut <= 0) - (33 if brake else 0) - (1.5 if not full else 0))); rpm = max(IDLE + 1200, v / G[gear] * TOP)
        if rpm > TOP * .985 and gear < 7: gear += 1; cut = .045; pops.append(s)
        elif brake and gear > 0 and v / G[gear - 1] < .86: gear -= 1; blips.append(s); cut = .06
    cut -= dt; log.append((rpm, (0. if cut > 0 and not brake else 1.) * full, corner, v))
q = np.arange(n) / SR; L = np.array(log); at = np.arange(len(L)) * dt; rpm = np.interp(q, at, np.convolve(np.pad(L[:, 0], 10, "edge"), np.ones(21) / 21, "valid")); load_ = np.interp(q, at, np.convolve(np.pad(L[:, 1], 6, "edge"), np.ones(13) / 13, "valid")); turn = np.interp(q, at, np.convolve(L[:, 2], np.ones(150) / 150, "same")); speed = np.interp(q, at, L[:, 3])
cycles = np.cumsum(rpm / 120 / SR); mix = np.zeros(n)
for kind, gain in (("last", np.sqrt(load_)), ("schub", np.sqrt(1 - load_) * .75)):
    B = bank[kind]; lr = np.log([b[0] for b in B]); pos = np.interp(np.log(rpm), lr, np.arange(len(B)))
    for j, (r0, z) in enumerate(B): # alle Loops laufen im selben Arbeitstakt mit
        g = np.cos(np.clip(np.abs(pos - j), 0, 1) * np.pi / 2); p = cycles * (120 / r0 * SR) % len(z); i0 = p.astype(int); mix += gain * g * (z[i0] * (1 - p + i0) + z[(i0 + 1) % len(z)] * (p - i0))
mix *= .72 + .5 * (rpm - IDLE) / (TOP - IDLE)
def put(z, s, g):
    i = int(s * SR); z = z[:n - i]; mix[i:i + len(z)] += z * g
def lay(z, rate, g): p = np.cumsum(np.broadcast_to(rate, n)) % len(z); i0 = p.astype(int); return (z[i0] * (1 - p + i0) + z[(i0 + 1) % len(z)] * (p - i0)) * g
mix += lay(FX["wind_loop"], .7 + speed / 110, (speed / 95) ** 1.6 * .5) + lay(FX["tyre_squeal_loop"], 1., np.clip(turn - .3, 0, 1) * .35) + lay(FX["kerb_loop"], speed / 25, ((q > 16.9) & (q < 17.7)) * .5)
for s in pops: put(FX["crackle"], s + .02, .35)
for s in np.r_[blips, 13.4 + np.cumsum(rng.uniform(.05, .3, 9))]: put(FX["crackle"], s + .03, .25)
mix = band(mix, 40, 15000); mix *= 10 ** (-15 / 20) / rms(mix); mix = np.tanh(mix * 1.1) * .84; f = SR // 2; mix[-f:] *= np.linspace(1, 0, f)
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-b:a", "192k", "-metadata", "title=Velosity Motorprobe", os.path.join(ROOT, "docs/audio/motor-probe.mp3")], input=mix.astype("<f4").tobytes(), check=True)

# ---------------------------------------------------------------- Selbsttest
for x_ in rows: print(*x_)
assert all(q_[8] < 1.5 for q_ in rows), "Klick an einer Loopnaht"
assert all(np.abs(z).max() < .95 for z in FX.values()) and np.abs(mix).max() < .95, "Übersteuert"
gap = max(b[i + 1][0] / b[i][0] for b in bank.values() for i in range(len(b) - 1)); hi = TOP / bank["last"][-1][0]; lo = IDLE / bank["last"][0][0]
print(f"PROBE Spitze {db(np.abs(mix).max()):.1f} dBFS, RMS {db(rms(mix)):.1f} dBFS, größter Loopabstand {gap:.2f}, Stimmung {lo:.2f} bis {hi:.2f}"); assert .7 <= lo and hi <= 1.5; print("AUDIO OK")
