class_name World extends Node3D
## Baut die Welt aus den erzeugten Dateien und wählt Material und Details je Grafikprofil.

const SUN := Color(1.0, 0.85, 0.66)
const GEN := "res://assets/generated/"
const TEXTURES := "res://assets/textures/"

var track: Track
var quest: bool
var night: bool
var sun := DirectionalLight3D.new()
var sunny := false ## echte Sonne statt Lampen
var L := {} ## Lichtstimmung aus data/licht.json
static var car_light := {} ## gleiche Stimmung für den Autolack
var _mats := {}
var _light_img: Image
var _L0 := {} ## Lichtstimmung ohne Wetter
var _lit: Array[ShaderMaterial] = [] ## Materialien, deren Licht sich mit dem Wetter ändert
var _flooded: Array[ShaderMaterial] = [] ## dazu Quest-Materialien mit gebackenem Licht
var _sky_mat: ShaderMaterial
var _wet := {} ## laufende Wetterlage
var _thick := 0.0 ## Nebeldichte ohne Gischt


func setup(t: Track, is_quest: bool, is_night: bool) -> void:
	track = t; quest = is_quest; night = is_night; L = Prefs.data("licht")[track.info.licht]; _L0 = L; sunny = night and not L.is_empty() and L.staerke > 0.0; car_light = {}
	_car_sky()
	if quest and night: _quest_world(); return
	if night: _night_environment()
	else: _environment()
	_track_meshes()
	if night: _palms(); _post_quad()
	if night and not sunny: _floodlights()
	if not night or track.info.wald.zahl > 0.0 and track.info.kulisse != "wueste":
		if night: _forest(); _blades()
		else:
			_trees()
			if not quest: _tufts()


var env := Environment.new()


static func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
static func _c(a: Array) -> Color: return Color(a[0], a[1], a[2]).linear_to_srgb()


## Quest: gleiche Stimmung wie auf dem Bildschirm, aber gebackenes Licht, ein Himmel ohne Rechenaufwand, wenige große Netze und keine Effekte nach dem Bild.
func _quest_world() -> void:
	_sky(); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_energy = 0.6; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY # der Himmel wird nur für die Spiegelung gerechnet und dann von dort gelesen
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 7.0 # ohne Überstrahlen und Nebellicht braucht das Bild mehr Grundhelligkeit
	env.fog_enabled = true; env.fog_sky_affect = 0.0; if not L: env.fog_light_energy = 0.35
	_tone_env()
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun.light_color = Color(1.0, 0.95, 0.88); sun.light_energy = 1.4; sun.shadow_enabled = false; sun.rotation = Vector3(-1.1, 0.6, 0); add_child(sun) # nur für die wenigen Teile mit Standardmaterial
	if sunny: sun.look_at_from_position(_v(track.d.sun), Vector3.ZERO)
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/car_quest.gdshader"); _flood(m)
	for k: String in ["flood", "flood_rect", "flood_on", "light_map", "sun_dir", "sun_col"]: car_light[k] = m.get_shader_parameter(k)
	_quest_track(); _quest_palms()
	if not sunny and not track.d.masts.is_empty(): _flares()
	if track.info.wald.zahl > 0.0 and track.info.kulisse != "wueste": _forest()


## Lichtkarte und Sonne an ein Material geben
func _flood(m: ShaderMaterial) -> void:
	var r: PackedFloat32Array = track.d.light_rect; var on := ResourceLoader.exists(track.dir + "flood.webp"); if on: m.set_shader_parameter("flood", load(track.dir + "flood.webp"))
	m.set_shader_parameter("flood_on", float(on)); m.set_shader_parameter("flood_rect", Vector4(r[0], r[1], r[2], r[3])); m.set_shader_parameter("light_map", load(_ground_map()))
	m.set_shader_parameter("sun_dir", _v(track.d.sun)); m.set_shader_parameter("sunlit", float(sunny)); _flooded.append(m); _tone_flood(m)


func _tone_flood(m: ShaderMaterial) -> void:
	m.set_shader_parameter("sun_col", _v(L.sonne) * float(L.staerke) if sunny else Vector3.ZERO)
	if L: var a := _v(L.oben).lerp(_v(L.horizont), 0.4) * float(L.umgebung); m.set_shader_parameter("sky_col", a); m.set_shader_parameter("bounce_col", _v(L.boden) * float(L.umgebung)); m.set_shader_parameter("horizon_col", _v(L.horizont))
	else: m.set_shader_parameter("sky_col", Vector3(0.012, 0.014, 0.020)); m.set_shader_parameter("bounce_col", Vector3(0.016, 0.014, 0.012)); m.set_shader_parameter("horizon_col", Vector3(0.09, 0.07, 0.055).lerp(Vector3(0.150, 0.162, 0.190), _wet.get("grau", 0.0)))


func _ground_map() -> String: var small := track.dir + "groundlight_quest.webp"; return small if quest and ResourceLoader.exists(small) else track.dir + "groundlight.webp"


