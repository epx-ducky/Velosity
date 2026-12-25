class_name DriverArms extends RefCounted
## Arme des Fahrers: Die Hände sitzen fest an den Griffen, Ellbogen und Schulter folgen mit festen Längen.

const REACH := 0.545 ## ab diesem Abstand kommt die Schulter mit nach vorn
const GRIP := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)) ## Griffpose des Controllers, wenn die Faust das Lenkrad hält
const LOCK := deg_to_rad(55.0) ## voller Einschlag in langsamen Kurven
const FAST := deg_to_rad(24.0) ## voller Einschlag bei hohem Tempo
const PULL := 0.24 ## Zeigefinger an der Schaltwippe, Bogenmaß


## Lenkrad mit Trägheit: folgt weich, ohne Überschwingen und nie schneller, als Arme es drehen können. Bei jeder Bildrate gleich.
class Wheel extends RefCounted:
	const QUICK := 15.0
	const TOP := deg_to_rad(300.0) ## je Sekunde
	var at := 0.0
	var _v := 0.0

	func follow(to: float, delta: float) -> void:
		if delta >= 0.5: at = to; _v = 0.0; return
		var d := clampf(at - to, -TOP * 2.0 / QUICK, TOP * 2.0 / QUICK); var goal := at - d; var k := (_v + QUICK * d) * delta; var e := exp(-QUICK * delta)
		_v = (_v - QUICK * k) * e; at = goal + (d + k) * e


## Sichtbarer Winkel des Lenkrads: weit in langsamen, wenig in schnellen Kurven
static func angle(steer: float, v: float) -> float: return steer * lerpf(LOCK, FAST, smoothstep(14.0, 75.0, v))


var _skel: Skeleton3D
var _steer_rest: Transform3D
var _sides: Array[Dictionary] = []


## Beim Erzeugen muss das Lenkrad geradeaus stehen
func _init(body: Node3D) -> void:
	_steer_rest = (body.find_child("steer") as Node3D).transform; _skel = body.find_child("arm_r").get_parent() as Skeleton3D
	for k: String in ["_l", "_r"]:
		var d := {"side": -1.0 if k == "_l" else 1.0}
		for n: String in ["upper", "fore", "twist", "hand", "finger"]: var b := _skel.find_bone(n + k); d[n] = b; d[n + "_rest"] = _skel.get_bone_global_rest(b)
		var a: Vector3 = d.upper_rest.origin; var e: Vector3 = d.fore_rest.origin; var w: Vector3 = d.hand_rest.origin
		d.merge({"a": a, "w": w, "l1": a.distance_to(e), "l2": e.distance_to(w), "upper_in": _frame(e - a, w - e).inverse(), "fore_in": _frame(w - e, e - a, true).inverse(), "axis": (w - e).normalized(), "e": e})
		d.pole = (e - a).slide((w - a).normalized()).normalized(); _sides.append(d)


## Achsen eines Knochens: Richtung und Scharnier des Ellbogens
static func _frame(along: Vector3, other: Vector3, second := false) -> Basis:
	var y := along.normalized(); var x := (other.cross(along) if second else along.cross(other)).normalized(); return Basis(x, y, x.cross(y))


## Haltung zur Lage des Lenkrads. pull: gezogene Schaltwippen links, rechts (0 bis 1)
## free: Lage der losgelassenen Hände, away: 0 am Lenkrad bis 1 ganz frei
func pose(steer: Node3D, pull := [0.0, 0.0], free: Array[Transform3D] = [], away := [0.0, 0.0]) -> void:
	var held := steer.transform * _steer_rest.affine_inverse()
	for i in 2:
		var turn := held if free.is_empty() or away[i] <= 0.0 else held.interpolate_with(free[i], away[i])
		var d := _sides[i]; var w: Vector3 = turn * d.w; var a: Vector3 = d.a; var to := w - a
		var far := to.length() - REACH; a += to.normalized() * (far + sqrt(far * far + 0.0004)) * 0.5 # weich, damit der Arm nie ganz durchgestreckt ist
		to = w - a; var l := minf(to.length(), (d.l1 + d.l2) * 0.998); var dir := to.normalized(); var along: float = (l * l + d.l1 * d.l1 - d.l2 * d.l2) / (2.0 * l)
		var e: Vector3 = a + dir * along + (d.pole as Vector3).slide(dir).normalized() * sqrt(maxf(d.l1 * d.l1 - along * along, 0.0))
		var ub: Basis = _frame(e - a, w - e) * d.upper_in; var fb: Basis = _frame(w - e, e - a, true) * d.fore_in
		_put(d, "upper", Transform3D(ub, a - ub * d.a)); var fore := Transform3D(fb, e - fb * d.e); _put(d, "fore", fore)
		var q := (fb.inverse() * turn.basis).get_rotation_quaternion(); var roll := 2.0 * atan2(Vector3(q.x, q.y, q.z).dot(d.axis), q.w) # Drehung der Hand um den Unterarm, verteilt über seine Länge
		var tb := fb * Basis(d.axis as Vector3, wrapf(roll, -PI, PI) * 0.55); _put(d, "twist", Transform3D(tb, w - tb * d.w)); _put(d, "hand", turn)
		var f: Transform3D = d.finger_rest; var up := _steer_rest.basis.y; _put(d, "finger", turn * Transform3D(Basis(), f.origin) * Transform3D(Basis(up, -d.side * PULL * pull[i]), Vector3.ZERO) * Transform3D(Basis(), -f.origin))


## Faust in Ruhe am Lenkrad: Mitte zwischen Handgelenk und Fingerwurzel
func palm(i: int) -> Vector3: return (_sides[i].hand_rest.origin + _sides[i].finger_rest.origin) * 0.5


## Lage einer freien Hand zum Controller at (Griffpose, im Auto gemessen)
func freed(i: int, at: Transform3D) -> Transform3D:
	var b := at.basis.orthonormalized() * (_steer_rest.basis * GRIP).inverse(); return Transform3D(b, at.origin - b * palm(i))


func _put(d: Dictionary, n: String, move: Transform3D) -> void: _skel.set_bone_global_pose(d[n], move * (d[n + "_rest"] as Transform3D))
