class_name Tyres extends RefCounted
## Reifen eines Autos: Temperatur je Rad (vorn links, vorn rechts, hinten links, hinten rechts) und der Halt daraus. Zahlen: data/tyres.json

static var D := Prefs.data("tyres")
var heat := [0.0, 0.0, 0.0, 0.0]


func _init() -> void: fill(D.warm)


func fill(t: float) -> void: heat.fill(t)


static func hold(t: float) -> float:
	var h: Array = D.halt
	if t <= h[0][0]: return h[0][1]
	for i in range(1, h.size()):
		if t < h[i][0]: return remap(t, h[i - 1][0], h[i][0], h[i - 1][1], h[i][1])
	return h[-1][1]


## Halt des ganzen Autos, 1 = alle Reifen im Fenster
func grip() -> float: return (hold(heat[0]) + hold(heat[1]) + hold(heat[2]) + hold(heat[3])) * 0.25


## Heißer Gummi nimmt weniger Wärme auf, dadurch pendelt sich die Temperatur ein.
## lat: Querbeschleunigung (plus = Rechtskurve), a: Antrieb oder Bremse, beides in m/s²
func step(dt: float, v: float, lat: float, a: float, slide: bool) -> void:
	var most := Track.grip(v); var work := v / 50.0; var u := clampf(lat / most, -1.2, 1.2); var push: float = (maxf(a, 0.0) / Drivetrain.TRACTION) ** 2; var stop := minf(maxf(-a, 0.0) / (18.0 + 0.004 * v * v), 1.0) ** 2
	for i in 4:
		var outer := 0.5 + 0.35 * u * (1.0 if i % 2 == 0 else -1.0)
		var q: float = D.rollen + D.kurve * u * u * most / 20.0 * outer * 2.0 + (D.bremse_vorn * stop if i < 2 else D.bremse_hinten * stop + D.antrieb * push) + (D.rutschen if slide else 0.0)
		heat[i] += (q * work * clampf(remap(heat[i], 60.0, 130.0, 1.5, 0.35), 0.35, 1.5) - (heat[i] - D.luft) * D.kuehlen * (0.3 + v / 60.0)) * dt


## Farbe zur Temperatur: blau zu kalt, grün im Fenster, rot zu heiß
static func tint(t: float) -> Color:
	var h: Array = D.halt; var cold := Color(0.10, 0.45, 1.0); var good := Color(0.05, 0.85, 0.20); var hot := Color(1.0, 0.12, 0.04)
	return cold.lerp(good, smoothstep(h[0][0] + 8.0, h[1][0], t)) if t < h[1][0] else good.lerp(hot, smoothstep(h[2][0], h[3][0], t))
