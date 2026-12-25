"""Lichtkarten für die Quest: Flutlicht je Strecke (flood.webp) und die Bodenkarte in kleinerer Auflösung.
flood.webp: RGB = mittlere Lichtrichtung (x, y, z), A = Wurzel der Lichtmenge / STARK. Gleiche Formel wie World.follow.
Aufruf: python3 tools/build_quest_light.py [strecke ...]"""
import json, os, sys
import numpy as np
from PIL import Image

Image.MAX_IMAGE_PIXELS = None
G = "assets/generated/"; STARK = 9.0


def imp(path):
    old = open(path.rsplit("/", 1)[0] + "/groundlight.webp.import").read().split("\n"); out = []
    for z in old:
        if z.startswith(("uid=", "path", "dest_files", "metadata", '"')) or z in ("}",): continue
        out.append(z.replace("groundlight.webp", os.path.basename(path)))
    t = "\n".join(out)
    if "flood" in path: # verlustfrei, ohne Mipmaps
        import re
        t = re.sub(r"compress/mode=\d", "compress/mode=0", t); t = re.sub(r"mipmaps/generate=\w+", "mipmaps/generate=false", t); t = re.sub(r"process/fix_alpha_border=\w+", "process/fix_alpha_border=false", t)
    if not os.path.exists(path + ".import"): open(path + ".import", "w").write(t)


def build(t):
    d = json.load(open(f"{G}{t}/track.json")); info = json.load(open(next(p for p in (f"data/tracks/{t}.json", f"data/story/{t}.json") if os.path.exists(p)))); licht = json.load(open("data/licht.json"))[info["licht"]]
    sunny = bool(licht) and licht["staerke"] > 0
    im = Image.open(f"{G}{t}/groundlight.webp"); w = 4096 if sunny else 2048; im.resize((w, round(w * im.height / im.width / 4) * 4), Image.LANCZOS).save(f"{G}{t}/groundlight_quest.webp", quality=92, method=6); imp(f"{G}{t}/groundlight_quest.webp")
    a = np.array(d["masts"], float).reshape(-1, 5)
    if not len(a): return print(t, "ohne Masten")
    lamp = info["masten"].get("staerke", 12.5), info["masten"].get("reichweite", 140.0); n = d["n"]; pos = np.array(d["pos"]).reshape(-1, 3); right = np.array(d["right"]).reshape(-1, 2)
    r = d["light_rect"]; W = 1024; H = round(W * r[3] / r[2]); x, z = np.meshgrid(r[0] + (np.arange(W) + .5) / W * r[2], r[1] + (np.arange(H) + .5) / H * r[3])
    best = np.full(x.shape, 1e18); y = np.zeros(x.shape)
    for p in pos[::8]:
        q = (x - p[0]) ** 2 + (z - p[2]) ** 2; m = q < best; best[m] = q[m]; y[m] = p[1]
    y += 0.8; F = np.zeros(x.shape); M = np.zeros(x.shape + (3,)); c = np.cos(np.radians(76.0))
    for px, py, pz, s, side in a:
        i = int(s / d["length"] * n) % n; aim = np.array([pos[i, 0] + right[i, 0] * np.sign(side) * 1.5, pos[i, 1], pos[i, 2] + right[i, 1] * np.sign(side) * 1.5]) - (px, py, pz); aim /= np.linalg.norm(aim)
        v = np.stack([x - px, y - py, z - pz], -1); l = np.linalg.norm(v, axis=-1); v /= l[..., None]
        rim = np.maximum(1e-4, (1 - np.maximum(v @ aim, c)) / (1 - c)); e = np.where(l < lamp[1], lamp[0] * (1 - np.minimum(l / lamp[1], 1) ** 4) ** 2 * l ** -.5 * (1 - rim ** .5), 0)
        F += e; M -= v * e[..., None]
    M /= np.maximum(F, 1e-4)[..., None]; M[F < 1e-3] = (0, 1, 0)
    out = np.concatenate([M * .5 + .5, np.sqrt(np.clip(F / STARK, 0.0001, 1))[..., None]], -1)
    Image.fromarray((out * 255 + .5).astype(np.uint8), "RGBA").save(f"{G}{t}/flood.webp", lossless=True, exact=True); imp(f"{G}{t}/flood.webp"); print(t, "max", F.max().round(2), "Fahrbahn", np.percentile(F[best < 30], [5, 50, 95]).round(2))


for t in sys.argv[1:] or [t for t in sorted(os.listdir(G)) if os.path.exists(f"{G}{t}/track.json")]: build(t)
