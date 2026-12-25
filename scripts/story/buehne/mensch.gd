class_name Mensch extends Node3D
## Eine Figur mit Gesicht aus assets/generated/menschen (tools/menschen.py). Blick nach -z, Füße auf y = 0.
## Haltung = Vektoren im eigenen Raum, Arme und Beine rechnen sich daraus aus. Dazu Blick, Lidschlag, Mund, Mimik, Finger, Gehen.
## StoryTalk spricht über say(stream) und quiet().

enum { HIP, CHEST, TURN, FOOT_L, FOOT_R, HAND_L, HAND_R, FING_L, FING_R, PALM_L, PALM_R, ELB_L, ELB_R, KNEE, CURL }
const DIR := "res://assets/generated/menschen/"
const TALL := 1.84 ## Haltungen sind für diese Größe geschrieben
static var _list := {}
static var _mats := {}
var skel: Skeleton3D
var size := 1.0
var voice := AudioStreamPlayer3D.new()
var look_to: Node3D ## dorthin schauen Kopf und Augen, null = geradeaus
var look_at_point := Vector3.INF ## fester Blickpunkt im Raum, wenn look_to leer ist
var base := PackedVector3Array() ## Haltung, zu der sich die Figur bewegt
var mood := {} ## Mimik: "lachen", "trauer", "zorn", "staunen" von 0 bis 1
var tremble := 0.0 ## Zittern der Hände
var hold := [null, null] ## Ziel der Hände im Weltraum: Node3D (Handgelenk sitzt dort) oder null
var speed := 5.0 ## wie schnell sich die Haltung ändert
var walking := false
var ghost := 1.0
var _now := PackedVector3Array()
var _rest := {}
var _faces: Array[MeshInstance3D] = []
var _shape := {}
var _t := randf() * 20.0
var _blink := 1.5
var _dart := Vector3.ZERO
var _dart_in := 0.0
var _head := Vector3.FORWARD
var _mouth := 0.0
var _silent := 0.0 ## redet ohne Tonspur
var _grab := [0.0, 0.0]
var _grab_at := [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _phase := 0.0
var _gait := 0.0
var _bones := {}


func _init(who: String) -> void:
	name = who; var g: Node3D = load(DIR + who + ".glb").instantiate(); add_child(g); skel = g.find_children("*", "Skeleton3D", true, false)[0]
	if _list.is_empty(): _list = JSON.parse_string(FileAccess.get_file_as_string(DIR + "figuren.json"))
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		m.extra_cull_margin = 0.6; m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; m.layers = 2
		for i in m.mesh.get_surface_count(): m.set_surface_override_material(i, look(who, m.mesh.surface_get_material(i).resource_name))
		if m.mesh.get_blend_shape_count(): _faces.append(m); if CarSkin.quest and not m.name.begins_with("kopf"): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in skel.get_bone_count(): var n := skel.get_bone_name(i).replace("_", "."); _bones[n] = i; _rest[n] = skel.get_bone_global_rest(i)
	size = ((_rest["head"] as Transform3D).origin.y + 0.20) / TALL
	for s: String in ["L", "R"]:
		var w := _o("wrist." + s); var palm := (_o("finger2-1." + s) - w).cross(_o("finger5-1." + s) - w).normalized() * (1.0 if s == "R" else -1.0); _rest["palm." + s] = palm; _rest["fing." + s] = (_o("finger3-1." + s) - w).normalized()
		for f in range(1, 6):
			for k in [1, 2]:
				var n := "finger%d-%d.%s" % [f, k, s]; if not _bones.has(n): continue
				var dir := (_o("finger%d-2.%s" % [f, s]) - _o("finger%d-1.%s" % [f, s])).normalized(); var axis := dir.cross(palm).normalized() if f > 1 else dir.cross((palm + _rest["fing." + s] * -0.3 + (_o("finger5-1." + s) - _o("finger2-1." + s)).normalized() * 0.8).normalized()).normalized()
				_rest["curl." + n] = ((_rest[n] as Transform3D).basis.inverse() * axis).normalized()
	voice.unit_size = 4.0; voice.max_distance = 60.0; voice.bus = "Stimmen"; voice.position.y = 1.62 * size; add_child(voice); base = stand(); _now = base.duplicate()


func _o(n: String) -> Vector3: return (_rest[n] as Transform3D).origin


## Material aus der Liste, je Bild und Farbe nur einmal
static func look(who: String, part: String) -> Material:
	part = part.get_slice(".", 0); if _list.is_empty(): _list = JSON.parse_string(FileAccess.get_file_as_string(DIR + "figuren.json"))
	var e: Array = _list[who].get(part, ["", [0.6, 0.5, 0.45], 0]); var key := str(e) + part
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new(); if e[0]: m.albedo_texture = load(DIR + e[0])
	m.albedo_color = Color(e[1][0], e[1][1], e[1][2]).linear_to_srgb() if e[1][0] < 1.0 else Color.WHITE; m.roughness = {"haut": 0.52, "eyes": 0.06, "hair": 0.55, "teeth": 0.35, "tongue": 0.4, "shoes": 0.5}.get(part, 0.86); m.metallic_specular = {"haut": 0.42, "hair": 0.35, "eyes": 0.6}.get(part, 0.28)
	if e[2]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR if part == "hair" else BaseMaterial3D.TRANSPARENCY_ALPHA; m.alpha_scissor_threshold = 0.45
		if part == "hair" and not CarSkin.quest: m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE; m.alpha_antialiasing_edge = 0.3
	if part == "huelle": m.normal_enabled = true; m.normal_texture = load(DIR + who + "_huelle_n.jpg"); m.normal_scale = 0.5; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if part == "haut" and not CarSkin.quest: m.subsurf_scatter_enabled = true; m.subsurf_scatter_strength = 0.35; m.subsurf_scatter_skin_mode = true
	_mats[key] = m; return m


# ------------------------------------------------------------ Haltungen
static func stand(wide := 0.11) -> PackedVector3Array:
	return PackedVector3Array([Vector3(0, 0.985, 0.0), Vector3(0, 1, -0.02), Vector3(0, 0, -1), Vector3(-wide, 0.085, 0.02), Vector3(wide, 0.085, -0.03), Vector3(-0.25, 0.90, -0.06), Vector3(0.25, 0.90, -0.06), Vector3(0.05, -1, -0.18), Vector3(-0.05, -1, -0.18), Vector3(1, 0, 0.1), Vector3(-1, 0, 0.1), Vector3(-0.5, -0.4, 1), Vector3(0.5, -0.4, 1), Vector3(0.12, 0, 0), Vector3(0.28, 0.28, 0)])


## Haltung nach Name. Alle für einen Menschen von 1,84 m, die Figur rechnet auf ihre Größe um.
static func pose(n: String) -> PackedVector3Array:
	var p := stand()
	match n:
		"sitz": # auf etwas von 0,46 m Höhe
			p[HIP] = Vector3(0, 0.55, 0.0); p[CHEST] = Vector3(0, 1, -0.12); p[FOOT_L] = Vector3(-0.15, 0.085, -0.46); p[FOOT_R] = Vector3(0.16, 0.085, -0.42); p[HAND_L] = Vector3(-0.15, 0.64, -0.36); p[HAND_R] = Vector3(0.15, 0.64, -0.36); p[FING_L] = Vector3(0.3, -0.3, -1); p[FING_R] = Vector3(-0.3, -0.3, -1); p[PALM_L] = Vector3(0.1, -1, 0.2); p[PALM_R] = Vector3(-0.1, -1, 0.2); p[ELB_L] = Vector3(-1, -0.4, 0.5); p[ELB_R] = Vector3(1, -0.4, 0.5)
		"sitz_vor": # Ellbogen auf den Knien
			p = pose("sitz"); p[CHEST] = Vector3(0, 0.82, -0.60); p[HAND_L] = Vector3(-0.05, 0.56, -0.58); p[HAND_R] = Vector3(0.05, 0.58, -0.60); p[FING_L] = Vector3(0.6, -0.5, -0.7); p[FING_R] = Vector3(-0.6, -0.5, -0.7); p[PALM_L] = Vector3(0.7, 0.2, 0.6); p[PALM_R] = Vector3(-0.7, 0.2, 0.6); p[CURL] = Vector3(0.5, 0.5, 0)
		"boden": # am Boden, Rücken an der Wand, ein Knie hoch
			p[HIP] = Vector3(0, 0.13, 0.0); p[CHEST] = Vector3(0, 1, 0.10); p[FOOT_L] = Vector3(-0.17, 0.085, -0.46); p[FOOT_R] = Vector3(0.18, 0.10, -0.78); p[HAND_L] = Vector3(-0.18, 0.50, -0.42); p[HAND_R] = Vector3(0.22, 0.26, -0.36); p[FING_L] = Vector3(0.2, -0.6, -0.8); p[FING_R] = Vector3(0, -0.2, -1); p[PALM_L] = Vector3(0, -0.5, 0.8); p[PALM_R] = Vector3(0, 1, 0)
		"hocke":
			p[HIP] = Vector3(0, 0.42, 0.14); p[CHEST] = Vector3(0, 0.88, -0.48); p[FOOT_L] = Vector3(-0.20, 0.085, -0.12); p[FOOT_R] = Vector3(0.20, 0.14, 0.12); p[HAND_L] = Vector3(-0.18, 0.55, -0.46); p[HAND_R] = Vector3(0.18, 0.55, -0.46); p[FING_L] = Vector3(0.3, -0.4, -1); p[FING_R] = Vector3(-0.3, -0.4, -1); p[PALM_L] = Vector3(0.4, -1, 0); p[PALM_R] = Vector3(-0.4, -1, 0); p[KNEE] = Vector3(0.45, 0, 0)
		"knie": # linkes Knie am Boden
			p[HIP] = Vector3(0, 0.55, 0.05); p[CHEST] = Vector3(0, 0.95, -0.28); p[FOOT_L] = Vector3(-0.13, 0.12, 0.48); p[FOOT_R] = Vector3(0.15, 0.085, -0.36); p[HAND_L] = Vector3(-0.17, 0.72, -0.40); p[HAND_R] = Vector3(0.17, 0.72, -0.40); p[FING_L] = Vector3(0.3, -0.3, -1); p[FING_R] = Vector3(-0.3, -0.3, -1); p[PALM_L] = Vector3(0.4, -1, 0); p[PALM_R] = Vector3(-0.4, -1, 0)
		"gebeugt": # über Motorhaube oder Werkbank
			p[HIP] = Vector3(0, 0.95, 0.16); p[CHEST] = Vector3(0, 0.84, -0.56); p[HAND_L] = Vector3(-0.20, 0.96, -0.50); p[HAND_R] = Vector3(0.20, 0.96, -0.50); p[FING_L] = Vector3(0.3, -0.3, -1); p[FING_R] = Vector3(-0.3, -0.3, -1); p[PALM_L] = Vector3(0.2, -1, 0); p[PALM_R] = Vector3(-0.2, -1, 0); p[FOOT_R] = Vector3(0.13, 0.085, 0.10); p[ELB_L] = Vector3(-1, 0, 0.6); p[ELB_R] = Vector3(1, 0, 0.6)
		"arme": # verschränkt
			for i in 2: var s := -1.0 if i == 0 else 1.0; p[HAND_L + i] = Vector3(-0.09 * s, 1.21 + 0.035 * s, -0.27 - 0.03 * s); p[FING_L + i] = Vector3(-1.0 * s, 0.15, 0.25); p[PALM_L + i] = Vector3(0, -0.2, 1); p[ELB_L + i] = Vector3(s, -0.5, 0.1)
			p[CURL] = Vector3(0.35, 0.35, 0); p[CHEST] = Vector3(0, 1, 0.03)
		"lehnt": # Rücken an etwas, ein Fuß vor
			p[HIP] = Vector3(0, 0.95, 0.02); p[CHEST] = Vector3(0, 1, 0.20); p[FOOT_L] = Vector3(-0.10, 0.085, -0.26); p[FOOT_R] = Vector3(0.12, 0.085, -0.36)
		"hueften": for i in 2: var s := -1.0 if i == 0 else 1.0; p[HAND_L + i] = Vector3(0.21 * s, 1.03, 0.00); p[FING_L + i] = Vector3(-0.5 * s, -0.7, -0.6); p[PALM_L + i] = Vector3(-s, 0, -0.1); p[ELB_L + i] = Vector3(s, 0.0, 0.5)
		"taschen": for i in 2: var s := -1.0 if i == 0 else 1.0; p[HAND_L + i] = Vector3(0.20 * s, 0.93, -0.09); p[FING_L + i] = Vector3(-0.1 * s, -0.9, -0.5); p[PALM_L + i] = Vector3(-s, 0, 0.2); p[ELB_L + i] = Vector3(s * 0.8, 0.0, 1)
		"kopf_haende": # sitzt, Gesicht in den Händen
			p = pose("sitz"); p[CHEST] = Vector3(0, 0.74, -0.70); for i in 2: var s := -1.0 if i == 0 else 1.0; p[HAND_L + i] = Vector3(0.09 * s, 0.93, -0.60); p[FING_L + i] = Vector3(-0.25 * s, 1, 0.15); p[PALM_L + i] = Vector3(-0.3 * s, 0.1, 1); p[ELB_L + i] = Vector3(0.4 * s, -1, 0)
		"fahrer": # in einem Autositz, Hände am Lenkrad
			p[HIP] = Vector3(0, 0.46, 0.0); p[CHEST] = Vector3(0, 1, 0.22); p[FOOT_L] = Vector3(-0.14, 0.16, -0.72); p[FOOT_R] = Vector3(0.14, 0.18, -0.76); for i in 2: var s := -1.0 if i == 0 else 1.0; p[HAND_L + i] = Vector3(0.17 * s, 0.86, -0.42); p[FING_L + i] = Vector3(-0.3 * s, 0.5, -0.8); p[PALM_L + i] = Vector3(-s, -0.2, -0.2)
		"rennsitz": # tief im Rennwagen, Beine lang, Hände auf den Oberschenkeln. Ursprung = Wagenboden
			p[HIP] = Vector3(0, 0.15, 0.0); p[CHEST] = Vector3(0, 1, 0.26); p[FOOT_L] = Vector3(-0.13, 0.12, -0.80); p[FOOT_R] = Vector3(0.13, 0.12, -0.76); p[HAND_L] = Vector3(-0.13, 0.36, -0.36); p[HAND_R] = Vector3(0.13, 0.36, -0.36); p[FING_L] = Vector3(0.2, -0.1, -1); p[FING_R] = Vector3(-0.2, -0.1, -1); p[PALM_L] = Vector3(0, -1, 0); p[PALM_R] = Vector3(0, -1, 0); p[ELB_L] = Vector3(-1, -0.5, 0.4); p[ELB_R] = Vector3(1, -0.5, 0.4)
		"kart": # auf dem Kartboden, Knie hoch, Hände am kleinen Lenkrad. Ursprung = 0,31 m hinter der Kartmitte
			p[HIP] = Vector3(0, 0.23, 0.0); p[CHEST] = Vector3(0, 1, 0.02); p[FOOT_L] = Vector3(-0.17, 0.17, -0.92); p[FOOT_R] = Vector3(0.17, 0.17, -0.92); p[KNEE] = Vector3(0.45, 0, 0); for i in 2: var s := -1.0 if i == 0 else 1.0; p[HAND_L + i] = Vector3(0.185 * s, 0.63, -0.70); p[FING_L + i] = Vector3(-0.25 * s, 0.45, -0.85); p[PALM_L + i] = Vector3(-s, -0.15, -0.15); p[ELB_L + i] = Vector3(s * 0.8, -0.5, 0.2)
			p[CURL] = Vector3(0.72, 0.72, 0)
		"beifahrer": p = pose("fahrer"); p[HAND_L] = Vector3(-0.14, 0.60, -0.28); p[HAND_R] = Vector3(0.14, 0.60, -0.28); p[FING_L] = Vector3(0.3, -0.2, -1); p[FING_R] = Vector3(-0.3, -0.2, -1); p[PALM_L] = Vector3(0, -1, 0); p[PALM_R] = Vector3(0, -1, 0)
	return p


## Weich in eine andere Haltung wechseln
func take(n: String, quick := 5.0) -> void: base = pose(n); speed = quick
func snap(n: String) -> void: base = pose(n); _now = base.duplicate()
func smile(k := 0.7) -> void: mood = {"lachen": k}
func sad(k := 0.7) -> void: mood = {"trauer": k}


## Hand fasst ein Ding im Raum an. target: Lage des Handgelenks, -z zeigt entlang der Finger, -y aus der Handfläche. null = loslassen
func reach(side: int, target: Node3D, curl := 0.6) -> void: hold[side] = target; base[CURL][side] = curl


## Helm (Ort.teil("helm")) auf den Kopf setzen: Unterkante unter dem Kinn, Haare verschwinden darunter. null = ab
func helm(n: Node3D, masse := 1.0) -> void:
	for m: MeshInstance3D in skel.find_children("*hair*", "MeshInstance3D", true, false): m.visible = n == null
	if n == null: return
	var a := skel.get_node_or_null("Helm") as BoneAttachment3D; if a == null: a = BoneAttachment3D.new(); a.name = "Helm"; skel.add_child(a); a.bone_idx = _bones["head"]
	if n.get_parent(): n.reparent(a, false)
	else: a.add_child(n)
	n.transform = helmort(masse)
func helmort(masse := 1.0) -> Transform3D: return (_rest["head"] as Transform3D).affine_inverse() * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * masse), (_o("eye.L") + _o("eye.R")) * 0.5 + Vector3(0, -0.122, 0.075) * masse)


