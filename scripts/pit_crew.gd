class_name PitCrew extends Node3D
## Mannschaft einer Box: je Rad einer mit Schrauber, einer nimmt ab, einer steckt auf, dazu je ein Wagenheber vorn und hinten.
## Eigener Raum: Auto steht im Ursprung, Nase nach -z. Alle Zeiten in Sekunden nach dem Halt, Wechsel in Pit.D.stopp.

const HUB := Vector3(0.80, 0.36, 1.75)
const LIFT := 0.055
var _gun: Array[Mechanic] = []
var _off: Array[Mechanic] = []
var _on: Array[Mechanic] = []
var _guns: Array[MeshInstance3D] = []
var _jacks: Array[MeshInstance3D] = []
var _lifters: Array[Mechanic] = []
var _old: Array[Node3D] = []
var _new: Array[Node3D] = []


func _init(c: Color, reach: float) -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/crew.gdshader"); var l := c.srgb_to_linear() if c.get_luminance() > 0.5 else c; m.set_shader_parameter("team", Vector3(l.r, l.g, l.b))
	for t: String in ["col", "nor", "orm"]: m.set_shader_parameter(t, load("res://assets/generated/crew_%s.png" % t))
	var tool := StandardMaterial3D.new(); tool.vertex_color_use_as_albedo = true; tool.roughness = 0.38; tool.metallic = 0.35
	var add := func(n: String) -> MeshInstance3D: var i := MeshInstance3D.new(); i.mesh = Mechanic.tool_mesh(n); i.material_override = tool; i.layers = World.CARS; i.visibility_range_end = reach; add_child(i); return i
	for q in 4:
		for a: Array in [_gun, _off, _on]: var p := Mechanic.new(m, reach); add_child(p); a.append(p)
		_guns.append(add.call("schrauber"))
	for q in 2: var p := Mechanic.new(m, reach); add_child(p); _lifters.append(p); _jacks.append(add.call("heber"))


## Quest: nur zu sehen, wenn sie arbeitet oder ganz nah ist
func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d(); visible = cam != null and cam.global_position.distance_to(global_position) < (70.0 if not _old.is_empty() else 24.0)


func _ready() -> void: set_process(CarSkin.quest); show_at(-1.0, 99.0) # Knochen nehmen Haltungen erst im Szenenbaum an


## Räder zum Tragen: Kopien der Autoräder, die neuen in der Farbe der neuen Sorte
func take(c: Vehicle, wheels: Array[Node3D], kind: String) -> void:
	drop(); var band: Array = Pit.D.sorten[kind].farbe; var rubber: ShaderMaterial = c.skin.tyre.duplicate(); rubber.set_shader_parameter("band", Vector3(band[0], band[1], band[2])); rubber.set_shader_parameter("blur", 0.0); rubber.set_shader_parameter("tread", float(Pit.D.sorten[kind].get("profil", 0)))
	var worn: ShaderMaterial = c.skin.tyre.duplicate()
	for q in 4:
		for k in 2:
			var w: Node3D = wheels[q].duplicate(); add_child(w); (_old if k == 0 else _new).append(w)
			for n: Node in [w] + w.find_children("*", "MeshInstance3D", true, false):
				if n is MeshInstance3D: for i in n.mesh.get_surface_count(): if n.get_surface_override_material(i) == c.skin.tyre: n.set_surface_override_material(i, worn if k == 0 else rubber)


func drop() -> void:
	for w: Node3D in _old + _new: w.queue_free()
	_old.clear(); _new.clear()


static func _seg(t: float, a: float, b: float) -> float: return smoothstep(a, b, t)


## Handfläche und Finger für ein Rad, das zwischen den Händen steht
static func _hold(p: PackedVector3Array, at: Vector3, r := 0.35) -> void:
	for i in 2: var s := -1.0 if i == 0 else 1.0; p[Mechanic.HAND_L + i] = at + Vector3(s * (r + 0.035), -0.02, 0.10); p[Mechanic.FING_L + i] = Vector3(-0.12 * s, 0.05, -1); p[Mechanic.PALM_L + i] = Vector3(-s, 0, 0)


