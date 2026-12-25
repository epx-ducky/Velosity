extends Szene
## Rolfs Halle am Abend. Zu zweit die Plane vom Wagen ziehen, sich in Antons Sitz setzen, sein Lenkrad aufstecken, klopfen. Dann kommt Elias mit dem Vertrag.

const TUCH := """shader_type spatial; render_mode cull_disabled;
uniform sampler2D bilder : filter_nearest, repeat_disable; uniform sampler2D schmutz : filter_linear_mipmap_anisotropic, repeat_enable; uniform int nx = 45; uniform int nz = 65; uniform float bild = 0.0;
vec3 pk(int i, int j) { int k = clamp(j, 0, nz - 1) * nx + clamp(i, 0, nx - 1); int b = int(bild); return mix(texelFetch(bilder, ivec2(k, b), 0).xyz, texelFetch(bilder, ivec2(k, min(b + 1, 47)), 0).xyz, fract(bild)); }
void vertex() { int i = VERTEX_ID % nx; int j = VERTEX_ID / nx; VERTEX = pk(i, j); NORMAL = normalize(cross(pk(i, j + 1) - pk(i, j - 1), pk(i + 1, j) - pk(i - 1, j)) + vec3(0.0, 1e-5, 0.0)); }
void fragment() {
	float s = texture(schmutz, UV * vec2(1.4, 2.1)).r; vec2 f = UV * vec2(3.5, 5.3); float g = 0.5 + 0.5 * sin(f.x * 900.0) * sin(f.y * 900.0); float naht = smoothstep(0.012, 0.004, abs(fract(f.x / 1.17) - 0.5) * 1.17); vec3 c = mix(vec3(0.115, 0.135, 0.095), vec3(0.30, 0.27, 0.21), clamp((1.0 - s) * 1.3, 0.0, 0.8)) * (0.92 + 0.08 * g);
	ALBEDO = c * (1.0 - 0.35 * naht); ROUGHNESS = 0.92; SPECULAR = 0.2; if (!FRONT_FACING) { ALBEDO *= 0.75; } }"""
const STAUB := """shader_type spatial; uniform sampler2D maske : filter_linear; uniform sampler2D schmutz : filter_linear_mipmap;
void fragment() { float r = texture(schmutz, UV * vec2(0.9, 0.3)).r; float a = texture(maske, UV).r; ALBEDO = mix(vec3(0.21, 0.17, 0.125), vec3(0.33, 0.28, 0.21), r); ROUGHNESS = 1.0; SPECULAR = 0.05; ALPHA = smoothstep(0.05, 0.6, a - (1.0 - r) * 0.2) * 0.94; }"""
const TINTE := """shader_type spatial; uniform sampler2D maske : filter_linear; uniform sampler2D zug : filter_linear_mipmap;
void fragment() { ALBEDO = vec3(0.015, 0.035, 0.16); ROUGHNESS = 0.6; ALPHA = (1.0 - texture(zug, UV).r) * smoothstep(0.75, 0.35, texture(maske, UV).r); }"""
const SITZ := Vector3(0, 0, 0.30)
var rolf: Mensch
var elias: Mensch
var reifen: Array[Taten.Ding] = []
var stapel: Array[Taten.Platz] = []
var heben := Taten.Zug.new()
var ziehen := Taten.Zug.new()
var tuch := ShaderMaterial.new()
var tuch_netz := MeshInstance3D.new()
var ecke := Node3D.new() ## Rolfs Ecke der Plane
var brett := Taten.Wisch.new()
var rad: Taten.Ding
var nabe: Taten.Platz
var klopf := Taten.Klopf.new()
var klemm := Node3D.new()
var stift: Taten.Ding
var zeile := Taten.Wisch.new()
var staub: CPUParticles3D
var _bild := 0.0
var _soll := 0.0
var _wald := AudioStreamPlayer.new()


