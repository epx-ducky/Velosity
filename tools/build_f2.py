"""Formel-2-Auto: Netz für PC (f2.glb) und Quest (f2_quest.glb). Benutzt die Bausteine und den Fahrer aus build_car.py.
Aufruf (Projektordner): blender -b --factory-startup --python tools/build_f2.py   oder   python tools/build_f2.py [-- --schnell] (nur die Quest-Stufe)
x rechts, y vorn, z oben, Ursprung am Boden in der Mitte des Radstands (3,13 m). Sitz und Lenkradmitte liegen wie im Formel-1-Auto.
"""
import math, os, sys
import bpy
import numpy as np
from mathutils import Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_car as bc
from build_car import NAVY, CORAL, WHITE, BLACK, GREY, SILVER, COCK, PARTS, box, body, curve, lathe, lathe_y, loft, meta_ball, obj, plate, smooth_outline, tube, wing

AXLE = 1.565
bc.HUB = {"wheel_fl": (-.795, AXLE), "wheel_fr": (.795, AXLE), "wheel_rl": (-.762, -AXLE), "wheel_rr": (.762, -AXLE)}
rot = lambda a, ax: np.array(Matrix.Rotation(a, 3, ax))
#        y     halbe Breite, unten, oben, Eckigkeit, Mitte
NOSE = [(2.56, .075, .215, .275, 2.4, 0), (2.52, .125, .195, .310, 2.6, 0), (2.42, .160, .182, .345, 2.9, 0), (2.2, .183, .178, .395, 3.2, 0), (1.85, .203, .178, .468, 3.4, 0), (1.565, .225, .175, .528, 3.6, 0), (1.1, .288, .15, .600, 4.0, 0), (.7, .335, .125, .632, 4.4, 0), (.2, .365, .115, .645, 4.2, 0), (-.3, .375, .11, .67, 4.0, 0), (-.72, .36, .11, .69, 3.6, 0)]
COVER = [(-.56, .150, .735, 1.055, 2.7, 0), (-.72, .215, .40, 1.075, 2.5, 0), (-.95, .285, .14, 1.045, 2.3, 0), (-1.30, .255, .14, .930, 2.2, 0), (-1.65, .180, .16, .765, 2.1, 0), (-1.95, .120, .20, .600, 2.1, 0), (-2.18, .085, .25, .480, 2.1, 0)]