static func _stand(wide := 0.17) -> PackedVector3Array:
	return PackedVector3Array([Vector3(0, 0.95, 0.02), Vector3(0, 1, -0.06), Vector3(0, -0.12, -1), Vector3(-wide, 0.10, -0.05), Vector3(wide, 0.10, 0.10), Vector3(-0.24, 0.92, -0.10), Vector3(0.24, 0.92, -0.10), Vector3(0.05, -1, -0.25), Vector3(-0.05, -1, -0.25), Vector3(1, 0, 0), Vector3(-1, 0, 0)])


static func _kneel() -> PackedVector3Array:
	return PackedVector3Array([Vector3(0, 0.50, 0.10), Vector3(0, 0.85, -0.42), Vector3(0, -0.35, -1), Vector3(-0.20, 0.10, -0.26), Vector3(0.17, 0.13, 0.42), Vector3(-0.05, 0.45, -0.42), Vector3(0.0, 0.32, -0.30), Vector3(0.5, -0.2, -1), Vector3(0, -0.25, -1), Vector3(0.3, -1, 0), Vector3(-1, 0, 0)])


static func _squat() -> PackedVector3Array:
	return PackedVector3Array([Vector3(0, 0.46, 0.20), Vector3(0, 0.80, -0.58), Vector3(0, -0.30, -1), Vector3(-0.31, 0.10, -0.06), Vector3(0.31, 0.10, 0.10), Vector3.ZERO, Vector3.ZERO, Vector3.FORWARD, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT])


static func _cheer(p: PackedVector3Array, both: bool, k: float) -> PackedVector3Array:
	var q := p.duplicate()
	for i in 2: if both or i == 0: var s := -1.0 if i == 0 else 1.0; q[Mechanic.HAND_L + i] = p[Mechanic.HIP] + Vector3(0.30 * s, 0.98, -0.10); q[Mechanic.FING_L + i] = Vector3(0.1 * s, 1, 0); q[Mechanic.PALM_L + i] = Vector3(0, 0, -1)
	q[Mechanic.LOOK] = Vector3(0, 0.05, -1); return Mechanic.mix(p, q, k)