## Ort für Dinge in der Hand der Figur: Mitte der Handfläche
func palm(side: int) -> BoneAttachment3D:
	var s := "R" if side else "L"; var n := "Handfläche" + s; if skel.has_node(n): return skel.get_node(n)
	var a := BoneAttachment3D.new(); a.name = n; skel.add_child(a); a.bone_idx = _bones["wrist." + s]; var c := Node3D.new(); c.name = "ort"; a.add_child(c)
	var b := _hand_frame(_rest["fing." + s], _rest["palm." + s]); var r: Transform3D = _rest["wrist." + s]; c.transform = r.affine_inverse() * Transform3D(b, r.origin + _rest["fing." + s] * 0.085 * size + _rest["palm." + s] * 0.035 * size); return a


## Gehen mit Schritten bis zu einem Punkt, danach drehen. Mit await.
func walk(to: Vector3, turn_to := INF, pace := 1.15) -> void:
	walking = true
	while is_inside_tree():
		var d := to - global_position; d.y = 0.0; var dt := get_process_delta_time(); if d.length() < 0.06: break
		var yaw := atan2(-d.x, -d.z); rotation.y = rotate_toward(rotation.y, yaw, dt * 4.5); var step := minf(pace * dt * clampf(1.0 - absf(angle_difference(rotation.y, yaw)) / 1.4, 0.0, 1.0) * clampf(d.length() / 0.35, 0.35, 1.0), d.length()); global_position += d.normalized() * step; _phase += step / (0.72 * size) * PI; await get_tree().process_frame
	walking = false
	if turn_to != INF: await turn(turn_to)


