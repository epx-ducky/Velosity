class_name World extends Node3D
## Baut die Welt aus den erzeugten Dateien und wählt Material und Details je Grafikprofil.

const SUN := Color(1.0, 0.85, 0.66)
const GEN := "res://assets/generated/"
const TEXTURES := "res://assets/textures/"

var track: Track
var quest: bool
var sun := DirectionalLight3D.new()
var _mats := {}
var _light_img: Image


func setup(t: Track, is_quest: bool) -> void:
	track = t; quest = is_quest
	_environment(); _track_meshes(); _trees()
	if not quest: _tufts()


func _environment() -> void:
	var env := Environment.new(); var sky := Sky.new(); var pano := PanoramaSkyMaterial.new()
	pano.panorama = load(TEXTURES + "sky.hdr"); pano.energy_multiplier = 0.85; sky.sky_material = pano; sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY; env.sky = sky
	var dir := Vector3(track.d.sun[0], track.d.sun[1], track.d.sun[2])
	env.sky_rotation = Vector3(0, SKY_YAW + atan2(-dir.x, -dir.z), 0) # Sonne im Bild auf die Lichtrichtung drehen
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 5.0; env.tonemap_exposure = 1.05
	env.fog_enabled = true; env.fog_light_color = Color(0.86, 0.72, 0.60); env.fog_light_energy = 0.85; env.fog_density = 0.00022; env.fog_sky_affect = 0.0; env.fog_sun_scatter = 0.25
	if not quest:
		env.glow_enabled = true; env.glow_intensity = 0.35; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.4
		env.adjustment_enabled = true; env.adjustment_contrast = 1.06; env.adjustment_saturation = 1.10
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun.light_color = SUN; sun.light_energy = 2.6; sun.look_at_from_position(dir, Vector3.ZERO)
	sun.light_angular_distance = 0.6; sun.shadow_enabled = not quest
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_max_distance = 260.0
	sun.directional_shadow_split_1 = 0.035; sun.directional_shadow_split_2 = 0.12; sun.directional_shadow_split_3 = 0.38; sun.directional_shadow_blend_splits = true
	add_child(sun)
	if quest: _light_img = (load(GEN + "groundlight.webp") as Texture2D).get_image(); _light_img.decompress(); _light_img.resize(1024, 1024 * _light_img.get_height() / _light_img.get_width())


const SKY_YAW := 0.6283 ## Sonne im Panorama bei u = 0,600


## Quest: Das Auto hat keine Echtzeitschatten und wird stattdessen mit dem gebackenen Licht gedimmt.
func shade_car(p: Vector3, delta: float) -> void:
	if not quest: return
	var r: PackedFloat32Array = track.d.light_rect; var u := Vector2((p.x - r[0]) / r[2], (p.z - r[1]) / r[3]).clampf(0.0, 0.999)
	var vis := _light_img.get_pixel(int(u.x * _light_img.get_width()), int(u.y * _light_img.get_height())).r
	sun.light_energy = lerpf(sun.light_energy, 0.25 + 2.35 * vis, 1.0 - exp(-delta * 14.0))


func shader(name_: String, tex := "", nor := "") -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % name_); var c := SUN.srgb_to_linear() * 2.6
	var set_ := func(k: String, v: Variant) -> void: m.set_shader_parameter(k, v)
	set_.call("sun_dir", Vector3(track.d.sun[0], track.d.sun[1], track.d.sun[2])); set_.call("sun_col", Vector3(c.r, c.g, c.b))
	set_.call("sky_col", Vector3(0.40, 0.50, 0.66)); set_.call("bounce_col", Vector3(0.20, 0.17, 0.13)); set_.call("horizon_col", Vector3(0.95, 0.78, 0.60))
	if tex: set_.call("tex", load(tex))
	if nor and not quest: set_.call("nor", load(nor))
	return m


func ground(name_: String, tex: String) -> ShaderMaterial:
	var m := shader(name_, TEXTURES + tex + "_diff.jpg", TEXTURES + tex + "_nor_gl.jpg"); var r: PackedFloat32Array = track.d.light_rect
	m.set_shader_parameter("light_map", load(GEN + "groundlight.webp")); m.set_shader_parameter("light_rect", Vector4(r[0], r[1], r[2], r[3]))
	var i: PackedFloat32Array = track.d.island; m.set_shader_parameter("pit", Vector4(i[0] - 170.0, i[1] - i[0] + 340.0, track.start - 190.0, 400.0)); m.set_shader_parameter("track_len", track.length)
	return m


