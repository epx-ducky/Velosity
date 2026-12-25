extends Szene
## Lagerfeuer hinter den Boxen. Stockbrot drehen, Holz nachlegen, und zwischen zwei Witzen das Versprechen.

const FLAMME := """shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float kraft = 1.0; uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { vec3 o = MODEL_MATRIX[3].xyz; vec3 v = CAMERA_POSITION_WORLD - o; v.y = 0.0; v = normalize(v + vec3(1e-4, 0, 0)); vec3 s = normalize(cross(vec3(0, 1, 0), v)); vec3 w = o + s * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0, 1, 0) * VERTEX.y * length(MODEL_MATRIX[1].xyz); VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; }
void fragment() {
	float y = 1.0 - UV.y; float t = TIME * 1.55 + seed * 7.0; float q = n(vec2(UV.x * 3.2 + seed * 13.0, y * 2.4 - t * 1.5)) * 0.62 + n(vec2(UV.x * 7.5 + seed, y * 5.0 - t * 2.9)) * 0.38;
	float x = (UV.x - 0.5) * 2.0 + (n(vec2(seed * 3.0 + y * 2.0, t * 1.1)) - 0.5) * y * 1.1; float form = 1.0 - abs(x) / mix(0.80, 0.10, pow(y, 0.75)); float a = smoothstep(0.02, 0.60, form * 0.95 + (q - 0.52) * 1.35 - y * 0.42) * smoothstep(0.0, 0.10, y) * smoothstep(1.0, 0.72, y);
	vec3 c = mix(vec3(0.95, 0.16, 0.015), vec3(1.0, 0.62, 0.17), smoothstep(0.25, 0.95, a)); ALBEDO = c * a * kraft; }"""
const IM_FEUER := 1 << 6 ## Ebene ohne die Lampe im Feuer
var elias: Mensch
var nora: Mensch
var stock: Taten.Ding
var gabel: Taten.Platz
var drehen := Taten.Dreh.new()
var latte: Taten.Ding
var glut: Taten.Platz
var klotz := Taten.Klopf.new()
var geben: Taten.Platz
var teig: MeshInstance3D
var teig_stoff: StandardMaterial3D
var funken: CPUParticles3D
var flammen: Array[ShaderMaterial] = []
var knistern := AudioStreamPlayer3D.new()
var kraft := 0.75 ## Größe des Feuers
var hitze := 0.0 ## so lange stand das Brot still
var garen := 0.0
var _liegt := false
var _t := 0.0
var _ohr := Node3D.new()
var _nah: Array = [] ## [Stoff, Farbe], was im Feuer liegt, glüht von ihm, statt von der Lampe mittendrin verbrannt zu werden
var _holz_an := 0.0


func baue() -> void:
	ort = Ort.new("feuer", ctx.quest); add_child(ort); sp.stell(Vector3(0.0, 0, 1.34), 0.0, 1.16); sp.grenze = 2.2; sp.gesichtslicht.light_energy = 0.03; sp.nahlicht.visible = false; _schau = Vector3(0, 0.45, 0)
	elias = mensch("elias_zivil", Vector3(-1.42, -0.02, -0.18), -PI * 0.5 - 0.25, "sitz_vor"); nora = mensch("nora", Vector3(1.18, 0.02, -0.55), PI * 0.5 + 0.15, "sitz"); elias.look_to = nora; for m: Mensch in [elias, nora]: (m.get_node("Fleck") as Node3D).visible = false
	for l in ort.hauptlicht: l.light_cull_mask &= ~IM_FEUER
	knistern.stream = StoryTalk.sound("feuer"); if knistern.stream: (knistern.stream as AudioStreamOggVorbis).loop = true
	knistern.volume_db = -5.0; knistern.unit_size = 2.5; knistern.bus = "Effekte"; add_child(knistern); knistern.position = Vector3(0, 0.2, 0); _baue_feuer(); _baue_brot(); _baue_rest(); for h: Hand in Hand.alle: h.aermel(Color(0.20, 0.22, 0.23))