## Strecke mit wenigen Zeichenaufrufen: gleiche Oberflächen hängen zusammen, nur Gelände und Bauten bleiben in großen Kacheln
func _quest_track() -> void:
	if track.info.masten and track.info.masten.has("staerke"): LAMP.x = track.info.masten.staerke; LAMP.y = track.info.masten.reichweite
	_materials(); var root: Node3D = load(track.dir + "track.glb").instantiate(); var groups := {}
	for k: String in ["asphalt", "grass", "gravel", "kerb", "paint", "prop", "ads", "crowd", "fence", "city", "water", "lamp"]: _flood(_mats[k])
	for k: String in ["asphalt"]: (_mats[k] as ShaderMaterial).set_shader_parameter("lamp_row", Vector4(track.d.lamp_gap, float(track.info.masten.hoehe) - 0.5, _mast_side(), LAMP.x * 0.24) if not sunny and track.info.masten else Vector4.ZERO)
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var kind := m.name.get_slice("_", 0)
		if m.name == "prop_sky": continue
		var c := m.get_aabb().get_center(); var tile := {"grass": 460.0, "prop": 330.0, "city": 900.0, "fence": 900.0, "crowd": 900.0}.get(kind, 0.0) as float
		var key := kind if tile == 0.0 or m.get_aabb().size.length() > 1500.0 else "%s_%d_%d" % [kind, floori(c.x / tile), floori(c.z / tile)]
		if not groups.has(key): groups[key] = []
		for i in m.mesh.get_surface_count(): groups[key].append([m.mesh.surface_get_arrays(i), m.transform, -1])
	root.free()
	for key: String in groups.keys(): # Geländer, Pfosten und Latten für sich, von weitem sind sie dünner als ein Bildpunkt
		if key.begins_with("prop"): var two := _sift(CarSkin.join(groups[key])); groups.erase(key); groups[key] = two[0]; groups["propfein" + key.substr(4)] = two[1]
	for key: String in groups:
		var arr: Array = groups[key] if key.begins_with("prop") else CarSkin.join(groups[key])
		if arr[Mesh.ARRAY_INDEX].is_empty(): continue
		var a := ArrayMesh.new(); a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); var n := MeshInstance3D.new(); n.name = key; n.mesh = a; n.material_override = _mats[key.get_slice("_", 0).trim_suffix("fein")]; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
		if key.begins_with("fence"): n.sorting_offset = -50.0
		if key.begins_with("propfein"): _until(n, FINE, a.get_aabb().size.length() * 0.5)


const FINE := 210.0 ## bis hier sind dünne Teile zu sehen
var _far: Array = [] ## [Netz, Sichtweite, Zuschlag für seine Größe] oder [Material, von, bis] der Bäume
var eased := 0 ## Stufen, um die das Bild für die Bildrate vereinfacht ist


## Netz nur bis zu dieser Entfernung zeichnen
func _until(n: GeometryInstance3D, sight: float, more: float) -> void: n.visibility_range_end = sight + more; _far.append([n, sight, more])


## Weniger Feinheiten in der Ferne, wenn die Brille nicht mitkommt: 0 alles, 1 und 2 weniger
func ease_(level: int) -> void:
	eased = level; var k: float = [1.0, 0.65, 0.4][level]
	for f: Array in _far:
		if f[0] is ShaderMaterial: f[0].set_shader_parameter("span", Vector2(f[1] * k, f[2] * k if f[2] < 1e5 else f[2]))
		else: f[0].visibility_range_end = f[1] * k + f[2]


## Trennt dünne Dreiecke (Höhe unter 25 cm) vom Rest. Zurück: [Großes, Dünnes]
static func _sift(a: Array) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var out := []
	var sets: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
	for i in range(0, ix.size(), 3):
		var p := v[ix[i]]; var e := v[ix[i + 1]] - p; var f := v[ix[i + 2]] - p; var most := maxf(maxf(e.length_squared(), f.length_squared()), (f - e).length_squared()); var q := int(e.cross(f).length_squared() < 0.0625 * most)
		sets[q].append(ix[i]); sets[q].append(ix[i + 1]); sets[q].append(ix[i + 2])
	for s in sets: # nur benutzte Punkte behalten
		var map := PackedInt32Array(); map.resize(v.size()); map.fill(-1); var keep := PackedInt32Array(); var j := PackedInt32Array(); j.resize(s.size())
		for i in s.size():
			var o := s[i]; if map[o] < 0: map[o] = keep.size(); keep.append(o)
			j[i] = map[o]
		var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_INDEX] = j
		for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
			var from: Variant = a[k]; var to: Variant = from.duplicate(); to.resize(keep.size())
			for i in keep.size(): to[i] = from[keep[i]]
			b[k] = to
		out.append(b)
	return out


## mittlerer Abstand der Masten von der Streckenmitte
func _mast_side() -> float:
	var a := PackedFloat32Array(track.d.masts); var sum := 0.0
	for i in range(0, a.size(), 5): var p := track.point(a[i + 3], 0.0); sum += Vector2(a[i] - p.x, a[i + 2] - p.z).length()
	return sum / maxf(a.size() / 5.0, 1.0)


func _flares() -> void:
	var a := PackedFloat32Array(track.d.masts); var q := QuadMesh.new(); q.size = Vector2(2, 2); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = a.size() / 5
	for i in mm.instance_count: var p := Vector3(a[i * 5], a[i * 5 + 1], a[i * 5 + 2]); var d := (track.point(a[i * 5 + 3], signf(a[i * 5 + 4]) * 1.5) - p).normalized(); mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p)); mm.set_instance_custom_data(i, Color(d.x, d.y, d.z))
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; var m := ShaderMaterial.new(); m.shader = load("res://shaders/flare.gdshader"); n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)


