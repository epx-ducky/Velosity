"""Tuning-Teile, Fahrzeugwerte und Meisterschaft für die Garage. Aufruf: python3 tools/build_tuning.py  (nur Standardbibliothek)
Rechnet für jeden Ausbau eine Runde auf der Ideallinie aus und legt danach das Tempo der Gegner fest.
Schreibt export/unreal/tuning/. Das Fahrmodell entspricht scripts/car.gd (Werte dort: 912 W/kg, Luftwiderstand 0,00117)."""
import csv, itertools, json, math, os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = os.path.join(ROOT, "export/unreal/tuning"); os.makedirs(OUT, exist_ok=True)

# Startwagen, bewusst schwächer als das bisherige Testauto
BASE = {"power_kw": 640.0, "mass_kg": 840.0, "drag": 0.96, "downforce": 3.35, "grip": 15.6, "brake": 16.0, "shift_s": 0.075}
# Je Stufe: (Name, Änderungen). "+": addieren, "*": multiplizieren. Stufen bauen aufeinander auf.
PARTS = {
    "Motor": [("Serienmotor", {}), ("Schärfere Nockenwellen", {"power_kw": 25}), ("Leichte Kolben", {"power_kw": 25}), ("Rennauspuff", {"power_kw": 25, "mass_kg": -3}), ("Hochdrehzahl-V12", {"power_kw": 30})],
    "Aerodynamik": [("Standardflügel", {}), ("Neuer Frontflügel", {"downforce": .18}), ("Überarbeiteter Unterboden", {"downforce": .20}), ("Schlanke Seitenkästen", {"downforce": .10, "drag": -.03}), ("Windkanal-Paket", {"downforce": .20, "drag": -.03})],
    "Reifen": [("Harte Reifen", {}), ("Mittlere Reifen", {"grip": .45}), ("Weiche Reifen", {"grip": .45}), ("Superweiche Reifen", {"grip": .45}), ("Qualifying-Mischung", {"grip": .45})],
    "Bremsen": [("Stahlbremsen", {}), ("Größere Scheiben", {"brake": .7}), ("Karbonbeläge", {"brake": .7}), ("Karbonscheiben", {"brake": .7}), ("Bremskühlung", {"brake": .7})],
    "Getriebe": [("Seriengetriebe", {}), ("Kürzere Schaltwege", {"shift_s": -.012}), ("Leichte Zahnräder", {"shift_s": -.012, "mass_kg": -2}), ("Doppelkupplung", {"shift_s": -.014}), ("Nahtloses Getriebe", {"shift_s": -.014})],
    "Gewicht": [("Standardbauweise", {}), ("Karbonteile", {"mass_kg": -10}), ("Titanschrauben", {"mass_kg": -9}), ("Leichtes Chassis", {"mass_kg": -9}), ("Magnesiumfelgen", {"mass_kg": -8})],
}
WING = {"downforce": .55, "drag": .13}  # Regler Flügel -1..1: wenig Abtrieb und schnell, viel Abtrieb und langsamer
GEAR = {"accel": .06, "vmax": .035}     # Regler Übersetzung -1..1: kurz (Antritt) bis lang (Endtempo)
WINS_PER_SEASON, UPGRADES_PER_WIN = 12, 2

line = list(csv.DictReader(open(os.path.join(ROOT, "export/unreal/track/racing_line.csv")))); K = [abs(float(r["CurvaturePerM"])) for r in line]; N = len(K)
# Krümmung leicht glätten, sonst bestimmen einzelne Messpunkte das Kurventempo
K = [sum(K[(i + j) % N] for j in range(-4, 5)) / 9 for i in range(N)]; DS = 4559.334 / N


def car(levels, wing=0., gear=0.):
    c = dict(BASE)
    for part, lv in levels.items():
        for _, ch in PARTS[part][1:lv + 1]:
            for k, v in ch.items(): c[k] += v
    c["downforce"] += WING["downforce"] * wing; c["drag"] += WING["drag"] * wing; c["accel"] = 1 - GEAR["accel"] * gear; c["gear"] = gear; return c


def lateral(c, v): return min(c["grip"] + c["downforce"] / c["mass_kg"] * v * v, 47.)
def push(c, v): return min(12.5 * c["grip"] / 17. * c["accel"], c["power_kw"] * 1000 * .985 / c["mass_kg"] / max(v, 1.)) - c["drag"] / c["mass_kg"] * v * v - .15
def stop(c, v): return min(c["brake"] + c["downforce"] / c["mass_kg"] * v * v * .85, 47.) + c["drag"] / c["mass_kg"] * v * v


def vmax(c):
    lo, hi = 20., 150.
    for _ in range(50): m = (lo + hi) / 2; lo, hi = (m, hi) if push(c, m) > 0 else (lo, m)
    return min(lo, 96. * (1 + GEAR["vmax"] * c["gear"]))  # Übersetzung begrenzt das Endtempo


def lap(c):
    top = vmax(c); v = []
    for k in K:
        lo, hi = 5., top
        if hi * hi * k > lateral(c, hi):
            for _ in range(30): m = (lo + hi) / 2; lo, hi = (m, hi) if m * m * k <= lateral(c, m) else (lo, m)
        else: lo = hi
        v.append(lo)
    share = lambda u, k: math.sqrt(max(0., 1 - min(1., u * u * k / lateral(c, u)) ** 2))  # Haftkreis
    for _ in range(2):
        for i in range(N): u = v[i - 1]; v[i] = min(v[i], math.sqrt(max(1., u * u + 2 * DS * min(push(c, u), max(.0, 12.5 * share(u, K[i - 1]))))))
        for i in range(N - 1, -1, -1): u = v[(i + 1) % N]; v[i] = min(v[i], math.sqrt(u * u + 2 * DS * stop(c, u) * share(u, K[(i + 1) % N])))
    shifts = 7 * sum(1 for i in range(N) if v[i] >= .8 * top > v[i - 1]) # grob: je lange Gerade einmal durchschalten
    return sum(DS / u for u in v) + shifts * c["shift_s"] * .6


