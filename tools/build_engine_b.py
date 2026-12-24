"""Motorsound "B": tiefer, rauer V12 fast nur aus der echten Aufnahme. Aufruf: python3 tools/build_engine_b.py (braucht numpy, ffmpeg)
Liest export/unreal/audio/engine_{last,schub}_*.wav (aus build_audio.py), schreibt engine_b_* daneben und docs/audio/motor-b2.mp3.
Kein künstlicher Zündton: nur Klangfarbe, Sättigung und Tiefbass auf den Motorordnungen 1, 1,5 und 2, die unter der Aufnahme liegen."""
import glob, os, re, shutil, subprocess, wave
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); A = os.path.join(ROOT, "export/unreal/audio"); SR = 48000
rng = np.random.default_rng(5)
rms = lambda x: float(np.sqrt(np.mean(x ** 2)))


def read(p):
    with wave.open(p) as w: return np.frombuffer(w.readframes(-1), "<i2") / 32768


def eq(x, pts):  # kreisförmig gefiltert, deshalb bleiben Loops nahtlos
    f = np.fft.rfftfreq(len(x), 1 / SR); g = np.interp(np.log2(np.maximum(f, 10)), np.log2([p[0] for p in pts]), [p[1] for p in pts]); return np.fft.irfft(np.fft.rfft(x) * 10 ** (g / 20), len(x))