## Palmen: nah das volle Netz, ab 55 m ein einfaches
func _quest_palms() -> void:
	var a := PackedFloat32Array(track.d.palms); var lib: Node3D = load(GEN + "palms.glb").instantiate(); var m := ShaderMaterial.new(); m.shader = load("res://shaders/palm.gdshader"); _flood(m)
	for l: Array in [[110.0, 0.0, 55.0, ""], [330.0, 55.0, 650.0, "_quest"]]:
		var cells := {}
		for i in range(0, a.size(), 6):
			var key := Vector3i(floori(a[i] / l[0]), floori(a[i + 2] / l[0]), int(a[i + 5]))
			if not cells.has(key): cells[key] = [[] as Array[Transform3D], [] as Array[Color]]
			cells[key][0].append(Transform3D(Basis(Vector3.UP, a[i + 3]).scaled(Vector3.ONE * a[i + 4]), Vector3(a[i], a[i + 1], a[i + 2]))); cells[key][1].append(Color.WHITE)
		var k2: ShaderMaterial = m.duplicate(); k2.set_shader_parameter("span", Vector2(l[1], l[2])); _flooded.append(k2)
		for k: Vector3i in cells: var n := multi(load(GEN + "palm%d_quest.res" % k.z) if l[3] else (lib.find_child("palm%d" % k.z) as MeshInstance3D).mesh, cells[k][0], cells[k][1], k2); n.visibility_range_end = l[2] + l[0]; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
	lib.free()


func _sky() -> void:
	var sky := Sky.new(); var m := ShaderMaterial.new(); _sky_mat = m
	if L.is_empty(): m.shader = load("res://shaders/sky_night.gdshader"); m.set_shader_parameter("pano", load(TEXTURES + "night_sky.hdr"))
	else:
		m.shader = load("res://shaders/sky.gdshader")
		_tone_sky(); m.set_shader_parameter("sun", _v(track.d.sun))
	if quest: m.set_shader_parameter("gain", 0.42 if not L else 0.62 if sunny else 0.28)
	sky.sky_material = m; sky.radiance_size = Sky.RADIANCE_SIZE_512 if quest else Sky.RADIANCE_SIZE_128; sky.process_mode = Sky.PROCESS_MODE_QUALITY; env.background_mode = Environment.BG_SKY; env.sky = sky


func _night_environment() -> void:
	_sky()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 2.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_exposure = 1.0; env.tonemap_white = 7.0
	env.glow_enabled = true; env.glow_intensity = 0.55; env.glow_strength = 1.05; env.glow_bloom = 0.02; env.glow_hdr_threshold = 1.2; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ssr_enabled = true; env.ssr_max_steps = 48; env.ssr_fade_in = 0.1; env.ssr_fade_out = 1.5; env.ssr_depth_tolerance = 0.5
	env.ssao_enabled = true; env.ssao_radius = 0.9; env.ssao_intensity = 2.2; env.ssao_light_affect = 0.25
	env.volumetric_fog_enabled = true; env.volumetric_fog_density = 0.0010; env.volumetric_fog_albedo = Color(0.86, 0.90, 1.0); env.volumetric_fog_length = 180.0; env.volumetric_fog_anisotropy = 0.45; env.volumetric_fog_ambient_inject = 0.0; env.volumetric_fog_sky_affect = 0.3
	env.fog_enabled = true; env.fog_light_color = Color(0.22, 0.21, 0.22); env.fog_light_energy = 0.10; env.fog_density = 0.0007; env.fog_sky_affect = 0.0
	env.adjustment_enabled = true; env.adjustment_contrast = 1.08; env.adjustment_saturation = 1.08
	if L:
		env.fog_light_energy = 1.0; env.fog_aerial_perspective = 0.35; env.volumetric_fog_ambient_inject = 0.25; env.adjustment_contrast = 1.05
	_tone_env()
	if sunny:
		sun.look_at_from_position(_v(track.d.sun), Vector3.ZERO); sun.light_angular_distance = 0.6; sun.shadow_enabled = true; sun.light_volumetric_fog_energy = 1.0; sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_max_distance = 260.0; sun.directional_shadow_split_1 = 0.035; sun.directional_shadow_split_2 = 0.12; sun.directional_shadow_split_3 = 0.38; sun.directional_shadow_blend_splits = true; sun.shadow_bias = 0.05; sun.shadow_normal_bias = 1.4; add_child(sun)
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)


var LAMP := Vector4(12.5, 140.0, 0.5, 0.5) ## Energie, Reichweite, Abnahme mit Entfernung und Winkel
const CARS := 2 ## Ebenen für Licht: 1 Bauten, 2 Autos, 4 Boden
const GROUND := 4
var _lamps := []
var _keys: Array[DirectionalLight3D] = []
var _fill := DirectionalLight3D.new()