func turn(yaw: float) -> void: while is_inside_tree() and absf(angle_difference(rotation.y, yaw)) > 0.02: var dt := get_process_delta_time(); rotation.y = rotate_toward(rotation.y, yaw, dt * 2.8); _phase += dt * 3.0; await get_tree().process_frame


func say(st: AudioStream) -> void:
	_silent = 0.0 if st else 999.0; voice.stream = st; if st: voice.play()
func quiet() -> void: _silent = 0.0
func talking() -> bool: return voice.playing or _silent > 0.0
func eyes() -> Vector3: return skel.global_transform * ((skel.get_bone_global_pose(_bones["eye.L"]).origin + skel.get_bone_global_pose(_bones["eye.R"]).origin) * 0.5)


# ------------------------------------------------------------ jedes Bild
func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_t += delta; _silent = maxf(0.0, _silent - delta); var k := 1.0 - exp(-delta * speed); var p := _now
	if p.size() != base.size(): _now = base.duplicate(); p = _now
	for i in p.size(): p[i] = p[i].lerp(base[i], k)
	_gait = move_toward(_gait, float(walking), delta * 4.0); _pose(p.duplicate(), delta); _face(delta)


func _pose(p: PackedVector3Array, delta: float) -> void:
	var talk := 1.0 if talking() else 0.0; var still := 1.0 - _gait
	for i in p.size(): if i in [HIP, FOOT_L, FOOT_R, HAND_L, HAND_R]: p[i] *= size
	p[CHEST] += Vector3(sin(_t * 0.7) * 0.010, 0, sin(_t * 1.5) * 0.008); if p[HIP].y > 0.7 * size: p[HIP] += Vector3(sin(_t * 0.43) * 0.014, 0, 0) * still
	if _gait > 0.0: # Schritte: ein Fuß steht, der andere schwingt
		for i in 2:
			var f := fposmod(_phase / PI + float(i), 2.0); var z := lerpf(-0.36, 0.36, f) if f < 1.0 else lerpf(0.36, -0.36, smoothstep(0.0, 1.0, f - 1.0)); var up := sin((f - 1.0) * PI) * 0.10 if f > 1.0 else 0.0
			p[FOOT_L + i] = p[FOOT_L + i].lerp(Vector3((0.09 if i else -0.09) * size, (0.085 + up) * size, z * size), _gait); if hold[i] == null: p[HAND_L + i] = p[HAND_L + i].lerp(Vector3((0.25 if i else -0.25) * size, 0.93 * size, (-0.06 - z * 0.55) * size), _gait)
		p[HIP].y += (absf(cos(_phase)) * 0.030 - 0.035) * _gait * size; p[HIP].x *= still
	if talk > 0.0 and still > 0.5: # beim Reden leben die Hände
		for i in 2: if hold[i] == null and base[HAND_L + i].y > 0.5: var w := maxf(0.0, sin(_t * (1.3 + 0.4 * i) + i * 2.0)); p[HAND_L + i] += Vector3(0, 0.07, -0.07) * w * size; p[PALM_L + i] = p[PALM_L + i].lerp(Vector3(-0.4 if i else 0.4, 0.8, 0.3), w * 0.5)
	var up := p[CHEST].normalized(); var fwd := p[TURN].normalized(); var hipb := Basis.looking_at(fwd.lerp(Vector3.FORWARD, 0.6).normalized(), Vector3.UP.lerp(up, 0.40).normalized()); var tz := -(fwd - up * fwd.dot(up)).normalized(); var top := Basis(up.cross(tz), up, tz)
	var root := _o("root"); _root("root", Transform3D(hipb, p[HIP])); var chain := p[HIP]; var lastn := "root"; var lastb := hipb # Wirbelsäule
	for a: Array in [["spine05", 0.35], ["spine03", 0.7], ["spine01", 1.0], ["neck01", 1.0]]:
		var b := hipb.slerp(top, a[1]); chain += lastb * (_o(a[0]) - (_o(lastn) if lastn != "root" else root)); _put(a[0], chain, b if a[0] != "neck01" else b.slerp(_gaze_basis(top), 0.45)); lastn = a[0]; lastb = b if a[0] != "neck01" else b.slerp(_gaze_basis(top), 0.45)
	var neck := chain; var hd := neck + lastb * (_o("head") - _o("neck01")); _aim(hd, top, talk, delta); _put("head", hd, _gaze_basis(top))
	for i in 2: _arm(i, p, delta)
	for i in 2:
		var s := "R" if i else "L"; var sg := 1.0 if i else -1.0; var a := p[HIP] + hipb * (_o("upperleg01." + s) - root)
		var foot := Basis(Vector3.UP, -sg * 0.13); var t := p[FOOT_L + i]; var tip := clampf((t.y / size - 0.10) * 2.4, 0.0, 0.9); _limb("upperleg01." + s, "lowerleg01." + s, "foot." + s, a, t, Vector3(sg * p[KNEE].x, 0.1, -1), Vector3.FORWARD); _put("foot." + s, skel.get_bone_global_pose(_bones["lowerleg01." + s]) * ((_rest["lowerleg01." + s] as Transform3D).affine_inverse() * _o("foot." + s)), foot * Basis(Vector3.RIGHT, -tip))