def chassis():
    o = loft("tub", body(NOSE, 110, 72), "paint", NAVY, sharp=60)
    q = np.r_[COCK, (COCK * [-1, 1])[1:-1][::-1]]; q = smooth_outline(q); n = len(q)       # Cockpitausschnitt wie in build_car.py
    c = obj("cut", np.r_[np.c_[q, np.full(n, .26)], np.c_[q, np.full(n, 1.2)]], [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], "carbon", BLACK, group="tmp")
    m = o.modifiers.new("c", 'BOOLEAN'); m.object = c; m.solver = 'EXACT'; m.operation = 'DIFFERENCE'; o.data.materials.append(c.data.materials[0]); m.material_mode = 'TRANSFER'
    K = sorted(NOSE); ztop = lambda y: float(curve([k[0] for k in K], [k[3] for k in K], np.array([y]))[0])
    P = [(x, y, ztop(y) - .012 * abs(x) / .25 + .004) for x, y in q]; tube("rim", P + [P[0]], .0125, "rubber", BLACK, 10, cap=(False, False))
    zt = np.array([ztop(y) - .012 * abs(x) / .25 - .004 for x, y in q]); iq = q * .988; loft("liner", [np.c_[iq, .27 + (zt - .27) * t] for t in np.linspace(0, 1, 12)], "carbon", BLACK, (False, False), fix=False); liner = PARTS["body"][-1]
    if sum(p.normal.x * p.center.x for p in liner.data.polygons) > 0: liner.data.flip_normals()
    H = ((0, -.505, .735), (.09, -.49, .735), (.17, -.42, .735), (.205, -.25, .725), (.218, -.05, .70), (.225, .12, .655)); tube("headrest", [(-x, y, z) for x, y, z in H[:0:-1]] + list(H), .042, "foam", (.02, .021, .024), 18, 1.0, 60)
    box("seat", (0, -.40, .42), (.19, .07, .22), "foam", (.015, .015, .017), bevel=.05); box("dash", (0, .70, .54), (.17, .10, .028), "carbon", bevel=.02)
    for s in (-1, 1): box("belt", (s * .075, -.31, .56), (.026, .012, .15), "suit", CORAL, rot(-.35, 'X'), bevel=.004)
    # Motorhaube mit großem, dreieckigem Lufteinlass und Überrollbügel darin
    R = body(COVER, 90, 72)
    for r in R:       # Einlass unten schmaler, nach hinten verläuft sich das
        k = np.clip((r[0, 1] + 1.05) / .45, 0, 1); z = r[:, 2]; r[:, 0] *= 1 - .30 * k * (1 - (z - z.min()) / (z.max() - z.min()))
    c0 = R[-1].mean(0); lip = [c0 + (R[-1] - c0) * f + np.array([0, d, 0]) for f, d in ((.975, .016), (.91, .018), (.86, 0), (.78, -.16))]
    loft("cover", R, "paint", NAVY, (True, False), sharp=60); loft("intake", [R[-1]] + lip, "carbon", BLACK, (False, True), sharp=70)
    tube("hoop", [(-.085, -.60, .74), (-.062, -.60, .90), (0, -.60, 1.03), (.062, -.60, .90), (.085, -.60, .74)], .012, "metal", GREY, 12, steps=30)
    box("hoopbar", (0, -.60, .885), (.068, .010, .006), "metal", GREY, bevel=.004)
    # Haifischflosse bis zum Heckflügel
    plate("fin", [(-1.00, 1.0), (-1.18, 1.055), (-1.50, 1.055), (-1.95, 1.030), (-2.02, 1.015), (-2.035, .90), (-2.045, .62), (-2.05, .50), (-1.6, .70)], 0, 0, .012, "paint", NAVY, .005)
    box("tcam", (0, -.86, 1.118), (.070, .050, .020), "paint", CORAL, bevel=.015); box("tcamfoot", (0, -.86, 1.085), (.011, .034, .03), "carbon", bevel=.005); box("lens", (0, -.808, 1.118), (.015, .006, .012), "glass", BLACK)
    tube("antenna", [(0, 1.25, .57), (0, 1.23, .70)], .0035, "carbon", BLACK, 8); tube("pitot", [(0, 1.45, .545), (0, 1.45, .600), (0, 1.52, .610)], .004, "metal", GREY, 8, steps=14)
    # Heck: Getriebegehäuse, ein Auspuffrohr, Rücklicht, Diffusor
    box("gearbox", (0, -2.10, .33), (.085, .20, .10), "metal", GREY, bevel=.03); lathe_y("exhaust", [(-.16, .042), (.06, .046), (.10, .048), (.10, .042), (0, .038), (-.1, .034), (-.1, .0005)], (0, -2.26, .475), "metal", (.3, .22, .16))
    for i in range(4):
        for j in range(4): box("rain", ((i - 1.5) * .022, -2.418, .285 + j * .024), (.008, .006, .009), "tail", (1, .02, .01), bevel=.002)
    box("rainbox", (0, -2.36, .32), (.052, .052, .060), "carbon", bevel=.012)
    for s in (-1, 1):
        for x in (.16, .33): plate("strake", [(-1.75, .05), (-2.28, .07), (-2.30, .25), (-2.0, .17)], 0, s * x, .007, "carbon", BLACK, .002)
        plate("diffside", [(-1.68, .055), (-2.30, .06), (-2.34, .29), (-1.95, .16)], 0, s * .475, .010, "carbon", BLACK, .003)
    g = np.linspace(-.48, .48, 20); loft("diffuser", [np.r_[np.c_[g, np.full(20, y), np.full(20, z)], np.c_[g[::-1], np.full(20, y), np.full(20, z + .012)]] for y, z in ((-1.65, .05), (-1.88, .08), (-2.10, .15), (-2.30, .25))], "carbon", BLACK)


