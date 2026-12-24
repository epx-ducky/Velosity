"""Schriftzüge und Startnummer aus der Lackierung lösen, damit die Garage Muster und Nummer frei wählen kann.
Aufruf: python3 tools/build_logos.py  (braucht numpy und Pillow, nach build_car.py --paint)
Schreibt assets/generated/logos.png: Rot = Sponsoren ohne Zierlinien und ohne 07, Grün = die 07."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

GEN = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets/generated"); PX = 4096 / 6.2; OFF = {"r": 6.2 * .8, "l": 6.2 * .6, "t": 6.2 * .2 + 1.2}
# weiße Zierlinien wie in build_car.py, Meter in der jeweiligen Ansicht
LINES = [[(2.3, .235), (1.2, .288), (.5, .316), (-.3, .186), (-1.9, .088), (-1.9, .076), (-.3, .170), (.5, .302), (1.2, .276), (2.3, .225)],
         [(-1.2, .805), (-1.9, .685), (-2.7, .585), (-2.7, .565), (-1.9, .665), (-1.2, .785), (-.6, 1.05), (-.6, 1.07)]]
TOP = [(3.1, .145), (2.4, .12), (1.5, .07), (.80, .012), (.78, 0), (.85, 0), (1.5, .055), (2.4, .105), (3.1, .13)]
NUMBER = [("r", -1.72, .765), ("l", -1.72, .765), ("t", 1.95, 0)]  # Mitte der 07

im = np.asarray(Image.open(os.path.join(GEN, "livery.png")).convert("RGB")).astype(np.int16); white = np.clip((im.min(2) - 110) * 255 // 100, 0, 255)
teal = np.clip((im[..., 1] - im[..., 0] - 40) * 6, 0, 255)  # ZYNTRIQ
line = Image.new("L", (4096, 4096)); d = ImageDraw.Draw(line); at = lambda v, a, b: ((a + 3.1) * PX, 4096 - (OFF[v] + b) * PX)
for v in "rl":
    for p in LINES: d.polygon([at(v, *q) for q in p], fill=255)
for s in (-1, 1): d.polygon([at("t", a, s * b) for a, b in TOP], fill=255)
line = np.asarray(line.filter(ImageFilter.MaxFilter(9)))
num = np.zeros_like(line)
for v, a, b in NUMBER:
    x, y = at(v, a, b); w, h = (.16, .09) if v != "t" else (.09, .10); num[int(y - h * PX):int(y + h * PX), int(x - w * PX):int(x + w * PX)] = 255
text = np.where(line > 0, 0, np.maximum(white, teal)); logo = np.where(num > 0, 0, text)
digits = np.asarray(Image.fromarray(np.where((num > 0) & (line == 0), white, 0).astype(np.uint8)).filter(ImageFilter.MaxFilter(7)))
Image.fromarray(np.dstack([logo, digits, np.zeros_like(line)]).astype(np.uint8)).save(os.path.join(GEN, "logos.png")); print("LOGOS OK", int((logo > 128).sum()), int((digits > 128).sum()))