func _floodlights() -> void:
	if track.info.masten.has("staerke"): LAMP.x = track.info.masten.staerke; LAMP.y = track.info.masten.reichweite
	for i in 3:
		var k := DirectionalLight3D.new(); k.light_cull_mask = CARS | GROUND; k.shadow_enabled = true; k.shadow_caster_mask = CARS; k.light_volumetric_fog_energy = 0.0; k.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; k.light_angular_distance = 1.2
		k.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; k.directional_shadow_max_distance = 55.0; k.directional_shadow_split_1 = 0.14; k.directional_shadow_blend_splits = true; k.shadow_bias = 0.045; k.shadow_normal_bias = 1.3; k.shadow_blur = 0.9; add_child(k); _keys.append(k)
	_fill.light_cull_mask = CARS; _fill.rotation.x = -PI * 0.5; _fill.light_volumetric_fog_energy = 0.0; _fill.light_specular = 0.0; _fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(_fill)
	var a := PackedFloat32Array(track.d.masts); var q := QuadMesh.new(); q.size = Vector2(2, 2); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = a.size() / 5
	for i in mm.instance_count:
		var p := Vector3(a[i * 5], a[i * 5 + 1], a[i * 5 + 2]); var aim := track.point(a[i * 5 + 3], signf(a[i * 5 + 4]) * 1.5); var l := SpotLight3D.new()
		l.light_color = [Color(1.0, 0.95, 0.87), Color(0.93, 0.96, 1.0), Color(1.0, 0.92, 0.80)][i % 3]; l.light_energy = LAMP.x; l.spot_range = LAMP.y; l.spot_attenuation = LAMP.z; l.spot_angle = 76.0; l.spot_angle_attenuation = LAMP.w; l.light_size = 0.25; l.light_specular = 0.8; l.light_volumetric_fog_energy = 0.9
		l.shadow_enabled = true; l.shadow_bias = 0.04; l.shadow_normal_bias = 1.0; l.shadow_blur = 1.2; l.light_cull_mask = 1 | GROUND; l.shadow_caster_mask = 1
		l.distance_fade_enabled = true; l.distance_fade_begin = 620.0; l.distance_fade_length = 120.0; l.distance_fade_shadow = 95.0; add_child(l); l.look_at_from_position(p, aim); _lamps.append([p, (aim - p).normalized(), l.light_color])
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p)); var d := (aim - p).normalized(); mm.set_instance_custom_data(i, Color(d.x, d.y, d.z))
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; var m := ShaderMaterial.new(); m.shader = load("res://shaders/flare.gdshader"); n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)


## Die drei stärksten Masten beleuchten die Autos als Richtungslichter mit feinen Schatten.
func follow(p: Vector3) -> void:
	if _keys.is_empty(): return
	var best := []
	for a: Array in _lamps:
		var v: Vector3 = p + Vector3(0, 0.5, 0) - a[0]; var d := v.length()
		if d > LAMP.y: continue
		var c := cos(deg_to_rad(76.0)); var rim := maxf(1e-4, (1.0 - maxf((v / d).dot(a[1]), c)) / (1.0 - c)) # gleiche Abnahme wie im SpotLight der Engine
		best.append([LAMP.x * (1.0 - (d / LAMP.y) ** 4) ** 2 * d ** -LAMP.z * (1.0 - rim ** LAMP.w), v / d, a[2]])
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var rest: float = best[3][0] if best.size() > 3 else 0.0
	for i in 3:
		_keys[i].visible = i < best.size() and best[i][0] - rest > 0.001
		if _keys[i].visible: _keys[i].light_energy = best[i][0] - rest; _keys[i].light_color = best[i][2]; _keys[i].look_at_from_position(Vector3.ZERO, best[i][1])
	_fill.light_energy = rest * 2.0


func _palms() -> void:
	var lib: Node3D = load(GEN + "palms.glb").instantiate(); var a := PackedFloat32Array(track.d.palms); var m := ShaderMaterial.new(); m.shader = load("res://shaders/palm.gdshader"); var cells := {}
	for i in range(0, a.size(), 6):
		var key := Vector3i(floori(a[i] / 250.0), floori(a[i + 2] / 250.0), int(a[i + 5]))
		if not cells.has(key): cells[key] = [[] as Array[Transform3D], [] as Array[Color]]
		cells[key][0].append(Transform3D(Basis(Vector3.UP, a[i + 3]).scaled(Vector3.ONE * a[i + 4]), Vector3(a[i], a[i + 1], a[i + 2]))); cells[key][1].append(Color.WHITE)
	for k: Vector3i in cells: var n := multi((lib.find_child("palm%d" % k.z) as MeshInstance3D).mesh, cells[k][0], cells[k][1], m); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
	lib.free()


var _post: ShaderMaterial
var _blur: MeshInstance3D
var _prev := Projection.IDENTITY


## Grafikstufe für den Bildschirm, Ultra = alles an. Die Quest hat ihr eigenes festes Profil.
func quality(level: String, vp: Viewport) -> void:
	if quest: return
	env.ssr_enabled = night and level == "ultra" and (track.info.kulisse != "wald" or _wet.get("wasser", 0.0) > 0.0); env.volumetric_fog_enabled = night and level != "mittel"; env.ssao_enabled = night and level != "mittel"
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if level == "ultra" else Viewport.SCALING_3D_MODE_FSR; vp.scaling_3d_scale = {"ultra": 1.0, "hoch": 0.85, "mittel": 0.7}[level]


## Dasselbe für die Brille am Mac oder PC, zwei Augen kosten mehr als ein Bildschirm: SSR, Nebel im Licht, SSAO, MSAA, Schatten der Autos (Lichter), Schatten der Masten (m), Bildgröße
const GRADES := [[true, true, true, Viewport.MSAA_4X, 3, 95.0, 1.0], [false, true, true, Viewport.MSAA_4X, 3, 95.0, 1.0], [false, false, false, Viewport.MSAA_4X, 2, 95.0, 1.0], [false, false, false, Viewport.MSAA_4X, 1, 95.0, 1.0],
	[false, false, false, Viewport.MSAA_2X, 1, 60.0, 0.85], [false, false, false, Viewport.MSAA_2X, 1, 60.0, 0.75], [false, false, false, Viewport.MSAA_2X, 1, 30.0, 0.65]] ## Schärfe zuletzt: erst Effekte weg, dann kleineres Bild
