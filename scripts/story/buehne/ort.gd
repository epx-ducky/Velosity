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
uniform float kachel = 1.0; uniform float rau = 0.7; uniform float metall = 0.0; uniform float glueh = 0.0; uniform float buckelstaerke = 1.0; uniform float staerke = 1.0; uniform float hauptstaerke = 0.0; uniform float an = 1.0; uniform float an_haupt = 1.0; uniform bool hat_bild = false; uniform bool hat_buckel = false;
void fragment() {
	vec3 b = hat_bild ? texture(bild, UV).rgb : vec3(1.0); vec3 l = texture(licht, UV2).rgb; vec3 h = texture(haupt, UV2).rgb;
	ALBEDO = clamp(farbe.rgb * b, 0.0, 1.0); METALLIC = metall; ROUGHNESS = clamp(rau * mix(1.12, 0.86, b.g), 0.04, 1.0); SPECULAR = 0.45;
	if (hat_buckel) { NORMAL_MAP = texture(buckel, UV).rgb; NORMAL_MAP_DEPTH = buckelstaerke; }
	vec3 e = l * l * staerke * an + h * h * hauptstaerke * an_haupt; IRRADIANCE = vec4(e, 1.0); EMISSION = farbe.rgb * glueh * an + ALBEDO * metall * e * 0.35;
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
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		m.layers = RAUM; m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for i in m.mesh.get_surface_count(): m.set_surface_override_material(i, stoff(m.mesh.surface_get_material(i).resource_name))
	var mi: Array = info.get("mittel", [0.1, 0.1, 0.1]); umgebung = Environment.new(); umgebung.background_mode = Environment.BG_COLOR; umgebung.background_color = Color.BLACK; umgebung.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; umgebung.ambient_light_color = Color(mi[0], mi[1], mi[2]).linear_to_srgb(); umgebung.ambient_light_energy = 0.75
	umgebung.tonemap_mode = Environment.TONE_MAPPER_AGX; umgebung.tonemap_exposure = 1.0; umgebung.tonemap_white = 8.0
	if not quest: umgebung.ssao_enabled = true; umgebung.ssao_radius = 0.35; umgebung.ssao_intensity = 1.6; umgebung.glow_enabled = true; umgebung.glow_intensity = 0.5; umgebung.glow_bloom = 0.02; umgebung.glow_hdr_threshold = 1.4
	for l: Dictionary in info.licht:
		var o: Light3D; var e: float = (0.6 if quest else 1.0) * l.watt / (4.0 * PI * PI)
		if l.ziel == null: var p := OmniLight3D.new(); p.omni_range = 9.0; p.omni_attenuation = 2.0; o = p
		else: var s := SpotLight3D.new(); s.spot_range = 11.0; s.spot_attenuation = 2.0; s.spot_angle = l.winkel * 0.5; s.spot_angle_attenuation = 0.8; o = s
		o.light_energy = e; o.light_color = Color(l.farbe[0], l.farbe[1], l.farbe[2]).linear_to_srgb(); o.light_specular = 0.6; add_child(o); o.position = _v(l.at); if l.ziel != null: o.look_at_from_position(_v(l.at), _v(l.ziel), Vector3.UP)
		if l.haupt: o.shadow_enabled = true; o.shadow_bias = 0.04; o.shadow_normal_bias = 1.2; o.shadow_blur = 1.6; o.light_size = 0.0 if quest else 0.06; hauptlicht.append(o)
		if quest or not l.haupt: o.light_cull_mask = 0xFFFFF & ~RAUM
		if quest and l.haupt: o.shadow_caster_mask = 0xFFFFF & ~RAUM
		lampen.append(o); _von.append(o.light_energy)


func _ready() -> void:
	var s := ReflectionProbe.new(); s.size = Vector3(11, 5, 11); s.box_projection = true; s.interior = true; s.ambient_mode = ReflectionProbe.AMBIENT_DISABLED; s.update_mode = ReflectionProbe.UPDATE_ONCE; s.cull_mask = RAUM; s.position = Vector3(0, 1.75, 0); s.origin_offset = Vector3(0.9, 0.05, 0.4); add_child(s)


static func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
func punkt(n: String) -> Vector3: return _v(info.anker[n])
func dreh(n: String) -> float: return info.anker[n][3]


## Licht des Raums: 1 = an. Lampen und gebackenes Licht gehen zusammen
func licht(an: float, haupt := -1.0) -> void:
	if haupt < 0.0: haupt = an
	for m: ShaderMaterial in _stoffe.values(): m.set_shader_parameter("an", an); m.set_shader_parameter("an_haupt", haupt)
	for i in lampen.size(): lampen[i].light_energy = _von[i] * (haupt if lampen[i] in hauptlicht else an)
	umgebung.ambient_light_energy = 0.75 * an


func stoff(n: String) -> Material:
	if _stoffe.has(n): return _stoffe[n]
	var d: Dictionary = info.stoffe[n]; var m := ShaderMaterial.new(); m.shader = _shader; _stoffe[n] = m; m.set_shader_parameter("farbe", Color(d.farbe[0], d.farbe[1], d.farbe[2]).linear_to_srgb()); for k: String in ["rau", "metall", "glueh"]: m.set_shader_parameter(k, d[k])
	if d.glueh: m.set_shader_parameter("glueh", minf(d.glueh, 9.0))
	var t := _bilder(d); if t[0]: m.set_shader_parameter("bild", t[0]); m.set_shader_parameter("hat_bild", true)
	if t[1] and d.nor > 0.0 and not quest: m.set_shader_parameter("buckel", t[1]); m.set_shader_parameter("hat_buckel", true); m.set_shader_parameter("buckelstaerke", d.nor)
	if info.has("staerke"): m.set_shader_parameter("licht", load(DIR + name_ + "_licht.webp")); m.set_shader_parameter("staerke", info.staerke)
	if info.has("haupt") and quest: m.set_shader_parameter("haupt", load(DIR + name_ + "_haupt.webp")); m.set_shader_parameter("hauptstaerke", info.haupt)
	return m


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
