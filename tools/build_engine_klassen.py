"""Motorloops und Zusatztöne für GT3 (V8) und Formel 2 (Turbo-V6) aus echten, frei lizenzierten Aufnahmen. Aufruf: python3 tools/build_engine_klassen.py [ZIEL FÜR HÖRPROBEN] (braucht numpy, ffmpeg)
GT3: Auspuff eines Ferrari-V8 (Freesound 370278, CC0), dazu die Höhen aus dem Motorraum eines F355 (43484, CC BY 3.0). F2: Turbo-Sechszylinder auf dem Prüfstand (496171, CC0).
Je Loop: Drehzahl verfolgen, Abschnitt auf feste Drehzahl ziehen, Arbeitsspiele in wechselnder Reihenfolge aneinanderblenden (kein Leiern), an den Klang der Reihe angleichen, Lautheit wie engine_b.
Schreibt assets/audio/{gt3,f2}_{last,schub}_<Drehzahl>.wav und assets/audio/x_*.wav; mit Ziel dazu gt3.mp3, gt3_gurke.mp3, f2.mp3. Quellen und Lizenzen: CREDITS.md."""
import glob, os, re, subprocess, sys, wave
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); RAW = os.path.join(ROOT, ".tools/audio"); OUT = os.path.join(ROOT, "assets/audio"); SR = 48000
SRC = {"43484": 462458, "370278": 6820745, "496171": 1784475, "399159": 1185437, "457733": 1900571, "520773": 2313592, "421154": 5820033, "852144": 13090201, "801435": 17244242, "344460": 2435274, "797982": 12873269}
rng = np.random.default_rng(8)
rms = lambda x: float(np.sqrt(np.mean(np.square(x)))) + 1e-12


def ff(args, inp=None): return subprocess.run(["ffmpeg", "-v", "error", *args], input=inp, capture_output=True, check=True).stdout


def read(i, sr=SR):
    os.makedirs(RAW, exist_ok=True); p = os.path.join(RAW, f"fs_{i}.mp3")
    if not os.path.exists(p): subprocess.run(["curl", "-sfL", "-A", "VelosityBuild/1.0", "-o", p, f"https://cdn.freesound.org/previews/{int(i) // 1000}/{i}_{SRC[i]}-hq.mp3"], check=True)
    return np.frombuffer(ff(["-i", p, "-ac", "1", "-ar", str(sr), "-f", "f32le", "-"]), "<f4").astype(float)


