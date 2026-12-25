class_name Wreck extends Node3D
## Sichtbare Folgen von Treffern: Funken, Splitter, abgerissene Flügel und Räder, Rauch. Höchstens MOST Teile gleichzeitig.

const MOST := 60
var track: Track
var cam: Camera3D
var _bits: Array = [] ## [Knoten, Tempo, Drehung, Alter, halbe Höhe, rollt, Streckenpunkt]
var _smoke := {} ## Auto -> Rauchfahne
var _fire := {} ## Auto -> Flammen am Wrack
var _flame := StandardMaterial3D.new()
var _soot := StandardMaterial3D.new()
var _boom := AudioStreamPlayer3D.new()
var _glow := StandardMaterial3D.new()
var _puff := StandardMaterial3D.new()


func _ready() -> void:
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _glow.albedo_color = Color(6.0, 2.6, 0.7); _glow.vertex_color_use_as_albedo = true
	if CarSkin.quest: _glow.albedo_color = Color(2.2, 1.0, 0.3); _glow.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER; _glow.distance_fade_min_distance = 1.0; _glow.distance_fade_max_distance = 3.5 # sonst weiße Balken direkt vor den Augen
	_puff.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; _puff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _puff.vertex_color_use_as_albedo = true; _puff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var g := GradientTexture2D.new(); g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(0.5, 0.0); var c := Gradient.new(); c.set_color(0, Color(1, 1, 1, 0.55)); c.set_color(1, Color(1, 1, 1, 0.0)); g.gradient = c; _puff.albedo_texture = g
	_soot = _puff.duplicate(); _soot.albedo_texture = load("res://assets/generated/puffs.png"); _soot.particles_anim_h_frames = 2; _soot.particles_anim_v_frames = 2; _flame = _soot.duplicate(); _flame.albedo_color = Color(1.0, 1.0, 1.0) if CarSkin.quest else Color(1.6, 1.6, 1.6)
	for m: StandardMaterial3D in [_puff, _soot, _flame]: # aus dem Cockpit: dicht vor den Augen durchsichtig, ohne harte Schnittkanten an Auto und Boden
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = 0.7; m.distance_fade_max_distance = 2.8
		if not CarSkin.quest: m.proximity_fade_enabled = true; m.proximity_fade_distance = 0.9 # braucht die Tiefe des Bildes, auf der Quest zu teuer
	_boom.stream = load("res://assets/audio/explosion.wav"); _boom.bus = "Effekte"; _boom.unit_size = 45.0; _boom.max_db = 0.0; _boom.attenuation_filter_db = 0.0; add_child(_boom)


func watch(c: Vehicle, skin: CarSkin, wheels: Array[Node3D]) -> void: c.broke.connect(_broke.bind(c, skin, wheels))


func _broke(what: String, at: Vector3, dv: float, c: Vehicle, skin: CarSkin, wheels: Array[Node3D]) -> void:
	if what not in ["funken", "aus", "feuer", "tod"]: skin.wounds(c, wheels)
	if cam and cam.global_position.distance_to(c.global_position) > 260.0: return
	var p := c.global_transform * at; var v := Vector3(c.vel.x, 0, c.vel.y)
	match what:
		"funken": _sparks(p, v, clampi(int(dv * 9.0), 10, 90))
		"vorn", "hinten":
			var base: Color = skin.tint[0]; var accent: Color = skin.tint[1]
			if what == "vorn": _part(Vector3(0.72, 0.03, 0.34), accent, p, v * 0.75, c)
			else: _part(Vector3(0.94, 0.03, 0.30), base, p, v * 0.7, c); _part(Vector3(0.03, 0.42, 0.5), accent, p + c.global_basis.x * 0.45, v * 0.65, c)
			for i in clampi(int(dv), 4, 12): _part(Vector3(randf_range(0.05, 0.22), 0.012, randf_range(0.04, 0.16)), accent if i % 3 == 0 else base if i % 3 == 1 else Color(0.02, 0.02, 0.022), p, v * randf_range(0.5, 0.9), c)
		"rad":
			var w: Node3D = wheels[c.lost].duplicate(); w.visible = true; add_child(w); w.global_transform = Transform3D(c.global_basis, p); _push([w, v * 0.8 + c.global_basis.x * signf(at.x) * randf_range(2.0, 5.0) + Vector3.UP * randf_range(2.0, 4.5), Vector3.ZERO, 0.0, 0.34, true, _at(c)])
		"aus": _trail(c)
		"feuer": _fireball(p, v, c, skin.tint)


