extends Szene
## Nachts im Transporter. Der Wischer geht nur, wenn zwei an der Schnur ziehen. Dann ruft einer an, der nur einen will.

const V := 21.0 ## Tempo draußen, m/s
const TAKT := 72.0 ## so oft wiederholt sich die Landschaft, m
const FACH := 48
const SCHWUNG := 1.30 ## halber Winkel des Wischers
const GLAS := """shader_type spatial; render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
uniform float alter[48]; uniform vec2 dreh[2]; uniform float schwung = 1.30; uniform float zeit = 0.0; varying vec2 p;
void vertex() { p = VERTEX.xy; }
vec2 h2(vec2 a) { vec3 q = fract(a.xyx * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }
float nn(vec2 a) { vec2 i = floor(a); vec2 f = fract(a); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i).x, h2(i + vec2(1, 0)).x, f.x), mix(h2(i + vec2(0, 1)).x, h2(i + vec2(1, 1)).x, f.x), f.y); }
vec4 tropfen(vec2 a, float z, float menge, float leben) { vec2 q = a / z; vec2 id = floor(q); vec2 h = h2(id); vec2 g = h2(id + 71.3); float ph = fract(g.x + zeit / leben); float r = (0.18 + 0.26 * h.y) * smoothstep(0.0, 0.1, ph) * step(g.y, menge); vec2 d = fract(q) - 0.5 - (h - 0.5) * 0.5; float l = length(d); return r < 0.01 || l > r ? vec4(0.0) : vec4(d / r, smoothstep(r, r * 0.7, l), 1.0); }
void fragment() {
	float a = 30.0; for (int k = 0; k < 2; k++) { vec2 d = p - dreh[k]; float r = length(d); float w = atan(d.x, d.y); if (r > 0.18 && r < 0.745 && abs(w) < schwung) { float f = (w / schwung * 0.5 + 0.5) * 47.0; int i = int(f); a = min(a, mix(alter[i], alter[min(i + 1, 47)], fract(f))); } }
	float nass = clamp(a / 5.0, 0.0, 1.0); float voll = smoothstep(1.5, 9.0, a);
	vec4 t = tropfen(p, 0.011, 0.75 * nass, 1.9); vec4 u = tropfen(p + 3.1, 0.021, 0.55 * nass, 2.7); if (u.w > 0.0) t = u;
	vec2 l = vec2(p.x * 16.0 + 0.8 * nn(vec2(p.x * 9.0, p.y * 4.0 + zeit * 0.9)), p.y * 2.4 + zeit * 1.6); float bahn = nn(l) * 0.65 + nn(l * vec2(2.3, 1.9) + 9.0) * 0.35;
	vec3 kalt = vec3(0.020, 0.023, 0.030); float schein = exp(-pow(max(p.y - 0.05, 0.0) * 2.6, 2.0)) * exp(-p.x * p.x * 0.9); vec3 c = (kalt + vec3(0.075, 0.064, 0.046) * schein) * (0.35 + 1.3 * bahn); float al = voll * (0.62 + 0.30 * bahn) + 0.05 * nass;
	float hell = smoothstep(0.35, 0.0, length(t.xy - vec2(-0.3, 0.45))); vec3 tc = (kalt * 1.4 + vec3(0.050, 0.044, 0.034) * schein) * (0.35 + 1.1 * clamp(0.5 - t.y * 0.6, 0.0, 1.0)) + vec3(0.40, 0.38, 0.33) * hell * 0.22; c = mix(c, tc, t.z * 0.8); al = max(al, t.z * 0.6); al += 0.10 * smoothstep(0.12, 0.0, a);
	ALBEDO = c; ALPHA = clamp(al, 0.0, 0.93); }"""
