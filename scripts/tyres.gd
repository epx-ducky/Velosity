class_name Tyres extends RefCounted
## Reifen eines Autos: Temperatur je Rad (vorn links, vorn rechts, hinten links, hinten rechts) und der Halt daraus. Zahlen: data/tyres.json

static var D := Prefs.data("tyres")
var heat := [0.0, 0.0, 0.0, 0.0]
var wear := [0.0, 0.0, 0.0, 0.0] ## 0 neu, 1 abgefahren
var kind := "mittel"
var bite := 1.0 ## dasselbe beim Beschleunigen
var firm := 1.0 ## Halt des Autos gegenüber dem Startwagen: mehr Halt belastet den Gummi nicht zusätzlich
var _span := INF ## Meter, die der Satz bei normaler Fahrt hält


func _init() -> void: fill(D.warm)


func fill(t: float) -> void: heat.fill(t)


## Neuer Satz. life: Meter, für die dauer = 1 gilt, INF ohne Verschleiß
func fit(k: String, life: float) -> void: kind = k; wear.fill(0.0); _span = life * float(Pit.D.sorten[k].dauer)


## Halt nach Verschleiß
static func left(w: float) -> float: return maxf(Pit.D.halt_mindestens, 1.0 - Pit.D.verlust * w * w)


static func hold(t: float) -> float:
	var h: Array = D.halt
	if t <= h[0][0]: return h[0][1]
	for i in range(1, h.size()):
		if t < h[i][0]: return remap(t, h[i - 1][0], h[i][0], h[i - 1][1], h[i][1])
	return h[-1][1]


## Halt des ganzen Autos, 1 = alle Reifen im Fenster
func grip() -> float:
	var g := 0.0
	for i in 4: g += hold(heat[i]) * left(wear[i])
	return g * 0.25 * float(Pit.D.sorten[kind].halt) * (lerpf(1.0, D.nass.regen if kind == "regen" else D.nass.glatt, Vehicle.nass) if Vehicle.nass > 0.0 else 1.0)


## Heißer Gummi nimmt weniger Wärme auf, dadurch pendelt sich die Temperatur ein.
## lat: Querbeschleunigung (plus = Rechtskurve), a: Antrieb oder Bremse, beides in m/s²
func step(dt: float, v: float, lat: float, a: float, slide: bool) -> void:
	var most := Track.grip(v) * firm; var load_ := minf(17.0 + 0.0046 * v * v, 47.0) * firm; var work := v / 50.0 * Wagen.waerme; var u := clampf(lat / most, -1.2, 1.2); var push: float = (maxf(a, 0.0) / (Drivetrain.TRACTION * bite)) ** 2; var stop := minf(maxf(-a, 0.0) / (Wagen.bremse + Wagen.bremse_v * v * v), 1.0) ** 2
	for i in 4:
		var outer := 0.5 + 0.35 * u * (1.0 if i % 2 == 0 else -1.0)
		var q: float = D.rollen + D.kurve * u * u * load_ / 20.0 * outer * 2.0 + (D.bremse_vorn * stop if i < 2 else D.bremse_hinten * stop + D.antrieb * push) + (D.rutschen if slide else 0.0)
		wear[i] += (0.55 + 0.45 * minf(q / D.arbeit, 3.0)) * v * dt / _span
		heat[i] += (q * work * clampf(remap(heat[i], 60.0, 130.0, 1.5, 0.35), 0.35, 1.5) - (heat[i] - D.luft) * D.kuehlen * (0.3 + v / 60.0)) * dt


## Farbe zur Temperatur: blau zu kalt, grün im Fenster, rot zu heiß
static func tint(t: float) -> Color:
	var h: Array = D.halt; var cold := Color(0.10, 0.45, 1.0); var good := Color(0.05, 0.85, 0.20); var hot := Color(1.0, 0.12, 0.04)
	return cold.lerp(good, smoothstep(h[0][0] + 8.0, h[1][0], t)) if t < h[1][0] else good.lerp(hot, smoothstep(h[2][0], h[3][0], t))
