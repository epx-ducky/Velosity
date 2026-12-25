class_name VrSeat extends RefCounted
## Setzt den Kopf in der Brille genau auf den Sitz, egal wo und wie hoch man wirklich sitzt oder steht.
## Rechnet nur mit frischen, ruhigen Messungen: kurz nach dem Aufsetzen oder der Meta-Taste ist die gemeldete Kopfposition noch die alte.

const ROOM := AABB(Vector3(-0.11, -0.05, -0.28), Vector3(0.22, 0.27, 0.36)) ## so weit dürfen sich die Augen vom Sollpunkt bewegen, dahinter kommt die Karosserie
const AWAY := 0.25 ## so weit außerhalb ist es kein Vorbeugen mehr, dann sitzt man woanders
const TURNED := deg_to_rad(40.0)

var frame := Transform3D.IDENTITY ## von der Messung der Brille zum Sitz, Augen am Sollpunkt = 0
var push := Vector3.ZERO ## hält die Augen im freien Raum
var waiting := false
var count := 0 ## wie oft gesetzt
var _turn := false ## auch die Blickrichtung neu setzen
var _hold := 0.0
var _since := 0.0
var _far := 0.0
var _calm := 0.0
var _was := Transform3D.IDENTITY
var _known := false


## Neu setzen, sobald der Kopf ruhig ist, frühestens nach hold Sekunden. turn: auch die Blickrichtung
func ask(turn: bool, hold := 0.0) -> void:
	_turn = turn or waiting and _turn; _hold = maxf(hold, _hold if waiting else 0.0); waiting = true; _since = 0.0


## Neue Strecke geladen: Lage behalten, Bewegung neu messen
func fresh() -> void: _known = false; _calm = 0.0; push = Vector3.ZERO


func eyes() -> Transform3D: return Transform3D(Basis(), push) * frame


## Jedes Bild. valid: die Brille kennt die Lage des Kopfes, inside: im Cockpit, wo Karosserie um einen herum ist
func step(head: Transform3D, valid: bool, inside: bool, delta: float) -> void:
	if not valid: _known = false; _calm = 0.0; return
	if _known and delta > 0.0:
		var way := head.origin.distance_to(_was.origin); var spun := absf(angle_difference(_yaw(head), _yaw(_was)))
		if way > 0.12 and way / delta > 6.0 or spun > 0.5 and spun / delta > 25.0 and absf(head.basis.z.y) < 0.8: ask(true, 0.1); _calm = 0.0 # so schnell bewegt sich kein Kopf: die Brille misst ab jetzt von einem anderen Punkt aus
		_calm = _calm + delta if way / delta < 0.15 else 0.0
	_was = head; _known = true
	if waiting:
		_since += delta
		if _since >= _hold and (_calm >= 0.12 and absf(head.basis.z.y) < 0.8 or _since > _hold + 1.2): put(head, _turn)
	var at := (frame * head).origin; push = Vector3.ZERO
	if not inside: _far = 0.0; return
	push = at.clamp(ROOM.position, ROOM.end) - at; _far = _far + delta if push.length() > AWAY else 0.0
	if _far > 0.8 and not waiting: ask(false) # aufgestanden oder umgesetzt


## Sofort setzen. Ohne turn bleibt die Blickrichtung, außer man sitzt deutlich verdreht
func put(head: Transform3D, turn: bool) -> void:
	var yaw := _yaw(head); var now := _yaw(Transform3D(frame.basis, Vector3.ZERO)); if not turn and absf(angle_difference(-now, yaw)) < TURNED: yaw = -now
	var b := Basis(Vector3.UP, -yaw); frame = Transform3D(b, -(b * head.origin)); push = Vector3.ZERO; waiting = false; _hold = 0.0; _far = 0.0; count += 1


## Blickrichtung in der Ebene. Schaut man steil nach unten oder oben, zählt die Oberkante des Kopfes
static func _yaw(t: Transform3D) -> float:
	var z := t.basis.z
	if absf(z.y) > 0.9: z = t.basis.y * signf(z.y)
	return atan2(z.x, z.z)
