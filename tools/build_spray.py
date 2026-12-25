"""Vier Wolken Gischt (2 x 2) nach assets/generated/spray.png. R = Helligkeit, A = Deckung, B und G dasselbe ohne einzelne Tropfen. Dazu visor.png, der Wasserfilm auf dem Visier: RB Neigung, G Dicke. Aufruf: python3 tools/build_spray.py (numpy, scipy, pillow)"""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as blur, zoom

rng = np.random.default_rng(7)
N = 256


def cloud(n, top):
    out = np.zeros((n, n))
    for k in range(top, 7):
        g = zoom(rng.random((2 ** k + 3,) * 2), n / 2 ** k, order=3)[:n, :n]
        out += g * 0.55 ** (k - top)
    return (out - out.min()) / (out.max() - out.min())


sheet = np.zeros((2 * N, 2 * N, 4))
y, x = np.mgrid[-1:1:N * 1j, -1:1:N * 1j]
for i in range(4):
    r = np.hypot(x, y) + (cloud(N, 2) - 0.5) * 0.55
    body = np.clip((0.86 - r) / 0.75, 0, 1) ** 1.25
    fine = np.zeros((N, N)); m = 1500  # einzelne Tropfen, sie machen aus Rauch Wasser
    px = np.clip(rng.normal(N / 2, N * 0.18, (m, 2)), 8, N - 9).astype(int)
    fine[px[:, 0], px[:, 1]] = rng.random(m) ** 2
    fine = blur(fine, 0.8) * 5.0
    a = body * (0.40 + 0.75 * cloud(N, 3)) + fine * np.clip(1 - np.hypot(x, y), 0, 1)
    edge = np.clip((0.97 - np.maximum(abs(x), abs(y))) / 0.12, 0, 1)
    j, k = divmod(i, 2)
    s = sheet[j * N:(j + 1) * N, k * N:(k + 1) * N]
    s[..., 1] = np.clip(body * (0.55 + 0.6 * cloud(N, 2)), 0, 1) * edge
    s[..., 2] = np.clip(0.30 + 0.6 * cloud(N, 2), 0, 1)
    s[..., 0] = np.clip(0.35 + 0.5 * cloud(N, 3) + fine, 0, 1)
    s[..., 3] = np.clip(a, 0, 1) * edge
Image.fromarray((sheet * 255).astype(np.uint8)).save("assets/generated/spray.png")

M = 512
f = np.fft.rfft2(rng.normal(size=(M, M)))  # kachelt, weil es aus ganzen Wellen besteht
kx, ky = np.fft.rfftfreq(M) * M, (np.fft.fftfreq(M) * M)[:, None]
k = np.hypot(kx, ky)
h = np.fft.irfft2(f * np.exp(-(k / 16) ** 2) * np.minimum(k / 3, 1), s=(M, M))
h = (h - h.mean()) / h.std()
gx, gy = np.roll(h, -1, 1) - np.roll(h, 1, 1), np.roll(h, -1, 0) - np.roll(h, 1, 0)
g = 0.5 / (3 * gx.std())
film = np.stack([0.5 + gx * g, 0.5 + h * 0.17, 0.5 + gy * g], -1)
Image.fromarray((np.clip(film, 0, 1) * 255).astype(np.uint8)).save("assets/generated/visor.png")