func baue() -> void:
	ort = Ort.new("halle", ctx.quest); add_child(ort); ort.umgebung.background_color = Color(1.0, 0.80, 0.56); ort.umgebung.ambient_light_color = Color(0.86, 0.85, 0.92); for l in ort.hauptlicht: l.light_energy *= 0.6 # sonst ist Rolf im Sonnenstreifen nur noch weiß
	sp.stell(Vector3(-0.62, 0, -3.42), PI, 1.66); sp.grenze = 1.4; sp.gesichtslicht.light_energy = 0.12; sp.nahlicht.visible = false; for h: Hand in Hand.alle: h.aermel(Color(0.20, 0.22, 0.23))
	rolf = mensch("rolf", Vector3(0.78, 0, -3.22), PI * 0.66, "taschen"); elias = mensch("elias_zivil", Vector3(-0.95, 0, -7.0), PI, "stand"); elias.visible = false; elias.look_to = null
	_wald.stream = StoryTalk.sound("wald"); _wald.bus = "Effekte"; _wald.volume_db = -20.0; if _wald.stream: (_wald.stream as AudioStreamOggVorbis).loop = true
	add_child(_wald); _baue_tuch(); _baue_reifen(); _baue_sitz(); _baue_vertrag(); _baue_staub()


## Die gerechnete Plane: 48 Bilder aus tools/plane.py, die Lage steht in einer Textur
func _baue_tuch() -> void:
	var f := FileAccess.open(Ort.DIR + "plane.bin", FileAccess.READ); var nx := f.get_32(); var nz := f.get_32(); var nb := f.get_32(); var roh := f.get_buffer(nx * nz * nb * 6); var w := PackedFloat32Array(); w.resize(nx * nz * nb * 3); for i in w.size(): w[i] = roh.decode_s16(i * 2) / 2000.0
	tuch.shader = Shader.new(); tuch.shader.code = TUCH; tuch.set_shader_parameter("bilder", ImageTexture.create_from_image(Image.create_from_data(nx * nz, nb, false, Image.FORMAT_RGBF, w.to_byte_array()))); tuch.set_shader_parameter("schmutz", load(Ort.DIR + "t_schmutz.jpg")); tuch.set_shader_parameter("nx", nx); tuch.set_shader_parameter("nz", nz)
	var p := PackedVector3Array(); var uv := PackedVector2Array(); var n := PackedVector3Array(); var ix := PackedInt32Array()
	for j in nz: for i in nx: p.append(Vector3(w[(j * nx + i) * 3], w[(j * nx + i) * 3 + 1], w[(j * nx + i) * 3 + 2])); uv.append(Vector2(float(i) / (nx - 1), float(j) / (nz - 1))); n.append(Vector3.UP)
	for j in nz - 1: for i in nx - 1: var a := j * nx + i; ix.append_array(PackedInt32Array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx]))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = p; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, 0); m.custom_aabb = AABB(Vector3(-3, -0.1, -4), Vector3(6, 2, 8)); tuch_netz.mesh = m; tuch_netz.material_override = tuch; tuch_netz.layers = 2; add_child(tuch_netz)
	heben.richtung = Vector3(0, 1, -0.25); heben.weg = 0.46; heben.weite = 0.25; heben.klang = "wischen"; heben.griffpunkt = Transform3D(Basis.looking_at(Vector3(0, -0.5, 1), Vector3(0, 1, 0.3)), Vector3.ZERO); stell_auf(heben, "ecke", Transform3D(Basis.IDENTITY, Vector3(-0.55, 0.36, -2.60)), "Ecke hochheben")
	ziehen.richtung = Vector3(-0.05, -0.05, -1); ziehen.weg = 0.34; ziehen.weite = 0.26; ziehen.huebe = 6; ziehen.zurueck = 0.8; ziehen.griffpunkt = Transform3D(Basis.looking_at(Vector3(0, -0.2, 1), Vector3(0, 1, 0.1)), Vector3.ZERO); stell_auf(ziehen, "plane", Transform3D(Basis.IDENTITY, Vector3(-0.55, 0.84, -2.68)), "Plane ziehen"); ziehen.hub.connect(func(_n: int) -> void: Tat.ton(ziehen, "wischen", 2.0, 0.55); staub.restart())
	add_child(ecke); ecke.transform = Transform3D(Basis.looking_at(Vector3(0, -0.3, 1), Vector3(0, 1, 0)), Vector3(0.55, 0.85, -2.72))