func _put(n: String, at: Vector3, turn_: Basis) -> void: skel.set_bone_global_pose(_bones[n], Transform3D(turn_ * (_rest[n] as Transform3D).basis, at))
func _root(n: String, t: Transform3D) -> void: skel.set_bone_global_pose(_bones[n], Transform3D(t.basis * (_rest[n] as Transform3D).basis, t.origin))


static func _hand_frame(f: Vector3, palm_: Vector3) -> Basis: var z := -f.normalized(); var y := -(palm_ - z * palm_.dot(z)).normalized(); return Basis(y.cross(z), y, z)
static func _frame(d: Vector3, pole: Vector3) -> Basis: var x := d.normalized(); var y := (pole - x * pole.dot(x)).normalized(); return Basis(x, y, x.cross(y))


## Zwei Knochen von a nach t, der Knick zeigt zum Pol
func _limb(up: String, low: String, end: String, a: Vector3, t: Vector3, pole: Vector3, rest_pole: Vector3) -> Vector3:
	var A := _o(up); var K := _o(low); var E := _o(end); var l1 := A.distance_to(K); var l2 := K.distance_to(E); var d := t - a; var l := clampf(d.length(), 0.10, (l1 + l2) * 0.997); d = d.normalized(); if absf(d.dot(pole.normalized())) > 0.995: pole += Vector3(0.2, 0.3, 0.1)
	var side := (pole - d * pole.dot(d)).normalized(); var c := clampf((l1 * l1 + l * l - l2 * l2) / (2.0 * l1 * l), -1.0, 1.0); var k := a + (d * c + side * sqrt(1.0 - c * c)) * l1; var e := a + d * l
	_put(up, a, _frame(k - a, side) * _frame(K - A, rest_pole).inverse()); _put(low, k, _frame(e - k, side) * _frame(E - K, rest_pole).inverse()); return e


