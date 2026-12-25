"""Lackierungen des GT3 malen: gt3_lack (Adler Motorsport), gt3_alt (Stufe 0: Teile aus drei Autos, Grundierung, Kratzer) und gt3_gegner (ohne Teamnamen).
Aufruf: python3 tools/paint_gt3.py [lack|alt|gegner]   Ansichten und Dateien: tools/lack.py. In gt3_alt trägt der Blaukanal von _logos die Maske "Grundierung"."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lack import AKZENT, GEN, GRUND, LINIE, N, PX, Blatt


def band(b, v, mid, w, col):
    """Geschwungener Streifen: Mittellinie als Punkte, Breite je Punkt"""
    P = np.array(mid, float); t = np.linspace(0, 1, 60); u = np.linspace(0, 1, len(P)); W = np.interp(t, u, w)
    c = np.array([np.polyval(np.polyfit(u, P[:, i], min(3, len(P) - 1)), t) for i in (0, 1)]).T; d = np.gradient(c, axis=0); d /= np.hypot(*d.T)[:, None]; n = np.c_[-d[:, 1], d[:, 0]] * W[:, None] / 2
    b.poly(v, [tuple(q) for q in np.r_[c + n, (c - n)[::-1]]], col)


def fugen(b):
    """Spaltmaße, Schrauben, Klappen: bei allen drei Lackierungen gleich"""
    for v in "rl":
        b.fuge(v, [(.60, .15), (.615, .55), (.56, .78), (.42, .875)], w=.0036); b.fuge(v, [(-.64, .875), (-.645, .60), (-.60, .30), (-.585, .15)], w=.0036); b.fuge(v, [(.60, .15), (-.585, .15)], w=.003)
        b.fuge(v, [(1.80, .15), (1.78, .55), (1.70, .80)], bolts=.10); b.fuge(v, [(.93, .72), (.62, .80)], bolts=.14); b.fuge(v, [(-1.76, .15), (-1.78, .60), (-1.70, .93)], bolts=.11); b.fuge(v, [(-1.0, .80), (-1.35, .885), (-1.76, .86)], bolts=.16)
        b.fuge(v, [(.92, .235), (-.92, .235)], bolts=.22); b.bogen(v, -1.52, .905, .05)
        b.fuge(v, [(-.98, 1.10), (-1.25, .97), (-1.62, .955)], bolts=.12)
    for x, y0, y1 in ((2.06, -.60, .60), (.76, -.60, .60)): b.fuge("t", [(x, y0), (x + .02, 0), (x, y1)], w=.0036, bolts=.12)
    for s in (-1, 1):
        b.fuge("t", [(2.06, s * .60), (1.70, s * .655), (1.2, s * .665), (.76, s * .60)], w=.0036, bolts=.13); b.fuge("t", [(1.74, s * .36), (1.32, s * .30)], bolts=.14)
        b.fuge("t", [(-.02, s * .49), (-.95, s * .47)], bolts=.12); b.bogen("t", .52, s * .56, .020); b.bogen("t", -1.95, s * .36, .045)
    b.fuge("t", [(-1.76, -.6), (-1.79, 0), (-1.76, .6)], bolts=.10); b.fuge("t", [(-.62, -.24), (-.62, .24), (-.86, .24), (-.86, -.24), (-.62, -.24)], bolts=.12)
    b.fuge("v", [(-.86, .545), (-.50, .555), (.50, .555), (.86, .545)], bolts=.12); b.bogen("v", .42, .185, .034); b.fuge("v", [(-.55, .20), (.55, .20)], bolts=.15)
    b.fuge("h", [(-.90, .355), (.90, .355)], bolts=.12); b.fuge("h", [(-.20, .66), (.20, .66)]); b.bogen("h", -.45, .30, .034)
    for s in (-1, 1): b.fuge("h", [(s * .87, .60), (s * .62, .60), (s * .56, .37)], bolts=.13)


def team(b, eigen):
    """Drei Federn vom Hinterrad nach vorn, wie die Rückleuchten. eigen: mit ADLER, sonst erfundener Rennstall"""
    T = "ADLER" if eigen else "KORVYX"
    for v in "rl":
        if eigen:
            for m, w, c in (([(-2.35, .82), (-1.5, .70), (-.5, .44), (.75, .30)], (.36, .30, .17, .02), AKZENT), ([(-2.35, .52), (-1.5, .42), (-.6, .29), (.45, .205)], (.13, .12, .07, .01), AKZENT), ([(-2.35, .39), (-1.4, .30), (-.6, .215), (.15, .17)], (.06, .05, .03, .008), LINIE), ([(-2.35, 1.035), (-1.45, .895), (-.45, .555), (.80, .335)], (.022, .020, .014, .008), LINIE)): band(b, v, m, w, c)
            band(b, v, [(2.35, .36), (2.0, .40), (1.75, .47), (1.45, .70)], (.16, .12, .08, .03), AKZENT); b.poly(v, [(2.4, .13), (1.0, .13), (1.0, .175), (2.4, .22)], AKZENT)
        else:
            b.poly(v, [(2.4, .13), (-2.4, .13), (-2.4, .40), (-1.0, .34), (.9, .30), (2.4, .24)], AKZENT); b.poly(v, [(-2.4, .425), (-1.0, .365), (.9, .32), (2.4, .258), (2.4, .24), (.9, .30), (-1.0, .34), (-2.4, .40)], LINIE); b.poly(v, [(-1.0, 1.24), (-1.75, 1.24), (-2.35, .52), (-1.62, .52)], AKZENT)
        # schwarzgrundiges Feld für die Startnummer bleibt frei: a -.30 bis .22, b .44 bis .76
        b.text(v, 1.40, .775, T, .050); b.text(v, -1.53, .800, "NIMBORA", .060); b.text(v, .69, .765, "VELOSITY", .028); b.text(v, -.10, .195, "ZYNTRIQ      aerylon", .032, font="SemiBoldItalic")
        b.text(v, -2.00, .70, T if eigen else "PULZENT", .070); b.text(v, 1.975, .29, "VOLTARQ", .030); b.text(v, -1.93, .30, "KORVYX" if eigen else "VOLTARQ", .045); b.text(v, .43, .67, "PULZENT", .036); b.text(v, -.47, .68, "OSTWALD", .036); eigen and b.text(v, .20, .825, "SPATZ", .032, font="SemiBold")
        b.text(v, -.80, .60, "102", .018, font="Medium")
    # Haube, Dach und Heckdeckel: Mittelstreifen, der sich zu Schwingen öffnet
    if eigen:
        b.oben([(2.45, 0), (2.45, .30), (2.0, .20), (1.72, .13), (1.35, .15), (.75, .20), (.75, 0)], AKZENT); b.oben([(2.45, .325), (2.45, .30), (2.0, .20), (1.72, .13), (1.35, .15), (.75, .20), (.75, .218), (1.35, .168), (1.72, .148), (2.0, .222)], LINIE)
        b.oben([(-.02, 0), (-.02, .19), (-.95, .15), (-.95, 0)], AKZENT); b.oben([(-.02, .19), (-.02, .208), (-.95, .166), (-.95, .15)], LINIE); b.oben([(-1.70, 0), (-1.70, .10), (-2.4, .52), (-2.4, 0)], AKZENT)
        for k in range(3): b.oben([(1.72 - k * .10, .50 + .0 * k), (1.60 - k * .10, .50), (1.06 - k * .10, .96), (1.10 - k * .10, .96)], AKZENT if k < 2 else LINIE)
    else:
        b.oben([(2.45, .18), (2.45, .44), (.75, .52), (.75, .30)], AKZENT); b.oben([(-.02, .16), (-.02, .42), (-.95, .38), (-.95, .16)], AKZENT); b.oben([(-1.70, .16), (-1.70, .52), (-2.4, .56), (-2.4, .16)], AKZENT)
    b.text("t", 1.17, 0, T, .115, rot=90); b.text("t", -.40, 0, "NIMBORA" if not eigen else "ADLER", .115, rot=90); b.text("t", -1.90, 0, "VELOSITY", .060, rot=-90);
    for s in (-1, 1): b.text("t", 1.86, s * .53, "VOLTARQ", .040, rot=90); b.text("t", -1.45, s * .80, "ZYNTRIQ", .035, rot=-90 if s < 0 else 90)
    # Bug und Heck
    b.poly("v", [(-1.0, .10), (1.0, .10), (1.0, .175), (.55, .20), (-.55, .20), (-1.0, .175)], AKZENT)
    for s in (-1, 1): b.poly("v", [(s * .57, .43), (s * .98, .47), (s * .98, .50), (s * .57, .455)], LINIE)
    if eigen: b.poly("v", [(-.30, .70), (-.26, .52), (.26, .52), (.30, .70)], AKZENT)
    b.text("v", 0, .185, "VELOSITY", .032); b.text("v", 0, .555, T, .055)
    b.poly("h", [(-1.0, .10), (1.0, .10), (1.0, .345), (-1.0, .345)], AKZENT if eigen else GRUND); b.text("h", 0, .795, T + ("  MOTORSPORT" if eigen else "  RACING"), .058); b.text("h", 0, .385, "NIMBORA", .036)
    for s in (-1, 1): b.text("h", s * .68, .47, "PULZENT", .040); b.text("h", s * .70, .29, "ZYNTRIQ", .034)


def alt(b):
    """Zusammengesuchtes Auto: weiße Tür links, Kotflügel rechts vom Spenderauto, Haube grundiert, alter verblichener Schriftzug"""
    m = Image.new("L", (N, N)); d = ImageDraw.Draw(m); prim = lambda v, P, k=255: d.polygon([b.at(v, *p, PX) for p in P], fill=k); rg = np.random.default_rng(8)
    for v in "rl": b.poly(v, [(-2.4, .30), (-1.0, .24), (-.65, .24), (-.65, .34), (-1.0, .36), (-2.4, .46)], AKZENT); b.text(v, -1.40, .835, "OSTWALD", .060); b.text(v, -2.0, .60, "ADLER", .075)
    b.poly("l", [(.60, .24), (.62, .80), (.42, .88), (.42, 1.25), (-.62, 1.25), (-.645, .875), (-.645, .60), (-.60, .24)], LINIE); b.text("l", -.02, .78, "FAHRSCHULE", .040, col=GRUND, font="SemiBold")       # Tür aus einem Straßenauto
    b.poly("r", [(1.80, .13), (1.78, .55), (1.62, .90), (.60, .90), (.615, .55), (.60, .13)], AKZENT); b.poly("r", [(1.70, .80), (1.0, .845), (1.0, .82), (1.70, .775)], LINIE)       # Kotflügel vorn rechts
    prim("l", [(1.78, .13), (1.78, .52), (1.70, .72), (1.45, .74), (.95, .66), (.62, .60), (.60, .13)]); prim("r", [(-1.76, .13), (-1.78, .60), (-1.0, .82), (-.66, .74), (-.62, .13)], 235)
    prim("t", [(2.06, -.60), (2.06, .10), (1.35, .16), (.76, .24), (.76, -.60), (1.7, -.655)]); prim("t", [(-.62, .10), (-.62, .42), (-.95, .40), (-.95, .10)], 220); prim("v", [(-.98, .12), (-.98, .42), (-.40, .52), (.02, .54), (.05, .12)], 240); prim("h", [(.05, .10), (.95, .10), (.95, .58), (.40, .56), (.12, .36)], 235)
    for _ in range(26):       # Spachtelflecken
        v = "rlrltvh"[rg.integers(7)]; a, c, r = rg.uniform(-2.1, 1.9) if v in "rlt" else rg.uniform(-.8, .8), rg.uniform(.25, .85) if v != "t" else rg.uniform(-.7, .7), rg.uniform(.03, .10); prim(v, [(a + r * rg.uniform(.7, 1.3) * np.cos(t), c + r * .7 * rg.uniform(.7, 1.3) * np.sin(t)) for t in np.linspace(0, 6.28, 14)], int(rg.uniform(170, 255)))
    b.text("t", 1.17, .33, "ADLER", .075, rot=90); b.text("t", -.40, 0, "ADLER", .115, rot=90); b.text("v", .46, .555, "VELOSITY", .030); b.text("h", 0, .795, "ADLER  MOTORSPORT", .058); b.text("h", -.60, .47, "ZYNTRIQ", .036); b.text("r", 1.40, .775, "TÜV 03", .030, font="Medium")
    return m.filter(ImageFilter.GaussianBlur(2.2))


def scratches(m, name):
    """Maske in den Blaukanal, Schmutz und Kratzer in die Reliefdatei"""
    p = os.path.join(GEN, name + "_logos.png"); L = np.asarray(Image.open(p)).copy(); rg = np.random.default_rng(21); s = Image.new("L", (N, N)); d = ImageDraw.Draw(s); q = Image.new("L", (N, N)); e = ImageDraw.Draw(q)
    for _ in range(520): x, y, l, a = rg.uniform(0, N), rg.uniform(0, N), rg.uniform(20, 260), rg.normal(0, .25); d.line([(x, y), (x + l * np.cos(a), y + l * np.sin(a))], fill=int(rg.uniform(90, 255)), width=int(rg.integers(1, 4)))
    for _ in range(240): x, y, r = rg.uniform(0, N), rg.uniform(0, N), rg.uniform(4, 20); e.polygon([(x + r * rg.uniform(.4, 1.4) * np.cos(t), y + r * rg.uniform(.4, 1.4) * np.sin(t)) for t in np.linspace(0, 6.28, 11)], fill=int(rg.uniform(140, 255)))       # abgeplatzte Stellen zeigen die Grundierung
    chips = np.asarray(q.filter(ImageFilter.GaussianBlur(1))); prim = np.maximum(np.asarray(m), chips); wear = np.asarray(Image.fromarray(rg.integers(0, 255, (N // 16, N // 16), "u1")).resize((N, N), Image.Resampling.BICUBIC)).astype("f") / 255
    L[..., 0] = np.where(prim > 120, L[..., 0] // 4, L[..., 0] * np.clip(wear * 1.9, .25, 1)).astype("u1"); L[..., 2] = prim; Image.fromarray(L).save(p)
    p = os.path.join(GEN, name + "_n.png"); R = np.asarray(Image.open(p)).copy(); dirt = R[..., 2].astype("f") / 255; R[..., 2] = (np.clip(dirt * 1.35 + .16 + np.asarray(s).astype("f") / 255 * .55, 0, 1) * 255).astype("u1"); Image.fromarray(R, "RGBA").save(p)


if __name__ == "__main__":
    for k in [a for a in sys.argv[1:] if a in ("lack", "alt", "gegner")] or ("lack", "alt", "gegner"):
        b = Blatt(); fugen(b); m = alt(b) if k == "alt" else team(b, k == "lack"); b.fertig("gt3_" + k)
        if k == "alt": scratches(m, "gt3_alt")