func grade(at: int, vp: Viewport) -> void:
	if quest: return
	var g: Array = GRADES[at]; env.ssr_enabled = night and g[0] and (track.info.kulisse != "wald" or _wet.get("wasser", 0.0) > 0.0); env.volumetric_fog_enabled = night and g[1]; env.ssao_enabled = night and g[2]; vp.msaa_3d = g[3]
	for i in _keys.size(): _keys[i].shadow_enabled = i < g[4]
	for l in find_children("*", "SpotLight3D", false, false): (l as SpotLight3D).distance_fade_shadow = g[5]
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if g[6] < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR; vp.scaling_3d_scale = g[6]


func _post_quad() -> void:
	var q := MeshInstance3D.new(); var m := QuadMesh.new(); m.size = Vector2(1, 1); q.mesh = m; _post = ShaderMaterial.new(); _post.shader = load("res://shaders/post.gdshader"); _post.render_priority = 120
	q.material_override = _post; q.extra_cull_margin = 16384.0; q.custom_aabb = AABB(Vector3.ONE * -9e3, Vector3.ONE * 18e3); q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.visible = false; _blur = q; add_child(q)


## Kamerabewegung an die Bewegungsunschärfe geben (nur Bildschirm, nie in VR).
func post(cam: Camera3D, car: Node3D, rivals: Array[Rival], delta: float, rush := 0.0) -> void:
	if _post == null: return
	_blur.visible = Prefs.get_("unschaerfe")
	var vp := cam.get_camera_projection() * Projection(cam.global_transform.affine_inverse()); _post.set_shader_parameter("to_prev", _prev * Projection(cam.global_transform)); _prev = vp
	_post.set_shader_parameter("amount", clampf((0.010 + 0.007 * rush) / maxf(delta, 0.001), 0.0, 1.0)); _post.set_shader_parameter("rush", rush); var inv := cam.global_transform.affine_inverse(); var list: Array[Vector4] = [Vector4(0, 0, 1e6, 1.0), Vector4(0, 0, 1e6, 1.0), Vector4(0, 0, 1e6, 1.0)]
	var near := rivals.duplicate(); near.sort_custom(func(a: Rival, b: Rival) -> bool: return a.global_position.distance_squared_to(cam.global_position) < b.global_position.distance_squared_to(cam.global_position))
	for i in mini(near.size(), 3): var p: Vector3 = inv * (near[i].global_position + Vector3(0, 0.5, 0)); list[i] = Vector4(p.x, p.y, p.z, 3.4)
	for i in 3: _post.set_shader_parameter("car%d" % i, list[i])


func _environment() -> void:
	var sky := Sky.new(); var pano := PanoramaSkyMaterial.new()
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
	if quest: _light_img = (load(track.dir + "groundlight.webp") as Texture2D).get_image(); _light_img.decompress(); _light_img.resize(1024, 1024 * _light_img.get_height() / _light_img.get_width())


const SKY_YAW := 0.6283 ## Sonne im Panorama bei u = 0,600


## Quest: Das Auto hat keine Echtzeitschatten und wird stattdessen mit dem gebackenen Licht gedimmt.
func shade_car(p: Vector3, delta: float) -> void:
	if _light_img == null: return # nur das ältere Abendlicht
	var r: PackedFloat32Array = track.d.light_rect; var u := Vector2((p.x - r[0]) / r[2], (p.z - r[1]) / r[3]).clampf(0.0, 0.999)
	var vis := _light_img.get_pixel(int(u.x * _light_img.get_width()), int(u.y * _light_img.get_height())).r
	sun.light_energy = lerpf(sun.light_energy, 0.25 + 2.35 * vis, 1.0 - exp(-delta * 14.0))


func shader(name_: String, tex := "", nor := "") -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % name_); var c := SUN.srgb_to_linear() * 2.6; var soil: int = ["wueste", "wald", "hafen", "pass"].find(track.info.kulisse)
	var set_ := func(k: String, v: Variant) -> void: m.set_shader_parameter(k, v)
	set_.call("sun_dir", Vector3(track.d.sun[0], track.d.sun[1], track.d.sun[2])); set_.call("sun_col", Vector3(c.r, c.g, c.b))
	set_.call("sky_col", Vector3(0.40, 0.50, 0.66)); set_.call("bounce_col", Vector3(0.20, 0.17, 0.13)); set_.call("horizon_col", Vector3(0.95, 0.78, 0.60))
	if tex: set_.call("tex", load(tex))
	if nor and not quest: set_.call("nor", load(nor))
	_lit.append(m); _tone_lit(m); set_.call("roof", roof())
	set_.call("sunlit", float(sunny)); set_.call("soil", soil); set_.call("hw", track.half); set_.call("dust_col", [Vector3(0.20, 0.155, 0.105), Vector3(0.085, 0.068, 0.045), Vector3(0.13, 0.128, 0.122), Vector3(0.16, 0.145, 0.125)][soil])
	set_.call("night", float(night)); set_.call("detail", load(GEN + "detail.png")); set_.call("sand", load(TEXTURES + "sandy_gravel_diff.jpg")); set_.call("concrete", load(TEXTURES + "concrete_floor_02_diff.jpg")); set_.call("concrete_n", load(TEXTURES + "concrete_floor_02_nor_gl.jpg"))
	return m


