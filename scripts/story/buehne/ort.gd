class_name Ort extends Node3D
## Ein Ort aus tools/orte.py: Netz mit gebackenem Licht, Lampen für Figuren und Dinge, benannte Punkte.
## Am Rechner leuchtet das Hauptlicht echt und wirft Schatten, auf der Quest kommt es für den Raum aus dem Bild.

const DIR := "res://assets/generated/orte/"
const RAUM := 16 ## Ebene des gebackenen Raums: Fülllichter lassen ihn aus
const SHADER := """shader_type spatial;
uniform sampler2D bild : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D buckel : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D licht : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D haupt : filter_linear, repeat_disable, hint_default_black;
uniform vec4 farbe : source_color = vec4(1.0);
uniform float kachel = 1.0; uniform float rau = 0.7; uniform float metall = 0.0; uniform float glueh = 0.0; uniform float buckelstaerke = 1.0; uniform float staerke = 1.0; uniform float hauptstaerke = 0.0; uniform float an = 1.0; uniform float an_haupt = 1.0; uniform vec3 fest = vec3(-1.0); uniform vec3 mindest = vec3(0.0); uniform bool hat_bild = false; uniform bool hat_buckel = false;
void fragment() {
	vec3 b = hat_bild ? texture(bild, UV).rgb : vec3(1.0); vec3 l = texture(licht, UV2).rgb; vec3 h = texture(haupt, UV2).rgb;
	ALBEDO = clamp(farbe.rgb * b, 0.0, 1.0); METALLIC = metall; ROUGHNESS = clamp(rau * mix(1.12, 0.86, b.g), 0.04, 1.0); SPECULAR = 0.45;
	if (hat_buckel) { NORMAL_MAP = texture(buckel, UV).rgb; NORMAL_MAP_DEPTH = buckelstaerke; }
	vec3 e = l * l * staerke * an + h * h * hauptstaerke * an_haupt; if (fest.r >= 0.0) { e = fest * an; } e = max(e, mindest * an);
	IRRADIANCE = vec4(e, 1.0); EMISSION = farbe.rgb * glueh * an + ALBEDO * metall * e * 0.35;
}"""
static var _shader: Shader
var name_: String
var info := {}
var umgebung: Environment
var quest := false
var lampen: Array[Light3D] = []
var hauptlicht: Array[Light3D] = []
var _stoffe := {}
var _von := [] ## Grundstärken der Lampen


func _init(n: String, ist_quest := false) -> void:
	name_ = n; name = "Ort"; quest = ist_quest; if _shader == null: _shader = Shader.new(); _shader.code = SHADER
	info = JSON.parse_string(FileAccess.get_file_as_string(DIR + n + ".json")); var g: Node3D = load(DIR + n + ".glb").instantiate(); add_child(g)
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false): # „fern“ liegt draußen und bekommt überall gleich viel Himmel
		m.layers = RAUM; m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for i in m.mesh.get_surface_count(): m.set_surface_override_material(i, stoff(m.mesh.surface_get_material(i).resource_name, m.name.begins_with("fern")))
	var mi: Array = info.get("mittel", [0.1, 0.1, 0.1]); umgebung = Environment.new(); umgebung.background_mode = Environment.BG_COLOR; umgebung.background_color = Color.BLACK; umgebung.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; umgebung.ambient_light_color = Color(mi[0], mi[1], mi[2]).linear_to_srgb(); umgebung.ambient_light_energy = 0.75
	umgebung.tonemap_mode = Environment.TONE_MAPPER_AGX; umgebung.tonemap_exposure = 1.0; umgebung.tonemap_white = 8.0
	if not quest: umgebung.ssao_enabled = true; umgebung.ssao_radius = 0.35; umgebung.ssao_intensity = 1.6; umgebung.glow_enabled = true; umgebung.glow_intensity = 0.5; umgebung.glow_bloom = 0.02; umgebung.glow_hdr_threshold = 1.4
	if info.has("himmel"): _draussen()
	for l: Dictionary in info.licht:
		var o: Light3D; var e: float = (0.6 if quest else 1.0) * l.watt / (4.0 * PI * PI)
		if l.get("art") == "sonne": o = _sonne(l); lampen.append(o); _von.append(o.light_energy); hauptlicht.append(o); continue
		if l.ziel == null: var p := OmniLight3D.new(); p.omni_range = 9.0; p.omni_attenuation = 2.0; o = p
		else: var s := SpotLight3D.new(); s.spot_range = 11.0; s.spot_attenuation = 2.0; s.spot_angle = l.winkel * 0.5; s.spot_angle_attenuation = 0.8; o = s
		o.light_energy = e; o.light_color = Color(l.farbe[0], l.farbe[1], l.farbe[2]).linear_to_srgb(); o.light_specular = 0.6; add_child(o); o.position = _v(l.at); if l.ziel != null: o.look_at_from_position(_v(l.at), _v(l.ziel), Vector3.UP if absf((_v(l.ziel) - _v(l.at)).normalized().y) < 0.99 else Vector3.RIGHT)
		if l.haupt: o.shadow_enabled = true; o.shadow_bias = 0.04; o.shadow_normal_bias = 1.2; o.shadow_blur = 1.6; o.light_size = 0.0 if quest else 0.06; hauptlicht.append(o)
		if quest or not l.haupt: o.light_cull_mask = 0xFFFFF & ~RAUM
		if quest and l.haupt: o.shadow_caster_mask = 0xFFFFF & ~RAUM
		lampen.append(o); _von.append(o.light_energy)


