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
# Unfallstelle: Dampf, abkühlendes Metall, Kraftstoffpumpe, Funkknacken, Gurtschloss, Schritte im Kies, Wald im Nebel
def schleife(x, s=.5): k = round(R * s); w = np.linspace(0, 1, k); x[:k] = x[:k] * w + x[-k:] * (1 - w); return x[:-k]
n = round(R * 6); z = np.arange(n) / R; raus("dampf", schleife(band(n, 2200, 9000) * (1 + .35 * np.sin(2 * np.pi * z / 6 * 5) + .2 * np.sin(2 * np.pi * z / 6 * 13)) + .5 * band(n, 300, 1400) * (np.sin(2 * np.pi * z * 7) > .3)), .5, .0005)
x = klang(.10, [(3900, 1, 110), (6350, .5, 160), (2150, .5, 90)]); raus("ticken", raum(x, .15, .10), .5)
z = t(4.5); raus("pumpe", schleife(sum(a * np.sin(2 * np.pi * f * z) for f, a in [(174, 1), (348, .5), (522, .35), (870, .2)]) * (1 + .12 * np.sin(2 * np.pi * 12 * z)) + .1 * band(len(z), 500, 3000)), .4, .0005)
x = np.zeros(round(R * .20)); x[:round(R * .16)] = band(round(R * .16), 900, 3200) * .5; x[:90] += band(90, 1000, 9000) * 1.5; x[round(R * .15):round(R * .15) + 90] += band(90, 1000, 9000); raus("funk", x, .5)
x = klang(.18, [(1650, 1, 60), (2790, .7, 70), (640, .6, 45)]); x[:250] += band(250, 800, 9000); y = np.zeros(round(R * .5)); setz(y, x, 0); setz(y, .5 * band(round(R * .25), 500, 3500) * np.sin(np.pi * t(.25) / .25), .12); raus("gurt", y, .6)
n = round(R * .34); x = np.zeros(n)
for _ in range(120): i = int(abs(rs.randn()) * .07 * R); x[i:i + 400] += (band(400, 900, 7000) * np.exp(-t(400 / R) * 500) * rs.rand() ** 2)[:max(0, min(400, n - i))] if i < n - 400 else 0
raus("kies", x + .3 * band(n, 80, 500) * np.exp(-t(.34) * 30), .55, .03)
n = round(R * 16); z = np.arange(n) / R; x = band(n, 120, 900) * .16 * (1 + .5 * np.sin(2 * np.pi * z / 16 * 2)) + band(n, 1500, 5000) * .035 * (1 + .6 * np.sin(2 * np.pi * z / 16 * 3 + 1))
for at, f, folge, laut in [(1.2, 3100, 6, .10), (4.9, 4200, 9, .05), (7.4, 3100, 5, .09), (10.8, 2500, 3, .07), (13.1, 4200, 8, .05)]: # Vögel, weit weg
    for i in range(folge): d = .07 + .03 * rs.rand(); y = t(d); setz(x, laut * np.sin(2 * np.pi * (f * y + (rs.rand() * 9000 - 3000) * y * y)) * np.sin(np.pi * y / d) ** 2, at + i * .13)
raus("wald", schleife(raum(x, .6, .5)[:n], 1.), .5, .0005)
# Lagerfeuer: leises Rauschen, Knistern in Schüben, ab und zu ein Knall. Dazu Holz, das ins Feuer fällt, und Grillen
n = round(R * 14); z = np.arange(n) / R; x = band(n, 60, 420) * .22 * (1 + .4 * np.sin(2 * np.pi * z / 14 * 4)) + band(n, 700, 4000) * .035
for at in rs.rand(26) * 13: # Schübe
    for _ in range(rs.randint(3, 22)): i = int((at + abs(rs.randn()) * .22) * R); d = rs.randint(60, 420); x[i:i + d] += (band(d, 900, 9000) * np.exp(-t(d / R) * 900))[:max(0, min(d, n - i))] * rs.rand() ** 2 * .5 if i < n - 500 else 0
