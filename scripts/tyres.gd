class_name Tyres extends RefCounted
## Reifen eines Autos: Temperatur je Rad (vorn links, vorn rechts, hinten links, hinten rechts) und der Halt daraus. Zahlen: data/tyres.json

static var D := Prefs.data("tyres")
static var water := 0.0 ## Wasser auf der Strecke 0 bis 1, stellt das Wetter ein
var heat := [0.0, 0.0, 0.0, 0.0]
var wear := [0.0, 0.0, 0.0, 0.0] ## 0 neu, 1 abgefahren
var kind := "mittel"
var bite := 1.0 ## dasselbe beim Beschleunigen
var firm := 1.0 ## Halt des Autos gegenüber dem Startwagen: mehr Halt belastet den Gummi nicht zusätzlich
var _span := INF ## Meter, die der Satz bei normaler Fahrt hält


func _init() -> void: fill(D.warm)


func fill(t: float) -> void: heat.fill(t)


## Neuer Satz. life: Meter, für die dauer = 1 gilt, INF ohne Verschleiß
func fit(k: String, life: float) -> void: kind = k; wear.fill(0.0); _span = life * last(k)


## Anteil des Rennens, den ein Satz hält: Regenreifen überhitzen auf trockener Strecke und lösen sich schnell auf
static func last(k: String) -> float: return float(Pit.D.sorten[k].dauer) * (lerpf(0.3, 1.0, clampf(water / 0.3, 0.0, 1.0)) if rainy(k) else 1.0)


## Anteil des Halts, den eine Sorte bei dieser Nässe behält
static func wet(k: String) -> float:
	var a: Array = Pit.D.sorten[k].nass; return lerpf(a[0], a[1], water / 0.45) if water < 0.45 else lerpf(a[1], a[2], (water - 0.45) / 0.55)


static func rainy(k: String) -> bool: return Pit.D.sorten[k].has("profil")


## Halt, mit dem heute alle rechnen: der passende Reifen auf dieser Strecke, trocken 1
static func base() -> float: var k := suited(); return wet(k) * float(Pit.D.sorten[k].halt) if k != "" else 1.0


## Passender Regenreifen, leer bei trockener Strecke
static func suited() -> String: return "" if water < 0.05 else "inter" if water < 0.7 else "regen"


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
	return g * 0.25 * float(Pit.D.sorten[kind].halt) * wet(kind)


## Heißer Gummi nimmt weniger Wärme auf, dadurch pendelt sich die Temperatur ein.
## lat: Querbeschleunigung (plus = Rechtskurve), a: Antrieb oder Bremse, beides in m/s²
func step(dt: float, v: float, lat: float, a: float, slide: bool) -> void:
	var wet_ := base(); var most := Track.grip(v) * firm * wet_; var work := v / 50.0; var u := clampf(lat / most, -1.2, 1.2); var push: float = (maxf(a, 0.0) / (Drivetrain.TRACTION * bite * wet_)) ** 2; var stop := minf(maxf(-a, 0.0) / ((18.0 + 0.004 * v * v) * wet_), 1.0) ** 2
	for i in 4:
		var outer := 0.5 + 0.35 * u * (1.0 if i % 2 == 0 else -1.0)
		var q: float = D.rollen + D.kurve * u * u * most / wet_ / 20.0 * outer * 2.0 + (D.bremse_vorn * stop if i < 2 else D.bremse_hinten * stop + D.antrieb * push) + (D.rutschen if slide else 0.0)
		wear[i] += (0.55 + 0.45 * minf(q / D.arbeit, 3.0)) * v * dt / _span
		heat[i] += (q * work * clampf(remap(heat[i], 60.0, 130.0, 1.5, 0.35), 0.35, 1.5) - (heat[i] - D.luft) * D.kuehlen * (0.3 + v / 60.0)) * dt


## Farbe zur Temperatur: blau zu kalt, grün im Fenster, rot zu heiß
static func tint(t: float) -> Color:
	var h: Array = D.halt; var cold := Color(0.10, 0.45, 1.0); var good := Color(0.05, 0.85, 0.20); var hot := Color(1.0, 0.12, 0.04)
	return cold.lerp(good, smoothstep(h[0][0] + 8.0, h[1][0], t)) if t < h[1][0] else good.lerp(hot, smoothstep(h[2][0], h[3][0], t))