const STRASSE := """shader_type spatial; render_mode unshaded, shadows_disabled;
uniform float weg = 0.0; uniform sampler2D asphalt : source_color, repeat_enable, filter_linear_mipmap_anisotropic; uniform sampler2D wiese : source_color, repeat_enable, filter_linear_mipmap_anisotropic; varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float strahl(vec3 q, float x) { vec2 d = vec2(q.x - x, -(q.z + 1.7)); float r = max(length(d), 0.5); float o = d.x / max(d.y, 0.01); return d.y < 0.0 ? 0.0 : exp(-o * o * 9.0) * smoothstep(1.0, 5.5, d.y) * (13.0 / (r + 8.0)) * smoothstep(75.0, 12.0, r); }
void fragment() {
	float z = w.z - weg; float x = w.x - 0.1; float l = strahl(w, -0.75) + strahl(w, 0.75); float f = smoothstep(2.9, 3.1, x) + smoothstep(-6.3, -6.5, x); vec3 t = texture(asphalt, vec2(x, z) * 0.28).rgb; vec3 g = texture(wiese, vec2(x, z) * 0.35).rgb * vec3(0.55, 0.62, 0.42); vec3 c = mix(t * 0.55, g, f);
	float px = fwidth(x) + 0.004; float strich = smoothstep(0.075 + px, 0.075, abs(x + 1.75)) * step(fract(z / 9.0), 0.45); float rand = smoothstep(0.07 + px, 0.07, abs(x - 2.65)) + smoothstep(0.07 + px, 0.07, abs(x + 6.15)); c = mix(c, vec3(0.72), clamp(strich + rand, 0.0, 1.0) * 0.85);
	vec3 v = normalize(CAMERA_POSITION_WORLD - w); float glanz = pow(1.0 - clamp(v.y, 0.0, 1.0), 6.0) * (1.0 - f); float pf = texture(asphalt, vec2(x * 0.05, z * 0.02)).r;
	ALBEDO = c * (l * vec3(1.0, 0.93, 0.80) * 2.4 + vec3(0.006, 0.008, 0.013)) + vec3(0.022, 0.026, 0.036) * glanz * (0.5 + pf); }"""
var elias: Mensch
var ruth: Mensch
var seil := Seil.new()
var gruen := Taten.Knopf.new()
var telefon := Telefon.new()
var glas := ShaderMaterial.new()
var strasse := ShaderMaterial.new()
var alter := PackedFloat32Array()
var blaetter: Array[Node3D] = []
var schnuere: Array = [] ## [Netz, Griff, Fensterecke]
var draussen := Node3D.new()
var steuer: Node3D
var griff_e: Node3D
var hand_w := Node3D.new()
var _weg := 0.0
var _phi := -SCHWUNG
var _fahrt: AudioStreamPlayer
var _regen: AudioStreamPlayer
var _t := 0.0


## Eine Schnur, zwei Hände: Der Spieler zieht hin, zurück kommt sie nur, wenn Elias zieht
class Seil extends Taten.Zug:
	var elias := true
	var frei := false ## erst dann darf die Tat fertig werden
	func stell(l: float, h: Hand = null) -> void: super(l if elias else maxf(l, lage), h)
	func weiter(w: float) -> void: super(w if frei else minf(w, 0.96))


class Telefon extends Node3D:
	var ton := AudioStreamPlayer3D.new()
	func _ready() -> void: ton.bus = "Stimmen"; ton.unit_size = 2.0; ton.attenuation_filter_cutoff_hz = 3000.0; add_child(ton)
	func say(st: AudioStream) -> void: ton.stream = st; if st: ton.play()
	func quiet() -> void: pass


func baue() -> void:
	ort = Ort.new("transporter", ctx.quest); add_child(ort); var a := ort.punkt("spieler"); sp.stell(Vector3(a.x, 0, a.z), 0.0, a.y); sp.grenze = 1.9; ort.licht(2.1); sp.gesichtslicht.light_energy = 0.22; sp.nahlicht.visible = false; for h: Hand in Hand.alle: h.aermel(Color(0.20, 0.22, 0.23))
	elias = mensch("elias_zivil", ort.punkt("elias"), 0.0, "sitz"); ruth = mensch("ruth", ort.punkt("ruth"), 0.0, "sitz"); for m: Mensch in [elias, ruth]: (m.get_node("Fleck") as Node3D).visible = false
	_fahrt = _schleife("diesel", -15.0); _regen = _schleife("dachregen", -11.0); _baue_wischer(); _baue_draussen(); _baue_innen()


func _schleife(n: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); p.stream = StoryTalk.sound(n); if p.stream: (p.stream as AudioStreamOggVorbis).loop = true
	p.volume_db = db; p.bus = "Effekte"; add_child(p); return p