def sides():
    for s in (-1, 1):
        S = [(.40, .185, .335, .605, 4.6, s * .545), (.28, .215, .27, .628, 4.6, s * .555), (.05, .245, .20, .630, 4.2, s * .545), (-.4, .255, .14, .595, 3.6, s * .505), (-.9, .220, .12, .500, 3.0, s * .410), (-1.35, .155, .12, .395, 2.7, s * .270), (-1.72, .085, .13, .32, 2.5, s * .16)]
        R = body(S, 80, 72, [(-1.72, 0), (-.9, .04), (-.2, .12), (.2, .14), (.40, .06)], s); c0 = R[-1].mean(0)
        for r in R:
            if r[0, 1] > -.55: r[:, 0] = s * np.maximum(s * r[:, 0], .268)       # nicht durch die Cockpitwand
        loft("pod", R, "paint", NAVY, (True, False), sharp=60); loft("inlet", [R[-1]] + [c0 + (R[-1] - c0) * f + np.array([0, d, 0]) for f, d in ((.985, .014), (.935, .016), (.89, 0), (.80, -.22))], "carbon", BLACK, (False, True), sharp=70)
        box("radiator", (s * .55, .235, .47), (.15, .004, .11), "metal", (.05, .05, .055), rot(.35, 'X'), bevel=0); box("vane", (s * .552, .335, .47), (.004, .035, .125), "carbon", bevel=.001)
        plate("sideimpact", smooth_outline([(s * .30, .60), (s * .50, .56), (s * .745, .40), (s * .75, .30), (s * .60, .30), (s * .30, .34)]), 2, .345, .016, "carbon", BLACK, .005)       # Crashflügel unter dem Einlass
        # Schlichter Unterboden mit einer einzigen Kante und zwei Leitblechen vorn
        plate("floor", smooth_outline([(s * .20, .92), (s * .50, .90), (s * .74, .66), (s * .775, .34), (s * .770, -.70), (s * .72, -1.08), (s * .55, -1.20), (s * .47, -1.68), (s * .20, -1.74)]), 2, .060, .016, "carbon", BLACK, .004)
        tube("edge", [(s * .73, .66, .075), (s * .772, .34, .080), (s * .768, -.5, .080), (s * .735, -1.0, .085)], .011, "carbon", BLACK, 10, 2.4, 36)
        for q in range(2): plate("fence", smooth_outline([(1.00 - q * .10, .07), (.44, .07), (.46, .115), (.70 - q * .05, .165), (.93 - q * .10, .185)]), 0, s * (.46 + q * .13), .007, "carbon", BLACK, .002)
        # Spiegel: eckiges Gehäuse auf einer Stütze
        tube("stalk", [(s * .325, .62, .622), (s * .43, .675, .690), (s * .50, .70, .712)], .0100, "carbon", BLACK, 12, .45, 18); tube("stalk2", [(s * .52, .30, .620), (s * .56, .66, .692)], .008, "carbon", BLACK, 12, .5)
        M = body([(.655, .090, .687, .757, 9, s * .585), (.69, .093, .684, .760, 8, s * .585), (.73, .080, .690, .754, 6, s * .583), (.765, .045, .705, .740, 4, s * .58)], 26, 48); c0 = M[0].mean(0)
        loft("mirror", M, "paint", CORAL, (False, True), sharp=60); loft("bezel", [M[0], c0 + (M[0] - c0) * .93, c0 + (M[0] - c0) * .92 + np.array([0, .008, 0])], "carbon", BLACK, (False, False)); obj("glass", c0 + (M[0] - c0) * .925 + np.array([0, .006, 0]), [tuple(range(48))], "mirror", WHITE, fix=False)