static func std(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.metallic = metal; m.roughness = rough; return m


func _track_meshes() -> void:
	_mats = {
		"asphalt": ground("asphalt", "asphalt_track"), "grass": ground("grass", "leafy_grass"), "gravel": ground("gravel", "gravel_floor_02"),
		"kerb": ground("kerb", "asphalt_track"), "paint": ground("paint", "asphalt_track"), "prop": shader("prop"),
		"ads": shader("ads", GEN + "atlas.png"), "crowd": shader("crowd", GEN + "crowd.png"), "fence": shader("fence", GEN + "fence.png"),
		"glass": std(Color(0.10, 0.12, 0.14), 0.9, 0.07),
	}
	var glow := StandardMaterial3D.new(); glow.vertex_color_use_as_albedo = true; glow.vertex_color_is_srgb = true; glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if not quest: glow.albedo_color = Color(1.5, 1.5, 1.5)
	_mats.glow = glow
	var ranges := {"fence": 420.0, "kerb": 800.0, "paint": 420.0, "crowd": 900.0, "ads": 1100.0}
	var root: Node3D = load(GEN + "track.glb").instantiate(); add_child(root)
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var kind := m.name.get_slice("_", 0); m.material_override = _mats[kind]
		if ranges.has(kind): m.visibility_range_end = ranges[kind] + m.get_aabb().size.length() * 0.5
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind in ["prop", "ads", "crowd", "glass"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func multi(mesh: Mesh, xf: Array[Transform3D], cols: Array[Color], mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = xf.size()
	var c := Vector3.ZERO
	for t in xf: c += t.origin / xf.size()
	for i in xf.size(): mm.set_instance_transform(i, Transform3D(xf[i].basis, xf[i].origin - c)); mm.set_instance_color(i, cols[i])
	var node := MultiMeshInstance3D.new(); node.multimesh = mm; node.material_override = mat; node.position = c; return node


func _trees() -> void:
	var lib: Node3D = load(GEN + "trees.glb").instantiate(); var mesh := func(k: String) -> Mesh: return (lib.find_child(k) as MeshInstance3D).mesh
	var leaf := shader("foliage", GEN + "foliage.png"); var far := shader("foliage", GEN + "impostor.png")
	if not quest: leaf.set_shader_parameter("sway", 0.006)
	# [Netz, ab, bis]
	var lod: Array = [["hi", 0.0, 120.0], ["lo", 120.0, 300.0], ["far", 300.0, 0.0]]
	var size := 120.0
	if quest: size = 300.0; lod = [["lo", 0.0, 240.0], ["far", 240.0, 0.0]] # große Zellen sparen Draw Calls
	var cells := {}; var a := PackedFloat32Array(track.d.trees)
	for i in range(0, a.size(), 7):
		var key := Vector3i(floori(a[i] / size), floori(a[i + 2] / size), int(a[i + 5]))
		if not cells.has(key): cells[key] = [[] as Array[Transform3D], [] as Array[Color]]
		var b := Basis(Vector3.UP, a[i + 3]).scaled(Vector3.ONE * a[i + 4]); cells[key][0].append(Transform3D(b, Vector3(a[i], a[i + 1], a[i + 2])))
		var t: float = a[i + 6]; cells[key][1].append(Color(0.48 + t * t * 0.75, 0.80 + t * 0.15, 0.6, 1.0) if key.z == 0 else Color(0.8, 0.85 + t * 0.3, 0.75 + t * 0.2, 1.0))
	for k: Vector3i in cells:
		for l: Array in lod:
			var node := multi(mesh.call(("broad_" if k.z == 0 else "pine_") + l[0]), cells[k][0], cells[k][1], far if l[0] == "far" else leaf)
			node.visibility_range_begin = l[1]; node.visibility_range_end = l[2]
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if l[0] != "far" and not quest else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
	lib.free()


## Grasbüschel neben der Strecke, nur Desktop.
func _tufts() -> void:
	var lib: Node3D = load(GEN + "trees.glb").instantiate(); var mesh: Mesh = (lib.find_child("tuft") as MeshInstance3D).mesh
	var mat := shader("foliage", GEN + "foliage.png"); mat.set_shader_parameter("sway", 0.12); var rng := RandomNumberGenerator.new(); rng.seed = 5
	var step := 40.0; var s := 0.0
	while s < track.length:
		var xf: Array[Transform3D] = []; var cols: Array[Color] = []
		for i in 1500:
			var q := s + rng.randf() * step; var side := -1.0 if rng.randf() < 0.5 else 1.0; var x := side * (7.4 + 24.0 * rng.randf() ** 1.6)
			if track.surface(q, x) != Track.GRASS or absf(x) > track.at(track.d["wall_r" if side > 0.0 else "wall_l"], q) + 0.4: continue
			var h := rng.randf_range(0.22, 0.5); xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.6, h, 0.6)), track.point(q, x) - Vector3(0, 0.02, 0)))
			var g := rng.randf_range(0.55, 0.95); cols.append(Color(g * 0.5, g * 0.62, g * 0.36))
		if not xf.is_empty():
			var n := multi(mesh, xf, cols, mat); n.visibility_range_end = 95.0; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
		s += step
	lib.free()