func _baue_wischer() -> void:
	var unten := Vector3(0, 0.985, -0.80); var oben := Vector3(0, 1.80, -0.42); var y := (oben - unten).normalized(); var g := Node3D.new(); add_child(g); g.global_transform = Transform3D(Basis(Vector3.RIGHT, y, Vector3.RIGHT.cross(y)), unten)
	var hoch := unten.distance_to(oben); var q := QuadMesh.new(); q.size = Vector2(2.24, hoch); q.center_offset = Vector3(0, hoch * 0.5, 0); glas.shader = Shader.new(); glas.shader.code = GLAS; var m := MeshInstance3D.new(); m.mesh = q; m.material_override = glas; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(m)
	alter.resize(FACH); alter.fill(12.0); var dreh := PackedVector2Array([Vector2(-0.56, -0.02), Vector2(0.42, -0.02)]); glas.set_shader_parameter("dreh", dreh); glas.set_shader_parameter("schwung", SCHWUNG)
	for d in dreh: var b := Node3D.new(); g.add_child(b); b.transform = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(d.x, d.y, -0.012)); var n := Ort.teil("wischerblatt"); b.add_child(n); blaetter.append(n)
	var r := ort.punkt("griff_r"); var l := ort.punkt("griff_l"); var k := Ort.teil("knebel"); seil.teil = k; seil.add_child(k); seil.richtung = Vector3(-0.05, -0.55, 0.85); seil.weg = 0.27; seil.weite = 0.2; seil.zurueck = 0.62; seil.huebe = 9; seil.griff_form = 0.8; seil.selbst = true; seil.dauer = true; seil.griffpunkt = Transform3D(Basis.looking_at(Vector3(-0.35, 0.1, -1.0), Vector3(-1, 0.2, 0.3)), Vector3.ZERO); stell_auf(seil, "schnur", Transform3D(Basis.IDENTITY, r), "Schnur ziehen")
	griff_e = Ort.teil("knebel"); add_child(griff_e); griff_e.global_position = l; var t := Node3D.new(); griff_e.add_child(t); t.transform = Transform3D(Basis.looking_at(Vector3(0.2, 0.25, -1.0), Vector3(1, 0.3, 0.2)), Vector3.ZERO); elias.reach(0, t, 0.85)
	var s := StandardMaterial3D.new(); s.albedo_color = Color(0.70, 0.62, 0.45); s.roughness = 0.95
	for z: Array in [[k, Vector3(1.10, 1.37, -0.52)], [griff_e, Vector3(-1.10, 1.37, -0.52)]]: var c := MeshInstance3D.new(); var zy := CylinderMesh.new(); zy.top_radius = 0.0022; zy.bottom_radius = 0.0022; zy.height = 1.0; zy.radial_segments = 6; c.mesh = zy; c.material_override = s; add_child(c); schnuere.append([c, z[0], z[1]])


func _baue_innen() -> void:
	steuer = Ort.teil("steuer"); add_child(steuer); steuer.global_transform = Transform3D(Basis(Vector3.RIGHT, -0.45), ort.punkt("steuer")); steuer.add_child(hand_w); hand_w.transform = Transform3D(Basis.looking_at(Vector3(-0.55, 0.5, -0.7), Vector3(0.75, 0.1, 0.65)), Vector3(0.20, 0.03, 0.01)); elias.reach(1, hand_w, 0.85)
	var becher := Ort.teil("becher"); add_child(becher); becher.global_position = Vector3(0.09, 0.80, -0.16); var h := Node3D.new(); becher.add_child(h); h.transform = Transform3D(Basis.looking_at(Vector3(-0.6, 0.0, -0.8), Vector3(0.8, 0, -0.6)), Vector3(0.035, 0.045, 0.02)); ruth.reach(1, h, 0.7)
	var at := ort.punkt("handy"); add_child(telefon); telefon.global_transform = Transform3D(Basis(Vector3.UP, -0.5) * Basis(Vector3.RIGHT, 0.10), at); telefon.add_child(Ort.teil("handy"))
	var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.034, 0.034); m.mesh = q; var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.albedo_color = Color(0.10, 0.95, 0.25); m.material_override = s; m.rotation.x = -PI * 0.5; m.position = Vector3(0, 0.0062, 0.040); m.name = "Gruen"; telefon.add_child(m); m.visible = false
	gruen.klang = "knopf"; gruen.weite = 0.12; gruen.selbst = true; gruen.name = "gruen"; gruen.hinweis = "rangehen"; telefon.add_child(gruen); gruen.position = Vector3(0, 0.012, 0.02); _schirm(false)


func _schirm(an: bool) -> void:
	var n := telefon.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	for i in n.mesh.get_surface_count(): var s: StandardMaterial3D = n.get_surface_override_material(i); if s.emission_enabled: s.emission_energy_multiplier = 1.6 if an else 0.0; s.albedo_color = Color(0.1, 0.42, 0.62) if an else Color(0.01, 0.012, 0.014)
	(telefon.get_node("Gruen") as Node3D).visible = an


