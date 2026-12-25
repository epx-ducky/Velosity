class_name Person extends Node3D
## Eine Figur der Story: Körper der Mechaniker mit eigener Größe und Farbe, dazu Helm oder eigener Kopf. Blick nach -z.

static var _heads: Node3D
var man: Mechanic
var face: Node3D ## eigener Kopf statt Helm
var voice := AudioStreamPlayer3D.new()
var look_to: Node3D ## dorthin schaut die Figur
var base := PackedVector3Array() ## Grundhaltung
var hush := false ## Kopf ausblenden, wenn die Kamera darin sitzt
var _t := randf() * 10.0
var _look := Vector3.FORWARD
var _was := Vector3.FORWARD


## colour: Kleidung, head: "" = Helm, sonst Name in heads.glb
func _init(colour: Color, tall := 1.0, head := "") -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/crew.gdshader"); var l := colour.srgb_to_linear()
	m.set_shader_parameter("team", Vector3(l.r, l.g, l.b)); m.set_shader_parameter("civil", 1.0)
	for t: String in ["col", "nor", "orm"]: m.set_shader_parameter(t, load("res://assets/generated/crew_%s.png" % t))
	for k: String in ["sunlit", "sun_dir", "sun_col", "flood", "flood_rect", "flood_on"]:
		if World.car_light.has(k): m.set_shader_parameter(k, World.car_light[k])
	man = Mechanic.new(m, 260.0); man.scale = Vector3.ONE * tall; add_child(man)
	if head:
		if not is_instance_valid(_heads): _heads = load("res://assets/generated/heads.glb").instantiate()
		face = _heads.find_child(head).duplicate(); man.add_child(face)
		var s := StandardMaterial3D.new(); s.vertex_color_use_as_albedo = true; s.roughness = 0.62; s.rim_enabled = true; s.rim = 0.25; s.rim_tint = 0.7
		s.subsurf_scatter_enabled = not CarSkin.quest; s.subsurf_scatter_strength = 0.25; s.subsurf_scatter_skin_mode = true
		for q: MeshInstance3D in ([face] if face is MeshInstance3D else []) + face.find_children("*", "MeshInstance3D", true, false): q.material_override = s
	voice.unit_size = 5.0; voice.max_distance = 70.0; voice.bus = "Stimmen"; voice.position.y = 1.6 * tall; add_child(voice)
	base = stand()


static func stand() -> PackedVector3Array: return PitCrew._stand(0.13)


## Ein Arm auf dem Geländer, Gewicht auf einem Bein
static func lean() -> PackedVector3Array:
	var p := stand(); p[Mechanic.HIP] = Vector3(0.03, 0.93, 0.10); p[Mechanic.CHEST] = Vector3(-0.06, 1, -0.30)
	for i in 2: var s := -1.0 if i == 0 else 1.0; p[Mechanic.HAND_L + i] = Vector3(0.20 * s, 1.03, -0.36); p[Mechanic.FING_L + i] = Vector3(-0.8 * s, -0.1, -0.5); p[Mechanic.PALM_L + i] = Vector3(0, -1, 0)
	return p


## Hält eine Stoppuhr vor der Brust
static func watch() -> PackedVector3Array:
	var p := stand(); p[Mechanic.HAND_R] = Vector3(0.10, 1.14, -0.30); p[Mechanic.FING_R] = Vector3(-0.7, 0.35, -0.6); p[Mechanic.PALM_R] = Vector3(-0.3, 0.6, 0.6); return p


## Beugt sich zum Kart hinunter, Hand streckt sich nach vorn. at: Ziel der rechten Hand im eigenen Raum
static func reach(at: Vector3) -> PackedVector3Array:
	var p := stand(); p[Mechanic.HIP] = Vector3(0, 0.90, 0.16); p[Mechanic.CHEST] = Vector3(0, 1, -0.72); p[Mechanic.HAND_R] = at; p[Mechanic.FING_R] = Vector3(-0.2, -0.45, -1); p[Mechanic.PALM_R] = Vector3(-0.2, -1, 0.3); p[Mechanic.HAND_L] = Vector3(-0.17, 0.62, -0.26); p[Mechanic.FING_L] = Vector3(0.1, -1, -0.3); return p


## Im Kart: Füße an den Pedalen, Hände folgen dem Lenkrad. wheel: Lenkrad im Raum der Figur
static func seated(wheel: Transform3D, gas: float, brk: float, sway: float) -> PackedVector3Array:
	var p := PackedVector3Array(); p.resize(11); p[Mechanic.HIP] = Vector3(0, 0.215, 0.27); p[Mechanic.CHEST] = Vector3(sway * 0.16, 1, 0.34); p[Mechanic.LOOK] = Vector3(-sway * 0.5, -0.06, -1)
	p[Mechanic.FOOT_L] = Vector3(-0.19, 0.19, -0.66 - 0.05 * brk); p[Mechanic.FOOT_R] = Vector3(0.19, 0.19, -0.66 - 0.05 * gas)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0; p[Mechanic.HAND_L + i] = wheel * Vector3(0.200 * s, -0.035, 0.075); p[Mechanic.FING_L + i] = wheel.basis * Vector3(-0.35 * s, 0.55, -0.75); p[Mechanic.PALM_L + i] = wheel.basis * Vector3(-s, -0.15, -0.35)
	return p


func say(st: AudioStream) -> void: voice.stream = st; voice.play()


func _process(delta: float) -> void:
	if not visible or not is_inside_tree(): return
	_t += delta; var p := base.duplicate(); var talk := 1.0 if voice.playing else 0.0
	if p.is_empty(): return
	p[Mechanic.CHEST] += Vector3(sin(_t * 0.7) * 0.012, 0, sin(_t * 1.6) * 0.010); p[Mechanic.HIP] += Vector3(sin(_t * 0.45) * 0.012, 0, 0)
	if talk > 0.0: p[Mechanic.HAND_L] += Vector3(sin(_t * 2.1) * 0.02, maxf(0.0, sin(_t * 1.7)) * 0.10, -0.05 * maxf(0.0, sin(_t * 1.7)))
	var to := p[Mechanic.LOOK]
	if look_to: to = (man.global_transform.affine_inverse() * look_to.global_position - Vector3(0, 1.62, 0)).normalized(); to.x = clampf(to.x, -0.85, 0.85); to.z = minf(to.z, -0.35); to = to.normalized()
	_look = _look.lerp(to + Vector3(0, sin(_t * 5.3) * 0.035 * talk, 0), 1.0 - exp(-delta * 4.0)); p[Mechanic.LOOK] = _look; show_pose(p)


func show_pose(p: PackedVector3Array) -> void:
	man.pose(p); var sk := man.skel; var b := sk.find_bone("kopf"); var g := sk.get_bone_global_pose(b)
	if not face and not hush: return
	if face: # Kopfknochen zeigt nach oben, der eigene Kopf bekommt Blick und Lage davon
		var up := p[Mechanic.CHEST].normalized().lerp(Vector3.UP, 0.6).normalized(); face.transform = Transform3D(Basis.looking_at(p[Mechanic.LOOK].normalized(), up), g.origin)
	sk.set_bone_global_pose(b, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), g.origin))