func _baue_feuer() -> void:
	for i in 6:
		var m := ShaderMaterial.new(); m.shader = Shader.new() if flammen.is_empty() else flammen[0].shader; if flammen.is_empty(): m.shader.code = FLAMME
		m.set_shader_parameter("seed", 0.37 + i * 1.71); var q := QuadMesh.new(); q.size = Vector2(0.42, 0.72) * [1.15, 0.85, 0.8, 0.95, 0.6, 0.55][i]; q.center_offset = Vector3(0, q.size.y * 0.5, 0); var n := MeshInstance3D.new(); n.mesh = q; n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.extra_cull_margin = 1.0; add_child(n); n.position = [Vector3(0, 0.04, 0), Vector3(-0.12, 0.02, 0.07), Vector3(0.13, 0.02, 0.05), Vector3(0.02, 0.05, -0.11), Vector3(-0.18, 0.0, -0.07), Vector3(0.17, 0.0, -0.10)][i]; flammen.append(m)
	funken = CPUParticles3D.new(); funken.amount = 16; funken.lifetime = 2.6; funken.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; funken.emission_sphere_radius = 0.16; funken.direction = Vector3.UP; funken.spread = 14.0; funken.initial_velocity_min = 0.5; funken.initial_velocity_max = 1.3; funken.gravity = Vector3(0.12, 0.22, 0.05); funken.scale_amount_min = 0.4; funken.randomness = 0.6
	var q2 := QuadMesh.new(); q2.size = Vector2(0.007, 0.007); var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; s.albedo_color = Color(1.9, 0.62, 0.13); s.vertex_color_use_as_albedo = true; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; q2.material = s; funken.mesh = q2; var g := Gradient.new(); g.colors = PackedColorArray([Color.WHITE, Color(1, 0.6, 0.4, 0.9), Color(1, 0.3, 0.2, 0)]); g.offsets = PackedFloat32Array([0, 0.6, 1]); funken.color_ramp = g; add_child(funken); funken.position = Vector3(0, 0.25, 0)


func _baue_brot() -> void:
	var netz := Node3D.new(); netz.add_child(Ort.teil("stock")); var t := Ort.teil("teig"); netz.add_child(t); teig_stoff = (t.get_surface_override_material(0) as StandardMaterial3D).duplicate(); t.set_surface_override_material(0, teig_stoff); teig = t
	stock = ding("stock", netz, lage(Vector3(0.52, 0.47, 0.72), Vector3.UP, Vector3(-0.15, 0.25, -1.0)), [Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.80))], "Stock nehmen"); stock.weite = 0.24; stock.vor = Vector3(0.20, -0.30, -0.34)
	gabel = platz("gabel", Transform3D(Basis.IDENTITY, ort.punkt("gabel") + Vector3(0, 0.012, 0)), ["stock"], 0.34); gabel.fern = 2.4; gabel.hinweis = "in die Gabeln legen"; gabel.selbst = true
	drehen.arm = 0.09; drehen.grad = 1500.0; drehen.klick = 95.0; drehen.klang = "wischen"; drehen.weite = 0.2; drehen.griffwinkel = 0.0; drehen.ende = false; stell_auf(drehen, "drehen", Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)), ort.punkt("gabel") + Vector3(0, 0.012, 0.97)), "Stock drehen")
	geben = platz("nora_hand", Transform3D(Basis(Vector3.UP, 1.25) * Basis(Vector3.RIGHT, 0.25), Vector3(0.70, 0.66, -0.20)), ["stock"], 0.42); geben.fern = 2.6; geben.selbst = true; geben.klang = ""; geben.hinweis = "Nora geben"


## Aus dem Licht der Feuerlampe nehmen, dafür leuchtet es selbst
func _im_feuer(k: Node3D) -> void:
	for n: MeshInstance3D in k.find_children("*", "MeshInstance3D", true, false):
		n.layers = IM_FEUER
		for i in n.mesh.get_surface_count(): var s: StandardMaterial3D = n.get_surface_override_material(i).duplicate(); s.emission_enabled = true; n.set_surface_override_material(i, s); _nah.append([s, s.albedo_color])