## Straße, Leitpfosten, Bäume und Regen im Licht der Scheinwerfer
func _baue_draussen() -> void:
	strasse.shader = Shader.new(); strasse.shader.code = STRASSE; strasse.set_shader_parameter("asphalt", load("res://assets/textures/asphalt_track_diff.jpg")); strasse.set_shader_parameter("wiese", load("res://assets/textures/leafy_grass_diff.jpg")); var m := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(90, 190); m.mesh = p; m.material_override = strasse; add_child(m); m.position = Vector3(0, -0.95, -78)
	add_child(draussen); var rs := RandomNumberGenerator.new(); rs.seed = 7; var baeume := []; var pfosten := []
	for i in 26: var s := 1.0 if i % 2 else -1.0; baeume.append([Vector3(s * rs.randf_range(7.5, 20.0) - 1.75, -0.95, -TAKT * i / 26.0), rs.randf() * TAU, rs.randf_range(0.8, 1.5)])
	for i in 3: for x: float in [3.6, -7.1]: pfosten.append(Vector3(x, -0.95, -24.0 * i))
	var lib: Node3D = load("res://assets/generated/forest.glb").instantiate(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = (lib.find_child("pine_lo") as MeshInstance3D).mesh; mm.instance_count = baeume.size() * 3; var n := 0
	for k in 3: for b: Array in baeume: mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, b[1]).scaled(Vector3.ONE * float(b[2])), b[0] + Vector3(0, 0, TAKT * (0 - k)))); mm.set_instance_color(n, Color(0.6, 0.7, 0.6)); n += 1
	var l := ShaderMaterial.new(); l.shader = load("res://shaders/leaves.gdshader"); l.set_shader_parameter("kind", 0); l.set_shader_parameter("sway", 0.004); l.set_shader_parameter("tex", load("res://assets/generated/leaves.png")); l.set_shader_parameter("sky_col", Vector3(0.022, 0.026, 0.034)); l.set_shader_parameter("bounce_col", Vector3(0.12, 0.105, 0.080)); l.set_shader_parameter("sun_col", Vector3.ZERO); lib.free()
	var w := MultiMeshInstance3D.new(); w.multimesh = mm; w.material_override = l; w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; draussen.add_child(w)
	for a: Array in [[Vector3(0.11, 0.95, 0.08), 0.47, Color(0.20, 0.20, 0.20)], [Vector3(0.115, 0.17, 0.085), 0.80, Color(1.7, 1.6, 1.4)]]:
		var b := BoxMesh.new(); b.size = a[0]; var u := MultiMesh.new(); u.transform_format = MultiMesh.TRANSFORM_3D; u.mesh = b; u.instance_count = pfosten.size() * 3; var j := 0
		for k in 3: for q: Vector3 in pfosten: u.set_instance_transform(j, Transform3D(Basis.IDENTITY, q + Vector3(0, a[1], -TAKT * k))); j += 1
		var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.albedo_color = a[2]; var x := MultiMeshInstance3D.new(); x.multimesh = u; x.material_override = s; draussen.add_child(x)
	var e := CPUParticles3D.new(); e.amount = 160 if ctx.quest else 420; e.lifetime = 0.75; e.preprocess = 1.0; e.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; e.emission_box_extents = Vector3(6.0, 1.2, 8.0); e.direction = Vector3(0, -0.40, 1); e.spread = 2.0; e.initial_velocity_min = 21.0; e.initial_velocity_max = 25.0; e.gravity = Vector3.ZERO; var r := BoxMesh.new(); r.size = Vector3(0.006, 0.006, 0.42); var f := StandardMaterial3D.new(); f.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; f.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; f.albedo_color = Color(0.75, 0.78, 0.82, 0.16); r.material = f; e.mesh = r; e.particle_flag_align_y = false; e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(e); e.position = Vector3(0, 3.0, -20.0)