func _at(c: Vehicle) -> int: return int(c.s / track.length * track.n)


func _push(b: Array) -> void:
	_bits.append(b)
	if _bits.size() > MOST: (_bits.pop_front()[0] as Node3D).queue_free()


func _part(size: Vector3, colour: Color, p: Vector3, v: Vector3, c: Vehicle) -> void:
	var n := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = size; n.mesh = m; var k := StandardMaterial3D.new(); k.albedo_color = colour.linear_to_srgb(); k.roughness = 0.35; k.metallic = 0.3; n.material_override = k; n.layers = World.CARS; add_child(n)
	n.global_transform = Transform3D(c.global_basis.rotated(Vector3.UP, randf() * TAU), p); _push([n, v + Vector3(randf_range(-3, 3), randf_range(1.0, 5.0), randf_range(-3, 3)), Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)), 0.0, maxf(size.y * 0.5, 0.012), false, _at(c)])


func _sparks(p: Vector3, v: Vector3, n: int) -> void:
	var e := CPUParticles3D.new(); var m := BoxMesh.new(); m.size = Vector3(0.008, 0.008, 0.11); m.material = _glow; e.mesh = m; e.amount = n; e.lifetime = 0.7; e.one_shot = true; e.explosiveness = 0.9; e.particle_flag_align_y = false; e.direction = Vector3.UP; e.spread = 75.0; e.initial_velocity_min = 2.0; e.initial_velocity_max = 9.0; e.gravity = Vector3(0, -9.8, 0); e.scale_amount_min = 0.4
	var g := Gradient.new(); g.set_color(0, Color.WHITE); g.set_color(1, Color(0.5, 0.08, 0.0)); e.color_ramp = g; e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(e); e.global_position = p; e.direction = (v * 0.08 + Vector3.UP).normalized(); e.emitting = true; e.finished.connect(e.queue_free)


## Gleiches Teilchenbild mit dem sparsamen Shader der Quest
var _lean := {}
func _on_quest(m: StandardMaterial3D) -> ShaderMaterial:
	if not _lean.has(m): var k := ShaderMaterial.new(); k.shader = load("res://shaders/puff_quest.gdshader"); k.set_shader_parameter("tex", m.albedo_texture); k.set_shader_parameter("tiles", float(m.particles_anim_h_frames)); _lean[m] = k
	return _lean[m]


## Wie viele Autos im Umkreis rauchen oder brennen
func clouds(at: Vector3) -> int: return (_smoke.keys() + _fire.keys()).filter(func(c: Vehicle) -> bool: return c.global_position.distance_to(at) < 150.0).size()


## Rauch am ausgefallenen Auto
func _trail(c: Vehicle) -> void:
	if _smoke.has(c): return
	var e := CPUParticles3D.new(); var m := QuadMesh.new(); m.size = Vector2.ONE * 1.1; m.material = _on_quest(_puff) if CarSkin.quest else _puff; e.mesh = m; e.amount = 40 if CarSkin.quest else 64; e.lifetime = 2.6; e.local_coords = false; e.direction = Vector3.UP; e.spread = 18.0; e.initial_velocity_min = 0.8; e.initial_velocity_max = 2.0; e.gravity = Vector3(0.4, 0.5, 0); e.angle_max = 360.0
	var s := Curve.new(); s.add_point(Vector2(0, 0.35)); s.add_point(Vector2(1, 1.0)); s.max_value = 4.0; s.set_point_value(1, 3.4); e.scale_amount_curve = s; var g := Gradient.new(); g.set_color(0, Color(0.16, 0.16, 0.17, 0.7)); g.set_color(1, Color(0.24, 0.24, 0.26, 0.0)); e.color_ramp = g; e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(e); e.position = Vector3(0, 0.5, 1.6); _smoke[c] = e