func _ready() -> void:
	var s := ReflectionProbe.new(); s.size = Vector3(11, 5, 11); s.box_projection = true; s.interior = not info.has("himmel"); s.ambient_mode = ReflectionProbe.AMBIENT_DISABLED; s.update_mode = ReflectionProbe.UPDATE_ONCE; s.cull_mask = RAUM; s.position = Vector3(0, 1.75, 0); s.origin_offset = Vector3(0.9, 0.05, 0.4); add_child(s)


## Tief stehende Sonne: am Rechner echt mit Schatten auf allem, auf der Quest nur für Figuren und Dinge, der Rest kommt aus dem Bild
func _sonne(l: Dictionary) -> Light3D:
	var o := DirectionalLight3D.new(); var von := _v(l.at); o.light_energy = l.watt / (4.0 * PI * PI) / von.length_squared(); o.light_color = Color(l.farbe[0], l.farbe[1], l.farbe[2]).linear_to_srgb(); o.light_specular = 0.5; o.light_angular_distance = 0.6; o.shadow_enabled = not quest; o.shadow_bias = 0.03; o.shadow_normal_bias = 1.0; o.directional_shadow_max_distance = 40.0; o.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; o.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	if quest: o.light_cull_mask = 0xFFFFF & ~RAUM
	add_child(o); o.look_at_from_position(von, Vector3.ZERO, Vector3.UP); return o


## Himmel aus dem Rennspiel, Farben aus data/licht.json
func _himmel(n: String, sonne: Vector3) -> void:
	var l: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/licht.json"))[n]; var m := ShaderMaterial.new(); m.shader = load("res://shaders/sky.gdshader")
	for q: Array in [["top", "oben"], ["horizon", "horizont"], ["glow", "schein"], ["cloud_lit", "wolke_hell"], ["cloud_dark", "wolke_dunkel"], ["ground", "boden"]]: m.set_shader_parameter(q[0], _v(l[q[1]]))
	m.set_shader_parameter("cover", l.wolken * 0.75); m.set_shader_parameter("disc", l.scheibe); m.set_shader_parameter("sun", sonne); if quest: m.set_shader_parameter("gain", 0.95)
	var s := Sky.new(); s.sky_material = m; s.radiance_size = Sky.RADIANCE_SIZE_512 if quest else Sky.RADIANCE_SIZE_128; s.process_mode = Sky.PROCESS_MODE_QUALITY; umgebung.background_mode = Environment.BG_SKY; umgebung.sky = s; umgebung.reflected_light_source = Environment.REFLECTION_SOURCE_SKY


static func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
func punkt(n: String) -> Vector3: return _v(info.anker[n])
func dreh(n: String) -> float: return info.anker[n][3]


## Licht des Raums: 1 = an. Lampen und gebackenes Licht gehen zusammen
func licht(an: float, haupt := -1.0) -> void:
	if haupt < 0.0: haupt = an
	for m: ShaderMaterial in _stoffe.values(): m.set_shader_parameter("an", an); m.set_shader_parameter("an_haupt", haupt)
	for i in lampen.size(): lampen[i].light_energy = _von[i] * (haupt if lampen[i] in hauptlicht else an)
	umgebung.ambient_light_energy = 0.75 * an