func _process(delta: float) -> void:
	super(delta); _t += delta; _weg += V * delta; draussen.position.z = fposmod(_weg, TAKT); strasse.set_shader_parameter("weg", fposmod(_weg, 1800.0))
	var phi := lerpf(-SCHWUNG, SCHWUNG, seil.lage); var a := minf(phi, _phi); var b := maxf(phi, _phi); var bewegt := b - a > 0.0004
	for i in FACH:
		var w := lerpf(-SCHWUNG, SCHWUNG, float(i) / (FACH - 1)); alter[i] = 0.0 if bewegt and w >= a - 0.025 and w <= b + 0.025 else alter[i] + delta
	_phi = phi; glas.set_shader_parameter("alter", alter); glas.set_shader_parameter("zeit", _t); for n in blaetter: n.rotation.z = phi
	griff_e.global_position = ort.punkt("griff_l") + Vector3(0.10, -0.35, 1.0).normalized() * 0.30 * (1.0 - seil.lage); steuer.rotation.z = 0.035 * sin(_t * 0.9) + 0.02 * sin(_t * 2.3)
	for s: Array in schnuere: var p: Vector3 = (s[1] as Node3D).global_transform * Vector3(0, 0.018, -0.03); var q: Vector3 = s[2]; var y := q - p; var l := maxf(y.length(), 0.01); y /= l; var x := y.cross(Vector3.UP).normalized(); (s[0] as Node3D).global_transform = Transform3D(Basis(x, y * l, x.cross(y)), (p + q) * 0.5)


# ------------------------------------------------------------ Ablauf
func spiel() -> void: _fahrt.play(); _regen.play(); await _ziehen(); await _anruf(); await _allein(); await dunkel(3.0); ergebnis.merge({"anruf": true})


func _ziehen() -> void:
	seil.hub.connect(func(_n: int) -> void: Tat.ton(seil, "wischer", -10.0)); elias.look_to = null; elias.look_at_point = Vector3(-0.6, 0.6, -12); ruth.look_to = null; ruth.look_at_point = Vector3(0.0, 0.5, -10); _schau = Vector3(0.55, 1.15, -2.0); await warte(1.6); hell(2.5); await warte(0.8); elias.look_to = sp.kopf; await sag("tr_1", elias); elias.look_to = null; seil.aktiv = true
	await beim([seil], [["tr_3", elias], func() -> void: ruth.look_to = sp.kopf, ["tr_4", ruth], func() -> void: ruth.look_to = null, ["tr_5", elias], ["tr_6", ruth], ["tr_7", elias], func() -> void: seil.frei = true], [["tr_2", ruth]], "Zieh an der Schnur")


## Während der Anrufer spricht, darf weiter gezogen werden. Bei „Einer“ hört Elias auf.
func _anruf() -> void:
	seil.neu(); seil.frei = false; seil.wahl = true; _schirm(true); _schau = telefon.global_position; for i in 2: Tat.ton(telefon, "brummen", -2.0); await warte(1.0)
	ruth.look_to = telefon; gruen.aktiv = true; await beim([gruen], [["tr_8", ruth]], [["tr_9", ruth]], "Geh ans Telefon"); gruen.aktiv = false; (telefon.get_node("Gruen") as Node3D).visible = false; _schau = Vector3(0.0, 1.05, -1.2)
	await warte(0.5); await sag("tr_10", telefon); elias.look_to = telefon; await warte(0.7); await sag("tr_11", ruth); await warte(0.4); seil.elias = false; await sag("tr_12", telefon); ruth.look_to = elias; await warte(1.3); ruth.look_to = null; await sag("tr_13", ruth); _schirm(false); Tat.ton(telefon, "knopf", -8.0)


## Allein kommt der Wischer nicht zurück. Erst als Elias wieder zieht, sieht man die Straße.
func _allein() -> void:
	elias.look_to = null; elias.look_at_point = Vector3(-0.7, 0.9, -1.0); _schau = Vector3(0.3, 1.3, -2.0); seil.wahl = false; ui.goal("Zieh an der Schnur"); await bis(func() -> bool: return seil.lage > 0.9, 14.0); await warte(5.5); ui.goal(""); await sag("tr_14", ruth); elias.look_at_point = Vector3(-0.6, 0.6, -12); await warte(0.9)
	seil.elias = true; seil.frei = false; seil.huebe = 5; seil.neu(); await beim([seil], [func() -> void: pass, func() -> void: pass, ["tr_15", elias], ["tr_16", ruth], func() -> void: seil.frei = true], [], "Zieh an der Schnur"); seil.aktiv = true
	var lied := AudioStreamPlayer3D.new(); lied.stream = StoryTalk.sound("lied"); lied.volume_db = -15.0; lied.unit_size = 2.0; lied.bus = "Stimmen"; elias.add_child(lied); lied.position.y = 1.1; lied.play(); await warte(4.0)
