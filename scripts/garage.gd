class_name Garage extends Node3D
## Der Raum der Garage: eigenes Auto unter Deckenlicht, Werkbank, Reifenregal, Kamerafahrten zu den Teilen. Liegt tief unter der Strecke, die solange aus ist.

const SHOTS := { ## Winkel (0 = von vorn, plus = linke Seite), Höhe, Abstand, Schwenk, Punkt am Auto (hoch, längs, vorn negativ), Blick neben das Auto, Öffnung
	"ganz": [0.72, 1.35, 6.6, 0.10, 0.15, -0.1, -0.50, 44.0], "motor": [2.40, 1.75, 4.2, 0.10, 0.43, 0.9, -0.45, 42.0], "aero": [0.52, 0.95, 4.4, 0.10, 0.05, -2.0, -0.50, 42.0], "fahrwerk": [0.75, 0.75, 3.1, 0.08, 0.26, -1.55, -0.45, 40.0],
	"bremsen": [1.45, 0.50, 2.7, 0.06, 0.26, -1.75, -0.50, 38.0], "getriebe": [2.85, 0.95, 4.0, 0.10, 0.27, 2.0, -0.45, 42.0], "gewicht": [1.52, 1.10, 6.8, 0.08, 0.14, 0.0, -0.55, 44.0], "seite": [1.25, 1.30, 6.7, 0.14, 0.15, 0.0, -0.60, 44.0],
	"oben": [0.62, 2.55, 6.2, 0.10, 0.12, -0.2, -0.40, 44.0], "helm": [0.70, 1.35, 3.1, 0.08, 0.61, 0.0, -0.62, 38.0], "halo": [0.95, 1.55, 3.4, 0.08, 0.65, -0.1, -0.62, 38.0], "nummer": [1.30, 1.25, 3.7, 0.10, 0.52, 1.75, -0.42, 40.0]}
const DEEP := Vector3(0, -200, 0)
var cam := Camera3D.new()
var shot := "ganz"
var skin: CarSkin
var body: Node3D
var _now := []
var _t := 0.0
var _mats := {}


func _init() -> void:
	position = DEEP; _room(); _things(); _lights(); add_child(cam); cam.near = 0.05; cam.far = 60.0
	body = load("res://assets/generated/%s.glb" % ("car_quest" if CarSkin.quest else "car")).instantiate(); add_child(body); skin = CarSkin.new(body, true, Color.BLACK, Color.BLACK); CarSkin.arms(body, body.find_child("steer"))
	for m in skin.mats: # Spiegelungen: zwei Lichtreihen über der Halle, unabhängig von der Strecke
		m.set_shader_parameter("sunlit", 0.0); m.set_shader_parameter("dusk", 0.0); m.set_shader_parameter("frame", Basis.IDENTITY); m.set_shader_parameter("hall", 1.0); m.set_shader_parameter("along", Vector4(3.0, 0.0, 11.0, 15.0))
	for n: String in ["wheel_fl", "wheel_fr"]: (body.find_child(n) as Node3D).rotation.y = -0.16
	skin.leds.set_shader_parameter("lights", PackedVector4Array(range(21).map(func(_i: int) -> Vector4: return Vector4.ZERO))); skin.tail.emission_energy_multiplier = 2.0