func _baue_reifen() -> void:
	for i in 2:
		var d := ding("reifen%d" % i, Ort.teil("kartreifen"), Transform3D(Basis(Vector3.UP, 0.7 * i) * Basis(Vector3.RIGHT, 0.08), Vector3(-0.95 + 0.42 * i, 0.10, -2.42 - 0.05 * i)), [Transform3D(Basis.IDENTITY, Vector3(0.12, 0.07, 0)), Transform3D(Basis.IDENTITY, Vector3(-0.12, 0.07, 0))], "Reifen"); d.weite = 0.25; d.vor = Vector3(0.12, -0.30, -0.55); reifen.append(d)
		var p := platz("stapel%d" % i, Transform3D(Basis(Vector3.UP, i), Vector3(-1.45, 0.076 + 0.15 * i, -3.30)), ["reifen0", "reifen1"], 0.40); p.hinweis = "auf den Stapel"; p.selbst = true; stapel.append(p)


func _baue_sitz() -> void:
	var l := Transform3D(Basis(Vector3.RIGHT, -0.22), ort.punkt("brett")); var b := _bogen("t_brett.jpg", Vector2(0.36, 0.118)); add_child(b); b.global_transform = l
	brett.flaeche = Vector2(0.37, 0.125); brett.breite = 0.10; brett.weite = 0.22; brett.genug = 0.8; stell_auf(brett, "staub", l * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.002)), "wischen"); var d := _bogen("", brett.flaeche); d.material_override = _maske(STAUB, brett, "schmutz", "t_schmutz.jpg"); brett.add_child(d)
	var g := func(q: float) -> Transform3D: return Transform3D(Basis(Vector3(0, q, 0), Vector3(0, 0, 1), Vector3(q, 0, 0)), Vector3(0.138 * q, 0.0, 0.0))
	rad = ding("altlenkrad", Ort.teil("altlenkrad"), Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, -0.7), Vector3(0.50, 0.80, -0.02)), [g.call(1.0), g.call(-1.0)], "Lenkrad nehmen"); rad.visible = false; rad.weite = 0.24; rad.vor = Vector3(0.14, -0.20, -0.42)
	nabe = platz("nabe", Transform3D(Basis(Vector3.RIGHT, -0.20), ort.punkt("lenkrad")), ["altlenkrad"], 0.24); nabe.selbst = true; nabe.klang = "metall"; nabe.hinweis = "aufstecken"
	klopf.klang = "klopfer"; klopf.zahl = 2; stell_auf(klopf, "klopf", Transform3D(Basis(Vector3.RIGHT, 1.2), ort.punkt("lenkrad") + Vector3(0, 0.10, 0.01)), "auf das Lenkrad klopfen")


func _baue_vertrag() -> void:
	add_child(klemm); klemm.add_child(Ort.teil("klemmbrett")); var b := _bogen("t_vertrag.jpg", Vector2(0.21, 0.27)); klemm.add_child(b); b.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.0045, 0.012)); klemm.visible = false
	zeile.flaeche = Vector2(0.115, 0.034); zeile.breite = 0.030; zeile.mit = "stift"; zeile.genug = 0.72; zeile.weite = 0.12; zeile.klang = "wischen"; zeile.name = "zeile"; zeile.hinweis = "unterschreiben"; klemm.add_child(zeile); zeile.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.032, 0.0055, 0.112)); var d := _bogen("", zeile.flaeche); d.material_override = _maske(TINTE, zeile, "zug", "t_name.jpg"); zeile.add_child(d)
	stift = ding("stift", Ort.teil("stift"), Transform3D.IDENTITY, [Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0.8, 0.6), Vector3(0, -0.6, 0.8)), Vector3(0, 0.018, 0.045))], "Stift nehmen"); stift.visible = false; stift.vor = Vector3(0.10, -0.16, -0.40)


func _bogen(bild: String, gr: Vector2) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = gr; m.mesh = q; m.layers = 2; if bild: var s := StandardMaterial3D.new(); s.albedo_texture = load(Ort.DIR + bild); s.roughness = 0.8; m.material_override = s
	return m


