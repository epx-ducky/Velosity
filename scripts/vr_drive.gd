class_name VrDrive extends RefCounted
## Fahren mit den zwei Controllern: aus Stick, Trigger und Handhaltung werden ruhige Werte für Lenkung, Gas und Bremse.
## Kleine Bewegungen werden geglättet, schnelle kommen fast ohne Verzögerung durch. Bei jeder Bildrate gleich.

const WAYS := {"ruhig": "Stick ruhig", "normal": "Stick normal", "direkt": "Stick direkt", "haende": "Mit den Händen"} ## Einstellung Lenken
const FEEL := {"ruhig": [1.8, 3.4], "normal": [1.45, 4.8], "direkt": [1.1, 7.5]} ## Kennlinie und Einschläge je Sekunde bei hohem Tempo
const DEAD := 0.09 ## so weit darf ein losgelassener Stick danebenstehen
const FULL := 0.94 ## ab hier voller Einschlag, der Rand des Sticks ist nicht überall gleich weit weg
const TURN := deg_to_rad(65.0) ## Drehung der Hände für vollen Einschlag
const REST := deg_to_rad(1.5)

var steer := 0.0
var gas := 0.0
var brake := 0.0
var _soft := 0.0 ## geglätteter Wunsch
var _was := 0.0
var _rate := 0.0
var _angle := 0.0
var _blind := 0.0 ## Sekunden ohne brauchbare Handposition


func clear() -> void: steer = 0.0; gas = 0.0; brake = 0.0; _soft = 0.0; _was = 0.0; _rate = 0.0; _angle = 0.0; _blind = 0.0


## Stick: Mitte ruhig, bei hohem Tempo feiner
static func bend(x: float, v: float, way: String) -> float:
	var a := clampf((absf(x) - DEAD) / (FULL - DEAD), 0.0, 1.0); return signf(x) * a ** (float(FEEL[way][0]) + lerpf(-0.15, 0.3, smoothstep(15.0, 80.0, v)))


func stick(x: float, v: float, way: String, delta: float) -> void:
	_turn(bend(x, v, way), float(FEEL[way][1]) * lerpf(1.6, 1.0, smoothstep(15.0, 80.0, v)), delta)


## Beide Controller wie ein Lenkrad halten: es zählt, wie schief die Linie von Hand zu Hand steht. l und r in Metern, von der Sitzposition aus
func hands(l: Vector3, r: Vector3, seen: bool, v: float, delta: float) -> void:
	var d := r - l; var want := _was
	if seen and d.length() > 0.10:
		var a := -atan2(d.y, Vector2(d.x, d.z).length() * (1.0 if d.x >= 0.0 else -1.0))
		if absf(a) > 2.2 and a * _angle < 0.0: a = signf(_angle) * PI # über Kopf nicht auf die andere Seite springen
		_angle = a; _blind = 0.0; var k := clampf((absf(a) - REST) / (TURN - REST), 0.0, 1.0); want = signf(a) * k ** lerpf(1.1, 1.35, smoothstep(15.0, 80.0, v))
	else:
		_blind += delta; if _blind > 0.3: want = move_toward(want, 0.0, delta * 2.0) # Hand kurz verdeckt: Einschlag halten, dann geradeaus
	_turn(want, lerpf(11.0, 7.5, smoothstep(15.0, 80.0, v)), delta)


func _turn(want: float, quick: float, delta: float) -> void:
	if delta <= 0.0: return
	_rate = lerpf(_rate, (want - _was) / delta, 1.0 - exp(-delta * 40.0)); _was = want
	_soft = lerpf(_soft, want, 1.0 - exp(-delta * TAU * (5.0 + 2.5 * maxf(absf(_rate) - 1.6, 0.0)))) # wer ruhig hält, bekommt Ruhe, wer schnell lenkt, keine Verzögerung
	steer = move_toward(steer, _soft, delta * quick * (1.35 if absf(_soft) < absf(steer) else 1.0))
	if want == 0.0 and absf(steer) < 0.002: steer = 0.0


## Trigger: leichtes Auflegen des Fingers zählt nicht, voll ist kurz vor dem Anschlag. Die Bremse ist am Anfang feiner.
func pedals(right: float, left: float, delta: float) -> void:
	gas = move_toward(gas, clampf((right - 0.05) / 0.88, 0.0, 1.0) ** 1.15, delta * 16.0); brake = move_toward(brake, clampf((left - 0.05) / 0.88, 0.0, 1.0) ** 1.4, delta * 16.0)
