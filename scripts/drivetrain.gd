class_name Drivetrain extends RefCounted
## Motor und Getriebe: Drehmomentkurve, acht Gänge, Begrenzer, Schaltpunkte. Werte für Unreal: export/unreal/tuning/drivetrain.json

signal shifted(up: bool)
signal denied

const POWER := 912.0 ## Spitzenleistung W/kg
const TRACTION := 12.5 ## größte Beschleunigung aus Reifenhaftung, m/s²
const DRAG := 0.00117
const GEARS: Array[float] = [21.0, 32.0, 43.0, 54.0, 64.0, 74.0, 84.0, 95.0] ## Tempo in m/s bei LIMIT
const REVERSE := 10.0
const IDLE := 4000.0
const RED := 9000.0
const LIMIT := 9600.0
const OVERREV := 10000.0 ## Runterschalten darüber wird verweigert
const CUT_UP := 0.06
const CUT_DOWN := 0.03
const BOUNCE := 0.055 ## Zugunterbrechung am Begrenzer
const SOFT := 15.0 ## so früh greift der Begrenzer
const REACT := 0.3 ## Sekunden zwischen erstem gelben Licht und Begrenzer
const LIGHTS_FROM := 6000.0
const TORQUE: Array[Vector2] = [Vector2(0, 0.15), Vector2(2000, 0.40), Vector2(4000, 0.76), Vector2(5000, 0.87), Vector2(6000, 0.95), Vector2(7000, 1.0), Vector2(8000, 1.0), Vector2(8600, 0.98), Vector2(9000, 0.95), Vector2(9600, 0.86), Vector2(10400, 0.6)]

var gear := 1 ## -1 rückwärts, 1 bis 8
var rpm := IDLE ## angezeigte Drehzahl
var auto := false
var cut := 0.0
var bounce := 0.0
var bounces := 0
var _hot := 0.0
static var yellow: Array[float] = [] ## Drehzahl des ersten gelben Lichts je Gang, Gang 8 ohne
static var _peak := 0.0


func _init() -> void:
	if yellow.is_empty(): _plan()


static func torque(r: float) -> float:
	for i in range(1, TORQUE.size()):
		if r <= TORQUE[i].x: return remap(r, TORQUE[i - 1].x, TORQUE[i].x, TORQUE[i - 1].y, TORQUE[i].y)
	return TORQUE[-1].y


static func revs(v: float, g: int) -> float: return absf(v) / (REVERSE if g < 0 else GEARS[g - 1]) * LIMIT


## Beschleunigung bei Vollgas ohne Reifengrenze, m/s²
static func pull(v: float, g: int) -> float: return POWER * torque(revs(v, g)) * LIMIT / (_peak * GEARS[g - 1])


## Bester Schaltpunkt (gleiche Zugkraft im nächsten Gang), aber mindestens REACT Sekunden vor dem Begrenzer
static func _plan() -> void:
	for r in range(4000, 9601, 20): _peak = maxf(_peak, torque(r) * r)
	for g in range(1, 8):
		var best := LIMIT; var r := RED - 1000.0
		while r < LIMIT:
			var v := r / LIMIT * GEARS[g - 1]
			if minf(pull(v, g), TRACTION) < minf(pull(v, g + 1), TRACTION) and pull(v, g) < TRACTION: best = r; break
			r += 10.0
		var v2 := GEARS[g - 1] * (LIMIT - SOFT) / LIMIT; var t := 0.0
		while t < REACT + 0.04: # 0,04 s hinkt die Anzeige nach
			v2 -= maxf(minf(pull(v2, g), TRACTION) - DRAG * v2 * v2, 0.05) * 0.002; t += 0.002
		yellow.append(minf(best, revs(v2, g)))


## Zahl der leuchtenden Punkte, 0 bis 15. Ab 11 (gelb) schalten.
func dots() -> int:
	if limiting(): return 15
	if rpm < LIGHTS_FROM: return 0
	if gear < 1 or gear > 7: return mini(10, 1 + int((rpm - LIGHTS_FROM) / (LIMIT - LIGHTS_FROM) * 10.0)) # letzter Gang: kein Schaltsignal
	var y := yellow[gear - 1]
	return 1 + int((rpm - LIGHTS_FROM) / (y - LIGHTS_FROM) * 10.0) if rpm < y else mini(15, 11 + int((rpm - y) / (LIMIT - 30.0 - y) * 5.0))


func limiting() -> bool: return _hot > 0.0 and gear in range(1, 8)


func shift(up: bool, v: float) -> void:
	if cut > 0.0: return
	if up:
		if gear == 8: return
		if gear < 0 and v < -1.5: denied.emit(); return
		gear = 1 if gear < 0 else gear + 1; cut = CUT_UP
	elif gear < 0: return
	elif gear == 1:
		if absf(v) > 1.5: denied.emit(); return
		gear = -1
	else:
		if revs(v, gear - 1) > OVERREV: denied.emit(); return
		gear -= 1; cut = CUT_DOWN
	shifted.emit(up)


## Ein Rechenschritt. v ist das Tempo nach vorn. Gibt die Antriebsbeschleunigung in m/s² zurück.
func step(dt: float, v: float, gas: float, traction: float) -> float:
	cut = maxf(0.0, cut - dt); _hot = maxf(0.0, _hot - dt); bounce = maxf(0.0, bounce - dt)
	if auto and cut <= 0.0 and gear > 0:
		if gear < 8 and revs(v, gear) > (yellow[gear - 1] + LIMIT) * 0.5: shift(true, v)
		elif gear > 1 and revs(v, gear - 1) < 8300.0 and (gas < 0.5 or revs(v, gear) < 6200.0): shift(false, v)
	var raw := revs(v, gear)
	if raw >= LIMIT - SOFT and gas > 0.05 and bounce <= 0.0: bounce = BOUNCE; _hot = 0.15; bounces += 1
	var show_ := maxf(raw, IDLE + (2600.0 * gas if absf(v) < 9.0 and absi(gear) == 1 else 0.0))
	rpm = lerpf(rpm, minf(show_, OVERREV + 200.0) * (0.965 if bounce > 0.0 else 1.0), 1.0 - exp(-dt * 38.0))
	var drag := 1.6 * minf(raw / LIMIT, 1.5) * (1.0 - gas) # Motorbremse
	if gear < 0: return (-gas * 5.0 if v > -REVERSE else 0.0) - signf(v) * minf(drag, absf(v) / dt)
	if cut > 0.0 or bounce > 0.0: return 0.0
	return gas * minf(traction, pull(maxf(v, 0.0), gear) if v > 9.0 or gear > 1 else INF) - signf(v) * minf(drag, absf(v) / dt)