## t = Sekunden seit dem Halt, davor negativ. ende = wann das Auto wieder abgesetzt wird. Gibt die Höhe des Autos zurück.
func show_at(t: float, ende: float) -> float:
	var up := (_seg(t, 0.22, 0.45) - _seg(t, ende - 0.32, ende - 0.18)) * LIFT; var job := t >= 0.0; var free := _seg(t, ende - 0.30, ende + 0.05)
	for q in 4:
		var sg := -1.0 if q % 2 == 0 else 1.0; var z := -HUB.z if q < 2 else HUB.z; var face := Basis(Vector3.UP, sg * PI * 0.5) # Blick zum Rad
		# Schrauber: ansetzen, zurück, ansetzen, Arm hoch
		var on := _seg(t, -0.10, 0.08) * (1.0 - _seg(t, 0.42, 0.62)) + _seg(t, 1.32, 1.5) * (1.0 - _seg(t, 1.86, 2.05)); var m := _gun[q]; var p := _kneel(); var buzz := sin(t * 190.0) * 0.004 * float(on > 0.95)
		m.transform = Transform3D(face, Vector3(sg * lerpf(1.92, 1.66, on), 0, z)); var g := Vector3(0.0, 0.26 + up + buzz, lerpf(-0.20, -0.375, on)); p[Mechanic.CHEST] += Vector3(0, 0, -0.12) * on
		p[Mechanic.HAND_R] = g + Vector3(0.035, -0.02, 0.085); p[Mechanic.HAND_L] = g + Vector3(-0.075, 0.115, 0.045); p[Mechanic.PALM_R] = Vector3(-1, 0.1, 0); p[Mechanic.FING_R] = Vector3(-0.1, -0.1, -1); p[Mechanic.PALM_L] = Vector3(1, -0.55, 0); p[Mechanic.FING_L] = Vector3(0.25, 0.15, -1)
		m.pose(_cheer(p, false, _seg(t, 1.92, 2.12) * (1.0 - _seg(t, ende + 1.2, ende + 1.8)))); _guns[q].transform = m.transform * Transform3D(Basis(Vector3.RIGHT, 0.0), g)
		# altes Rad ab: gerade heraus, dann nach hinten; neues Rad: von vorn heran, dann gerade hinein
		for k in 2:
			var dir := 1.0 if k == 0 else -1.0; var u := _seg(t, 0.48, 0.95) if k == 0 else 1.0 - _seg(t, 0.78, 1.34); var pull := _seg(u, 0.0, 0.45); var turn := _seg(u, 0.3, 1.0)
			var hub := Vector3(sg * (HUB.x + 0.62 * pull + 0.38 * turn), HUB.y + up * (1.0 - turn) + 0.40 * turn, z + dir * 1.02 * turn); var man: Mechanic = _off[q] if k == 0 else _on[q]
			# wartet ohne Rad neben dem Schrauber, greift zu, trägt weg
			var yaw := sg * PI * 0.5 + sg * dir * lerpf(0.0, 0.55, turn); var b := Basis(Vector3.UP, yaw); var foot := hub - b * Vector3(0, 0, -0.56 + 0.02 * pull); var grab := 1.0
			if k == 0: grab = _seg(t, 0.12, 0.42); foot = foot.lerp(Vector3(sg * 2.0, 0, z + 0.98), 1.0 - grab)
			else: grab = 1.0 - _seg(t, 1.36, 1.6); foot = foot.lerp(Vector3(sg * 2.0, 0, z - 0.98), 1.0 - grab)
			foot.y = 0.0; man.transform = Transform3D(b, foot); var w := man.transform.affine_inverse() * hub; var low := _squat(); var tall := _stand(0.25); var s := Mechanic.mix(low, tall, maxf(turn * 0.62, (1.0 - grab) * 0.75)); var free_ := s.duplicate(); _hold(s, w)
			for i in 2: var h := -1.0 if i == 0 else 1.0; free_[Mechanic.HAND_L + i] = s[Mechanic.HIP] + Vector3(0.20 * h, 0.10, -0.38); free_[Mechanic.FING_L + i] = Vector3(-0.1 * h, -0.2, -1); free_[Mechanic.PALM_L + i] = Vector3(-h, -0.2, 0)
			s = Mechanic.mix(free_, s, grab); if k == 1: s = _cheer(s, true, _seg(t, 1.62, 1.85) * (1.0 - _seg(t, ende + 1.0, ende + 1.6)))
			man.pose(s); var wheels := _old if k == 0 else _new
			if not wheels.is_empty(): wheels[q].transform = Transform3D(Basis(Vector3.UP, sg * dir * 0.55 * turn), hub + Vector3(sg * (0.0 if q < 2 else -0.045), 0, 0)); wheels[q].visible = t >= 0.45 if k == 0 else t < 1.40 or not job
	for i in 2:
		var dir := -1.0 if i == 0 else 1.0; var face := Basis(Vector3.UP, PI if i == 0 else 0.0); var away := free if i == 0 else 1.0 - _seg(t, 0.0, 0.24) + _seg(t, ende - 0.1, ende + 0.4)
		var at := Vector3(1.95 * away, 0, dir * ((3.84 if i == 0 else 3.52) + 0.22 * away)); var down := _seg(t, 0.20, 0.42) * (1.0 - _seg(t, ende - 0.32, ende - 0.16)); var tilt := lerpf(-0.10, 0.14, down)
		var j := Transform3D(face, at); var axle := Vector3(0, 0.075, -0.78); _jacks[i].transform = j * Transform3D(Basis(), axle) * Transform3D(Basis(Vector3.RIGHT, tilt), -axle)
		var man := _lifters[i]; man.transform = Transform3D(face, at + face * Vector3(0, 0, 0.46)); var bar := man.transform.affine_inverse() * _jacks[i].transform; var p := _stand(0.19); p[Mechanic.HIP] = Vector3(0, 0.93 - 0.10 * down, 0.10 + 0.05 * down); p[Mechanic.CHEST] = Vector3(0, 1, -0.22 - 0.25 * down); p[Mechanic.LOOK] = Vector3(0, -0.35, -1)
		for k in 2: var s := -1.0 if k == 0 else 1.0; p[Mechanic.HAND_L + k] = bar * Vector3(0.13 * s, 1.03, 0.075); p[Mechanic.FING_L + k] = Vector3(0, -0.45, -1); p[Mechanic.PALM_L + k] = Vector3(0, -1, 0.35)
		man.pose(p)
	return up