func stoff(n: String, fern := false) -> Material:
	var key := n + ("/fern" if fern else ""); if _stoffe.has(key): return _stoffe[key]
	var d: Dictionary = info.stoffe[n]; var m := ShaderMaterial.new(); m.shader = _shader; _stoffe[key] = m; m.set_shader_parameter("farbe", Color(d.farbe[0], d.farbe[1], d.farbe[2]).linear_to_srgb()); for k: String in ["rau", "metall", "glueh"]: m.set_shader_parameter(k, d[k])
	if d.glueh: m.set_shader_parameter("glueh", minf(d.glueh, 9.0))
	var t := _bilder(d); if t[0]: m.set_shader_parameter("bild", t[0]); m.set_shader_parameter("hat_bild", true)
	if info.has("mindest") and not fern: m.set_shader_parameter("mindest", _v(info.mindest)) # so viel sieht das Auge im Dunkeln noch
	if t[1] and d.nor > 0.0 and not quest: m.set_shader_parameter("buckel", t[1]); m.set_shader_parameter("hat_buckel", true); m.set_shader_parameter("buckelstaerke", d.nor)
	if fern: var h := Vector3(info.himmel.farbe[0], info.himmel.farbe[1], info.himmel.farbe[2]) * float(info.himmel.staerke); m.set_shader_parameter("fest", h * 0.92)
	elif info.has("staerke"): m.set_shader_parameter("licht", load(DIR + name_ + "_licht.webp")); m.set_shader_parameter("staerke", info.staerke)
	if not fern and info.has("haupt") and quest: m.set_shader_parameter("haupt", load(DIR + name_ + "_haupt.webp")); m.set_shader_parameter("hauptstaerke", info.haupt)
	return m


## Im Freien: Himmel und Nebel in einer Farbe, weiches Licht von oben für Figuren, dazu Wald, Gras und Fangzaun
func _draussen() -> void:
	var h: Dictionary = info.himmel; var f := Color(h.farbe[0], h.farbe[1], h.farbe[2]); var ne := Color(h.nebel[0], h.nebel[1], h.nebel[2]); umgebung.background_color = ne.linear_to_srgb(); umgebung.background_energy_multiplier = 1.0; umgebung.ambient_light_color = f.linear_to_srgb(); umgebung.ambient_light_energy = h.staerke * 0.72; umgebung.fog_enabled = true; umgebung.fog_light_color = ne.linear_to_srgb(); umgebung.fog_light_energy = 1.0; umgebung.fog_density = h.dichte; umgebung.fog_sky_affect = 0.0
	var o := DirectionalLight3D.new(); o.light_color = f.linear_to_srgb(); o.light_energy = h.kraft; o.light_cull_mask = 0xFFFFF & ~RAUM; o.shadow_enabled = not quest; o.shadow_blur = 3.0; o.light_specular = 0.2; o.directional_shadow_max_distance = 25.0; add_child(o); o.look_at_from_position(_v(h.sonne) * 10.0, Vector3.ZERO, Vector3.RIGHT)
	if h.has("bild"): _himmel(h.bild, _v(h.sonne).normalized())
	if info.has("baeume"): _wald(f * float(h.staerke))
	if info.has("zaun"):
		var a := _v(info.zaun[0]); var b := _v(info.zaun[1]); var hoch: float = info.zaun[2]; var q := QuadMesh.new(); q.size = Vector2(a.distance_to(b), hoch); var m := ShaderMaterial.new(); m.shader = load("res://shaders/fence.gdshader"); m.set_shader_parameter("tex", load("res://assets/generated/fence.png")); var st := SurfaceTool.new(); st.create_from(q, 0); var arr := q.get_mesh_arrays(); var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]; for i in uv.size(): uv[i] *= q.size / 0.8
		arr[Mesh.ARRAY_TEX_UV] = uv; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); m.set_shader_parameter("tint", Color(0.30, 0.31, 0.32)); var n := MeshInstance3D.new(); n.mesh = am; n.material_override = m; add_child(n); n.position = (a + b) * 0.5 + Vector3.UP * hoch * 0.5; n.rotation.y = -atan2(b.z - a.z, b.x - a.x)


