class_name Mechanic extends Node3D
## Ein Mechaniker mit Skelett. Haltung = elf Vektoren im eigenen Raum (Blick nach -z), Arme und Beine rechnen sich daraus aus.

enum { HIP, CHEST, LOOK, FOOT_L, FOOT_R, HAND_L, HAND_R, FING_L, FING_R, PALM_L, PALM_R }
static var _lib: Node3D
var skel: Skeleton3D
var _rest := {} ## Knochen -> [Nummer, Anfang, Länge, Ausgangslage]
var _now := PackedVector3Array()


static func tool_mesh(n: String) -> Mesh: return (lib().find_child(n) as MeshInstance3D).mesh
static func lib() -> Node3D:
	if not is_instance_valid(_lib): _lib = load("res://assets/generated/crew.glb").instantiate()
	return _lib


func _init(mat: Material, reach: float) -> void:
	skel = (lib().find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).duplicate(); add_child(skel)
	for m: MeshInstance3D in skel.find_children("*", "MeshInstance3D", true, false):
		if CarSkin.quest: m.mesh = load("res://assets/generated/crew_quest.res")
		m.material_override = mat; m.layers = World.CARS; m.visibility_range_end = reach; m.extra_cull_margin = 1.0
	for i in skel.get_bone_count(): _rest[skel.get_bone_name(i)] = [i, skel.get_bone_global_rest(i).origin, 0.0, skel.get_bone_global_rest(i).basis]
	for a: Array in [["oberarm_", "unterarm_"], ["unterarm_", "hand_"], ["schenkel_", "wade_"], ["wade_", "fuss_"]]:
		for s: String in ["l", "r"]: _rest[a[0] + s][2] = (_rest[a[0] + s][1] as Vector3).distance_to(_rest[a[1] + s][1])


## Dreibein aus Richtung und Pol
static func _frame(d: Vector3, pole: Vector3) -> Basis: var x := d.normalized(); var y := (pole - x * pole.dot(x)).normalized(); return Basis(x, y, x.cross(y))


func _bone(n: String, at: Vector3, was: Basis, to: Basis) -> void: var r: Array = _rest[n]; skel.set_bone_global_pose(r[0], Transform3D(to * was.inverse() * (r[3] as Basis), at))


## Zwei Knochen von a zum Ziel t, der Knick zeigt zum Pol
func _limb(up: String, low: String, a: Vector3, t: Vector3, pole: Vector3, rest_dir: Array, rest_pole: Vector3) -> Vector3:
	var l1: float = _rest[up][2]; var l2: float = _rest[low][2]; var d := t - a; var l := clampf(d.length(), 0.12, (l1 + l2) * 0.998); d = d.normalized(); var side := (pole - d * pole.dot(d)).normalized()
	var c := (l1 * l1 + l * l - l2 * l2) / (2.0 * l1 * l); var k := a + (d * c + side * sqrt(maxf(0.0, 1.0 - c * c))) * l1; var end := a + d * l
	_bone(up, a, _frame(rest_dir[0], rest_pole), _frame(k - a, side)); _bone(low, k, _frame(rest_dir[1], rest_pole), _frame(end - k, side)); return end


func pose(p: PackedVector3Array) -> void:
	if p == _now: return
	_now = p.duplicate(); var up := p[CHEST].normalized(); var fw := Vector3.FORWARD; var hip := _frame(Vector3.UP.lerp(up, 0.45), fw); var top := _frame(up, fw + p[LOOK] * Vector3(0.35, 0, 0)); var was := _frame(Vector3.UP, fw)
	_bone("huefte", p[HIP], was, hip); var hb := hip * was.inverse(); var tb := top * was.inverse(); var h0: Vector3 = _rest.huefte[1]; var b0: Vector3 = _rest.brust[1]; var chest := p[HIP] + hb * (b0 - h0)
	_bone("brust", chest, was, top); _bone("kopf", chest + tb * ((_rest.kopf[1] as Vector3) - b0), was, _frame(up.lerp(Vector3.UP, 0.6), p[LOOK]))
	for i in 2:
		var s := "l" if i == 0 else "r"; var sg := -1.0 if i == 0 else 1.0; var ua: Vector3 = _rest["oberarm_" + s][1]; var fa: Vector3 = _rest["unterarm_" + s][1]; var hd: Vector3 = _rest["hand_" + s][1]; var th: Vector3 = _rest["schenkel_" + s][1]; var sh: Vector3 = _rest["wade_" + s][1]; var ft: Vector3 = _rest["fuss_" + s][1]
		var from := chest + tb * (ua - b0); from += Vector3(-0.03 * sg, 0.05, 0.0) * smoothstep(0.0, 0.45, p[HAND_L + i].y - from.y); var arm := (hd - ua).normalized(); var back := arm.cross(Vector3.BACK).normalized(); if back.x * sg < 0.0: back = -back
		var wrist := _limb("oberarm_" + s, "unterarm_" + s, from, p[HAND_L + i], tb * Vector3(0.75 * sg, -0.75, 0.55), [fa - ua, hd - fa], Vector3.BACK)
		_bone("hand_" + s, wrist, _frame(arm, -back), _frame(p[FING_L + i], p[PALM_L + i]))
		var ankle := _limb("schenkel_" + s, "wade_" + s, p[HIP] + hb * (th - h0), p[FOOT_L + i], Vector3((0.35 + 4.0 * maxf(absf(p[FOOT_L + i].x) - 0.2, 0.0)) * sg, 0.05, -1.0), [sh - th, ft - sh], Vector3.FORWARD); var toe := Vector3(0.14 * sg, -0.42 - 3.2 * maxf(p[FOOT_L + i].y - 0.10, 0.0), -1.0)
		_bone("fuss_" + s, ankle, _frame(Vector3(0.14 * sg, -0.42, -1.0), Vector3.UP), _frame(toe, Vector3.UP))


static func mix(a: PackedVector3Array, b: PackedVector3Array, k: float) -> PackedVector3Array:
	var o := a.duplicate(); k = smoothstep(0.0, 1.0, k)
	for i in o.size(): o[i] = a[i].lerp(b[i], k)
	return o