func _arm(i: int, p: PackedVector3Array, delta: float) -> void:
	var s := "R" if i else "L"; var sg := 1.0 if i else -1.0; var t := p[HAND_L + i]; var hb := _hand_frame(p[FING_L + i], p[PALM_L + i])
	_grab[i] = move_toward(_grab[i], float(hold[i] != null), delta * 3.2)
	if hold[i] != null and is_instance_valid(hold[i]): _grab_at[i] = skel.global_transform.affine_inverse() * (hold[i] as Node3D).global_transform.orthonormalized()
	if _grab[i] > 0.0: var g := smoothstep(0.0, 1.0, _grab[i]); t = t.lerp(_grab_at[i].origin, g); hb = hb.orthonormalized().slerp(_grab_at[i].basis.orthonormalized(), g)
	if tremble > 0.0: t += Vector3(sin(_t * 47.0 + i), sin(_t * 53.0 + 2.0 * i), sin(_t * 41.0)) * 0.0035 * tremble; hb = hb * Basis(Vector3.BACK, sin(_t * 49.0 + i) * 0.05 * tremble)
	var sh := skel.get_bone_global_pose(_bones["spine01"]) * ((_rest["spine01"] as Transform3D).affine_inverse() * _o("clavicle." + s)); var chest := skel.get_bone_global_pose(_bones["spine01"]).basis * (_rest["spine01"] as Transform3D).basis.inverse()
	sh += chest * Vector3(-0.012 * sg, 0, 0) * size; var ua := sh + chest * (_o("upperarm01." + s) - _o("clavicle." + s)); var to := t - ua; var lift := lerpf(-0.30, 0.45, smoothstep(-1.0, 0.75, to.normalized().y)) + clampf((to.length() - 0.46 * size) * 1.2, 0.0, 0.12) # Schulter geht mit
	var cb := chest * Basis(Vector3.BACK, sg * lift * 0.8); _put("clavicle." + s, sh, cb); ua = sh + cb * (_o("upperarm01." + s) - _o("clavicle." + s)); var rp := (_o("lowerarm01." + s) - _o("upperarm01." + s)).cross(Vector3.UP).normalized() * 0.0 + Vector3(0, -0.35, 1).normalized()
	var w := _limb("upperarm01." + s, "lowerarm01." + s, "wrist." + s, ua, t, chest * p[ELB_L + i], rp); _put("wrist." + s, w, hb * _hand_frame(_rest["fing." + s], _rest["palm." + s]).inverse())
	# Unterarm dreht mit der Hand mit
	var fa := skel.get_bone_global_pose(_bones["lowerarm01." + s]); var fd := fa.basis * (_rest["lowerarm01." + s] as Transform3D).basis.inverse(); var axis := (w - fa.origin).normalized(); var want := (hb * _hand_frame(_rest["fing." + s], _rest["palm." + s]).inverse()) * fd.inverse(); var q := want.orthonormalized().get_rotation_quaternion(); var roll := wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(axis), q.w), -PI, PI)
	var wrist := skel.get_bone_global_pose(_bones["wrist." + s]); skel.set_bone_global_pose(_bones["lowerarm01." + s], Transform3D(Basis(axis, roll * 0.45) * fa.basis, fa.origin)); skel.set_bone_global_pose(_bones["wrist." + s], wrist)
	fingers(i, p[CURL][i])