func _maske(code: String, w: Taten.Wisch, n: String, bild: String) -> ShaderMaterial: var s := ShaderMaterial.new(); s.shader = Shader.new(); s.shader.code = code; s.set_shader_parameter("maske", w.maske()); s.set_shader_parameter(n, load(Ort.DIR + bild)); return s


## Staub im Abendlicht, dazu ein Schwung bei jedem Zug an der Plane
func _baue_staub() -> void:
	for i in 2:
		var e := CPUParticles3D.new(); e.amount = 50 if ctx.quest else 130; e.lifetime = 9.0 if i == 0 else 3.0; e.preprocess = 9.0 * (1 - i); e.one_shot = i == 1; e.explosiveness = 0.8 * i; e.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; e.emission_box_extents = Vector3(2.6, 1.3, 3.0) if i == 0 else Vector3(0.9, 0.2, 1.4); e.gravity = Vector3(0.01, -0.012, 0); e.direction = Vector3(0, 1, -0.3); e.spread = 180.0 if i == 0 else 60.0; e.initial_velocity_min = 0.01; e.initial_velocity_max = 0.05 if i == 0 else 0.5; e.damping_min = 0.4 * i; e.damping_max = 0.6 * i
		var q := SphereMesh.new(); q.radius = 0.0016; q.height = 0.0032; q.radial_segments = 4; q.rings = 2; var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.albedo_color = Color(1.0, 0.80, 0.55, 0.55); q.material = s; e.mesh = q; e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(e); e.position = Vector3(-0.2, 1.5, -1.2) if i == 0 else Vector3(0, 0.8, -1.2); if i == 1: e.emitting = false; staub = e


func _process(delta: float) -> void:
	super(delta); var s := 0.09 * heben.lage if not heben.getan else 0.09 + 0.91 * (ziehen._n + (0.0 if ziehen._hin else ziehen.lage * 0.9)) / ziehen.huebe
	_soll = clampf(maxf(_soll, s), 0.0, 1.0); _bild = lerpf(_bild, _soll, 1.0 - exp(-delta * 3.5)); tuch.set_shader_parameter("bild", _bild * 47.0); ecke.position = Vector3(0.55, 0.40 + 0.46 * minf(1.0, _bild / 0.09), -2.62 - 0.30 * ziehen.lage)


# ------------------------------------------------------------ Ablauf
func spiel() -> void: _wald.play(); await _reifen(); await _plane(); await _anton(); await _rad(); await _vertrag(); await dunkel(3.0); ergebnis.merge({"anton": true})


func _reifen() -> void:
	_schau = Vector3(0, 0.7, -1.0); await warte(1.0); hell(2.5); await warte(1.4); await sag("pl_1", rolf); for p in stapel: p.aktiv = true
	await beim(reifen, [["pl_2", rolf], ["pl_3", rolf], ["pl_4a" if ctx.memory.call("gewinnen_lassen", false) else "pl_4b", rolf]], [], "Räum die Reifen zur Seite"); for p in stapel: p.aktiv = false


func _plane() -> void:
	rolf.walk(Vector3(0.70, 0, -3.32), PI); 	rolf.take("gebeugt", 2.5); rolf.look_to = null; rolf.look_at_point = Vector3(0, 0.5, -1.0); await warte(0.5); rolf.reach(0, ecke, 0.9); rolf.reach(1, ecke, 0.9); _schau = Vector3(-0.3, 0.7, -1.5)
	await beim([heben], [["pl_5", rolf]], [["pl_6", rolf]], "Heb die Ecke der Plane hoch"); rolf.take("stand", 2.5); rolf.reach(0, ecke, 0.9); rolf.reach(1, ecke, 0.9)
	await beim([ziehen], [func() -> void: pass, func() -> void: pass, ["pl_7", rolf]], [["pl_6", rolf]], "Zieh die Plane zu dir"); rolf.reach(0, null, 0.3); rolf.reach(1, null, 0.3); _schau = Vector3(0, 0.6, 0.2); await warte(3.2); await sag("pl_8", rolf); await warte(1.6); rolf.look_to = sp.kopf; await sag("pl_9", rolf); await warte(0.8)