def sprint(c, target):
    t = v = 0.
    while v < target and t < 60: v += push(c, v) * .005; t += .005
    return t + c["shift_s"] * sum(v > g for g in (21, 32, 43, 54, 64, 74, 84))


def specs(c): return {"vmax_kmh": round(vmax(c) * 3.6), "leistung_ps": round(c["power_kw"] * 1.35962), "gewicht_kg": round(c["mass_kg"]), "t_0_100_s": round(sprint(c, 27.78), 2), "t_0_200_s": round(sprint(c, 55.56), 2), "bremsweg_200_0_m": round(sum(v * .005 for v in brakes(c))), "kurven_g": round(lateral(c, 200 / 3.6) / 9.81, 2), "runde_ideal_s": round(lap(c), 2)}


def brakes(c):
    v = 55.56
    while v > 0: yield v; v -= stop(c, v) * .005


def best_next(lv):  # sinnvollster nächster Kauf, simuliert einen vernünftigen Spieler
    return min((p for p in PARTS if lv[p] < 4), key=lambda p: (lap(car({**lv, p: lv[p] + 1})), p))


zero = {p: 0 for p in PARTS}; full = {p: 4 for p in PARTS}; t0 = lap(car(zero)); rows = []
for p, steps in PARTS.items():
    for i, (name, ch) in enumerate(steps):
        a, b = car({**zero, p: max(0, i - 1)}), car({**zero, p: i})
        rows.append([f"{p}_{i}", p, i, name, *(ch.get(k, 0) for k in BASE), 0 if i == 0 else 1, round(lap(a) - lap(b), 3)])
with open(os.path.join(OUT, "parts.csv"), "w", newline="") as f: w = csv.writer(f); w.writerow(["Name", "Part", "Level", "Title", *BASE, "Cost", "LapGainS"]); w.writerows(rows)

# Meisterschaft: Gegner sind gegen den Wagen gerechnet, den man bis dahin haben kann
MARGIN = [1.075, 1.070, 1.064, 1.058, 1.053, 1.048, 1.043, 1.038, 1.034, 1.030, 1.026, 1.022]
lv, races, gain = dict(zero), [], []
for i in range(WINS_PER_SEASON):
    mine = lap(car(lv)); lead = mine * MARGIN[i]; races.append([f"Race_{i + 1:02d}", i + 1, 3 + i // 4, 7, min(5 + i // 3, 8), round(lead, 2), round(lead * 1.035, 2), UPGRADES_PER_WIN, round(mine, 2), round(vmax(car(lv)) * 3.6)]); gain.append(mine)
    for _ in range(UPGRADES_PER_WIN): lv[best_next(lv)] += 1
with open(os.path.join(OUT, "races.csv"), "w", newline="") as f: w = csv.writer(f); w.writerow(["Name", "Race", "Laps", "Opponents", "StartPosition", "FastestRivalLapS", "SlowestRivalLapS", "UpgradesForWin", "PlayerIdealLapS", "PlayerVmaxKmh"]); w.writerows(races)

json.dump({"basis": BASE, "regler": {"fluegel": WING, "uebersetzung": GEAR, "bereich": [-1, 1]}, "regeln": {"upgrades_pro_sieg": UPGRADES_PER_WIN, "kosten_je_stufe": 1, "umruesten_kostenlos": True, "bei_niederlage": "Rennen wiederholen, nichts geht verloren"},
           "lackierung": {"flaechen": ["Grundfarbe", "Akzentfarbe", "Halo", "Felgen", "Helm"], "lackarten": ["Glanz", "Metallic", "Matt", "Chrom"], "startnummer": [1, 99], "muster": ["Streifen", "Blitz", "Verlauf", "Karo", "Einfarbig"], "freischaltung": "alles von Anfang an frei"},
           "beispielwerte": {"startwagen": specs(car(zero)), "voll_ausgebaut": specs(car(full)), "voll_wenig_fluegel": specs(car(full, -1, 1)), "voll_viel_fluegel": specs(car(full, 1, -1))}}, open(os.path.join(OUT, "garage.json"), "w"), ensure_ascii=False, indent=1)

# ---------------------------------------------------------------- Selbsttest
S = json.load(open(os.path.join(OUT, "garage.json")))["beispielwerte"]
for k, v in S.items(): print(f"{k:20s}", v)
for r in races: print(*r)
print("Gewinn je Teil über alle Stufen:", {p: round(t0 - lap(car({**zero, p: 4})), 2) for p in PARTS})
assert all(r[-1] > 0 for r in rows if r[2]), "Ein Teil macht den Wagen nicht schneller"
assert lv == full, "Nach der Meisterschaft ist nicht alles ausgebaut"
assert all(a > b for a, b in itertools.pairwise(gain)) and all(races[i][5] > races[i + 1][5] for i in range(11)), "Rennen werden nicht schneller"
assert S["voll_wenig_fluegel"]["vmax_kmh"] > S["voll_ausgebaut"]["vmax_kmh"] > S["voll_viel_fluegel"]["vmax_kmh"], "Regler ohne Abwägung"
assert all(1 <= r[4] <= r[3] + 1 for r in races), "Startplatz gibt es nicht"
print("TUNING OK")
