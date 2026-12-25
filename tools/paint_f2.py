"""Lackierung des Formel-2-Autos: assets/generated/f2_lack.png, f2_lack_n.png, f2_lack_logos.png. Aufruf: python3 tools/paint_f2.py
Mit --gegner entsteht dasselbe ohne Teamnamen als f2_gegner_lack*.png, damit auf den Autos der Gegner nicht ADLER steht."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lack import AKZENT, LINIE, Blatt

GEGNER = "--gegner" in sys.argv; TEAM = "KORVYX" if GEGNER else "ADLER"
b = Blatt()
# Seiten: Keil von der Nase über den Seitenkasten, schräge Balken auf der Motorhaube, Akzent am unteren Rand
b.beide([(2.7, .17), (2.7, .29), (1.7, .385), (.75, .475), (.40, .50), (.02, .20), (.35, .20), (1.2, .22)], AKZENT)
b.beide([(2.7, .295), (2.7, .312), (1.7, .407), (.75, .497), (.385, .523), (.40, .505), (.75, .479), (1.7, .389)], LINIE)
for a, w in ((-1.02, .16), (-1.27, .09), (-1.43, .045)): b.beide([(a, 1.12), (a - w, 1.12), (a - w - .78, .20), (a - .78, .20)], AKZENT)
b.beide([(-.985, 1.12), (-1.003, 1.12), (-1.783, .20), (-1.765, .20)], LINIE)
b.beide([(-1.84, 1.1), (-3.0, 1.1), (-3.0, .60), (-1.84, .60)], AKZENT)       # Flossenende und Endplatte
for v in "rl":
    b.text(v, -.27, .455, "NIMBORA", .115); b.text(v, .74, .555, "VELOSITY", .040); b.text(v, .745, .335, "VOLTARQ", .055); b.text(v, -.77, .325, "KORVYX", .048)
    b.text(v, -.77, .885, TEAM, .068); b.text(v, -.77, .815, "RACING" if GEGNER else "MOTORSPORT", .030); b.text(v, -2.24, .775, TEAM, .095); b.text(v, 2.27, .125, "PULZENT", .040); b.text(v, -.79, 1.005, "aerylon", .030, font="SemiBold")
    b.text(v, -.27, .335, "ZYNTRIQ", .036, font="SemiBoldItalic")
# Draufsicht
b.oben([(2.7, 0), (2.7, .12), (2.0, .062), (1.52, .018), (1.42, 0)], AKZENT); b.oben([(2.7, .128), (2.7, .142), (2.0, .083), (1.52, .038), (1.38, .012), (1.355, 0), (1.42, 0), (1.52, .025), (2.0, .070)], LINIE)
b.oben([(.40, .30), (.40, .75), (.27, .75), (-.02, .30)], AKZENT); b.oben([(-.045, .30), (-.065, .30), (.225, .75), (.245, .75)], LINIE)
b.oben([(-1.05, 0), (-1.05, .20), (-1.4, .20), (-2.02, .05), (-2.02, 0)], AKZENT)
for s in (-1, 1): b.text("t", -.20, s * .60, "NIMBORA", .070, rot=180 if s > 0 else 0)
b.text("t", 1.22, 0, TEAM, .085, rot=90); b.text("t", 2.33, 0, "VELOSITY", .033, rot=90)
b.text("t", -2.16, 0, "NIMBORA" if GEGNER else "ADLER MOTORSPORT", .078, rot=-90)
for s in (-1, 1): b.text("t", 2.27, s * .55, "PULZENT", .046, rot=90)
# Fugen und Schrauben
for v in "rl":
    b.fuge(v, [(2.02, .1), (2.02, .5)], bolts=.07); b.fuge(v, [(.93, .1), (.93, .65)], bolts=.09); b.fuge(v, [(1.86, .30), (.95, .34)])
    b.fuge(v, [(-.55, .1), (-.60, .72), (-.70, .74)], bolts=.10); b.fuge(v, [(.30, .585), (-.45, .555), (-1.05, .43), (-1.62, .30)], bolts=.15); b.fuge(v, [(-.33, .14), (-.40, .57)]); b.fuge(v, [(-1.10, .12), (-1.05, .62), (-.93, 1.04)], bolts=.10); b.fuge(v, [(-1.05, .62), (-2.10, .44)], bolts=.14); b.fuge(v, [(-1.12, .985), (-2.0, .66)], bolts=.12)
    b.fuge(v, [(1.42, .40), (1.18, .41), (1.18, .50), (1.42, .49), (1.42, .40)], bolts=.10); b.bogen(v, 1.05, .28, .024); b.fuge(v, [(-1.99, .96), (-1.99, .70)])
for x in (2.02, .93): b.fuge("t", [(x, -.4), (x, .4)], bolts=.08)
b.fuge("t", [(-1.10, -.9), (-1.10, .9)], bolts=.10)
for s in (-1, 1):
    b.fuge("t", [(2.02, s * .13), (.95, s * .20)], bolts=.18); b.fuge("t", [(.28, s * .44), (-.40, s * .39), (-1.10, s * .24)], bolts=.13); b.fuge("t", [(-.95, s * .13), (-2.05, s * .05)], bolts=.12); b.bogen("t", -.45, s * .315, .020)
    for q in range(6): b.fuge("t", [(-.42 - q * .080, s * .46), (-.47 - q * .080, s * .64)], w=.011, depth=1.9)
b.fertig("f2_gegner_lack" if GEGNER else "f2_lack")