for at in (2.7, 8.8, 11.4): i = int(at * R); x[i:i + 2200] += band(2200, 300, 6000) * np.exp(-t(2200 / R) * 160) * .55
for at in rs.rand(5) * 12: # Grillen weit weg
    for k in range(9): y = t(.018); setz(x, .012 * np.sin(2 * np.pi * 4350 * y) * np.sin(np.pi * y / .018), at + k * .055)
raus("feuer", schleife(x, 1.), .6, .0005)
x = klang(.5, [(190, 1, 18), (410, .7, 26), (830, .35, 40)]); x[:1200] += band(1200, 100, 3500) * np.exp(-t(1200 / R) * 130) * 1.2; y = np.zeros(round(R * 1.6)); setz(y, x, 0); setz(y, x * .5, .16)
for _ in range(70): setz(y, band(260, 1200, 9000) * np.exp(-t(260 / R) * 900) * rs.rand() ** 2, .15 + rs.rand() ** 1.6 * 1.3)
raus("scheit", y, .7, .1)
# Transporter: Diesel im Leerlauf der Autobahn, Regen aufs Blechdach, der Wischer von Hand, das Telefon auf dem Armaturenbrett
n = round(R * 8); z = np.arange(n) / R; x = sum(a * np.sin(2 * np.pi * f * z + f) for f, a in [(41, 1), (82, .8), (123, .35), (164, .4), (246, .18)]) * .16 * (1 + .25 * np.sin(2 * np.pi * 20.5 * z)) + band(n, 60, 380) * .30 + band(n, 500, 2600) * .035 * (1 + .4 * np.sin(2 * np.pi * z / 8 * 3)); raus("diesel", schleife(x, 1.), .6, .0005)
n = round(R * 9); x = band(n, 900, 7000) * .05
for at in rs.rand(2600) * 8.9: d = 500; i = int(at * R); a = rs.rand() ** 3; f = 500 + 1500 * rs.rand(); x[i:i + d] += ((np.sin(2 * np.pi * f * t(d / R)[:d]) * .5 + band(d, 700, 6000)) * np.exp(-t(d / R)[:d] * 420) * a * .5)[:max(0, min(d, n - i))] if i < n - d else 0
raus("dachregen", schleife(raum(x, .12, .15)[:n], 1.), .55, .0005)
n = round(R * .55); h = np.sin(np.pi * np.linspace(0, 1, n)) ** .6; x = band(n, 300, 2200) * .30 * h + .10 * np.sin(2 * np.pi * (310 * t(.55)[:n] + 90 * t(.55)[:n] ** 2)) * h * (band(n, 5, 40) > .2); x[-900:] += band(900, 80, 700) * np.exp(-t(900 / R)[:900] * 150) * 1.2; raus("wischer", x, .55, .01)
x = np.zeros(round(R * 1.0)); y = t(.32); b = (np.sin(2 * np.pi * 168 * y) + .5 * np.sin(2 * np.pi * 336 * y) + .35 * np.sign(np.sin(2 * np.pi * 168 * y)) * band(len(y), 800, 4000)) * np.minimum(1, np.minimum(y, .32 - y) * 60); setz(x, b, .02); setz(x, b, .46); raus("brummen", x, .5, .01)
# Am Zaun: Kaffee aus der Thermoskanne in einen Blechbecher
n = round(R * 2.0); x = band(n, 700, 5000) * .05
for at in np.sort(rs.rand(420)) * 1.85: d = 900; i = int(at * R); f = 520 + 520 * at + 700 * rs.rand(); a = .25 + .75 * rs.rand() ** 2; e = (np.sin(2 * np.pi * f * t(d / R)[:d] * (1 + .15 * t(d / R)[:d] * 40)) * np.exp(-t(d / R)[:d] * 160) * a * .12); m = min(d, n - i, len(e)); x[i:i + m] += e[:m]
x *= np.minimum(1, np.minimum(np.arange(n) / (R * .12), (n - np.arange(n)) / (R * .25))); raus("einschenken", raum(x, .15, .12), .5)
print("FERTIG")