## Licht eines Materials nach der laufenden Stimmung
func _tone_lit(m: ShaderMaterial) -> void:
	if not night: return
	if sunny: m.set_shader_parameter("sun_col", _v(L.sonne) * float(L.staerke))
	if L:
		var a := _v(L.oben).lerp(_v(L.horizont), 0.4) * float(L.umgebung); m.set_shader_parameter("sky_col", a); m.set_shader_parameter("bounce_col", _v(L.boden) * float(L.umgebung)); if not sunny: m.set_shader_parameter("sun_col", Vector3.ZERO)


# ------------------------------------------------------------ Wetter
## Tunnel: Anfang und Länge in Streckenmetern, (0, 0) = keiner
func roof() -> Vector2:
	var t: Variant = track.info.get("tunnel"); if not t: return Vector2.ZERO
	for c: Dictionary in track.d.corners: if c.name == t.nach: return Vector2(c.s + t.ab, t.laenge)
	return Vector2.ZERO


## Lichtstimmung unter Wolken: Farben werden grau, die Sonne verschwindet dahinter
func _clouded(w: Dictionary) -> Dictionary:
	var g: float = w.grau; if _L0.is_empty() or g <= 0.0: return _L0
	var out := _L0.duplicate(); var dark: float = w.dunkel
	for q: Array in [["oben", 0.95], ["horizont", 0.62], ["wolke_hell", 0.42], ["wolke_dunkel", 0.42], ["boden", 0.9], ["nebel", 0.80]]:
		var c := _v(_L0[q[0]]); var grey := Vector3(0.95, 1.0, 1.06) * c.dot(Vector3(0.3, 0.6, 0.1)) * float(q[1]); c = c.lerp(grey, g * 0.9) * lerpf(1.0, dark, g); out[q[0]] = [c.x, c.y, c.z]
	var s := _v(_L0.schein) * (1.0 - 0.94 * g); out.schein = [s.x, s.y, s.z]; out.wolken = lerpf(_L0.wolken, 1.25, g); out.scheibe = 0.0; out.staerke = _L0.staerke * lerpf(1.0, 0.05, g); out.umgebung = _L0.umgebung * lerpf(1.0, 1.15, g); out.belichtung = _L0.belichtung * lerpf(1.0, 1.12, g); return out


## Himmel, Licht und Nebel auf eine Wetterlage stellen
func air(w: Dictionary) -> void:
	_wet = w
	if not night: return # das ältere Abendlicht kennt kein Wetter
	L = _clouded(w); _car_sky(); _tone_sky(); _tone_env()
	for m in _lit: _tone_lit(m)
	for m in _flooded: _tone_flood(m)
	if quest and sunny: car_light["sun_col"] = _v(L.sonne) * float(L.staerke)


func _car_sky() -> void: if night and L: car_light.merge({"sunlit": float(sunny), "dusk": float(not sunny), "sky_top": _v(L.oben), "sky_hor": _v(L.horizont)}, true)


func _tone_sky() -> void:
	if L.is_empty(): _sky_mat.set_shader_parameter("cover", _wet.get("grau", 0.0)); return
	for q: Array in [["top", "oben"], ["horizon", "horizont"], ["glow", "schein"], ["cloud_lit", "wolke_hell"], ["cloud_dark", "wolke_dunkel"], ["ground", "boden"]]: _sky_mat.set_shader_parameter(q[0], _v(L[q[1]]))
	_sky_mat.set_shader_parameter("cover", L.wolken); _sky_mat.set_shader_parameter("disc", L.scheibe)


var _bright := 1.0 ## Belichtung ohne Blitz


func _tone_env() -> void:
	var more: float = _wet.get("nebel", 0.0); env.fog_sky_affect = clampf(more * 90.0, 0.0, 0.85)
	if quest:
		env.ambient_light_color = _c(L.horizont) if L else Color(0.30, 0.31, 0.35); env.fog_light_color = _c(L.nebel) if L else Color(0.10, 0.095, 0.10); _thick = (L.nebeldichte if L else 0.0005) + more; _bright = 1.35 * L.belichtung if L else 1.9 # nachts hell genug, um Kurven und Autos von weitem zu sehen
		if not L: env.fog_light_energy = 0.35 + minf(more * 160.0, 0.45)
	elif L: env.ambient_light_energy = L.umgebung; _bright = L.belichtung; env.fog_light_color = _c(L.nebel); _thick = L.nebeldichte + more; env.volumetric_fog_density = L.dunst + more * 0.35
	else: _thick = 0.0007 + more; env.volumetric_fog_density = 0.0010 + more * 0.8; env.fog_light_energy = 0.10 + minf(more * 12.0, 0.09)
	env.fog_density = _thick; env.tonemap_exposure = _bright
	if sunny: sun.light_color = _c(L.sonne); sun.light_energy = L.staerke if not quest else minf(1.4, L.staerke * 1.4)


## Farbe von Wasser in der Luft: nimmt das Licht ringsum an
func haze() -> Vector3:
	if not night: return Vector3(0.55, 0.52, 0.50)
	return Vector3(0.40, 0.395, 0.40) if L.is_empty() else _v(L.nebel) * 1.1 + _v(L.horizont) * 0.25


## Gischt vor den Augen als dichterer Nebel
func dim(veil: float) -> void: if night: env.fog_density = _thick + veil * 0.020


## Blitz hellt das ganze Bild kurz auf
func lit(flash: float) -> void: if night: env.tonemap_exposure = _bright * (1.0 + 1.1 * flash); env.background_energy_multiplier = 1.0 + 1.5 * flash