def drive(x, amt, bias=.2):
    """Sättigung mit vierfacher Abtastrate gegen Aliasing: gibt der dumpfen Aufnahme echte Obertöne zurück."""
    n = len(x); X = np.fft.rfft(x); Y = np.zeros(2 * n + 1, complex); Y[:len(X)] = X; u = np.fft.irfft(Y, 4 * n) * 4
    u = np.tanh(u * amt + bias) - np.tanh(bias); return np.fft.irfft(np.fft.rfft(u)[:n // 2 + 1], n) / 4


def loop_b(x, rpm, load):
    x = x / rms(x); t = np.arange(len(x)) / len(x); cyc = max(1, round(len(x) / SR * rpm / 120))
    y = drive(eq(x, [(45, -6), (110, 4), (260, -1), (600, 1), (1500, 5), (3500, 7), (7000, 2), (14000, -8)]), 1.9 if load else 1.3); y /= rms(y)
    y = .75 * y + .45 * eq(x, [(60, 0), (400, 3), (1500, 0), (6000, -6)])                       # unverzerrte Aufnahme bleibt hörbar
    ph = 2 * np.pi * cyc * t; am = 1 + .25 * np.sin(ph) + .15 * np.sin(2 * ph + 1)
    y += (.62 if load else .30) * am * (np.sin(2 * ph + .4) + .55 * np.sin(3 * ph) + .3 * np.sin(4 * ph + 1.1))  # Ordnungen 1, 1,5 und 2
    y = eq(y, [(30, -20), (50, 2), (150, 4), (320, -3), (700, 0), (2400, 3), (5000, 1), (9000, -6), (16000, -18)])
    y *= 10 ** ((-17 if load else -21) / 20) / rms(y); pk = np.abs(y).max(); return y if pk < .89 else np.tanh(y / pk * 1.2) / np.tanh(1.2) * .89


bank = {}; seam = []
for kind in ("last", "schub"):
    bank[kind] = []
    for p in sorted(glob.glob(os.path.join(A, f"engine_{kind}_*.wav"))):
        r = int(re.search(r"_(\d+)\.wav", p)[1]); z = loop_b(read(p), r, kind == "last"); bank[kind].append((r, z)); seam.append(abs(z[0] - z[-1]) / np.percentile(np.abs(np.diff(z)), 99.9))
        with wave.open(os.path.join(A, f"engine_b_{kind}_{r:05d}.wav"), "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((z * 32767).round().astype("<i2").tobytes())
        shutil.copy(os.path.join(A, f"engine_b_{kind}_{r:05d}.wav"), os.path.join(ROOT, "assets/audio"))      # fürs Godot-Spiel

# ---------------------------------------------------------------- Hörprobe mit Handschaltung, nur aus den Loops wie im Spiel
IDLE, RED, LIM = 4000., 9000., 9600.; GEARS = [21, 32, 43, 54, 64, 74, 84, 95]; T, dt = 26, .001; n = T * SR; q = np.arange(n) / SR
v, g, cut, rpm, bounce = 0., 0, 0., IDLE, 0.; log = []; ups = []; downs = []; lims = []
for i in range(int(T / dt)):
    s = i * dt; idle = s < 2.4; gas = (.4 < s < .75 or 1.2 < s < 1.7) if idle else 2.4 < s < 13. or 17. < s < 24.6; brk = 13.4 < s < 16.4
    if idle: rpm += ((8600 if gas else IDLE) - rpm) * dt * (8 if gas else 4.5)
    else:
        pull = gas and cut <= 0 and bounce <= 0; v = max(16., v + dt * ((min(12, 820 / max(v, 1)) - .0011 * v * v) * pull - (30 if brk else 0) - (1.5 if not gas else 0)))
        want = max(IDLE * 1.3, v / GEARS[g] * LIM); rpm += (want - rpm) * min(1, dt * 45)
        if rpm > LIM * .995 and g < 7 and bounce <= 0 and gas:
            if g == 2 and len(lims) < 9: bounce = .055; lims.append(s)          # im dritten Gang kurz im Begrenzer
            else: g += 1; cut = .06; ups.append(s)
        elif gas and g != 2 and g < 7 and v / GEARS[g] * LIM > 9350: g += 1; cut = .06; ups.append(s)
        elif brk and g > 1 and v / GEARS[g - 1] < .88: g -= 1; downs.append(s); cut = .09
    cut -= dt; bounce -= dt; log.append((rpm * (1 - .035 * (bounce > 0)), float(gas and cut <= 0 and bounce <= 0) or .75 * (brk and cut > 0), v))
L = np.array(log); at = np.arange(len(L)) * dt; sm = lambda x, k: np.convolve(np.pad(x, k // 2, "edge"), np.hanning(k + 2)[1:-1] / np.hanning(k + 2).sum(), "valid")[:len(x)]
rpm, ld, spd = np.interp(q, at, sm(L[:, 0], 25)), np.clip(np.interp(q, at, sm(L[:, 1], 17)), 0, 1), np.interp(q, at, L[:, 2])
wob = np.interp(q, np.arange(0, T + .1, .05), rng.normal(0, .0022, int((T + .1) / .05) + 1)[:len(np.arange(0, T + .1, .05))]); cyc = np.cumsum(rpm * (1 + wob) / 120 / SR); mix = np.zeros(n)
for kind, gain in (("last", np.sqrt(ld)), ("schub", np.sqrt(1 - ld))):
    B = bank[kind]; pos = np.interp(np.log(rpm), np.log([b[0] for b in B]), np.arange(len(B)))
    for j, (r0, z) in enumerate(B):
        a = np.cos(np.clip(np.abs(pos - j), 0, 1) * np.pi / 2); p = cyc * (120 / r0 * SR) % len(z); k = p.astype(int); mix += gain * a * (z[k] * (1 - p + k) + z[(k + 1) % len(z)] * (p - k))
mix *= .75 + .45 * (rpm - IDLE) / (LIM - IDLE)
def hit(at_s, f, d, amp):
    m = int(.2 * SR); t = np.arange(m) / SR; y = eq(rng.standard_normal(m), [(60, 0), (300, 0), (1500, -8), (6000, -24)]); y = (y / np.abs(y).max() + np.sin(2 * np.pi * np.cumsum(f * (.5 + .5 * np.exp(-t * 30))) / SR)) * np.exp(-t * d) * amp; i = int(at_s * SR); y = y[:n - i]; mix[i:i + len(y)] += y
for s in ups: hit(s + .01, 110, 30, .20)
for s in downs: hit(s + .02, 95, 26, .15)
for s in 13.05 + np.cumsum(rng.exponential(.13, 9)): hit(s, rng.uniform(90, 170), 45, rng.uniform(.05, .13))
wind = eq(rng.standard_normal(n), [(60, -12), (300, 0), (2000, -12), (9000, -26)]); mix += wind / rms(wind) * .035 * (spd / 95) ** 1.6
out = []
for ds in ((.0113, .0291, .0537), (.0149, .0247, .0613)):
    y = mix.copy(); far = eq(mix, [(100, -6), (800, 0), (5000, -8), (12000, -24)])
    for a, d in zip((.24, .16, .10), ds): m = int(d * SR); y[m:] += a * far[:-m]
    out.append(y)
y = np.stack(out, 1); y *= 10 ** (-15 / 20) / rms(y); y = np.tanh(y * 1.05) * .88; f = SR // 2; y[-f:] *= np.linspace(1, 0, f)[:, None]
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-b:a", "224k", "-metadata", "title=Velosity Motor B2", os.path.join(ROOT, "docs/audio/motor-b2.mp3")], input=y.astype("<f4").tobytes(), check=True)

m = y.mean(1); S = np.abs(np.fft.rfft(m)) ** 2; fr = np.fft.rfftfreq(n, 1 / SR)
print("Anteile", {f"{a}-{b}": f"{100 * S[(fr >= a) & (fr < b)].sum() / S.sum():.0f}%" for a, b in ((0, 200), (200, 500), (500, 1000), (1000, 3000), (3000, 8000))}, "hoch", len(ups), "runter", len(downs), "Begrenzer", len(lims), f"Spitze {np.abs(y).max():.2f} größte Naht {max(seam):.2f}")
assert max(seam) < 1.5 and np.abs(y).max() < .95 and len(ups) >= 7 and lims; print("MOTOR B OK")