func fingers(i: int, curl: float) -> void: curl_fingers(skel, _bones, _rest, "R" if i else "L", curl)


static func curl_fingers(sk: Skeleton3D, bones: Dictionary, rest: Dictionary, s: String, curl: float) -> void:
	for f in range(1, 6):
		for k in [1, 2]:
			var n := "finger%d-%d.%s" % [f, k, s]; if not bones.has(n): continue
			var a := curl * (1.45 if k == 1 else 1.55) * (1.0 + 0.06 * (f - 3)) if f > 1 else curl * (0.55 if k == 1 else 0.75)
			sk.set_bone_pose_rotation(bones[n], sk.get_bone_rest(bones[n]).basis.get_rotation_quaternion() * Quaternion(rest["curl." + n], a))


# ------------------------------------------------------------ Blick und Gesicht
func _aim(from: Vector3, top: Basis, talk: float, delta: float) -> void:
	var to := top * Vector3(0, -0.02, -1); var at := look_to.global_position if is_instance_valid(look_to) else look_at_point
	if at != Vector3.INF: to = (skel.global_transform.affine_inverse() * at - from - Vector3(0, 0.09 * size, 0)).normalized()
	var l := top.inverse() * to; var yaw := clampf(atan2(-l.x, -l.z), -1.15, 1.15); var pitch := clampf(asin(clampf(l.y, -1.0, 1.0)), -0.75, 0.55); _dart_in -= delta
	if _dart_in <= 0.0: _dart_in = randf_range(0.5, 2.6); _dart = Vector3(randfn(0.0, 0.035), randfn(0.0, 0.022), 0)
	var want := Vector3(-sin(yaw * 0.82) * cos(pitch * 0.8), sin(pitch * 0.8), -cos(yaw * 0.82) * cos(pitch * 0.8)) + Vector3(sin(_t * 0.9) * 0.015, sin(_t * 4.6) * 0.030 * talk + sin(_t * 1.1) * 0.012, 0); _head = _head.lerp(want.normalized(), 1.0 - exp(-delta * 5.0)).normalized()
	for n: String in ["eye.L", "eye.R"]: # Augen sind schneller als der Kopf
		var e := skel.get_bone_global_pose(_bones["head"]) * ((_rest["head"] as Transform3D).affine_inverse() * _o(n)); var hb := _gaze_basis(top); var dir := (skel.global_transform.affine_inverse() * at - e).normalized() if at != Vector3.INF else hb * Vector3.FORWARD
		var h := hb.inverse() * dir; h = Vector3(clampf(h.x, -0.42, 0.42), clampf(h.y, -0.28, 0.25), minf(h.z, -0.5)).normalized() + _dart; skel.set_bone_global_pose(_bones[n], Transform3D(hb * Basis.looking_at(h.normalized(), Vector3.UP) * (_rest[n] as Transform3D).basis, e))


