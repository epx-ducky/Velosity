"""Lackierung für GT3 und Formel 2 malen: Schriften, Flächen, Fugen. Braucht numpy und Pillow, kein Blender.
Ein Blatt hat fünf Ansichten in Metern: "r" und "l" (Seiten: a = nach vorn, b = Höhe), "t" (Draufsicht: a = nach vorn, b = nach links),
"v" und "h" (Vorder- und Heckansicht: a = nach rechts vom Fahrer aus, b = Höhe, nur mit uniform ends = 1 im Lackshader, unterster Streifen 0 bis .2).
Die Farben sind nur Platzhalter, der Shader ersetzt sie: GRUND, AKZENT und LINIE (Schrift). Dateien: <name>.png, <name>_n.png, <name>_logos.png in assets/generated.
livery_n: RG Normale, B Schmutz, A Fugen. logos: R Schriften, G Startnummer."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); GEN = os.path.join(ROOT, "assets/generated")
N, SS = 4096, 2; PX = N / 6.2; Q = PX * SS
GRUND, AKZENT, LINIE = (12, 50, 110), (236, 78, 38), (232, 232, 234)
OFF = {"r": 6.2 * .8, "l": 6.2 * .6, "t": 6.2 * .2, "v": 0., "h": 0.}; MID = {"v": 6.2 * .25, "h": 6.2 * .75}
FONTS = {k: os.path.join(ROOT, "assets/fonts/BarlowCondensed-%s.ttf" % k) for k in ("BoldItalic", "SemiBold", "SemiBoldItalic", "Medium")}


class Blatt:
    def __init__(self):
        self.im = Image.new("RGB", (N * SS, N * SS), GRUND); self.d = ImageDraw.Draw(self.im)
        self.logo = Image.new("L", (N * SS, N * SS)); self.num = Image.new("L", (N * SS, N * SS)); self.h = np.zeros((N, N), "f"); self.gap = np.zeros((N, N), "f")

    def at(self, v, a, b, k=Q):
        """Punkt einer Ansicht in Bildpunkten, Zeile 0 oben"""
        x = a + 3.1 if v in "rlt" else MID[v] + (a if v == "h" else -a); y = OFF[v] + b + (1.2 if v == "t" else 0); return x * k, (6.2 - y) * k

    def poly(self, v, pts, col): self.d.polygon([self.at(v, *p) for p in pts], fill=col)

    def beide(self, pts, col):
        for v in "rl": self.poly(v, pts, col)

    def oben(self, pts, col):
        """Fläche der Draufsicht links und rechts gespiegelt"""
        for s in (-1, 1): self.poly("t", [(a, s * b) for a, b in pts], col)

    def text(self, v, a, b, s, size, col=LINIE, font="BoldItalic", rot=0., nummer=False):
        """size: Höhe der Großbuchstaben in Metern, rot in Grad gegen den Uhrzeiger. Die linke Seite wird gespiegelt gemalt, damit sie am Auto lesbar sind."""
        f = ImageFont.truetype(FONTS[font], int(size * Q / .7)); x0, y0, x1, y1 = f.getbbox(s); m = Image.new("L", (x1 - x0 + 8, y1 - y0 + 8)); ImageDraw.Draw(m).text((4 - x0, 4 - y0), s, fill=255, font=f)
        if v == "l": m = m.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        if rot: m = m.rotate(rot, expand=True, resample=Image.Resampling.BICUBIC)
        x, y = self.at(v, a, b); p = (int(x - m.width / 2), int(y - m.height / 2)); self.im.paste(col, p, m)
        if col == LINIE or nummer: (self.num if nummer else self.logo).paste(255, p, m)

    # Fugen und Schrauben als Höhenbild
    def fuge(self, v, pts, w=.0028, depth=1., bolts=0.):
        P = [np.array(self.at(v, *p, PX)) for p in pts]
        for p, q in zip(P, P[1:]): self._seg(p, q, w, depth, bolts)

    def bogen(self, v, a, b, r, von=0., bis=360., **k): t = np.radians(np.linspace(von, bis, 40)); self.fuge(v, [(a + r * np.cos(x), b + r * np.sin(x)) for x in t], **k)

    def _seg(self, p, q, w, depth, bolts):
        L = np.hypot(*(q - p))
        if L < 1e-6: return
        d = (q - p) / L; r = 14; lo = np.maximum(np.minimum(p, q).astype(int) - r, 0); hi = np.minimum(np.maximum(p, q).astype(int) + r, N)
        if (hi <= lo).any(): return
        yy, xx = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]]; t = np.clip((xx - p[0]) * d[0] + (yy - p[1]) * d[1], 0, L); g = np.exp(-(np.hypot(xx - p[0] - t * d[0], yy - p[1] - t * d[1]) / (w * PX)) ** 2) * depth; sl = np.s_[lo[1]:hi[1], lo[0]:hi[0]]
        self.h[sl] = np.minimum(self.h[sl], -g); self.gap[sl] = np.maximum(self.gap[sl], g)
        if bolts:
            for u in np.arange(bolts * PX / 2, L, bolts * PX):
                for s in (-1, 1): self.schraube(*(p + d * u + np.array([-d[1], d[0]]) * s * .016 * PX))

    def schraube(self, cx, cy, r=.0052):
        k = 9; a, e = int(cy) - k, int(cx) - k
        if a < 0 or e < 0 or a + 2 * k > N or e + 2 * k > N: return
        yy, xx = np.mgrid[a:a + 2 * k, e:e + 2 * k]; d = np.hypot(xx - cx, yy - cy) / (r * PX); sl = np.s_[a:a + 2 * k, e:e + 2 * k]; self.h[sl] += .5 * np.clip(1.2 - d, 0, .4) - .8 * np.exp(-((d - 1.35) / .25) ** 2) - .7 * (d < .4); self.gap[sl] = np.maximum(self.gap[sl], .8 * np.exp(-((d - 1.35) / .3) ** 2) + .7 * (d < .4))

    def fertig(self, name):
        small = lambda i: i.resize((N, N), Image.Resampling.BOX); small(self.im).save(os.path.join(GEN, name + ".png"))
        z = np.zeros((N, N), "u1"); Image.fromarray(np.dstack([np.asarray(small(self.logo)), np.asarray(small(self.num)), z])).save(os.path.join(GEN, name + "_logos.png"))
        gy, gx = np.gradient(self.h); nx, ny = -gx * 2.2, gy * 2.2; q = 1 / np.sqrt(nx ** 2 + ny ** 2 + 1)
        def noise(f, seed):       # kachelndes Rauschen über Fourier
            g = np.random.default_rng(seed).normal(size=(1024, 1024)); fr = np.hypot(*np.meshgrid(np.fft.fftfreq(1024), np.fft.fftfreq(1024))) * 1024; g = np.fft.ifft2(np.fft.fft2(g) * np.exp(-(np.log((fr + 1e-3) / f)) ** 2)).real; return np.tile(g / g.std(), (4, 4))
        dirt = np.clip(.35 + .22 * noise(6, 1) + .16 * noise(40, 2), 0, 1); dirt = np.maximum(dirt, (noise(170, 3) > 2.6) * .95); ll = np.random.default_rng(5)
        for _ in range(900): x, y = ll.uniform(0, N - 120), ll.uniform(4, N - 5); xs = np.arange(int(ll.uniform(20, 110))); ys = np.clip((y + xs * ll.normal(0, .12)).astype(int), 0, N - 1); dirt[ys, (x + xs).astype(int)] = np.maximum(dirt[ys, (x + xs).astype(int)], ll.uniform(.5, .9))
        im = np.dstack([nx * q * .5 + .5, ny * q * .5 + .5, dirt, np.clip(self.gap, .02, 1)]); Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype("u1"), "RGBA").save(os.path.join(GEN, name + "_n.png")); print("LACK", name)
