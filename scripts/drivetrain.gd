class_name Drivetrain extends RefCounted
## Motor und Getriebe: Drehmomentkurve, Gänge, Begrenzer, Schaltpunkte. Werte setzt Wagen.waehle(), Formel 1: data/drivetrain.json, für Unreal: export/unreal/tuning/drivetrain.json

signal shifted(up: bool)
signal denied
signal graded(text: String, good: bool) ## Rückmeldung nach dem Hochschalten von Hand

static var D := {} ## alle Zahlen, gesetzt von Wagen.waehle(): data/drivetrain.json oder data/wagen
static var POWER := 0.0 ## Spitzenleistung W/kg
static var TRACTION := 12.5 ## größte Beschleunigung aus Reifenhaftung, m/s²
static var DRAG := 0.0
static var GEARS: Array = [] ## Tempo in m/s bei LIMIT
static var TOP := 8 ## höchster Gang
static var REVERSE := 10.0
static var IDLE := 4000.0
static var LIMIT := 9600.0
static var OVERREV := 10000.0 ## Runterschalten darüber wird verweigert
static var BOUNCE := 0.05
static var S := {}
const SOFT := 15.0 ## so früh greift der Begrenzer
static var TORQUE: Array = []


## Motor und Getriebe einer Fahrzeugklasse
static func use(d: Dictionary) -> void:
	D = d; POWER = D.leistung_w_kg; TRACTION = D.reifen_beschleunigung; DRAG = D.luftwiderstand; GEARS = D.gang_tempo; TOP = GEARS.size(); REVERSE = D.rueckwaerts_tempo; IDLE = D.leerlauf; LIMIT = D.begrenzer; OVERREV = D.runterschalten_hoechstens; BOUNCE = D.begrenzer_aussetzer; S = D.schalten
	TORQUE = D.drehmoment.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1])); _peak = 0.0; yellow = []; red = []


var gear := 1 ## -1 rückwärts, 1 bis TOP
var rpm := IDLE ## angezeigte Drehzahl
var auto := false
var cut := 0.0
var bounce := 0.0
var bounces := 0
var strong := 1.0 ## Zug gegenüber der Vorgabe, dazu Länge der Gänge und Dauer der Gangwechsel (Tuning, nur eigenes Auto)
var long := 1.0
var quick := 1.0
var lean := 0.0 ## Abstimmung: plus = weniger Zug aus dem Stand, mehr bei Höchsttempo
var lo: Array[float] ## yellow und red dieses Autos
var hi: Array[float]
var _hot := 0.0
var _gas := 0.0
static var yellow: Array[float] = [] ## Drehzahl des ersten gelben Punkts (6) je Gang, der letzte ohne
static var red: Array[float] = [] ## Drehzahl des ersten roten Punkts (11): zu spät
static var _peak := 0.0


func _init() -> void:
	if GEARS.is_empty(): Wagen.waehle(Wagen.id)
	if yellow.is_empty(): var p := _plan(); yellow = p[0]; red = p[1]
	lo = yellow; hi = red


func tune(strong_: float, long_: float, quick_: float, air: float, lean_ := 0.0, most := TRACTION) -> void:
	lean = lean_;
	strong = strong_; long = long_; quick = quick_; var p := _plan(strong, long, air, most); lo = p[0]; hi = p[1]


## Drehzahl und Zug dieses Autos
func at_revs(v: float, g: int) -> float: return revs(v / long, g)
func force(v: float, g: int) -> float: return pull(v / long, g) * strong / long * (1.0 - lean * (1.0 - 2.0 * minf(v / (float(GEARS[-1]) * long), 1.0)))


static func torque(r: float) -> float:
	for i in range(1, TORQUE.size()):
		if r <= TORQUE[i].x: return remap(r, TORQUE[i - 1].x, TORQUE[i].x, TORQUE[i - 1].y, TORQUE[i].y)
	return TORQUE[-1].y


static func revs(v: float, g: int) -> float: return absf(v) / (REVERSE if g < 0 else GEARS[g - 1]) * LIMIT


## Beschleunigung bei Vollgas ohne Reifengrenze, m/s²
static func pull(v: float, g: int) -> float: return POWER * torque(revs(v, g)) * LIMIT / (_peak * GEARS[g - 1])


## Rot beginnt bei rot_ab, in kurzen Gängen früher (rot_dauer vor dem Begrenzer). Gelb leuchtet davor mindestens gelb_dauer.
static func _plan(s := 1.0, l_ := 1.0, air := DRAG, most := TRACTION) -> Array:
	var y_: Array[float] = []; var r_: Array[float] = []
	for r in range(int(LIMIT * 0.4), int(LIMIT) + 1, 20): _peak = maxf(_peak, torque(r) * r)
	var l: Dictionary = D.leuchten
	for g in range(1, TOP):
		r_.append(minf(D.rot_ab, _back(LIMIT - SOFT, g, l.rot_dauer, s, l_, air, most))); y_.append(minf(r_[-1] - l.gelb_breite_mindestens, _back(r_[-1], g, l.gelb_dauer, s, l_, air, most)))
	return [y_, r_]