func _gaze_basis(top: Basis) -> Basis: return Basis.looking_at(top * _head, (top.y + Vector3.UP * 0.8).normalized())


func _face(delta: float) -> void:
	_blink -= delta; var lid := 0.0; if _blink < 0.0: lid = sin(clampf(-_blink / 0.15, 0.0, 1.0) * PI); if _blink < -0.15: _blink = randf_range(1.6, 5.0)
	var loud := 0.0
	if voice.playing: var db := AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index("Stimmen"), 0); loud = clampf((db + 42.0) / 34.0, 0.0, 1.0) if db > -90.0 else (0.35 + 0.35 * sin(_t * 17.0)) * float(sin(_t * 3.1) > -0.7)
	elif _silent > 0.0: loud = clampf(0.35 + 0.35 * sin(_t * 17.0) + 0.2 * sin(_t * 7.3), 0.0, 1.0) * float(sin(_t * 2.7) > -0.75)
	_mouth = lerpf(_mouth, loud, 1.0 - exp(-delta * 22.0)); var wide := 0.5 + 0.5 * sin(_t * 5.1); var want := {"lid": lid, "auf": _mouth * 0.36, "spitz": _mouth * 0.50 * (1.0 - wide), "breit": _mouth * 0.20 * wide}
	for n: String in ["lachen", "trauer", "zorn", "staunen"]: want[n] = float(mood.get(n, 0.0))
	for n: String in want:
		var v: float = want[n]; if n in ["lachen", "trauer", "zorn", "staunen"]: v = lerpf(_shape.get(n, 0.0), v, 1.0 - exp(-delta * 3.0))
		if absf(v - float(_shape.get(n, -1.0))) < 0.002: continue
		_shape[n] = v; for m in _faces: var i := m.find_blend_shape_by_name(n); if i >= 0: m.set_blend_shape_value(i, v)