func ground(name_: String, tex: String) -> ShaderMaterial:
	var m := shader(name_, TEXTURES + tex + "_diff.jpg", TEXTURES + tex + "_nor_gl.jpg"); var r: PackedFloat32Array = track.d.light_rect
	m.set_shader_parameter("light_map", load(_ground_map())); m.set_shader_parameter("light_rect", Vector4(r[0], r[1], r[2], r[3]))
	var i: PackedFloat32Array = track.d.island; m.set_shader_parameter("pit", Vector4(i[0] - 170.0, i[1] - i[0] + 340.0, track.start - 190.0, 400.0)); m.set_shader_parameter("track_len", track.length)
	return m


static func std(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.metallic = metal; m.roughness = rough; return m


func _materials() -> void:
	_mats = {
		"asphalt": ground("asphalt", "asphalt_track"), "grass": ground("grass", "sandy_gravel" if night and track.info.kulisse == "wueste" else "leafy_grass"), "gravel": ground("gravel", "gravel_floor_02"),
		"kerb": ground("kerb", "asphalt_track"), "paint": ground("paint", "asphalt_track"), "prop": shader("prop"),
		"ads": shader("ads", GEN + "atlas.png"), "crowd": shader("crowd", GEN + "crowd.png"), "fence": shader("fence", GEN + "fence.png"),
		"glass": std(Color(0.10, 0.12, 0.14), 0.9, 0.07),
	}
	var glow := StandardMaterial3D.new(); glow.vertex_color_use_as_albedo = true; glow.vertex_color_is_srgb = true; glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if not quest: glow.albedo_color = Color(1.5, 1.5, 1.5)
	if night and not sunny: glow.albedo_color = Color(5, 5, 5)
	_mats.glow = glow; _mats.city = shader("city"); _mats.city.set_shader_parameter("town", track.info.kulisse == "hafen"); _mats.water = shader("water"); _mats.fall = shader("fall"); _mats.lamp = shader("lamp"); (_mats.lamp as ShaderMaterial).set_shader_parameter("power", 26.0 if night and not sunny else 1.2)


func _track_meshes() -> void:
	_materials(); var ranges := {"fence": 420.0, "kerb": 800.0, "paint": 420.0, "crowd": 900.0, "ads": 1100.0}
	var root: Node3D = load(track.dir + "track.glb").instantiate(); add_child(root)
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var kind := m.name.get_slice("_", 0)
		if (m.name == "prop_sky") if night else (kind == "city" and track.info.kulisse == "wueste" or m.name.ends_with("crane")): m.queue_free(); continue
		m.material_override = _mats[kind]
		if night and kind in ["asphalt", "grass", "gravel", "kerb", "paint"]: m.layers = GROUND
		if ranges.has(kind): m.visibility_range_end = ranges[kind] + m.get_aabb().size.length() * 0.5
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind in ["prop", "ads", "crowd", "glass"] and not m.name.ends_with("crane") or "fels" in m.name else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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


func _leaf(kind: int, from: float, to: float, sway: float, size := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/leaves.gdshader"); m.set_shader_parameter("kind", kind); m.set_shader_parameter("span", Vector2(from, to)); m.set_shader_parameter("sway", sway); m.set_shader_parameter("size", size)
	if quest: _flood(m)
	if kind < 2: m.set_shader_parameter("tex", load(GEN + ("leaves_far.png" if kind == 1 else "leaves.png")))
	return m


## Quest: 62.000 Bäume im Nordwald haben die Bildrate an zwei Stellen halbiert. Tief im Wald sieht man nur Wipfel, dort reichen weniger und
## etwas größere Bäume. Dazu die Reihenfolge: was nah an der Strecke steht, wird zuerst gezeichnet und verdeckt alles dahinter.
func _thinned(a: PackedFloat32Array) -> PackedFloat32Array:
	const CELL := 40.0; const REACH := 7; var way := {}; var i := 0
	while i < track.n:
		var p := Vector2(track.pos[i].x, track.pos[i].z); var c := Vector2i((p / CELL).floor()); i += 8
		for x in range(-REACH, REACH + 1): for y in range(-REACH, REACH + 1):
			var k := c + Vector2i(x, y); var d := p.distance_to((Vector2(k) + Vector2(0.5, 0.5)) * CELL)
			if d < way.get(k, INF): way[k] = d
	var rows: Array[Array] = [[], [], [], [], [], [], [], []]
	for q in range(0, a.size(), 7):
		var d: float = way.get(Vector2i(floori(a[q] / CELL), floori(a[q + 2] / CELL)), 400.0); var keep := 1.0 if d < 100.0 else 0.5 if d < 200.0 else 0.25
		if fposmod(a[q + 6] * 57.31, 1.0) < keep: rows[mini(int(d / 50.0), 7)].append([q, 1.0 if keep == 1.0 else 1.15 if keep == 0.5 else 1.3])
	var out := PackedFloat32Array()
	for r in rows: for e: Array in r: var one := a.slice(e[0], e[0] + 7); one[4] *= e[1]; out.append_array(one)
	return out


## Wald für Tagstrecken: nah volle Äste, dann wenige große, fern ein Bild. Die Stufe wählt der Shader je Baum, die Zellen sortieren nur grob vor.
func _forest() -> void:
	var lib: Node3D = load(GEN + "forest.glb").instantiate(); var a := PackedFloat32Array(track.d.trees); if quest: a = _thinned(a)
	const NEAR := 70.0; const MID := 190.0; var far: Array[Mesh] = []
	for k in 2:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]: st.set_uv(Vector2((q.x + 1 - k) * 0.5, 1.0 - q.y)); st.set_normal(Vector3.BACK); st.add_vertex(Vector3(q.x - 0.5, q.y, 0))
		far.append(st.commit())
	var steps: Array = [["_lo", 110.0, 0.0, 50.0, 0.004], ["", 1300.0, 50.0, 1e6, 0.0]] if quest else [["_hi", 30.0, 0.0, NEAR, 0.004], ["_lo", 30.0, 0.0, NEAR, 0.004], ["_lo", 90.0, NEAR, MID, 0.004], ["", 260.0, MID, 1e6, 0.0]] # Die zweite Stufe wirft nur den Schatten für die erste: ein Fünfzehntel der Dreiecke
	for l: Array in steps:
		var cells := {}; var mats: Array = [_leaf(1, l[2], l[3], 0.0, 10.6), _leaf(1, l[2], l[3], 0.0, 14.6)] if l[0] == "" else [_leaf(0, l[2], l[3], l[4])]
		if quest: for w: ShaderMaterial in mats: _far.append([w, l[2], l[3]])
		for i in range(0, a.size(), 7):
			var key := Vector3i(floori(a[i] / l[1]), floori(a[i + 2] / l[1]), int(a[i + 5])); var t: float = a[i + 6]; var slim := 0.85 + 0.35 * fposmod(t * 7.3, 1.0)
			if not cells.has(key): cells[key] = [[] as Array[Transform3D], [] as Array[Color]]
			cells[key][0].append(Transform3D(Basis(Vector3.UP, a[i + 3]).scaled(Vector3(slim, 1.0, slim) * a[i + 4]), Vector3(a[i], a[i + 1], a[i + 2]))); cells[key][1].append(Color(0.75 + t ** 4 * 2.2, 0.85 + t * 0.35, 0.8) if key.z == 0 else Color(0.8 + t * 0.35, 0.85 + t * 0.35, 0.8 + t * 0.5))
		for k: Vector3i in cells:
			var n := multi(far[k.z] if l[0] == "" else (lib.find_child(("broad" if k.z == 0 else "pine") + l[0]) as MeshInstance3D).mesh, cells[k][0], cells[k][1], mats[k.z if l[0] == "" else 0])
			n.visibility_range_end = l[3] * 1.06 + l[1] * 0.75 if l[0] != "" else 0.0; n.extra_cull_margin = 4.0; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if l[0] in ["", "_hi"] else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if l[2] == 0.0 and not quest else GeometryInstance3D.SHADOW_CASTING_SETTING_ON; add_child(n)
			if quest and l[0] != "": _until(n, l[3] * 1.06, l[1] * 0.75)
	lib.free()


## Einzelne Grashalme neben der Fahrbahn
func _blades() -> void:
	var lib: Node3D = load(GEN + "forest.glb").instantiate(); var mesh: Mesh = (lib.find_child("tuft") as MeshInstance3D).mesh; var mat := _leaf(2, 0.0, 60.0, 0.10); var rng := RandomNumberGenerator.new(); rng.seed = 5; var step := 24.0; var s := 0.0; var alp: bool = track.info.kulisse == "pass"
	while s < track.length:
		for side: float in [-1.0, 1.0]:
			var xf: Array[Transform3D] = []; var cols: Array[Color] = []
			for i in 1100:
				var q := s + rng.randf() * step; var x := side * (track.half + 0.25 + 15.0 * rng.randf() ** 1.9)
				if track.surface(q, x) != Track.GRASS or absf(x) > track.at(track.d["wall_r" if side > 0.0 else "wall_l"], q) + 0.4: continue
				var h := rng.randf_range(0.10, 0.24) * (1.0 + 0.5 * sin(q * 0.31) * sin(x * 0.7)); xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.9, h, 0.9)), track.point(q, x))); var g := rng.randf_range(0.7, 1.15); cols.append(Color(g * (1.18 if alp else 1.05), g, g * 0.95))
			if xf: var n := multi(mesh, xf, cols, mat); n.visibility_range_end = 78.0; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
		s += step
	lib.free()