def wings():
    # Frontflügel: durchgehendes Hauptblatt unter der Nase, zwei Klappen je Seite
    wing("fw_main", [(-.935, 2.505, .100, .235, .20), (-.70, 2.555, .078, .255, .15), (-.40, 2.615, .082, .275, .10), (-.15, 2.640, .108, .285, .03), (0, 2.645, .112, .285, .02), (.15, 2.640, .108, .285, .03), (.40, 2.615, .082, .275, .10), (.70, 2.555, .078, .255, .15), (.935, 2.505, .100, .235, .20)], "carbon", BLACK, 64)
    for s in (-1, 1):
        wing("fw1", [(s * .19, 2.375, .150, .165, .22), (s * .55, 2.350, .165, .175, .34), (s * .935, 2.270, .165, .165, .42)], "paint", NAVY, 26)
        wing("fw2", [(s * .21, 2.225, .205, .100, .30), (s * .55, 2.205, .235, .115, .46), (s * .935, 2.130, .255, .125, .60)], "paint", CORAL, 26)
        plate("fep", smooth_outline([(2.56, .045), (2.40, .045), (1.985, .05), (1.965, .20), (2.015, .325), (2.16, .335), (2.40, .21), (2.54, .13)]), 0, s * .941, .014, "paint", CORAL, .005); box("foot", (s * .925, 2.28, .048), (.030, .24, .005), "carbon", bevel=.003)
        plate("pylon", smooth_outline([(2.50, .235), (2.20, .24), (2.22, .15), (2.34, .10), (2.56, .10)]), 0, s * .115, .016, "carbon", BLACK, .005)
        for x in (.42, .70): box("bracket", (s * x, 2.255, .185), (.004, .10, .014), "metal", GREY, rot(-.35, 'X'), bevel=.001)
        # Heckflügel: zwei Blätter, gerade Endplatten mit Schlitzen, eine Mittelstütze je Seite
        plate("rep", [(-1.99, .985), (-2.02, 1.0), (-2.44, 1.0), (-2.475, .965), (-2.475, .62), (-2.38, .50), (-2.30, .33), (-2.20, .33), (-2.10, .55), (-1.99, .68)], 0, s * .478, .015, "paint", NAVY, .006)
        for q in range(3): box("louvre", (s * .478, -2.12, .885 + q * .028), (.0095, .070, .005), "carbon", BLACK, rot(.12, "X"), .002)
        tube("swan", [(s * .085, -2.12, .40), (s * .085, -2.13, .62), (s * .085, -2.15, .79), (s * .085, -2.19, .845)], .018, "carbon", BLACK, 14, .35, 30)
        # Aufhängung
        F, B = AXLE, -AXLE
        for y0, z0, x0, y1, z1, x1, r in ((F - .37, .515, .26, F - .03, .500, .70, .017), (F + .34, .440, .19, F + .03, .500, .70, .017), (F - .33, .225, .25, F - .03, .222, .71, .016), (F + .35, .235, .18, F + .03, .222, .71, .016), (F - .12, .515, .22, F, .265, .69, .013), (F + .22, .320, .19, F + .15, .325, .70, .011),
                                          (B + .48, .455, .22, B + .05, .495, .63, .017), (B - .33, .420, .10, B - .05, .495, .63, .017), (B + .50, .205, .24, B + .05, .215, .65, .016), (B - .36, .245, .09, B - .05, .215, .65, .016), (B + .20, .245, .19, B, .465, .63, .013), (B - .20, .300, .10, B - .12, .310, .64, .011)):
            P = np.linspace((s * (x0 - (.05 if z0 > .4 else .02)), y0, z0), (s * x1, y1, z1), 10); tube("arm", P, np.array([.8, 1, 1.15, 1.2, 1.2, 1.2, 1.15, 1.05, .9, .7]) * r, "carbon", BLACK, 16, .42)
            for e in (P[0], P[-1]): meta_ball("joint", e, r * .95, "metal", GREY)
        for y, x in ((F, .672), (B, .610)):       # Radträger, Bremssattel und kleiner Kühlschacht, sichtbar durch die offene Felge
            lathe("upright", [(-.050, .02), (-.050, .070), (.055, .062), (.055, .02)], (s * x, y, .36), s, "metal", (.22, .22, .24), 28); box("caliper", (s * (x + .062), y - .128, .385), (.040, .034, .068), "paint", CORAL, bevel=.012); box("scoop", (s * (x - .045), y + .085, .37), (.030, .070, .060), "carbon", bevel=.02)
    wing("rw1", [(-.472, -2.02, .835, .30, .17), (0, -2.02, .835, .30, .17), (.472, -2.02, .835, .30, .17)], "paint", NAVY, 30); wing("rw2", [(-.472, -2.305, .925, .16, .55), (0, -2.305, .925, .16, .55), (.472, -2.305, .925, .16, .55)], "paint", CORAL, 24)
    wing("beam", [(-.472, -2.20, .385, .13, .22), (0, -2.20, .385, .13, .22), (.472, -2.20, .385, .13, .22)], "carbon", BLACK, 20); box("drs", (0, -2.24, .955), (.015, .07, .016), "carbon", bevel=.007)