## Bäume und Gras aus dem Rennspiel. Fern reichen die groben, auf der Quest überall
func _wald(licht_: Color) -> void:
	var lib: Node3D = load("res://assets/generated/forest.glb").instantiate(); var haufen := {}; var laub := Color(0.62, 0.70, 0.62) if not (info.himmel as Dictionary).has("bild") else Color(0.56, 0.44, 0.40)
	for b: Array in info.baeume:
		var p := Vector3(b[0], 0.0, b[1]); var k: String = ("broad" if b[4] else "pine") + ("_hi" if p.length() < 15.0 and not quest else "_lo"); if not haufen.has(k): haufen[k] = []
		haufen[k].append([Transform3D(Basis(Vector3.UP, b[2]).scaled(Vector3.ONE * float(b[3])), p), laub * (0.8 + 0.4 * float(b[5]))])
	haufen["tuft"] = (info.get("gras", []) as Array).map(func(g: Array) -> Array: return [Transform3D(Basis(Vector3.UP, g[0] * 7.0).scaled(Vector3(0.9, g[2], 0.9)), Vector3(g[0], 0.0, g[1])), Color(0.95, 0.95, 0.85)])
	for k: String in haufen:
		if haufen[k].is_empty(): continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = (lib.find_child(k) as MeshInstance3D).mesh; mm.instance_count = haufen[k].size(); for i in mm.instance_count: mm.set_instance_transform(i, haufen[k][i][0]); mm.set_instance_color(i, haufen[k][i][1])
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/leaves.gdshader"); m.set_shader_parameter("kind", 2 if k == "tuft" else 0); m.set_shader_parameter("sway", 0.05 if k == "tuft" else 0.003); m.set_shader_parameter("tex", load("res://assets/generated/leaves.png")); var l := Vector3(licht_.r, licht_.g, licht_.b); m.set_shader_parameter("sky_col", l); m.set_shader_parameter("bounce_col", l * 0.25); m.set_shader_parameter("sun_col", Vector3.ZERO); for so: Dictionary in info.licht: if so.get("art") == "sonne": var w: float = so.watt / (4.0 * PI) / _v(so.at).length_squared(); m.set_shader_parameter("sun_dir", _v(so.at).normalized()); m.set_shader_parameter("sun_col", _v(so.farbe) * w)
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
	lib.free()


static func _bilder(d: Dictionary) -> Array:
	if d.tex == null: return [null, null]
	var t: String = d.tex; var a := DIR + t + ".jpg" if t.begins_with("t_") else "res://assets/textures/%s_diff.jpg" % t; var b := DIR + t + "_n.jpg" if t.begins_with("t_") else "res://assets/textures/%s_nor_gl.jpg" % t
	return [load(a), load(b) if ResourceLoader.exists(b) else null]


# ------------------------------------------------------------ Bewegliche Dinge
static var _dinge := {}
static var _dinge_info := {}
static var _matt := {}
## Ein Netz aus dinge.glb mit normalem Stoff: Ort.teil("ratsche")
static func teil(n: String) -> MeshInstance3D:
	if _dinge.is_empty():
		_dinge_info = JSON.parse_string(FileAccess.get_file_as_string(DIR + "dinge.json")); var g: Node3D = load(DIR + "dinge.glb").instantiate()
		for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false): _dinge[String(m.name)] = m.mesh
		g.free()
	var o := MeshInstance3D.new(); o.mesh = _dinge[n]; o.name = n
	for i in o.mesh.get_surface_count(): o.set_surface_override_material(i, _einfach(o.mesh.surface_get_material(i).resource_name))
	return o


static func _einfach(n: String) -> StandardMaterial3D:
	if _matt.has(n): return _matt[n]
	var d: Dictionary = _dinge_info.stoffe[n]; var m := StandardMaterial3D.new(); m.albedo_color = Color(d.farbe[0], d.farbe[1], d.farbe[2]).linear_to_srgb(); m.roughness = d.rau; m.metallic = d.metall; var t := _bilder(d); m.albedo_texture = t[0]; if t[1]: m.normal_enabled = true; m.normal_texture = t[1]
	if d.glueh: m.emission_enabled = true; m.emission = m.albedo_color; m.emission_energy_multiplier = minf(d.glueh, 6.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED if n == "lappen" else BaseMaterial3D.CULL_BACK; _matt[n] = m; return m