## Grasbüschel neben der Strecke, nur Desktop.
func _tufts() -> void:
	var lib: Node3D = load(GEN + "trees.glb").instantiate(); var mesh: Mesh = (lib.find_child("tuft") as MeshInstance3D).mesh
	var mat := shader("foliage", GEN + "foliage.png"); mat.set_shader_parameter("sway", 0.12); var rng := RandomNumberGenerator.new(); rng.seed = 5
	var step := 40.0; var s := 0.0
	while s < track.length:
		var xf: Array[Transform3D] = []; var cols: Array[Color] = []
		for i in 1500:
			var q := s + rng.randf() * step; var side := -1.0 if rng.randf() < 0.5 else 1.0; var x := side * (track.half + 0.4 + 24.0 * rng.randf() ** 1.6)
			if track.surface(q, x) != Track.GRASS or absf(x) > track.at(track.d["wall_r" if side > 0.0 else "wall_l"], q) + 0.4: continue
			var h := rng.randf_range(0.22, 0.5); xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.6, h, 0.6)), track.point(q, x) - Vector3(0, 0.02, 0)))
			var g := rng.randf_range(0.55, 0.95); cols.append(Color(g * 0.5, g * 0.62, g * 0.36))
		if not xf.is_empty():
			var n := multi(mesh, xf, cols, mat); n.visibility_range_end = 95.0; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
		s += step
	lib.free()