def filt(x, gain, ring=False):
    """Filter im Spektrum. ring: kreisförmig, deshalb bleiben Loops nahtlos."""
    n = len(x) + (0 if ring else SR // 5); return np.fft.irfft(np.fft.rfft(x, n) * gain(np.fft.rfftfreq(n, 1 / SR)), n)[:len(x)]


def eq(x, pts, ring=True): return filt(x, lambda f: 10 ** (np.interp(np.log2(np.maximum(f, 10)), np.log2([p[0] for p in pts]), [p[1] for p in pts]) / 20), ring)
def band(x, lo, hi, ring=False): return filt(x, lambda f: (1 / np.sqrt(1 + (lo / np.maximum(f, 1)) ** 6) if lo else 1) * (1 / np.sqrt(1 + (f / hi) ** 6) if hi else 1), ring)


def drive(x, amt):
    """Leichte Sättigung mit vierfacher Abtastrate, kreisförmig."""
    n = len(x); u = np.fft.irfft(np.fft.rfft(x), 4 * n) * 4; u = np.tanh(u * amt + .15) - np.tanh(.15); return np.fft.irfft(np.fft.rfft(u)[:n // 2 + 1] / 4, n) / amt


def save(name, x, peak=.89, sr=SR):
    m = np.abs(x).max()
    if m > peak: x = x * peak / m
    y = x
    if sr != SR: n = int(len(x) * sr / SR); y = np.clip(np.fft.irfft(np.fft.rfft(x)[:n // 2 + 1], n) * n / len(x), -.99, .99) # kreisförmig: Loops bleiben zu
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((y * 32767).round().astype("<i2").tobytes())
    return x


def lufs(x):
    x = np.tile(x, int(np.ceil(4 * SR / len(x)))) if len(x) < 4 * SR else x
    s = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-af", "ebur128", "-f", "null", "-"], input=x.astype("<f4").tobytes(), capture_output=True).stderr.decode("utf8", "replace")
    return float(s.rsplit("I:", 1)[1].split("LUFS")[0])


# ---------------------------------------------------------------- Drehzahl
def track(x8, lines, lo, hi, hop=80):
    """Hauptlinie über die Zeit bei 8 kHz: Pfad mit der stärksten Liniensumme im Spektrogramm."""
    N, Z, fs = 1024, 8192, 8000; x8 = np.pad(x8, N // 2); n = (len(x8) - N) // hop
    S = np.log(np.abs(np.fft.rfft(np.stack([x8[i * hop:i * hop + N] for i in range(n)]) * np.hanning(N), Z)) + 1e-4); S -= np.stack([np.convolve(s, np.ones(161) / 161, "same") for s in S])
    F = np.geomspace(lo, hi, 420); C = np.zeros((n, len(F))); idx = np.arange(len(F))
    for k, g in lines: b = F * k * Z / fs; i = b.astype(int); C += g * (S[:, i] * (1 - b + i) + S[:, i + 1] * (b - i))
    P = np.zeros((n, len(F)), int); A = C[0]
    for t in range(1, n):
        c = np.stack([np.where((idx - j >= 0) & (idx - j < len(F)), A[np.clip(idx - j, 0, len(F) - 1)] - .05 * j * j, -1e9) for j in range(-7, 8)]); a = c.argmax(0); P[t] = idx - (a - 7); A = c.max(0) + C[t]
    p = [int(A.argmax())]
    for t in range(n - 1, 0, -1): p.append(P[t][p[-1]])
    w = np.hanning(13)[1:-1]; return np.arange(n) * hop / fs, np.convolve(np.pad(F[np.array(p[::-1])], 5, "edge"), w / w.sum(), "valid")


def phase(x, t, f):
    """Genaue Phase der Hauptlinie: Spur grob, dann Restphase aus der Aufnahme selbst."""
    ph = np.cumsum(np.interp(np.arange(len(x)) / SR, t, f)) / SR; z = x * np.exp(-2j * np.pi * ph); k = np.hanning(int(.03 * SR)); k /= k.sum(); m = len(z) + len(k)
    d = np.fft.ifft(np.fft.fft(z, m) * np.fft.fft(k, m))[len(k) // 2:][:len(z)]; return ph + np.unwrap(np.angle(d)) / 2 / np.pi


CACHE = {}
def rec(i, order, lines, lo, hi, a, b, clean=False):
    """Abschnitt einer Aufnahme mit genauer Motorphase in Umdrehungen."""
    if (i, a, b) not in CACHE:
        x = read(i)[int(a * SR):int(b * SR)]; x8 = read(i, 8000)[int(a * 8000):int(b * 8000)]; t, f = track(x8, lines, lo, hi); ph = phase(band(x, 40, None), t, f) / order
        CACHE[i, a, b] = (detone(x) if clean else x, ph)
    return CACHE[i, a, b]


def detone(x, lo=2600, N=2048):
    """Pfeifton des Turboladers aus der Aufnahme nehmen: einzelne Spitzen über lo auf ihre Umgebung drücken. Der Pfiff läuft im Spiel getrennt."""
    H = N // 4; w = np.hanning(N + 1)[:-1]; y = np.pad(x, N); k = np.arange(0, len(y) - N, H); S = np.fft.rfft(np.stack([y[i:i + N] for i in k]) * w); M = np.abs(S); a = int(lo * N / SR)
    P = np.pad(M, ((0, 0), (20, 20)), "edge"); med = np.median(np.lib.stride_tricks.sliding_window_view(P, 41, 1), 2); g = np.minimum(1, 1.6 * med / (M + 1e-9)); g[:, :a] = 1
    z = np.zeros(len(y))
    for i, fr in zip(k, np.fft.irfft(S * g, N)): z[i:i + N] += fr * w / 1.5
    return z[N:N + len(x)]


def cycles(seg, t0, t1, rpm=None):
    """Abschnitt mit fester Drehzahl: Zeile = Arbeitsspiel (2 Umdrehungen) mit einem Arbeitsspiel Nachlauf."""
    x, ph = seg[0]; a0 = seg[1]; i0, i1 = int((t0 - a0) * SR), int((t1 - a0) * SR); p = np.maximum.accumulate(ph[i0:i1]); own = (p[-1] - p[0]) / ((i1 - i0) / SR) * 60; rpm = rpm or own
    y = x[i0:i1]; e = np.sqrt(np.convolve(y * y, np.hanning(7201) / np.hanning(7201).sum(), "same")) + 1e-6; y = y / e
    L = 120 / rpm * SR; k = np.arange(np.ceil(p[0]), p[-1] - 4, 1); at = (np.arange(int(2 * L) + 2)[None] / L * 2 + k[:, None]); return np.interp(np.interp(at, p, np.arange(len(p))), np.arange(len(y)), y), rpm, own


def weave(C, rpm, sec):
    """Loop aus Arbeitsspielen: kurze Stücke laufen am Original entlang und springen dann, immer an gleicher Stelle im Takt. Schließt ohne Naht.
    Zeilen beginnen bei jeder Umdrehung; gesprungen wird nur auf Zeilen, deren Zündfolge passt."""
    L = 120 / rpm * SR; n = max(6, int(round(sec * SR / L))); N = int(round(n * L)); U = C[:, :int(L)]; U = (U - U.mean(1, keepdims=True)); U /= np.linalg.norm(U, axis=1, keepdims=True); G = U @ U.T; m = len(C)
    best = None
    for _ in range(60):
        j = int(rng.integers(m)); seq = [j]
        while len(seq) < n:
            if j + 2 < m and rng.random() < .62: j += 2 # weiter wie aufgenommen
            else: w = np.where((np.abs(np.arange(m) - j) > 1), np.maximum(G[seq[-1]], 0) ** 4, 0) + 1e-9; j = int(rng.choice(m, p=w / w.sum()))
            seq.append(j)
        s = sum(G[seq[i - 1], seq[i]] for i in range(n)) + .5 * len(set(seq)) * min(1, n / m)
        if best is None or s > best[0]: best = (s, seq)
    z = np.zeros(N); f = int(.35 * L); up = np.sin(np.linspace(0, np.pi / 2, f)) ** 2; seq = best[1]
    for i, j in enumerate(seq):
        c = C[j][:int(L) + f].copy(); c[:f] *= up; c[-f:] *= up[::-1]; a = int(round(i * L)); z[(a + np.arange(len(c))) % N] += c
    return z


def color(x, ring=True):
    """Grober Klang in Halboktaven, für das Angleichen der Loops einer Reihe."""
    X = np.abs(np.fft.rfft(x)) ** 2; f = np.fft.rfftfreq(len(x), 1 / SR); c = np.geomspace(70, 16000, 17); return c, np.array([np.sqrt(X[(f > q / 1.3) & (f < q * 1.3)].mean()) for q in c]) / rms(x) / len(x)


L8 = [(1, 1), (2, 1), (3, .7)]; L6 = [(1, 1), (2, 1), (3, .7), (.5, .4)]
FERRARI = lambda a, b: (rec("370278", 2, L8, 100, 340, a, b), a)
F355 = lambda a, b: (rec("43484", 2, L8, 130, 330, a, b), a)
SUPRA = lambda a, b: (rec("496171", 3, L6, 110, 450, a, b, True), a)
#            Abschnitte: Quelle, Fenster für die Spur, von, bis
CARS = {
    "gt3": dict(limit=8000,
        last=[(FERRARI, 8.5, 11, 9.15, 9.95), (FERRARI, 23.2, 26.5, 23.7, 25.4), (FERRARI, 47, 48.6, 47.2, 48.4), (FERRARI, 12.3, 13.95, 12.5, 13.6), (FERRARI, 144.05, 145.35, 144.2, 145.2), (FERRARI, 30.4, 31.4, 30.5, 31.3)],
        schub=[(F355, 10.6, 15.0, 13.5, 14.75), (FERRARI, 19.6, 21.8, 20.1, 21.6), (FERRARI, 147.6, 150.1, 148.9, 150.0), (FERRARI, 147.6, 150.1, 147.7, 148.8)],
        top=dict(last=[(F355, .3, 7.15, .5, 2.6), (F355, .3, 7.15, 1.2, 3.4), (F355, .3, 7.15, 3.6, 5.1), (F355, .3, 7.15, 4.6, 6.6), (F355, .3, 7.15, 5.2, 7.0), (F355, .3, 7.15, 5.2, 7.0)], schub=[(F355, 10.6, 15.0, 13.2, 14.7), (F355, 10.6, 15.0, 12.6, 14.2), (F355, 10.6, 15.0, 11.4, 13.2), (F355, 10.6, 15.0, 10.8, 12.4)]), mix=(.5, .45),
        tone=dict(last=[(35, -12), (55, 2), (110, 5), (220, 3.5), (420, -.5), (800, .5), (1800, 3), (3500, 3.5), (6500, 1), (12000, -5)], schub=[(35, -12), (55, 2), (110, 5), (220, 3), (420, 0), (1800, 3), (4000, 3), (12000, -5)]), amt=(1.7, 1.2), sub=(.34, .22), orders=[(.5, .35), (1, .8), (1.5, .4), (2, 1)]),
    "f2": dict(limit=8750,
        last=[(SUPRA, 11, 26.2, 16.6, 18.2), (SUPRA, 11, 26.2, 20.4, 21.15), (SUPRA, 11, 26.2, 21.4, 22.05), (SUPRA, 11, 26.2, 22.1, 22.75), (SUPRA, 11, 26.2, 22.95, 23.55), (SUPRA, 11, 26.2, 23.9, 24.55), (SUPRA, 11, 26.2, 24.7, 25.55)],
        schub=[(SUPRA, 25.7, 28.3, 27.0, 27.6), (SUPRA, 25.7, 28.3, 26.45, 26.95), (SUPRA, 25.7, 28.3, 25.95, 26.35)],
        top=None, mix=(0, 0),
        tone=dict(last=[(35, -14), (60, 0), (130, 3), (300, 4.5), (430, 3.5), (700, -1.5), (1500, 1.5), (3000, 2.5), (6000, 0), (12000, -6)], schub=[(35, -14), (60, 0), (130, 3), (300, 1), (1500, 0), (4000, -2), (12000, -8)]), amt=(1.4, .8), sub=(.16, .14), orders=[(1.5, 1), (3, .6)]),
}


def ref_level():
    """Lautheit von engine_b je Zustand: danach richten sich die anderen Klassen."""
    r = {}
    for kind in ("last", "schub"): r[kind] = float(np.mean([lufs(np.frombuffer(wave.open(p).readframes(-1), "<i2") / 32768) for p in sorted(glob.glob(os.path.join(OUT, f"engine_b_{kind}_*.wav")))]))
    return r


def bank(name, ref):
    c = CARS[name]; out = {}
    for kid, kind in enumerate(("last", "schub")):
        raw = []
        for n, (src, a, b, t0, t1) in enumerate(c[kind]):
            C, rpm, own = cycles(src(a, b), t0, t1); z = band(weave(C, rpm, 1.1), 45, None, True); z /= rms(z)
            if c["top"] and c["top"][kind]: # Höhen aus dem Motorraum, auf dieselbe Drehzahl gezogen, im selben Takt
                s2, a2, b2, u0, u1 = c["top"][kind][n]; D, _, own2 = cycles(s2(a2, b2), u0, u1, rpm); y = band(weave(D, rpm, 1.1), 900, None, True); y = y[:len(z)] if len(y) >= len(z) else np.resize(y, len(z)); z = z + y / rms(y) * c["mix"][kid]
            raw.append((rpm, z / rms(z)))
        raw.sort(key=lambda r: r[0]); cs = [color(z) for _, z in raw]; fr = cs[0][0]; mean = np.exp(np.mean(np.log([s[1] for s in cs]), 0)); L = []
        for (rpm, z), (_, s) in zip(raw, cs):
            g = np.clip(mean / s, .3, 3.2); z = filt(z, lambda q: np.interp(np.log(np.maximum(q, 1)), np.log(fr), g), True); z /= rms(z); y = drive(z, c["amt"][kid]); z = .6 * y / rms(y) + .45 * z
            n = len(z); cyc = round(n / SR * rpm / 120); ph = 2 * np.pi * cyc * np.arange(n) / n # Tiefbass auf den Motorordnungen wie bei engine_b, unter der Aufnahme
            low = sum(g * np.sin(2 * o * ph + .7 * o) for o, g in c["orders"]); z = z / rms(z) + c["sub"][kid] * low / rms(low) * (1 + .2 * np.sin(ph)); z = eq(z, c["tone"][kind]); z /= rms(z)
            z *= 10 ** ((ref[kind] - lufs(z * .1) - 20) / 20); pk = np.abs(z).max()
            if pk > .89: q = .89; z = np.where(np.abs(z) > .6, np.sign(z) * (.6 + .29 * np.tanh((np.abs(z) - .6) / .29)), z)
            r = int(round(rpm / 10) * 10); L.append((r, save(f"{name}_{kind}_{r:05d}", z)))
        out[kind] = L
    return out


# ---------------------------------------------------------------- Zusatztöne
def seamless(x, f): n = len(x) - f; u = np.linspace(0, np.pi / 2, f); z = x[:n].copy(); z[:f] = x[:f] * np.sin(u) + x[n:] * np.cos(u); return z
def ends(x, a=.003, b=.08): x = x.copy(); i, j = int(a * SR), int(b * SR); x[:i] *= np.linspace(0, 1, i); x[-j:] *= np.linspace(1, 0, j) ** 1.5; return x
def level(x, db): return x * 10 ** (db / 20) / rms(x)
def noise(sec): return rng.standard_normal(int(sec * SR))
def cut(i, a, b): return read(i)[int(a * SR):int(b * SR)]


def ring(n, parts):
    """Töne mit ganzer Zahl Schwingungen in n Werten, mit leichtem Schwanken: nahtlos."""
    t = np.arange(n) / n; w = sum(a * np.sin(2 * np.pi * k * t + p) for k, a, p in ((1, .5, 0.), (3, .3, 1.), (7, .2, 2.))); return sum(g * (1 + .12 * w) * np.sin(2 * np.pi * round(f * n / SR) * t + .25 * w * f / parts[0][0] + 1.3 * i) for i, (f, g) in enumerate(parts))


def extras():
    X = {}
    # Fehlzündung: kräftigster Schlag aus dem Auspuff eines R8, darunter ein kurzer Druckstoß
    x = band(cut("457733", 60, 92), 50, None); hp = band(x, 1500, None); e = np.convolve(hp * hp, np.ones(500) / 500, "same"); hits = []
    for _ in range(3): c = int(e.argmax()); hits.append(c); e[max(0, c - SR // 2):c + SR // 2] = 0
    for k, c in enumerate(hits[:2]):
        y = x[max(0, c - 500):c + int(.42 * SR)].copy(); t = np.arange(len(y)) / SR; y = y / np.abs(y).max() * np.exp(-np.maximum(t - .02, 0) * 9); f = 78 + 90 * np.exp(-t * 40); y += .75 * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 17) * np.minimum(t / .008, 1)
        X[f"x_knall_{k + 1}"] = ends(np.tanh(y * 2.4) * .88, .002, .15)
    # Gerade verzahntes Getriebe: Zahneingriff mit Obertönen und Seitenbändern (selbst erzeugt), Tonhöhe folgt dem Tempo
    n = int(1.5 * SR); y = ring(n, [(820, 1), (1640, .62), (2460, .4), (3280, .16), (786, .22), (854, .22), (1606, .14), (1674, .14), (410, .25)]); X["x_getriebe"] = level(y / rms(y) + .22 * level(band(noise(1.5), 700, 2600, True), 0), -20)
    # Klappern im Innenraum: zwei Aufnahmen loser Metallteile, dazu hohles Verkleidungsteil
    a = level(cut("421154", 2, 4.3), 0); b = cut("852144", 3, 20); e = np.convolve(b * b, np.ones(SR // 2), "valid"); i = int(np.convolve(b * b, np.ones(int(2.3 * SR)), "valid")[::4800].argmax()) * 4800; b = level(b[i:i + int(2.3 * SR)], 0)
    m = min(len(a), len(b)); y = .7 * a[:m] + .5 * b[:m]; h = np.convolve(np.abs(y), np.ones(900) / 900, "same"); y = y + 1.1 * level(band(rng.standard_normal(m) * h ** 1.5, 170, 520), 0); y = np.tanh(level(band(y, 140, 7500), -14) * 1.6); X["x_klappern"] = level(seamless(y, int(.3 * SR)), -20)
    # Turbopfiff: Plateau der Prüfstandaufnahme, nur das Band um den Ton
    y = cut("496171", 24.15, 25.45); S = np.abs(np.fft.rfft(y * np.hanning(len(y)))); f = np.fft.rfftfreq(len(y), 1 / SR); m = (f > 7000) & (f < 13000); f0 = float(f[m][S[m].argmax()]); y = filt(y, lambda q: np.exp(-((q - f0) / 420) ** 2) + .1 * np.exp(-((q - f0) / 2500) ** 2)); y = y / (np.sqrt(np.convolve(y * y, np.ones(4801) / 4801, "same")) + 1e-9); y = y[2400:-2400]
    ratio = .5; k = np.arange(0, len(y) - 1, ratio); y = np.interp(k, np.arange(len(y)), y); X["x_turbo"] = level(seamless(y, int(.35 * SR)), -20); print(f"  Turbopfiff {f0:.0f} Hz, abgelegt bei {f0 * ratio:.0f} Hz")
    # Abblasventil: Druckluft einer Busbremse, mit Flattern
    y = band(cut("801435", 1.6, 2.29), 700, None); t = np.arange(len(y)) / SR; X["x_abblasen"] = ends(level(y, -12) * np.exp(-t * 5) * (1 + .5 * np.sin(2 * np.pi * (30 * t - 8 * t * t)) * np.exp(-t * 3)) * np.minimum(t / .012, 1), .003, .2)
    # Anlasser: Ford GT springt sofort an; der kranke GT3 dreht lange, zündet dreimal fehl, fängt sich und stirbt fast
    y = band(cut("399159", 2.75, 8.4), 35, None); g = np.where(np.arange(len(y)) < 2.27 * SR, 6., 1.); g = np.convolve(np.pad(g, 600, "edge"), np.ones(1201) / 1201, "valid"); X["x_anlasser_gut"] = ends(np.tanh(y * g / np.percentile(np.abs(y * g), 99.7) * 1.1) * .8, .01, .7)
    s = level(band(cut("520773", .5, 8.2), 60, None), -17); t = np.arange(len(s)) / SR; s *= np.interp(t, [0, 3, 4.6, 5.0, 7.7], [1, .95, .7, .85, .8]); n = int(9.2 * SR); y = np.zeros(n); y[:len(s)] += ends(s, .005, .1); k = X["x_knall_1"]
    for at, g in ((1.9, .3), (3.35, .55), (4.75, .4), (6.05, .8), (6.9, .5), (8.05, .6)): i = int(at * SR); z = k[:n - i]; y[i:i + len(z)] += z * g
    r = band(cut("399159", 6.0, 7.5), 35, None); r = level(np.r_[r, r[::-1][:0]], -11); i = int(7.55 * SR); m = min(len(r), n - i); u = np.arange(m) / SR; stut = np.interp(u, np.arange(0, 2, .09), np.clip(rng.uniform(.15, 1.15, 23), 0, 1)); y[i:i + m] += r[:m] * stut * np.minimum(u / .15, 1); X["x_anlasser_schlecht"] = ends(np.tanh(y * 1.15) * .85, .005, .5)
    # Regen aufs Dach (im Auto aufgenommen), Wischer: ein Zug
    X["x_regen"] = level(seamless(eq(band(cut("344460", 3, 7.5), 90, None), [(80, 0), (500, 0), (2500, 5), (8000, 6), (14000, 0)], False), SR // 2), -20)
    y = band(cut("797982", 1.33, 1.95), 45, 9000); X["x_wischer"] = ends(eq(y, [(40, -8), (150, -3), (800, 3), (4000, 7)], False) / 1, .04, .15)
    for k, v in X.items(): X[k] = save(k, v / np.abs(v).max() * .85 if np.abs(v).max() > .85 or k in ("x_wischer", "x_abblasen") else v, sr=SR if k.startswith(("x_knall", "x_abblasen")) else 32000)
    return X


# ---------------------------------------------------------------- Hörprobe: gleiche Regeln wie scripts/car_sound.gd
def wav(name): return np.frombuffer(wave.open(os.path.join(OUT, name + ".wav")).readframes(-1), "<i2") / 32768


def probe(name, B, X, path, krank=0., T=25):
    gears, idle, lim, acc, drag, trac = {"gt3": ([25, 34.5, 44.5, 56, 68, 82], 2500., 8000., 293, .00059, 8.5), "f2": ([25, 36, 47.5, 60, 74, 90], 3500., 8750., 573, .0008, 10.5)}[name]
    dt = .001; n = T * SR; q = np.arange(n) / SR; v, g, cut_, bounce, rpm, gas_, kick = 0., 0, 0., 0., idle, 0., 0.; log = []; ev = []; r = np.random.default_rng(3)
    for i in range(int(T / dt)):
        s = i * dt; still = s < 2.2; gas = (.4 < s < .8 or 1.2 < s < 1.7) if still else s < 13 or 16.6 < s < 24.2; brk = 13.2 < s < 16.3
        if still: rpm += ((.88 * lim if gas else idle) - rpm) * dt * (7 if gas else 4)
        else:
            pull = gas and cut_ <= 0 and bounce <= 0 and kick <= 0; v = max(14., v + dt * ((min(trac, acc / max(v, 1)) * (1 - .25 * krank) - drag * v * v) * pull - (22 if brk else 0) - (1.2 if not gas else 0))); rpm += (max(idle * 1.2, v / gears[g] * lim) - rpm) * min(1, dt * 45)
            if rpm > lim * .993 and g < 5 and gas and cut_ <= 0: g += 1; cut_ = .07; ev.append((s, "hoch"))
            elif brk and g > 1 and v / gears[g - 1] < .9 and cut_ <= 0: g -= 1; cut_ = .1; ev.append((s, "runter"))
        if krank and gas and kick <= 0 and r.random() < dt * 1.5: kick = r.uniform(.04, .16); ev.append((s, "fehl"))
        cut_ -= dt; bounce -= dt; kick -= dt; on = float(gas and cut_ <= 0 and kick <= 0) or .75 * (brk and cut_ > 0); gas_ += np.clip(on - gas_, -30 * dt, 18 * dt); log.append((rpm, gas_, v, float(gas)))
    Lg = np.array(log); at = np.arange(len(Lg)) * dt; rpm, load, spd, gas = (np.interp(q, at, Lg[:, i]) for i in range(4)); loud = .8 * (.75 + .45 * (rpm - idle) / (lim - idle)); y = np.zeros(n)
    if krank: w = np.interp(q, np.arange(0, T + .06, .045), np.random.default_rng(4).uniform(1 - .5 * krank, 1, int(T / .045) + 3)[:len(np.arange(0, T + .06, .045))]); rpm = rpm * (1 - .03 * krank * (1 - w)); loud = loud * w
    def lay(z, rate): p = np.cumsum(np.broadcast_to(rate, n)) % len(z); i = p.astype(int); return z[i] * (1 - p + i) + z[(i + 1) % len(z)] * (p - i)
    for kind, side in (("last", np.sqrt(load)), ("schub", np.sqrt(1 - load))):
        R = np.log([b[0] for b in B[kind]]); pos = np.interp(np.log(rpm), R, np.arange(len(R)))
        for j, (r0, z) in enumerate(B[kind]): y += lay(z, rpm / r0) * side * loud * np.cos(np.clip(np.abs(pos - j), 0, 1) * np.pi / 2)
    def put(z, s, g): i = int(s * SR); m = min(len(z), n - i); y[i:i + m] += z[:m] * g
    f = spd / 95; wind, crack = wav("wind_loop"), wav("crackle"); y += band(lay(wind, .7 + spd / 100), None, 1500 if name == "gt3" else None) * f ** 1.7 * .72
    if name == "gt3": y += lay(X["x_getriebe"], .35 + spd / 42) * np.clip(spd / 25, 0, 1) * (.2 + .22 * load) * .8; y += lay(X["x_klappern"], .85 + spd / 300) * krank * (.25 + .5 * np.clip(spd / 60, 0, 1))
    else:
        boost = np.zeros(n); b = 0.; step = 480
        for i in range(0, n, step): want = gas[i] * np.clip((rpm[i] / lim - .3) / .5, 0, 1); b += (want - b) * (.045 if want > b else .12); boost[i:i + step] = b
        y += lay(X["x_turbo"], .55 + .75 * boost) * boost ** 1.5 * .16
    for s, k in ev:
        if k == "fehl": put(X["x_knall_%d" % (1 + int(s * 10) % 2)], s, .55)
        elif k == "hoch": put(crack, s + .02, .22); (name == "f2") and put(X["x_abblasen"], s, .3)
        else: put(crack, s + .02, .3)
    for s in np.r_[13.05 + np.cumsum(r.exponential(.17, 12))]: s < 16.2 and put(crack, s, r.uniform(.06, .22))
    st = []
    for ds in ((.0113, .0291, .0537), (.0149, .0247, .0613)):
        z = y.copy()
        for g, d in zip((.16, .10, .06), ds): m = int(d * SR); z[m:] += g * y[:-m]
        st.append(z)
    y = np.stack(st, 1); y *= 10 ** ((-15.6 - lufs(y[:, 0] * .1) - 20) / 20); y = np.where(np.abs(y) > .7, np.sign(y) * (.7 + .22 * np.tanh((np.abs(y) - .7) / .22)), y); f = SR // 2; y[-f:] *= np.linspace(1, 0, f)[:, None]
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-b:a", "224k", path], input=y.astype("<f4").tobytes(), check=True); return y


# ---------------------------------------------------------------- Messung
def measure(name, kind, r, z):
    """Naht, Drehzahl aus dem Spektrum, Pegel, Klangschwerpunkt, Anteil unter 250 Hz und über 2 kHz in dB."""
    seam = abs(z[0] - z[-1]) / np.percentile(np.abs(np.diff(z)), 99.9); X = np.abs(np.fft.rfft(z * 1.)) ** 2; f = np.fft.rfftfreq(len(z), 1 / SR); cyc = len(z) / SR * r / 120; part = lambda a, b: 10 * np.log10(X[(f >= a) & (f < b)].sum() / X.sum())
    n = round(cyc); off = 100 * (n / cyc - 1); comb = X[1:int(40 * n)]; k = np.arange(1, len(comb) + 1); share = comb[k % n == 0].sum() / comb.sum()
    seg = np.array([rms(s) for s in np.array_split(z, 12)]); o = np.arange(1, 25); p = [X[int(q * n) - 1:int(q * n) + 2].sum() for q in o]; top = "/".join(f"{o[i] * .5:g}" for i in np.argsort(p)[::-1][:4]); print(f"  {name:6} {kind:5} {r:5}  {len(z) / SR:.2f}s  Naht {seam:.2f}  Drehzahl {off:+.2f} %  auf Ordnungen {100 * share:3.0f} %, stärkste {top:14}  {lufs(z):6.1f} LUFS  Spitze {np.abs(z).max():.2f}  <250 {part(20, 250):5.1f}  250-2k {part(250, 2000):5.1f}  >2k {part(2000, 20000):5.1f} dB  Schwerpunkt {(f * X).sum() / X.sum():5.0f} Hz  Pumpen {20 * np.log10(seg.max() / seg.min()):.1f} dB"); return seam, off, np.abs(z).max()


if __name__ == "__main__":
    for p in glob.glob(os.path.join(OUT, "gt3_*_*.wav")) + glob.glob(os.path.join(OUT, "f2_*_*.wav")): os.remove(p)
    ref = ref_level(); banks = {k: bank(k, ref) for k in CARS}; X = extras(); bad = []
    for kind in ("last", "schub"):
        for p in sorted(glob.glob(os.path.join(OUT, f"engine_b_{kind}_*.wav"))): measure("B2", kind, int(re.search(r"_(\d+)\.wav", p)[1]), np.frombuffer(wave.open(p).readframes(-1), "<i2") / 32768)
        for k, B in banks.items():
            for r, z in B[kind]: s, o, pk = measure(k, kind, r, z); (s > 1.5 or abs(o) > .7 or pk > .9) and bad.append((k, kind, r, round(s, 2), round(o, 2)))
    for k, z in X.items(): print(f"  {k:20} {len(z) / SR:.2f}s  Spitze {np.abs(z).max():.2f}  RMS {20 * np.log10(rms(z)):.1f} dB  Naht {abs(z[0] - z[-1]) / np.percentile(np.abs(np.diff(z)), 99.9):.2f}")
    size = sum(os.path.getsize(p) for g in ("gt3_*.wav", "f2_*.wav", "x_*.wav") for p in glob.glob(os.path.join(OUT, g))); print(f"zusammen {size / 1e6:.2f} MB"); [print(k, {q: [r for r, _ in B[q]] for q in B}) for k, B in banks.items()]
    assert not bad, bad
    if len(sys.argv) > 1:
        os.makedirs(sys.argv[1], exist_ok=True); D = sys.argv[1]
        probe("gt3", banks["gt3"], X, D + "/gt3.mp3"); probe("gt3", banks["gt3"], X, D + "/gt3_gurke.mp3", 1.); probe("f2", banks["f2"], X, D + "/f2.mp3")