## Teilchenwolke. size: Kantenlänge am Anfang und am Ende
func _cloud(mat: Material, n: int, life: float, size: Vector2, speed: Vector2, colours: Array[Color]) -> CPUParticles3D:
	var e := CPUParticles3D.new(); var m := QuadMesh.new(); m.size = Vector2.ONE; m.material = _on_quest(mat) if CarSkin.quest else mat; e.mesh = m; e.amount = n; e.lifetime = life; e.local_coords = false; e.direction = Vector3.UP; e.spread = 80.0; e.initial_velocity_min = speed.x; e.initial_velocity_max = speed.y; e.damping_min = speed.y * 0.5; e.damping_max = speed.y * 0.8; e.gravity = Vector3(0.3, 2.6, 0); e.angle_max = 360.0; e.angular_velocity_min = -35.0; e.angular_velocity_max = 35.0; e.anim_offset_max = 1.0; e.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; e.emission_sphere_radius = 0.8
	var s := Curve.new(); s.max_value = maxf(size.x, size.y); s.add_point(Vector2(0, size.x)); s.add_point(Vector2(0.35, lerpf(size.x, size.y, 0.75))); s.add_point(Vector2(1, size.y)); e.scale_amount_curve = s; var g := Gradient.new(); g.set_color(0, colours[0]); g.set_color(1, colours[-1])
	for i in range(1, colours.size() - 1): g.add_point(float(i) / (colours.size() - 1), colours[i])
	e.color_ramp = g; e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return e


## Aufprall mit Tempo: Feuerball, schwarzer Rauchpilz, Trümmer, danach brennt das Wrack
func _fireball(p: Vector3, v: Vector3, c: Vehicle, tint: Array[Color]) -> void:
	const HOT: Array[Color] = [Color(1.0, 0.27, 0.035, 0.95), Color(1.0, 0.33, 0.045, 0.95), Color(0.42, 0.07, 0.01, 0.8), Color(0.03, 0.02, 0.018, 0.0)]
	const SOOT: Array[Color] = [Color(0.05, 0.04, 0.035, 0.0), Color(0.05, 0.045, 0.04, 0.95), Color(0.09, 0.085, 0.08, 0.6), Color(0.14, 0.14, 0.14, 0.0)]
	var few := 0.4 if CarSkin.quest else 1.0
	for a: Array in [[_soot, 40, 4.4, Vector2(4.0, 14.0), Vector2(2.0, 9.0), SOOT, 0], [_flame, 70, 1.5, Vector2(2.2, 5.6), Vector2(2.0, 12.0), HOT, 1]]:
		var e := _cloud(a[0], int(a[1] * few), a[2], a[3], a[4], a[5]); e.one_shot = true; e.explosiveness = 0.92; e.sorting_offset = a[6] * 4.0; add_child(e); e.global_position = p + Vector3.UP * 0.4; e.emitting = true; e.finished.connect(e.queue_free)
	_sparks(p, v, 90); _boom.global_position = p; _boom.play()
	for i in 16: _part(Vector3(randf_range(0.06, 0.4), randf_range(0.012, 0.05), randf_range(0.06, 0.3)), tint[0] if i % 3 == 0 else tint[1] if i % 3 == 1 else Color(0.02, 0.02, 0.022), p, v * randf_range(0.2, 0.7) + Vector3(randf_range(-6, 6), randf_range(3, 9), randf_range(-6, 6)), c)
	if not CarSkin.quest: _flash(p)
	if _fire.has(c): return
	var both := Node3D.new(); c.add_child(both); _fire[c] = both
	for z: float in [0.9, -1.9]: # Motor und Nase, die Flammen vorn sieht der Fahrer
		var f := _cloud(_flame, int(34 * few), 0.8, Vector2(1.2, 0.7), Vector2(0.8, 2.4), HOT); f.spread = 20.0; f.gravity = Vector3(0.3, 3.5, 0); f.preprocess = 0.8; both.add_child(f); f.position = Vector3(0, 0.4, z)


## Schein des Feuerballs auf Strecke und Autos
func _flash(p: Vector3) -> void:
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.5, 0.16); l.omni_range = 45.0; l.light_energy = 3.0; add_child(l); l.global_position = p + Vector3.UP * 2.0; var t := l.create_tween(); t.tween_property(l, "light_energy", 13.0, 0.12); t.tween_property(l, "light_energy", 0.0, 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD); t.tween_callback(l.queue_free)