def steering():
    """Kompaktes Lenkrad: schmale Carbonplatte, kleine Anzeige, acht Knöpfe, drei Regler, unten offen. Griffe, Wippen und Leuchtennummern wie in build_car.py."""
    g = "steer"; MB = (.012, .012, .013); mir = lambda P: [(x, z) for x, z in P] + [(-x, z) for x, z in P[::-1]]
    def slab(name, P, y0, y1, mat, col, bevel): n = len(P); return obj(name, [(x, y, z) for y in (y0, y1) for x, z in P], [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], mat, col, g, bevel=bevel)
    def disc(c, r, h, col, mat="plastic", seg=24, dome=.5, name="disc"):
        a = np.arange(seg) * 2 * math.pi / seg; return loft(name, [np.c_[c[0] + np.cos(a) * k, np.full(seg, c[1] - y), c[2] + np.sin(a) * k] for k, y in ((r, 0), (r, h * .72), (r * .93, h * .9), (r * dome, h), (r * .04, h * 1.02))], mat, col, group=g)
    def label(x, z, t, size=.0046, col=(.75, .76, .78), y=-.01225):
        cu = bpy.data.curves.new("t", 'FONT'); cu.body = t; cu.size = size; cu.align_x = cu.align_y = 'CENTER'; cu.resolution_u = 2; o = bpy.data.objects.new("t", cu); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.update()
        me = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); v = [(x + q.co.x, y, z + q.co.y) for q in me.vertices]; f = [tuple(q.vertices) for q in me.polygons]; bpy.data.objects.remove(o); obj("label", v, f, "plastic", col, g, fix=False, smooth=False)
    # Platte: oben breit, in der Mitte tailliert, unten zwei kurze Stege zu den Griffen
    E = np.array([(0, .092), (.070, .092), (.098, .087), (.122, .090), (.134, .080), (.128, .062), (.108, .050), (.100, .030), (.100, -.020), (.104, -.050), (.122, -.070), (.126, -.090), (.110, -.096), (.088, -.082), (.060, -.076), (0, -.076)])
    O = [tuple(q) for q in E[1:-1]]
    for _ in range(2): O = [O[0]] + [(a[0] * t + b[0] * (1 - t), a[1] * t + b[1] * (1 - t)) for a, b in zip(O, O[1:]) for t in (.76, .24)] + [O[-1]]
    O = np.array(mir(O)); slab("carbon", O, -.008, .010, "carbon", BLACK, .0022); slab("front", O * (.955, .955), -.0115, -.006, "carbon", SILVER, .0012)
    slab("mitte", np.array(mir([(.030, .085), (.074, .085), (.082, .076), (.082, -.052), (.066, -.066), (.030, -.066)])), -.0135, -.010, "rubber", MB, .0015)
    # Anzeige: Fläche 92 mal 50 mm, Mitte 36 mm über der Lenkradmitte
    a, b, c, d = -.0465, .0465, .0110, .0615
    for x0, x1, z0, z1 in ((a - .007, b + .007, d, d + .0165), (a - .007, b + .007, c - .007, c), (a - .007, a, c - .001, d + .001), (b, b + .007, c - .001, d + .001)): box("frame", ((x0 + x1) / 2, -.0150, (z0 + z1) / 2), ((x1 - x0) / 2, .0040, (z1 - z0) / 2), "plastic", MB, group=g, bevel=.0010)
    obj("screen", [(a, -.0145, d), (b, -.0145, d), (b, -.0145, c), (a, -.0145, c)], [(0, 1, 2, 3)], "screen", (0, 0, 0), g, fix=False)
    for q in range(21): x, z = ((q - 7) * .0066, .0700) if q < 15 else ((-.0605 if q < 18 else .0605), .0560 - (q % 3) * .0085); disc((x, -.0186 if q < 15 else -.0132, z), .0027, .0026, (q / 32, 0, 0), "led", 14, .62, "led")
    for s in (-1, 1): box("ledrail", (s * .0605, -.0132, .0475), (.0045, .0012, .0135), "plastic", MB, group=g, bevel=.0008)
    label(0, -.0610, "ADLER  F2", .0085, CORAL, -.01375)
    # Acht Druckknöpfe
    RED, GRN, WHT, BLU, YEL, ORG = (.62, .012, .012), (.01, .34, .05), (.72, .73, .74), (.01, .08, .55), (.78, .50, .01), (.85, .20, .01)
    for x, z, col, t in ((-.088, .070, RED, "BOX"), (-.074, .000, WHT, "N"), (-.074, -.026, BLU, "FUNK"), (-.074, .026, ORG, "RADIO"), (.088, .070, GRN, "DRS"), (.074, .000, WHT, "OK"), (.074, -.026, YEL, "GELB"), (.074, .026, ORG, "LICHT")):
        y = -.0110 if abs(x) > .085 else -.0132; r = .0088 if abs(x) > .085 else .0066; disc((x, y, z), r + .0021, .0022, MB, "metal", 24, .9); disc((x, y - .0017, z), r, .0054, col, "plastic", 28, .6)
        if abs(x) > .085: label(x, z - .0150, t, y=y - .0008)
    # Drei Drehregler
    for x, z, r, col, t, ang in ((-.036, -.022, .0135, WHT, "DIFF", -.5), (0, -.022, .0135, ORG, "MOTOR", .2), (.036, -.022, .0135, BLU, "BREMSE", .7)):
        disc((x, -.0132, z), r * 1.12, .0014, col, "plastic", 36, .95, "ring"); disc((x, -.0145, z), r * .88, .0085, MB, "plastic", 36, .92); R = rot(ang, 'Y'); box("handle", (x, -.0245, z), (r * .24, .0040, r * .80), "plastic", (.02, .02, .022), R, .0016, group=g); box("arrow", np.array([x, -.0287, z]) + R @ np.array([0, 0, r * .42]), (.0008, .0003, r * .36), "plastic", WHT, R, 0, group=g)
        for q in range(12): R = rot(q * math.pi / 6, 'Y'); box("tick", np.array([x, -.0148, z]) + R @ np.array([0, 0, r * 1.0]), (.0004, .00015, .0011), "plastic", MB, R, 0, group=g)
        label(x, z - r - .0062, t, y=-.0138)
    for s in (-1, 1):
        S = np.array([s, 1, 1])
        for x, z in ((.0885, .040), (.108, -.078)): disc((s * x, -.0110, z), .0030, .0015, (.45, .45, .47), "metal", 12, .8, "screw")
        G = np.array([(.1290, -.001, .0800), (.1400, -.004, .0760), (.1475, -.007, .0600), (.1470, -.008, .0350), (.1455, -.008, .0050), (.1465, -.008, -.0250), (.1465, -.007, -.0550), (.1400, -.005, -.0820), (.1240, -.001, -.0960), (.1080, .001, -.0920)]) * S; rr = np.interp(np.arange(64), [0, 6, 14, 22, 34, 46, 56, 63], [.0100, .0150, .0180, .0162, .0178, .0185, .0150, .0090]); tube("grip", G, rr, "foam", (.045, .046, .050), 26, 1.05, 64, group=g)       # Wildleder statt Gummi
        tube("naht", G[1:9] + np.array([-s * .0172, -.004, 0]), .0009, "suit", CORAL, 6, steps=50, group=g)
        x, z = .1475, .057; disc((s * x, -.0225, z), .0070, .0030, MB, "metal", 24, .9); disc((s * x, -.0245, z), .0054, .0046, RED if s < 0 else BLU, "plastic", 24, .6)
        Q = smooth_outline([(s * x, z) for x, z in ((.060, .010), (.095, -.004), (.126, -.004), (.130, .030), (.130, .070), (.120, .092), (.100, .086), (.060, .050))][::s]); n = len(Q); pg = "paddle_l" if s < 0 else "paddle_r"
        obj("paddle", [(x, y, z) for y in (.020, .024) for x, z in Q], [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], "metal", (.30, .30, .32), pg, bevel=.0012)
        bc.glove(s, S)
    disc((0, .045, 0), .034, .034, (.05, .05, .055), "metal", 40, .9, "hub"); tube("column", [(0, .04, 0), (0, .22, 0)], .021, "carbon", BLACK, 18, group=g)


