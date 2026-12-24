"""Motorsounds F, G, H aus echten Ferrari-Aufnahmen mit klaren Höhen, ohne gerechnete Töne. Aufruf: python3 tools/build_engine_f.py f|g|h (braucht numpy, ffmpeg)
F: Motorraum, Freesound 43484 (enginemusic, CC BY 3.0) aus .tools/audio/f355.mp3
G: Auspuff, Freesound 370278 (biholao, CC0) aus .tools/audio/ferrari_auspuff.mp3
H: G mit den Höhen von F, Korn für Korn in gleicher Zündphase gemischt
Schreibt assets/audio/engine_<x>.{wav,json} im Format von scripts/grain_engine.gd und docs/audio/motor-<x>.mp3.
Beides sind V8 mit flacher Kurbelwelle: stärkste Linie = Ordnung 2 (Drehzahl / 30 Hz), vier Perioden davon je Arbeitsspiel."""
import json, os, subprocess, sys, wave
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SR, HZ, PER, CYC = 44100, 30, 4, 4  # U/min je Hz der Hauptlinie, Perioden je Arbeitsspiel, Arbeitsspiele je Korn
IDLE, LIM = 4000., 9600.
KIND = ("last", "schub")
rng = np.random.default_rng(11)
# Zeiten in s der Aufnahme, je Abschnitt eigene Drehzahlspur, lines = (Vielfaches der Hauptlinie, Gewicht)
SRC = {
    "f": dict(file="f355.mp3", hp=110, lines=[(1, 1), (2, 1), (3, .7), (4, 1)], lo=150, hi=300,
              last=[(2.0, 7.0), (7.75, 10.4)], schub=[(10.8, 14.7)]),
    "g": dict(file="ferrari_auspuff.mp3", hp=70, lines=[(1, 1), (2, 1), (3, 1)], lo=120, hi=330,
              last=[(10.1, 10.95), (12.45, 13.8), (29.35, 30.35), (30.55, 31.3), (48.75, 50.05), (142.6, 143.7), (144.1, 145.3), (145.6, 146.9)],
              schub=[(147.6, 150.1)]),
}


def rms(x): return float(np.sqrt(np.mean(np.square(x))))


def read(path, sr=SR):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(sr), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<f4").astype(float)


def filt(x, gain):
    n = len(x) + SR // 10
    return np.fft.irfft(np.fft.rfft(x, n) * gain(np.fft.rfftfreq(n, 1 / SR)), n)[:len(x)]


def highpass(x, fc, order=3): return filt(x, lambda f: 1 / np.sqrt(1 + (fc / np.maximum(f, 1)) ** (2 * order)))