## Brille: jede Teilchenart einmal winzig zeichnen, solange das Menü offen ist. Sonst ruckelt die erste Berührung im Rennen.
func warm(at: Vector3) -> void:
	for m: Material in [_puff, _soot, _flame]: var e := _cloud(m, 1, 0.3, Vector2(0.002, 0.002), Vector2(0.0, 0.01), [Color.WHITE, Color.WHITE]); e.process_mode = PROCESS_MODE_ALWAYS; e.one_shot = true; add_child(e); e.global_position = at; e.emitting = true; e.finished.connect(e.queue_free)
	_sparks(at, Vector3.ZERO, 1); var s := get_child(-1) as CPUParticles3D; s.process_mode = PROCESS_MODE_ALWAYS; s.scale_amount_max = 0.05; s.scale_amount_min = 0.01
	var n := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3.ONE * 0.003; n.mesh = b; var k := StandardMaterial3D.new(); k.roughness = 0.35; k.metallic = 0.3; n.material_override = k; add_child(n); n.global_position = at; get_tree().create_timer(0.5).timeout.connect(n.queue_free)


## Geborgenes Auto raucht nicht mehr
func drop(c: Vehicle) -> void:
	if _fire.has(c): (_fire[c] as Node3D).queue_free(); _fire.erase(c)
	if _smoke.has(c): (_smoke[c] as Node3D).queue_free(); _smoke.erase(c)


## Alles wegräumen, vor jedem Start
func clear() -> void:
	for b: Array in _bits: (b[0] as Node3D).queue_free()
	for c: Vehicle in _smoke: (_smoke[c] as Node3D).queue_free()
	for c: Vehicle in _fire: (_fire[c] as Node3D).queue_free()
	_bits.clear(); _smoke.clear(); _fire.clear(); _boom.stop()


func _process(delta: float) -> void:
	for b: Array in _bits:
		var n: Node3D = b[0]; b[3] += delta
		if b[1] == Vector3.ZERO: continue
		b[1].y -= 9.81 * delta; n.global_position += b[1] * delta; var p := n.global_position; var a := track.locate(Vector2(p.x, p.z), b[6]); b[6] = int(a.x / track.length * track.n); var floor_: float = track.height(a.x, a.y) + b[4]
		var side := track.right[int(a.x / track.length * track.n) % track.n]; var lim_r := track.at(track.d.wall_r, a.x) - 0.3; var lim_l := -track.at(track.d.wall_l, a.x) + 0.3
		if a.y > lim_r and b[1].dot(Vector3(side.x, 0, side.y)) > 0.0 or a.y < lim_l and b[1].dot(Vector3(side.x, 0, side.y)) < 0.0: var r := Vector3(side.x, 0, side.y); b[1] -= r * b[1].dot(r) * 1.4 # Leitplanke
		if b[5]: n.rotate_object_local(Vector3.RIGHT, -Vector2(b[1].x, b[1].z).length() / 0.36 * delta)
		else: var w: Vector3 = b[2]; n.rotate(w.normalized() if w.length() > 0.01 else Vector3.UP, w.length() * delta)
		if p.y < floor_:
			n.global_position.y = floor_; b[1].y = absf(b[1].y) * 0.38 if b[1].y < -1.0 else 0.0; var slow := (1.6 if b[5] else 9.0) * delta; var flat := Vector2(b[1].x, b[1].z).move_toward(Vector2.ZERO, slow); b[1].x = flat.x; b[1].z = flat.y
			if not b[5]: b[2] *= 0.5; if b[1].y == 0.0: n.global_basis = n.global_basis.orthonormalized().slerp(Basis(Vector3.UP, n.global_rotation.y), minf(1.0, delta * 10.0))
			if flat.length() < 0.15 and b[1].y == 0.0: b[1] = Vector3.ZERO; if b[5]: n.rotate_object_local(Vector3.BACK, PI * 0.5); n.global_position.y += -b[4] + 0.19 # Rad kippt um