## Drehzahl, die im Gang g bei Vollgas `sec` Sekunden vor r anliegt
static func _back(r: float, g: int, sec: float, s: float, l: float, air: float, most: float) -> float:
	var v: float = GEARS[g - 1] * r / LIMIT * l
	while sec > 0.0: v -= maxf(minf(pull(v / l, g) * s / l, most) - air * v * v, 0.05) * 0.002; sec -= 0.002
	return revs(v / l, g)


## Zahl der leuchtenden Punkte, 0 bis 15: 1 bis 5 grün, 6 bis 10 gelb, ab 11 rot. Bester Schaltpunkt: 10 leuchtet.
func dots() -> int:
	if limiting(): return 15
	if gear < 1 or gear >= TOP: return clampi(int((rpm - D.leuchten.gruen_ab) / (LIMIT - D.leuchten.gruen_ab) * 5.0) + 1, 0, 5) # letzter Gang: kein Schaltsignal
	var y := lo[gear - 1]; var r := hi[gear - 1]; var from := minf(D.leuchten.gruen_ab, y - 1000.0)
	if rpm < from: return 0
	if rpm < y: return 1 + int((rpm - from) / (y - from) * 5.0)
	return 6 + int((rpm - y) / (r - y) * 5.0) if rpm < r else mini(15, 11 + int((rpm - r) / (LIMIT - 30.0 - r) * 5.0))


## passender Gang für ein Tempo, zum Einsetzen mitten in der Fahrt
func pick(v: float) -> void:
	gear = 1; while gear < TOP and at_revs(v, gear) > LIMIT * 0.86: gear += 1
	rpm = maxf(at_revs(v, gear), IDLE)


func limiting() -> bool: return _hot > 0.0 and gear in range(1, TOP)


## Runterschalten lohnt, ohne dass gleich wieder hochgeschaltet werden müsste
func can_drop(v: float) -> bool: return at_revs(v, gear - 1) < minf(LIMIT * 0.8646, 0.9 * lerpf(lo[gear - 2], hi[gear - 2], (S.automatik_ab_punkt - 6.0) / 5.0))


func shift(up: bool, v: float) -> void:
	if cut > 0.0: return
	if up:
		if gear == TOP: return
		if gear < 0 and v < -1.5: denied.emit(); return
		var lit := dots(); var pulling := gear > 0 and _gas > 0.5
		cut = quick * (S.automatik if auto else S.gelb if not pulling else S.rot if lit > 10 else S.perfekt if lit > 8 else S.gelb if lit > 5 else S.gruen)
		if pulling and not auto: graded.emit("Zu spät" if lit > 10 else "Perfekt" if lit > 8 else "Zu früh", lit in [9, 10])
		gear = 1 if gear < 0 else gear + 1
	elif gear < 0: return
	elif gear == 1:
		if absf(v) > 1.5: denied.emit(); return
		gear = -1
	else:
		if at_revs(v, gear - 1) > OVERREV: denied.emit(); return
		gear -= 1; cut = quick * (S.automatik_runter if auto else S.runter)
	shifted.emit(up)


## Ein Rechenschritt. v ist das Tempo nach vorn. Gibt die Antriebsbeschleunigung in m/s² zurück.
func step(dt: float, v: float, gas: float, traction: float) -> float:
	_gas = gas; cut = maxf(0.0, cut - dt); _hot = maxf(0.0, _hot - dt); bounce = maxf(0.0, bounce - dt)
	if auto and cut <= 0.0 and gear > 0:
		if gear < TOP and dots() >= int(S.automatik_ab_punkt): shift(true, v)
		elif gear > 1 and can_drop(v) and (gas < 0.5 or at_revs(v, gear) < LIMIT * 0.6458): shift(false, v)
	var raw := at_revs(v, gear)
	if raw >= LIMIT - SOFT and gas > 0.05 and bounce <= 0.0: bounce = BOUNCE; _hot = 0.15; bounces += 1
	var show_ := maxf(raw, IDLE + ((LIMIT - IDLE) * 0.4643 * gas if absf(v) < 9.0 and absi(gear) == 1 else 0.0))
	rpm = lerpf(rpm, minf(show_, OVERREV + 200.0) * (0.965 if bounce > 0.0 else 1.0), 1.0 - exp(-dt * 38.0))
	var drag: float = (S.motorbremse_automatik if auto else S.motorbremse_manuell) * minf(raw / LIMIT, 1.5) * (1.0 - gas) # Motorbremse
	if gear < 0: return (-gas * 5.0 if v > -REVERSE else 0.0) - signf(v) * minf(drag, absf(v) / dt)
	if cut > 0.0 or bounce > 0.0: return 0.0
	var late: float = 1.0 if gear >= TOP else lerpf(1.0, S.leistung_am_ende_von_rot, clampf((raw - hi[gear - 1]) / (LIMIT - hi[gear - 1]), 0.0, 1.0)) # im Rot fällt die Leistung
	return gas * late * minf(traction, force(maxf(v, 0.0), gear) if v > 9.0 or gear > 1 else INF) - signf(v) * minf(drag, absf(v) / dt)
