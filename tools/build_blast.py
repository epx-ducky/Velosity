"""Explosion: vier Rauchballen (assets/generated/puffs.png) und der Knall (assets/audio/explosion.wav), beides gerechnet. Aufruf: python3 tools/build_blast.py"""
import os, wave
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); r = np.random.default_rng(7)

# Ballen: ausgefranste Kugeln aus Rauschen, Helligkeit als Licht von oben, Deckkraft im Alphakanal
S = 256; yy, xx = (np.mgrid[0:S, 0:S] + .5) / S * 2 - 1
def fbm(f):
    out = 0; a = 1
    for o in range(5): n = f * 2 ** o; g = Image.fromarray(r.random((n + 1, n + 1)).astype("f")).resize((S, S), Image.BICUBIC); out = out + a * (np.asarray(g) - .5); a *= .56
    return out
tiles = []
for _ in range(4):
    n = fbm(4); d = np.hypot(xx, yy) + n * .55; a = np.clip((.80 - d) / .42, 0, 1); a = a * a * (3 - 2 * a) * np.clip((1 - np.hypot(xx, yy)) / .12, 0, 1); lum = np.clip(.72 - yy * .22 + fbm(6) * .75, .25, 1)
    tiles.append(np.dstack([lum] * 3 + [a]))
img = np.vstack([np.hstack(tiles[:2]), np.hstack(tiles[2:])]); Image.fromarray((img * 255).astype("u1"), "RGBA").save(os.path.join(ROOT, "assets/generated/puffs.png"))

# Knall: tiefer Schlag, der abfällt, dazu dumpfes Rauschen, ohne harte Spitzen
SR = 44100; T = 3.2; n = int(SR * T); t = np.arange(n) / SR; k = lambda x: x / np.abs(x).max()
def low(x, f): X = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / SR); return np.fft.irfft(X / (1 + (q / f) ** 4) ** .5, len(x))
w = r.normal(size=n); y = .9 * np.sin(2 * np.pi * (34 * t + 46 / 7 * (1 - np.exp(-7 * t)))) * np.exp(-t * 2.6) + .75 * k(low(w, 900)) * np.exp(-t * 7) + .8 * k(low(r.normal(size=n), 190)) * np.exp(-t * 1.9) + .25 * k(low(w, 3500)) * np.exp(-t * 22)
y = low(np.tanh(y * np.minimum(t / .004, 1) * 1.3), 6000) * np.minimum((T - t) / .5, 1); y *= .8 / np.abs(y).max()
with wave.open(os.path.join(ROOT, "assets/audio/explosion.wav"), "wb") as f: f.setparams((1, 2, SR, n, "NONE", "")); f.writeframes((y * 32767).astype("<i2").tobytes())
