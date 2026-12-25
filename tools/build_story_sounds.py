"""Kleine Geräusche für die Szenen neben der Strecke, alle selbst berechnet: Ratsche, Ablegen, Metall, Wischen, Schritt, Schalter, Pedal, Raumton.
Aufruf: python3 tools/build_story_sounds.py (braucht numpy und ffmpeg)"""
import numpy as np, subprocess, os
R = 44100; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/audio/story/"); rs = np.random.RandomState(5)
t = lambda s: np.arange(round(R * s)) / R
def band(n, lo, hi): f = np.fft.rfft(rs.randn(n)); q = np.fft.rfftfreq(n, 1 / R); f *= 1 / (1 + (lo / np.maximum(q, 1)) ** 6) / (1 + (q / hi) ** 6); x = np.fft.irfft(f, n); return x / np.abs(x).max()
def klang(s, toene): x = t(s); return sum(a * np.sin(2 * np.pi * f * x + rs.rand() * 6) * np.exp(-x * d) for f, a, d in toene)
def setz(o, x, at): i = int(at * R); n = min(len(x), len(o) - i); o[i:i + n] += x[:n]
def raus(n, x, pegel=.8, rand=.004):
    x = x / np.abs(x).max() * pegel; k = round(R * rand); x[-k:] *= np.linspace(1, 0, k)
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(R), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", OUT + n + ".ogg"], input=x.astype(np.float32).tobytes(), check=True)
def raum(x, s=.25, a=.18): h = band(round(R * s), 200, 5000) * np.exp(-t(s) * 22); y = np.convolve(x, h)[:len(x) + len(h)]; o = np.zeros(len(y)); o[:len(x)] = x; return o + y / np.abs(y).max() * np.abs(x).max() * a


o = np.zeros(round(R * .16)); k = klang(.05, [(3150, 1, 190), (4720, .7, 240), (6900, .4, 300), (1420, .4, 160)]); k[:88] += band(88, 2000, 12000); setz(o, k, .004); setz(o, k * .55, .034); setz(o, k * .8, .068); raus("ratsche", raum(o, .12, .12), .6)
x = klang(.35, [(310, 1, 26), (742, .7, 20), (1180, .5, 18), (2310, .3, 24)]); x[:900] += band(900, 100, 3000) * np.exp(-t(900 / R) * 200) * 1.6; raus("ablegen", raum(x), .7)
x = klang(.6, [(1870, 1, 9), (2954, .7, 11), (4410, .45, 14), (6120, .25, 18)]); x[:300] += band(300, 1500, 9000); raus("metall", raum(x, .3, .25), .6)
n = round(R * .42); raus("wischen", band(n, 700, 5200) * np.sin(np.pi * t(.42) / .42) ** 1.4 * (1 + .25 * np.sin(2 * np.pi * 23 * t(.42))), .35, .03)
x = band(round(R * .22), 60, 900) * np.exp(-t(.22) * 34) + .25 * band(round(R * .22), 900, 5000) * np.exp(-t(.22) * 55); setz(x, .5 * band(round(R * .1), 80, 1600) * np.exp(-t(.1) * 60), .07); raus("schritt", raum(x, .2, .15), .6)
x = klang(.12, [(2100, 1, 90), (3600, .6, 120), (900, .7, 70)]); x[:200] += band(200, 1000, 9000); y = np.zeros(round(R * .22)); setz(y, x, .0); setz(y, x * .7, .075); raus("knopf", raum(y, .15, .12), .6)
n = round(R * .7); raus("pedal", band(n, 90, 900) * np.minimum(1, t(.7) / .08) * np.exp(-t(.7) * 4) + .35 * band(n, 1500, 6000) * np.exp(-t(.7) * 7), .45, .05)
n = round(R * 12); x = band(n, 40, 160) * .5; z = np.arange(n) / R; x += .16 * sum(np.sin(2 * np.pi * f * z) * a for f, a in [(50, .5), (100, 1), (150, .25), (200, .5), (300, .22), (400, .12)]); reg = band(n, 900, 7000) * .13 * (1 + .3 * np.sin(2 * np.pi * z / 12 * 3)); x += reg # Neonröhren und Regen auf dem Dach
for _ in range(700): i = rs.randint(0, n - 900); x[i:i + 700] += band(700, 500, 3500) * np.exp(-t(700 / R) * 260) * rs.rand() ** 3 * .34
k = round(R * .5); w = np.linspace(0, 1, k); x[:k] = x[:k] * w + x[-k:] * (1 - w); raus("werkstatt", x[:-k], .5, .0005)
print("FERTIG")