func _baue_rest() -> void:
	latte = ding("latte", Ort.teil("latte"), Transform3D(Basis(Vector3.UP, 0.5), ort.punkt("latte") + Vector3(0, 0.02, 0)), [Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(0.20, 0.02, 0))], "Latte"); latte.weite = 0.24; latte.selbst = true
	glut = platz("ins_feuer", Transform3D(Basis(Vector3.UP, 1.1) * Basis(Vector3.BACK, 0.42), Vector3(0.06, 0.24, -0.10)), ["latte"], 0.36); glut.selbst = true; glut.klang = "scheit"; glut.hinweis = "ins Feuer legen"; glut.fern = 2.4; glut.belegt.connect(_brennt)
	klotz.weite = 0.12; stell_auf(klotz, "klotz", Transform3D(Basis.IDENTITY, ort.punkt("klotz") + Vector3(0, 0.03, 0)), "auf Holz klopfen")
	var kohle := Node3D.new(); kohle.add_child(Ort.teil("stock")); var t := Ort.teil("teig"); var s: StandardMaterial3D = (t.get_surface_override_material(0) as StandardMaterial3D).duplicate(); s.albedo_color = Color(0.05, 0.045, 0.04); t.set_surface_override_material(0, s); kohle.add_child(t); add_child(kohle); kohle.name = "Kohle"; kohle.global_transform = lage(Vector3(-0.42, 0.52, -0.12), Vector3.UP, Vector3(1.0, -0.08, 0.04))
	var g := Node3D.new(); kohle.add_child(g); g.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, 0.74)); elias.reach(1, g, 0.85); elias.add_child(_ohr); _ohr.transform = Transform3D(Basis.looking_at(Vector3(0.35, 1, 0.1), Vector3(-1, 0.2, 0)), Vector3(-0.15, 1.10, -0.40))


func _brennt(_d: Taten.Ding) -> void:
	_im_feuer(latte); _holz_an = 0.01
	funken.amount = 90; funken.restart(); var t := create_tween(); t.tween_property(self, "kraft", 1.45, 0.8); t.tween_interval(6.0); t.tween_callback(func() -> void: funken.amount = 20); t.tween_property(self, "kraft", 1.05, 8.0)


func _process(delta: float) -> void:
	super(delta); _t += delta; var f := kraft * (0.90 + 0.09 * sin(_t * 9.7) * sin(_t * 3.1) + 0.07 * sin(_t * 17.3 + 1.0) + 0.05 * sin(_t * 5.3)); ort.licht(1.0, f); for i in flammen.size(): flammen[i].set_shader_parameter("kraft", 1.1 + 0.5 * kraft)
	if _liegt and not drehen.getan: # still über dem Feuer wird es schwarz, gedreht wird es braun
		garen = minf(1.0, drehen.wert); hitze = clampf(hitze + delta * (0.045 if fleiss < 0.05 and drehen.hand == null else -0.02), 0.0, 1.0)
	var braun := Color(0.93, 0.80, 0.62).lerp(Color(0.66, 0.38, 0.17), garen); teig_stoff.albedo_color = braun.lerp(Color(0.07, 0.055, 0.045), clampf(hitze * 1.3, 0.0, 0.92))
	var schein := Color(1.0, 0.50, 0.20) * f; if teig_stoff.emission_enabled: teig_stoff.emission = teig_stoff.albedo_color * schein; teig_stoff.emission_energy_multiplier = 0.9
	if _holz_an > 0.0: # die Latte verkohlt
		_holz_an += delta; for a: Array in _nah: a[0].albedo_color = (a[1] as Color).lerp(Color(0.06, 0.05, 0.045), smoothstep(2.0, 22.0, _holz_an)); a[0].emission = a[0].albedo_color * schein; a[0].emission_energy_multiplier = 0.4
	if _liegt: stock.global_transform = drehen.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(drehen.griffwinkel)), Vector3.ZERO) * Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.97))


# ------------------------------------------------------------ Ablauf
func spiel() -> void: knistern.play(); hell(3.0); await _ankommen(); await _brot(); await _holz(); await _geheimnis(); await _regel(); await dunkel(3.0); ergebnis.merge({"brot": 0 if hitze > 0.55 else 1, "versprechen": true})