def wheels():
    RIM = (.10, .10, .11)
    for g, (x, y) in bc.HUB.items():
        s = 1 if x > 0 else -1; w = .305 if y > 0 else .375; c = (x, y, .36); h = w / 2
        T = [(-h + .012, .232), (-h - .004, .245), (-h - .012, .27), (-h - .014, .30), (-h - .006, .325), (-h + .012, .343), (-h + .032, .354), (-h * .5, .3595), (0, .3605), (h * .5, .3595), (h - .032, .354), (h - .012, .343), (h + .006, .325), (h + .014, .30), (h + .012, .27), (h + .004, .245), (h - .012, .232)]
        lathe("tyre", T, c, s, "tyre", BLACK, 96, group=g, sharp=60)
        # Offene Felge: Horn, tiefes Bett, zehn Speichen in fünf Paaren
        lathe("lip", [(h - .012, .234), (h - .002, .237), (h + .001, .230), (h - .004, .222), (h - .020, .216), (h - .050, .212), (-h + .03, .210), (-h + .012, .222), (-h + .008, .234)], c, s, "metal", RIM, 96, group=g, sharp=50)
        lathe("bett", [(-h + .008, .234), (-h + .03, .216), (h - .05, .218), (h - .012, .232)], c, s, "metal", (.05, .05, .055), 72, group=g)
        for q in range(10):
            a = (q // 2) * math.pi * 2 / 5 + (.17 if q % 2 else -.17); d = np.array([0, math.cos(a), math.sin(a)]); b = np.array([0, -math.sin(a), math.cos(a)]) * (.012 if q % 2 else -.012); X = np.array([s, 0, 0]); C = np.array(c)
            P = [C + X * (h - .062) + d * .036 - b * .8, C + X * (h - .046) + d * .080 - b * .3, C + X * (h - .030) + d * .150 + b * .4, C + X * (h - .022) + d * .216 + b]
            R = []
            for p, (u, v) in zip(P, ((.017, .016), (.0125, .015), (.0115, .012), (.0175, .010))):       # trapezförmiger Querschnitt, außen schmaler
                e = np.cross(X, d); R.append(np.array([p - e * u - X * v, p + e * u - X * v, p + e * u * .62 + X * v * .7, p - e * u * .62 + X * v * .7]))
            R = [R[0] * (1 - t) + R[1] * t for t in (0, .5)] + [R[1] * (1 - t) + R[2] * t for t in (0, .5)] + [R[2] * (1 - t) + R[3] * t for t in (0, .5, 1)]; loft("spoke", R, "metal", RIM, group=g, bevel=.0025, seg=2)
        lathe("nabe", [(h - .085, .058), (h - .050, .056), (h - .040, .046), (h - .040, .028)], c, s, "metal", RIM, 40, group=g); lathe("nut", [(h - .045, .034), (h - .022, .030), (h - .016, .025), (h - .022, .015), (h - .022, .0005)], c, s, "metal", (.55, .06, .04) if s > 0 else (.04, .10, .55), 24, group=g)
        for q in range(10): a = q * math.pi / 5; R = rot(a, 'X'); box("bolt", np.array(c) + R @ np.array([s * (h - .010), .2265, 0]), (.003, .0035, .0035), "metal", GREY, R, .001, group=g)
        m = h - .098; lathe("disc", [(m - .013, .075), (m - .013, .150), (m - .011, .152), (m + .011, .152), (m + .013, .150), (m + .013, .075)], c, s, "carbon", BLACK, 64, group=g, sharp=40)


def undersides():
    """Nach unten zeigende Lackflächen werden Sichtcarbon, sonst stünden dort die Schriften der Oberseite gespiegelt."""
    c = bpy.data.materials["carbon"]
    for o in PARTS["body"]:
        if o.name.split(".")[0] not in ("tub", "pod", "fw1", "fw2", "rw1", "rw2"): continue
        o.data.materials.append(c); k = len(o.data.materials) - 1; low = -.72 if o.name.startswith(("tub", "pod")) else -.2
        for q in o.data.polygons:
            if q.material_index == 0 and q.normal.z < low: q.material_index = k


def mesh():
    for ratio, path in ((1.0, "f2.glb"), (.21, "f2_quest.glb")):
        if ratio == 1.0 and "--schnell" in sys.argv: continue
        bpy.ops.wm.read_factory_settings(use_empty=True); PARTS.clear(); chassis(); sides(); wings(); bc.halo(); steering(); bc.driver(); wheels(); undersides(); bc.finish(ratio, path)


if __name__ == "__main__": mesh()