def track(x8, lines, lo, hi, hop=80):
    """Hauptlinie über die Zeit bei 8 kHz: Pfad mit der stärksten Liniensumme im Spektrogramm."""
    N, Z, fs = 1024, 8192, 8000
    x8 = np.pad(x8, N // 2); n = (len(x8) - N) // hop
    S = np.log(np.abs(np.fft.rfft(np.stack([x8[i * hop:i * hop + N] for i in range(n)]) * np.hanning(N), Z)) + 1e-4)
    S -= np.stack([np.convolve(s, np.ones(161) / 161, "same") for s in S])
    F = np.geomspace(lo, hi, 420); C = np.zeros((n, len(F))); idx = np.arange(len(F))
    for k, g in lines:
        b = F * k * Z / fs; i = b.astype(int); C += g * (S[:, i] * (1 - b + i) + S[:, i + 1] * (b - i))
    P = np.zeros((n, len(F)), int); A = C[0]
    for t in range(1, n):
        c = np.stack([np.where((idx - j >= 0) & (idx - j < len(F)), A[np.clip(idx - j, 0, len(F) - 1)] - .05 * j * j, -1e9) for j in range(-7, 8)])
        a = c.argmax(0); P[t] = idx - (a - 7); A = c.max(0) + C[t]
    p = [int(A.argmax())]
    for t in range(n - 1, 0, -1): p.append(P[t][p[-1]])
    w = np.hanning(13)[1:-1]
    return np.arange(n) * hop / fs, np.convolve(np.pad(F[np.array(p[::-1])], 5, "edge"), w / w.sum(), "valid")


def phase(x, t, f):
    """Genaue Phase der Hauptlinie: Spur grob, dann Restphase aus der Aufnahme selbst."""
    ph = np.cumsum(np.interp(np.arange(len(x)) / SR, t, f)) / SR
    z = x * np.exp(-2j * np.pi * ph); k = np.hanning(int(.022 * SR)); k /= k.sum(); m = len(z) + len(k)
    d = np.fft.ifft(np.fft.fft(z, m) * np.fft.fft(k, m))[len(k) // 2:][:len(z)]
    return ph + np.unwrap(np.angle(d)) / 2 / np.pi


def smooth_spectrum(x):
    N = 8192; y = np.pad(x, N // 2)
    a = np.mean([np.abs(np.fft.rfft(y[i:i + N] * np.hanning(N))) ** 2 for i in range(0, len(y) - N, N // 2)], 0)
    f = np.arange(len(a)) * SR / N; g = np.geomspace(60, 20000, 60)
    return g, np.array([np.sqrt(a[(f > c / 1.35) & (f < c * 1.35)].mean()) for c in g]) / rms(x)


class Bank:
    """Alle Körner einer Aufnahme, beginnend immer in derselben Zündphase."""
    def __init__(self, cfg):
        path = os.path.join(ROOT, ".tools/audio", cfg["file"]); raw = read(path); raw8 = read(path, 8000)
        self.grains = {k: [] for k in KIND}; self.env = {}
        for kind in KIND:
            segs = [(a, b, highpass(raw[int(a * SR):int(b * SR)], cfg["hp"])) for a, b in cfg[kind]]
            spec = [smooth_spectrum(x) for _, _, x in segs]; fr = spec[0][0]
            w = np.array([len(x) for _, _, x in segs], float); mean = np.exp(np.average(np.log([s[1] for s in spec]), axis=0, weights=w)); self.env[kind] = (fr, mean)
            for (a, b, x), (_, s) in zip(segs, spec):
                t, f = track(raw8[int(a * 8000):int(b * 8000)], cfg["lines"], cfg["lo"], cfg["hi"]); ph = phase(x, t, f)
                corr = np.clip(mean / s, .4, 2.5); x = filt(x, lambda q: np.interp(np.log(np.maximum(q, 1)), np.log(fr), corr)) # Abschnitte klanglich angleichen
                k = int(np.ceil(ph[0])) + PER
                while k + (CYC + 2) * PER < ph[-1]:
                    s0, s1 = np.searchsorted(ph, [k, k + (CYC + 1) * PER]); rpm = (CYC + 1) * PER / ((s1 - s0) / SR) * HZ
                    if np.diff(ph[s0:s1]).min() > 0 and abs(rpm / HZ / np.interp((s0 + s1) / 2 / SR, t, f) - 1) < .03:
                        self.grains[kind].append(dict(x=x, ph=ph, k=k, rpm=rpm, id=int(a * 1000) + k))
                    k += 6  # dichter bringt nur fast gleiche Körner
            self._align(self.grains[kind])
            self.grains[kind] = [g for g in self.grains[kind] if g["k"] - PER >= g["ph"][0] and g["k"] + (CYC + 2) * PER < g["ph"][-1]]
            r = [g["rpm"] for g in self.grains[kind]]; print(f"  {cfg['file']} {kind}: {len(r)} Körner, {min(r):.0f} bis {max(r):.0f} U/min")

    def cut(self, g, rpm, kind):
        """Korn mit je einem Arbeitsspiel Rand auf feste Drehzahl. Die Klangfarbe (Resonanzen) bleibt beim Nachstimmen stehen."""
        spc = PER * HZ / rpm * SR; n = int((CYC + 3) * spc) + 2; ph = g["ph"]
        y = np.interp(np.interp(g["k"] - PER + np.arange(n) / spc * PER, ph, np.arange(len(ph))), np.arange(len(ph)), g["x"]); rho = rpm / g["rpm"]
        if abs(rho - 1) > .01:
            fr, e = self.env[kind]; env = lambda q: np.interp(np.log(np.maximum(q, 1)), np.log(fr), e)
            y = filt(y, lambda q: np.clip(env(q) / env(q / rho), .3, 3))
        a = int(spc); return y[a:a + int((CYC + 1) * spc) + 3], spc

    def _align(self, gs):
        """Jede der vier Hauptperioden sieht anders aus: gleiche sollen auf gleiche fallen."""
        ref = None
        for g in sorted(gs, key=lambda g: g["rpm"]):
            q = g["k"] + np.arange(4 * 240) / 240 * PER; u = np.interp(q, g["ph"], g["x"]).reshape(4, 240).mean(0); u /= rms(u) + 1e-9
            c = [0. if ref is None else float(np.dot(np.roll(u, -o * 240 // PER), ref)) for o in range(PER)]; o = int(np.argmax(c)); g["k"] += o if o < 3 else -1
            u = np.roll(u, -o * 240 // PER); ref = u if ref is None else .85 * ref + .15 * u

    def near(self, kind, rpm, n):
        gs = self.grains[kind]; return [gs[i] for i in np.argsort([abs(np.log(g["rpm"] / rpm)) for g in gs])[:n]]


def build(name):
    main = Bank(SRC["f" if name == "f" else "g"]); top = Bank(SRC["f"]) if name == "h" else None
    out, index, units, pos = [], [], [], 0
    def put(y):
        nonlocal pos
        at = pos; out.append(np.r_[y, np.zeros(8)]); pos += len(y) + 8; return at
    for kid, kind in enumerate(KIND):
        jobs = [(g, g["rpm"]) for g in main.grains[kind]]; have = np.array([g["rpm"] for g in main.grains[kind]])
        for c in np.geomspace(3900, 9800, 26): # Lücken aus den nächstliegenden Körnern füllen
            miss = 14 - int((np.abs(np.log(have / c)) < .03).sum()); jobs += [(g, c * rng.uniform(.985, 1.015)) for g in main.near(kind, c, 14)[:max(miss, 0)]]
        for g, rpm in jobs:
            y, spc = main.cut(g, rpm, kind); y = y / rms(y)
            if top:
                z, _ = top.cut(top.near(kind, rpm, 8)[int(rng.integers(8))], rpm, kind); m = min(len(y), len(z)); z = highpass(z, 900, 2)
                y = y[:m] + z[:m] / rms(z) * (.55 if kid == 0 else .4)
            y *= (.17 if kid == 0 else .10) / rms(y); m = np.abs(y).max(); y = y if m < .8 else np.tanh(y / m) / np.tanh(1) * .8
            index.append([put(y), round(rpm, 1), round(spc, 4), kid, g["id"], round(rpm / g["rpm"], 3)])
            u = np.interp(np.arange(4 * 240) / 240 * spc, np.arange(len(y)), y).reshape(4, 240).mean(0); units.append(u / rms(u))
    U = np.array(units); I = np.array(index); R = np.log(I[:, 1]); follow = []
    for j, u in enumerate(U): # passende Nachfolger: ähnliche Drehzahl und Zündfolge
        ok = np.flatnonzero((np.abs(R - R[j]) < .05) & (I[:, 3] == I[j, 3]) & (I[:, 4] != I[j, 4])); follow.append([int(a) for a in ok[np.argsort(-(U[ok] @ u))][:14]])
    pops = []; z = highpass(read(os.path.join(ROOT, ".tools/audio", SRC["g"]["file"]))[120 * SR:141 * SR], 500); e = np.convolve(z * z, np.ones(400) / 400, "same")
    for _ in range(8): # die acht kräftigsten Schläge beim Gaswegnehmen
        c = int(e.argmax()); y = z[max(0, c - 300):c + 5000].copy(); y *= np.exp(-np.arange(len(y)) / SR * 32); y[:60] *= np.linspace(0, 1, 60); y[-200:] *= np.linspace(1, 0, 200)
        pops.append([put(y / np.abs(y).max() * .7), len(y)]); e[max(0, c - SR // 3):c + SR // 3] = 0
    return np.concatenate(out), index, follow, pops


def play(data, index, follow, rpm, on):
    """Gleiche Regeln wie scripts/grain_engine.gd."""
    I = np.array(index, float); fade = lambda u: np.clip(u, 0, 1) ** .75
    n = len(rpm); C = np.cumsum(rpm / HZ / PER / SR); y = np.zeros(n + SR); last, used, i, j = [], [], 0, -1
    while i < n:
        k = int(not on[i]); fit = lambda c, d: [a for a in c if I[a, 4] not in last and abs(I[a, 1] / rpm[i] - 1) < d]
        c = fit(follow[j], .03) if j >= 0 and I[j, 3] == k else []
        if len(c) < 3: c = np.flatnonzero(I[:, 3] == k); c = fit(c[np.argsort(np.abs(np.log(I[c, 1] / rpm[i])))][:16], .06)
        j = int(rng.choice(c)); last = (last + [I[j, 4]])[-5:]; used.append((i, j, rpm[i] / I[j, 1]))
        m = int(rng.integers(2, CYC + 1)); e = np.searchsorted(C, C[i] + np.arange(1, m + 1)); e = e[e < n]
        stop = next((int(b) for b in e if on[b] != on[i]), int(e[-1]) if len(e) == m else n)
        z = min(n, int(np.searchsorted(C, C[min(stop, n - 1)] + 1))); q = C[i:z] - C[i]; body = C[min(stop, n - 1)] - C[i]
        p = q * I[j, 2]; a = p.astype(int) + int(I[j, 0]); w = p - p.astype(int)
        y[i:z] += (data[a] * (1 - w) + data[a + 1] * w) * (fade(q) if i else 1) * fade(1 - (q - body)) * rng.uniform(.93, 1.07); i = stop
    return y[:n], used


def drive():
    """Dieselbe Fahrt wie motor-b2: Drehzahl, Last und Schaltpunkte aus tools/build_engine_b.py."""
    src = open(os.path.join(ROOT, "tools/build_engine_b.py")).read(); a = src.index("IDLE, RED, LIM")
    ns = {"np": np}; exec(src[a:src.index("wob = np.interp")].replace("n = T * SR", f"n = T * {SR}").replace("arange(n) / SR", f"arange(n) / {SR}"), ns)
    return ns


def lufs(args, inp=None):
    s = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", *args, "-af", "ebur128", "-f", "null", "-"], input=inp, capture_output=True).stderr.decode("utf8", "replace")
    return float(s.rsplit("I:", 1)[1].split("LUFS")[0])


def main(name):
    data, index, follow, pops = build(name); base = os.path.join(ROOT, "assets/audio/engine_" + name); mp3 = os.path.join(ROOT, f"docs/audio/motor-{name}.mp3")
    with wave.open(base + ".wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((data * 32767).round().astype("<i2").tobytes())
    json.dump(dict(rate=SR, per=PER, cycles=CYC, grains=index, follow=follow, pops=pops), open(base + ".json", "w"), separators=(",", ":"))
    d = drive(); rpm, ld, spd = d["rpm"], d["ld"], d["spd"]; n = len(rpm); wt = np.arange(0, n / SR + .2, .05); rpm = rpm * (1 + np.interp(np.arange(n) / SR, wt, rng.normal(0, .0025, len(wt)))); on = ld > .4
    for s in d["lims"]: a, b = int(s * SR), int((s + .055) * SR); on[a:b] = np.arange(b - a) > .03 * SR # Begrenzer: 30 ms aus, 25 ms an
    y, used = play(data, index, follow, rpm, on); y *= np.where(on, .8 + .2 * ld, 1.) * (.75 + .45 * (rpm - IDLE) / (LIM - IDLE))
    for ts, lo, hi in ((d["ups"], .16, .16), (d["downs"], .14, .14), (13.05 + np.cumsum(rng.exponential(.16, 9)), .06, .2)):
        for s in ts: a, m = pops[int(rng.integers(len(pops)))]; i = int((s + .02) * SR); z = data[a:a + m][:max(0, n - i)]; y[i:i + len(z)] += z * rng.uniform(lo, hi)
    wind = filt(rng.standard_normal(n), lambda f: 1 / (1 + (f / 500) ** 2) * (f > 60)); y += wind / rms(wind) * .02 * (spd / 95) ** 1.6
    st = []
    for ds in ((.0113, .0291, .0537), (.0149, .0247, .0613)): # kurze Rückwürfe des Cockpits
        z = y.copy()
        for g, t in zip((.16, .10, .06), ds): m = int(t * SR); z[m:] += g * y[:-m]
        st.append(z)
    y = np.stack(st, 1); y *= .178 / rms(y); y = np.tanh(y * 1.05) * .88; f = SR // 2; y[:900] *= np.linspace(0, 1, 900)[:, None]; y[-f:] *= np.linspace(1, 0, f)[:, None]
    raw = ["-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-"]; goal = lufs(["-i", os.path.join(ROOT, "docs/audio/motor-b2.mp3")]); y *= 10 ** ((goal - lufs(raw, y.astype("<f4").tobytes())) / 20)
    y = np.where(np.abs(y) > .7, np.sign(y) * (.7 + .25 * np.tanh((np.abs(y) - .7) / .25)), y)
    subprocess.run(["ffmpeg", "-v", "error", "-y", *raw, "-b:a", "224k", "-metadata", f"title=Velosity Motor {name.upper()}", mp3], input=y.astype("<f4").tobytes(), check=True)
    ratio = np.array([max(u[2], 1 / u[2]) for u in used]); st = np.array([i[5] for i in index])
    print(f"Motor {name.upper()}: Bank {len(data) / SR:.0f} s, {len(index)} Körner, Nachstimmung {st.min():.2f} bis {st.max():.2f}, beim Abspielen höchstens {100 * (ratio.max() - 1):.1f} %")
    assert np.percentile(ratio, 99) < 1.06


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in "fgh": sys.exit(__doc__)
    main(sys.argv[1])