func _ankommen() -> void:
	nora.look_to = sp.kopf; await warte(1.6); await sag("fe_1", nora); elias.look_to = nora; await sag("fe_2", elias); gabel.aktiv = true; elias.look_to = sp.kopf
	await beim([stock], [["fe_3", nora], ["fe_4", elias]], [["fe_5", nora]], "Leg den Stock in die Astgabeln"); gabel.aktiv = false; stock.aktiv = false; _liegt = true; teig.layers = IM_FEUER; teig_stoff.emission_enabled = true


func _brot() -> void:
	nora.look_to = elias; await beim([drehen], [["fe_6", nora], ["fe_7", nora], ["fe_8", elias], ["fe_9", nora], ["fe_10", nora], func() -> void: elias.reach(0, _ohr, 0.3), ["fe_11", elias], ["fe_12", nora], func() -> void: elias.reach(0, null, 0.3)], [["fe_6", nora]], "Dreh das Stockbrot"); nora.smile(0.6)


func _holz() -> void:
	latte.aktiv = true; glut.aktiv = true; elias.look_to = sp.kopf; await beim([latte], [["fe_13", elias], ["fe_14", nora]], [["fe_15", elias]], "Leg Holz nach"); glut.aktiv = false; latte.aktiv = false
	await warte(1.4); var ruth := Ferne.new(); add_child(ruth); ruth.position = Vector3(-5.0, 1.7, 1.6); nora.look_to = ruth; elias.look_to = ruth; await sag("fe_16", ruth); elias.smile(0.8); await sag("fe_17", elias); nora.smile(0.9); nora.look_to = elias; elias.look_to = nora


## Er flüstert ihr etwas zu. Was es war, erfährt der Spieler erst ganz am Ende.
func _geheimnis() -> void:
	elias.mood = {"lachen": 0.35}; await warte(1.8); nora.mood = {"staunen": 0.8, "lachen": 0.4}; await sag("fe_18", nora); await sag("fe_19", elias); nora.look_to = sp.kopf; nora.smile(0.8); await sag("fe_20", nora); _liegt = false; teig.layers = 1; teig_stoff.emission_enabled = false; stock.neu(); stock.wahl = false; gabel.ding = null; stock.platz = null; stock.aktiv = true; geben.aktiv = true
	nora.reach(1, _hand_fuer_brot(), 0.35); await beim([stock], [["fe_21", nora]], [["fe_21", nora]], "Gib Nora das Brot"); geben.aktiv = false; stock.aktiv = false; nora.reach(1, geben.get_child(0), 0.85); await sag("fe_23" if hitze > 0.55 else "fe_22", nora)


func _hand_fuer_brot() -> Node3D: var g := Node3D.new(); geben.add_child(g); g.transform = Transform3D(Basis.looking_at(Vector3(-1, 0, 0), Vector3.UP), Vector3(0.0, 0.03, 0.30)); return g


func _regel() -> void:
	await warte(2.0); nora.mood = {}; elias.mood = {}; nora.look_to = elias; elias.look_to = null; elias.look_at_point = Vector3(0, 0.3, 0); await sag("fe_24", nora); await warte(1.2); await sag("fe_25", elias); nora.sad(0.4); await sag("fe_26", nora); elias.look_to = sp.kopf; await sag("fe_27", elias); await warte(2.6) # nur das Feuer. Das ist der wichtigste Satz der Geschichte
	await beim([klotz], [["fe_28", elias]], [["fe_29", elias]], "Klopf zweimal auf den Klotz"); await warte(0.6); for i in 2: Tat.ton(elias, "klopfer", -3.0); await warte(0.36)
	nora.look_to = null; nora.look_at_point = Vector3(0, 0.3, 0); await warte(1.0); await sag("fe_30", nora); await warte(2.5)


## Stimme von weit weg
class Ferne extends Node3D:
	var ton := AudioStreamPlayer3D.new()
	func _ready() -> void: ton.bus = "Stimmen"; ton.unit_size = 5.0; ton.attenuation_filter_cutoff_hz = 2600.0; add_child(ton)
	func say(st: AudioStream) -> void: ton.stream = st; if st: ton.play()
	func quiet() -> void: pass