func _anton() -> void:
	await dunkel(0.8); sp.stell(SITZ, 0.0, 0.83); sp.grenze = 2.0; for d in reifen: d.aktiv = false
	rolf.global_position = Vector3(1.02, 0, -0.30); rolf.rotation.y = PI * 0.5; rolf.snap("hocke"); rolf.look_to = null; rolf.look_at_point = Vector3(0, 0.5, -0.2); _schau = Vector3(0, 0.62, -2.0); Tat.ton(brett, "gurt", -12.0, 0.7); await warte(0.6); await hell(1.6); await warte(1.0)
	await beim([brett], [["pl_10", rolf], ["pl_11", rolf], ["pl_12", rolf]], [], "Wisch den Staub ab"); _schau = rolf.eyes(); await warte(1.8); await sag("pl_13", rolf); await warte(2.6); await sag("pl_14", rolf); await warte(1.8)


## Antons Lenkrad, zwei Klopfer, und vom Tor kommen zwei zurück
func _rad() -> void:
	rad.visible = true; var halt := Node3D.new(); rad.add_child(halt); halt.transform = Transform3D(Basis.looking_at(Vector3(-0.8, 0.1, -0.3), Vector3(0, 0, 1)), Vector3(0.10, -0.12, -0.02)); rolf.reach(1, halt, 0.8); rad.gegriffen.connect(func() -> void: rolf.reach(1, null, 0.4), CONNECT_ONE_SHOT); rolf.look_to = sp.kopf; nabe.aktiv = true
	await beim([rad], [["pl_15", rolf]], [], "Steck das Lenkrad auf"); nabe.aktiv = false; rolf.look_to = null; rolf.look_at_point = nabe.global_position; await warte(0.8)
	await beim([klopf], [["pl_16", rolf]], [], "Klopf zweimal auf das Lenkrad"); await warte(1.7); var tor := Node3D.new(); add_child(tor); tor.global_position = ort.punkt("tor"); elias.visible = true; elias.global_position = Vector3(-0.55, 0, -5.4); _schau = Vector3(-0.3, 1.3, -4.6); for i in 2: Tat.ton(tor, "metall", 6.0, 0.7); await warte(0.45)
	rolf.look_at_point = Vector3(-0.4, 1.5, -5.0); await warte(1.1); elias.look_to = sp.kopf; elias.smile(0.4); await sag("pl_17", elias)


func _vertrag() -> void:
	klemm.visible = true; var p := elias.palm(0).get_node("ort"); klemm.reparent(p, false); klemm.transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0)), Vector3(0.02, 0, -0.05)); await elias.walk(Vector3(-1.55, 0, -3.5)); talk.say("pl_18", elias); await elias.walk(Vector3(-1.55, 0, -0.9)); await elias.walk(Vector3(-0.98, 0, -0.22), -PI * 0.5); elias.look_to = sp.kopf
	klemm.reparent(self); var ziel := Transform3D(Basis(Vector3.RIGHT, 0.50), Vector3(0.0, 0.655, -0.115)); var t := create_tween(); t.tween_property(klemm, "global_transform", ziel, 0.7).set_trans(Tween.TRANS_SINE); elias.take("hocke", 2.0); await t.finished
	stift.heim = klemm.global_transform * Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.075, 0.011, -0.03)); stift.global_transform = stift.heim; stift.visible = true; rolf.look_to = elias; _schau = klemm.global_position; elias.look_to = rolf; await sag("pl_19", rolf); await warte(0.7); await sag("pl_20", elias); await warte(1.4); rolf.look_to = sp.kopf; elias.look_to = sp.kopf; elias.mood = {}
	zeile.aktiv = true; stift.nur_nehmen = false; stift.aktiv = true; stift.selbst = true; zeile.fertig.connect(func() -> void: stift.aktiv = false, CONNECT_ONE_SHOT); elias.look_to = klemm
	await beim([zeile], [["pl_21", elias]], [["pl_22", elias]], "Unterschreib in der unteren Zeile"); await warte(0.9); elias.look_to = sp.kopf; elias.smile(0.8); await sag("pl_23", elias); await warte(1.0); rolf.look_to = null; rolf.look_at_point = Vector3(0, 0.3, -2.8); await sag("pl_24", rolf); await warte(1.5)