func _mat(c: Color, rough: float, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var key := [c, rough, metal, glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal
		if glow > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = glow
		_mats[key] = m
	return _mats[key]


func _box(size: Vector3, at: Vector3, m: Material, shadow := true) -> MeshInstance3D:
	var n := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; n.mesh = b; n.material_override = m; n.position = at; add_child(n)
	if not shadow: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func _tex(name_: String, tint: Color, size: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_texture = load("res://assets/textures/%s_diff.jpg" % name_); m.normal_enabled = true; m.normal_texture = load("res://assets/textures/%s_nor_gl.jpg" % name_); m.albedo_color = tint; m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE / size; m.roughness = rough; m.normal_scale = 0.5; return m


func _room() -> void:
	var floor_ := _tex("concrete_floor_02", Color(0.42, 0.44, 0.48), 3.0, 0.30); floor_.metallic_specular = 0.35; floor_.normal_scale = 0.12; var wall := _tex("concrete_floor_02", Color(0.55, 0.58, 0.66), 4.0, 0.85); var dark := _mat(Color(0.15, 0.17, 0.22), 0.55, 0.1); var red := _mat(Look.ACCENT, 0.4, 0.0, 0.25)
	_box(Vector3(15, 0.2, 19), Vector3(0, -0.1, 0), floor_); _box(Vector3(15, 0.2, 19), Vector3(0, 4.7, 0), _mat(Color(0.03, 0.033, 0.04), 0.9), false)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0.2, 4.8, 19), Vector3(s * 7.4, 2.3, 0), wall, false); _box(Vector3(15, 4.8, 0.2), Vector3(0, 2.3, s * 9.4), wall, false)
		for i in 7: _box(Vector3(0.08, 2.9, 2.3), Vector3(s * 7.26, 1.75, -7.5 + 2.5 * i), dark, false) # Wandtafeln
		_box(Vector3(0.10, 0.07, 18.6), Vector3(s * 7.25, 3.32, 0), red, false); _box(Vector3(0.12, 0.16, 18.8), Vector3(s * 7.25, 0.08, 0), dark, false); _box(Vector3(0.10, 0.07, 0.10), Vector3(s * 7.25, 3.32, 0), red, false)
		_box(Vector3(14.6, 0.07, 0.10), Vector3(0, 3.32, s * 9.25), red, false)
		for i in 5: _box(Vector3(2.6, 2.9, 0.08), Vector3(-5.6 + 2.8 * i, 1.75, s * 9.26), dark, false)
	for x: float in [-1.7, 1.7]: _box(Vector3(0.07, 0.004, 7.0), Vector3(x, 0.002, 0), _mat(Color(0.8, 0.8, 0.78), 0.5), false)
	for z: float in [-3.5, 3.5]: _box(Vector3(3.47, 0.004, 0.07), Vector3(0, 0.002, z), _mat(Color(0.8, 0.8, 0.78), 0.5), false)
	for at: Array in [[Vector3(-7.18, 2.35, 0.2), PI * 0.5, 0.0080], [Vector3(7.18, 2.35, 0.2), -PI * 0.5, 0.0080], [Vector3(0, 2.35, 9.18), PI, 0.0080], [Vector3(0, 2.35, -9.18), 0.0, 0.0080]]:
		var l := Label3D.new(); l.text = "VELOSITY"; l.font = Look.bold; l.font_size = 170; l.outline_size = 0; l.pixel_size = at[2]; l.modulate = Color(0.92, 0.94, 1.0); l.shaded = false; l.position = at[0]; l.rotation.y = at[1]; l.double_sided = false; add_child(l)


## Werkbänke, Rollwagen, Bildschirme und Reifenregale an den Wänden
func _things() -> void:
	var steel := _mat(Color(0.35, 0.37, 0.41), 0.35, 0.9); var red := _mat(Color(0.55, 0.05, 0.03), 0.35, 0.2); var black := _mat(Color(0.02, 0.022, 0.027), 0.5, 0.2); var screen := _mat(Color(0.12, 0.42, 0.95), 0.3, 0.0, 1.6)
	for s: float in [-1.0, 1.0]:
		for i in 3: # Schubladenschränke mit Arbeitsplatte
			var p := Vector3(s * 6.75, 0.0, -6.6 + 2.15 * i); _box(Vector3(0.8, 0.86, 2.0), p + Vector3(0, 0.45, 0), black); _box(Vector3(0.9, 0.05, 2.12), p + Vector3(0, 0.91, 0), steel)
			for d in 4: _box(Vector3(0.02, 0.17, 1.86), p + Vector3(-s * 0.405, 0.16 + 0.2 * d, 0), red); _box(Vector3(0.03, 0.02, 1.5), p + Vector3(-s * 0.42, 0.22 + 0.2 * d, 0), steel, false)
		for i in 2: var q := Vector3(s * 6.95, 1.45, -5.6 + 2.15 * i); _box(Vector3(0.05, 0.58, 1.0), q, black); _box(Vector3(0.02, 0.50, 0.92), q + Vector3(-s * 0.03, 0, 0), screen, false); _box(Vector3(0.06, 0.3, 0.08), q - Vector3(0, 0.36, 0), steel)
		_box(Vector3(0.6, 0.75, 0.9), Vector3(s * 4.9, 0.48, 5.6), red); _box(Vector3(0.64, 0.04, 0.94), Vector3(s * 4.9, 0.88, 5.6), steel) # Rollwagen
		for d in 4: _box(Vector3(0.02, 0.012, 0.82), Vector3(s * 4.59, 0.25 + 0.17 * d, 5.6), black, false)
	var lib: Node3D = load("res://assets/generated/car_quest.glb").instantiate(); var stock := CarSkin.new(lib, true, Color(0.01, 0.011, 0.014), Color(0.02, 0.02, 0.024)); var k := 0
	for m in stock.mats: m.set_shader_parameter("hall", 1.0); m.set_shader_parameter("sunlit", 0.0); m.set_shader_parameter("dusk", 0.0); m.set_shader_parameter("along", Vector4(3.0, 0.0, 11.0, 15.0))
	var proto: MeshInstance3D = lib.find_child("wheel_rl")
	for s: float in [-1.0, 1.0]:
		for h: float in [0.12, 0.92, 1.72]: _box(Vector3(0.62, 0.04, 4.6), Vector3(s * 6.85, h, 3.4), steel) # Regalböden
		for z: float in [1.12, 5.68]: _box(Vector3(0.62, 2.5, 0.05), Vector3(s * 6.85, 1.25, z), steel)
		for row in 3:
			for i in 6:
				var kind: String = ["weich", "mittel", "hart"][row]; var w: MeshInstance3D = proto.duplicate(); add_child(w); w.position = Vector3(s * 6.85, 0.50 + 0.8 * row, 1.55 + 0.74 * i); w.rotation = Vector3(0.7 * k, 0.0 if s > 0.0 else PI, 0); k += 1
				for q in w.mesh.get_surface_count():
					var o: Material = proto.get_surface_override_material(q)
					if o == stock.tyre:
						if not _mats.has(kind): var c: Array = Pit.D.sorten[kind].farbe; _mats[kind] = o.duplicate(); (_mats[kind] as ShaderMaterial).set_shader_parameter("band", Vector3(c[0], c[1], c[2]))
						o = _mats[kind]
					w.set_surface_override_material(q, o)
	lib.free()


func _lights() -> void:
	var tube := _mat(Color(0.93, 0.96, 1.0), 0.5, 0.0, 2.6)
	for x: float in [-4.6, -2.3, 0.0, 2.3, 4.6]:
		for z: float in [-5.2, 0.0, 5.2]: _box(Vector3(0.16, 0.05, 3.6), Vector3(x, 4.52, z), tube, false)
	for a: Array in [[Vector3(-3.6, 4.4, -4.6), 26.0, true], [Vector3(3.6, 4.4, -3.8), 20.0, true], [Vector3(-3.2, 4.4, 4.4), 16.0, true], [Vector3(3.6, 4.4, 4.6), 16.0, false], [Vector3(0, 4.4, 0), 14.0, true]]:
		var l := SpotLight3D.new(); l.position = a[0]; l.light_energy = a[1]; l.light_color = Color(0.97, 0.98, 1.0); l.spot_range = 13.0; l.spot_angle = 62.0; l.spot_angle_attenuation = 0.8; l.spot_attenuation = 1.0; l.light_size = 0.5; l.light_specular = 0.12; l.shadow_enabled = a[2] and not CarSkin.quest; l.shadow_bias = 0.03; l.shadow_blur = 2.0; add_child(l)
		l.basis = Basis.looking_at(Vector3(0, 0.3, a[0].z * 0.2) - a[0], Vector3.FORWARD)
	for a: Array in [[Vector3(-5.4, 2.8, -4.5), 1.6], [Vector3(5.4, 2.8, -4.5), 1.6], [Vector3(-5.2, 2.6, 3.5), 1.8], [Vector3(5.2, 2.6, 3.5), 1.8]]: var o := OmniLight3D.new(); o.position = a[0]; o.light_energy = a[1] * 1.6; o.light_specular = 0.1; o.omni_range = 7.5; add_child(o)
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.02, 0.022, 0.03); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.62, 0.68, 0.80); e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_white = 6.0; e.glow_enabled = true; e.glow_intensity = 0.22; e.glow_bloom = 0.0; e.glow_hdr_threshold = 3.0; e.ssr_max_steps = 48; e.adjustment_enabled = true; e.adjustment_contrast = 1.06; e.adjustment_saturation = 1.06
	if CarSkin.quest: e.glow_enabled = false; e.adjustment_enabled = false
	cam.environment = e


func quality(level: String) -> void:
	if not CarSkin.quest: cam.environment.ssr_enabled = level == "ultra"; cam.environment.ssao_enabled = level != "mittel"


func dress() -> void: Tuning.dress(skin, body)


## Kamera langsam ums Auto, bei neuer Einstellung weich hinüber
func advance(delta: float) -> void:
	_t += delta; var to: Array = SHOTS[shot]
	if _now.is_empty(): _now = to.duplicate()
	for i in to.size(): _now[i] = lerpf(_now[i], to[i], 1.0 - exp(-delta * 3.4))
	var a: float = _now[0] + sin(_t * 0.22) * _now[3]; var p := Vector3(0, _now[4], _now[5]); var side := Vector3(-sin(a), 0, -cos(a)) * float(_now[2]); var from := p + side; from.y = _now[1] + sin(_t * 0.17) * 0.05
	from.x = clampf(from.x, -6.2, 6.2); cam.position = from; var right := -side.cross(Vector3.UP).normalized(); cam.look_at(global_position + p + right * float(_now[6]) * float(_now[2]) * 0.62); cam.fov = _now[7]
