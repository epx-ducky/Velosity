extends Szene
## Nacht vor dem letzten Rennen. Jeder wickelt dem anderen Noras Band um das Lenkrad, dann sitzt der Spieler im Auto. Zwei Klopfer.

const LICHT := {"sunlit": 1.0, "dusk": 0.0, "sky_top": Vector3(0.10, 0.105, 0.115), "sky_hor": Vector3(0.035, 0.04, 0.05), "sun_dir": Vector3(0.2, 0.9, 0.1), "sun_col": Vector3.ZERO, "flood_on": 0.0} ## Neonlicht von oben, vorn die Nacht
const MARIN := Color(0.006, 0.030, 0.16)
const ORANGE := Color(0.80, 0.045, 0.012)
const RUNDEN := 5
const STAND := Vector3(-0.17, 1.17, 0.70) ## hier steckt sein Lenkrad vor dem Spieler
const DRUEBEN := Vector3(0.19, 1.17, 0.40) ## und hier das des Spielers vor Elias
var elias: Mensch
var mila: Mensch
var autos: Array[Node3D] = []
var brief: Taten.Ding
var wickel := Taten.Dreh.new()
var band: Band ## um sein Rad, wickelt der Spieler
var band_er: Band ## um das Rad des Spielers, wickelt Elias
var rad: Taten.Ding ## Lenkrad des Spielers
var rad_er := Node3D.new()
var nabe: Taten.Platz
var klopf := Taten.Klopf.new()
var fest := Taten.Wisch.new() ## das gewickelte Band andrücken
var telefon: Node3D
var helm: Node3D
var _faust := Node3D.new() ## freies Ende seines Bands
var _er := Node3D.new() ## seine Hand beim Wickeln
var _halt := Node3D.new() ## und die andere am Rad
var _er_wickelt := false
var _er_fertig := false
var _menge := AudioStreamPlayer.new()
var _halle := AudioStreamPlayer.new()


## Lenkradband um den rechten Griff: ein Streifen, der sich mit lage 0 bis 1 aufwickelt. Das freie Ende läuft zur Hand
class Band extends Node3D:
	const MITTE := Vector3(0.1455, 0.032, 0.0085)
	const HOCH := 0.100
	const BREIT := 0.030
	const CODE := """shader_type spatial; render_mode cull_disabled;
uniform sampler2D vogel : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D schmutz : filter_linear_mipmap, repeat_enable; uniform float lage = 0.0; uniform vec2 ort; uniform vec2 gross; uniform float links = 0.05;
void fragment() {
	if (UV.x > lage) discard;
	float g = 0.94 + 0.06 * sin(UV2.x * 5200.0) * sin(UV2.y * 5200.0); vec3 c = vec3(0.62, 0.58, 0.48) * g * mix(0.86, 1.0, texture(schmutz, UV2 * 6.0).r); c *= 1.0 - 0.35 * smoothstep(0.045, 0.0, UV.y);
	vec2 q = (UV2 - ort) / gross + 0.5; if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) { c = texture(vogel, vec2(links + 0.42 * q.x, 0.18 + 0.68 * (1.0 - q.y))).rgb * 0.8; }
	ALBEDO = c; ROUGHNESS = 0.9; SPECULAR = 0.2; }"""
	var lage := 0.0: set = _lage
	var ende: Node3D ## Hand am freien Ende, null = angedrückt
	var _m := ShaderMaterial.new()
	var _frei := MeshInstance3D.new()
	var _fm := ImmediateMesh.new()

	func _init(blau: bool) -> void:
		_m.set_shader_parameter("links", 0.53 if blau else 0.05); var p := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var ix := PackedInt32Array(); var z := RUNDEN * 40; var um := 0.132
		for i in z + 1:
			var f := float(i) / z
			for k in 2: var o := punkt_bei(f, k); p.append(o[0]); n.append(o[1]); uv.append(Vector2(f, k)); uv2.append(Vector2(f * RUNDEN * um, k * BREIT))
			if i < z: var a := i * 2; ix.append_array(PackedInt32Array([a, a + 1, a + 2, a + 1, a + 3, a + 2]))
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = p; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_INDEX] = ix; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_m.shader = Shader.new(); _m.shader.code = CODE; _m.set_shader_parameter("vogel", load(Ort.DIR + "t_spatz2.jpg")); _m.set_shader_parameter("schmutz", load(Ort.DIR + "t_schmutz.jpg")); _m.set_shader_parameter("lage", 0.0); _m.set_shader_parameter("gross", Vector2(0.034, 0.025)); _m.set_shader_parameter("ort", Vector2((RUNDEN - 0.27) * um, BREIT * 0.5))
		var m := MeshInstance3D.new(); m.mesh = am; m.material_override = _m; m.layers = 2; add_child(m); _frei.mesh = _fm; _frei.layers = 2; add_child(_frei); var s := StandardMaterial3D.new(); s.albedo_color = Color(0.62, 0.58, 0.48).linear_to_srgb(); s.roughness = 0.9; s.cull_mode = BaseMaterial3D.CULL_DISABLED; _frei.material_override = s

	## Punkt und Normale auf dem Griff, k = unterer oder oberer Rand des Streifens. Winkel 0 = außen, dann nach vorn zum Fahrer
	static func punkt_bei(f: float, k: int) -> Array:
		var w := f * RUNDEN * TAU; var r := Vector2(cos(w), -sin(w)); var dick := 0.0012 + 0.0008 * k; var y := -HOCH * 0.5 + (HOCH - BREIT) * f + BREIT * k; var bauch := 1.0 - 1.6 * pow(y / HOCH, 2.0) * 0.12
		return [MITTE + Vector3(r.x * (0.0212 * bauch + dick), y, r.y * (0.0190 * bauch + dick)), Vector3(r.x, 0.0, r.y).normalized()]

	func _lage(x: float) -> void: lage = clampf(x, 0.0, 1.0); _m.set_shader_parameter("lage", lage)
	func _process(_d: float) -> void:
		_fm.clear_surfaces(); if ende == null or lage >= 1.0: return
		var h := global_transform.affine_inverse() * ende.global_position; var a: Vector3 = punkt_bei(lage, 0)[0]; var b: Vector3 = punkt_bei(lage, 1)[0]; var l := (h - (a + b) * 0.5).length(); _fm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in 9: var t := i / 8.0; var tief := Vector3(0, -0.10 * l * 4.0 * t * (1.0 - t), 0); var n := Vector3(0, 0, 1); _fm.surface_set_normal(n); _fm.surface_add_vertex(a.lerp(h - Vector3(0, BREIT * 0.5, 0), t) + tief); _fm.surface_set_normal(n); _fm.surface_add_vertex(b.lerp(h + Vector3(0, BREIT * 0.5, 0), t) + tief)
		_fm.surface_end()


func baue() -> void:
	ort = Ort.new("box", ctx.quest); add_child(ort); ort.umgebung.background_color = Color(0.010, 0.014, 0.028); var a := ort.punkt("spieler"); sp.stell(Vector3(-0.10, 0, a.z), 0.0, 1.66); sp.grenze = 1.9; sp.gesichtslicht.light_energy = 0.20; sp.nahlicht.visible = false
	elias = mensch("elias", Vector3(0.9, 0, -3.1), 0.25, "stand"); mila = mensch("mila", Vector3(0.55, 0, 2.72), PI, "stand"); elias.look_to = null; mila.look_to = null; mila.look_at_point = Vector3(0.6, 1.6, 3.6)
	Wagen.waehle("f1"); World.car_light = LICHT; for i in 2: autos.append(_auto(ort.punkt("wagen_l" if i == 0 else "wagen_r")))
	for x: Array in [[_menge, "menge", -21.0], [_halle, "werkstatt", -24.0]]: var t: AudioStreamPlayer = x[0]; t.stream = StoryTalk.sound(x[1]); t.bus = "Effekte"; t.volume_db = x[2]; add_child(t); if t.stream is AudioStreamOggVorbis: (t.stream as AudioStreamOggVorbis).loop = true
	_baue_tisch(); _baue_sitz()


## Das Auto aus dem Rennen ohne Fahrer und ohne Lenkrad
func _auto(wo: Vector3) -> Node3D:
	var n: Node3D = load("res://assets/generated/%s.glb" % Wagen.D.modell["quest" if CarSkin.quest else "auto"]).instantiate(); Wagen.ruesten(n); add_child(n); var s := CarSkin.new(n, true, MARIN, ORANGE); n.set_meta("skin", s); n.position = wo
	s.tail.emission_energy_multiplier = 0.0; for k: String in ["arm_l", "arm_r", "helmet", "steer", "paddle_l", "paddle_r"]: var m := n.find_child(k) as Node3D; if m: m.visible = false
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): m.layers = 1
	if CarSkin.quest: for m in s.mats: m.set_shader_parameter("hall", 1.0); m.set_shader_parameter("sunlit", 0.0) # Deckenlicht wie in der Garage
	return n


## Lenkrad mit Schaltwippen als eigenes Teil, Ursprung in der Nabe wie im Auto
func _lenkrad() -> Node3D:
	var n := Node3D.new(); var v := autos[0].find_child("steer") as Node3D
	for k: String in ["steer", "paddle_l", "paddle_r"]:
		var q := autos[0].find_child(k) as MeshInstance3D; if q == null: continue
		var m := MeshInstance3D.new(); m.mesh = q.mesh; m.layers = 2; for i in q.mesh.get_surface_count(): m.set_surface_override_material(i, q.get_surface_override_material(i))
		n.add_child(m); if q != v: m.transform = q.transform if q.get_parent() == v else v.transform.affine_inverse() * q.transform
	return n


func _baue_tisch() -> void:
	var metall := StandardMaterial3D.new(); metall.albedo_color = Color(0.20, 0.21, 0.23); metall.metallic = 0.7; metall.roughness = 0.35; var tisch := ort.punkt("tisch").y
	for p: Vector3 in [STAND, DRUEBEN]:
		var v := 1.0 if p == STAND else -1.0
		for z: Array in [[0.045, 0.018, Vector3(p.x, tisch + 0.009, p.z - 0.11 * v), 0.0], [0.013, p.y - tisch, Vector3(p.x, (p.y + tisch) * 0.5, p.z - 0.11 * v), 0.0], [0.016, 0.09, Vector3(p.x, p.y - 0.01, p.z - 0.075 * v), PI * 0.5]]: var m := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = z[0]; c.bottom_radius = z[0]; c.height = z[1]; m.mesh = c; m.material_override = metall; m.layers = 2; add_child(m); m.position = z[2]; m.rotation.x = z[3]
	add_child(rad_er); rad_er.transform = Transform3D(Basis(Vector3.RIGHT, -0.18), STAND); rad_er.add_child(_lenkrad()); band = Band.new(false); rad_er.add_child(band)
	rad = ding("lenkrad", _lenkrad(), Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.18), DRUEBEN), [_griff(1.0), _griff(-1.0)], "Lenkrad nehmen"); rad.weite = 0.24; rad.vor = Vector3(0.14, -0.20, -0.42); band_er = Band.new(true); rad.add_child(band_er)
	wickel.grad = 360.0 * RUNDEN; wickel.arm = 0.085; wickel.gerade = true; wickel.weite = 0.20; wickel.klick = 90.0; wickel.klang = "wischen"; stell_auf(wickel, "band", rad_er.global_transform * Transform3D(Basis.IDENTITY, Band.MITTE), "Band herumwickeln")
	fest.flaeche = Vector2(0.05, 0.10); fest.breite = 0.028; fest.weite = 0.16; fest.genug = 0.9; stell_auf(fest, "fest", rad_er.global_transform * Transform3D(Basis.IDENTITY, Band.MITTE + Vector3(0, 0, 0.022)), "Band andrücken")
	brief = ding("brief", _blatt(), Transform3D(Basis(Vector3.UP, 0.25), Vector3(0.20, tisch + 0.004, 0.72)), [Transform3D(Basis.looking_at(Vector3(-0.3, 0.0, -1), Vector3.UP), Vector3(0.07, 0.004, 0.05))], "Noras Post nehmen"); brief.nur_nehmen = true; brief.vor = Vector3(0.10, -0.10, -0.42)


func _griff(q: float) -> Transform3D: return Transform3D(Basis(Vector3(0, q, 0), Vector3(0, 0, 1), Vector3(q, 0, 0)), Vector3(0.145 * q, 0.0, 0.0))


## Noras Bild: zwei Spatzen, diesmal gleich groß
func _blatt() -> Node3D:
	var n := Node3D.new(); var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.21, 0.131); m.mesh = q; m.layers = 2; var s := StandardMaterial3D.new(); s.albedo_texture = load(Ort.DIR + "t_spatz2.jpg"); s.roughness = 0.9; s.cull_mode = BaseMaterial3D.CULL_DISABLED; m.material_override = s; m.rotation.x = -PI * 0.5; n.add_child(m); return n


func _baue_sitz() -> void:
	var v := autos[0].find_child("steer") as Node3D; nabe = platz("nabe", v.global_transform.orthonormalized(), ["lenkrad"], 0.26); nabe.selbst = true; nabe.klang = "metall"; nabe.hinweis = "aufstecken"
	klopf.klang = "klopfer"; klopf.zahl = 2; klopf.weite = 0.20; stell_auf(klopf, "klopf", Transform3D(Basis.IDENTITY, Vector3(0, 3, 0)), "auf seinen Helm klopfen")
	telefon = MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.072, 0.150, 0.009); (telefon as MeshInstance3D).mesh = b; var s := StandardMaterial3D.new(); s.albedo_color = Color(0.015, 0.015, 0.02); s.roughness = 0.15; (telefon as MeshInstance3D).material_override = s; var p := elias.palm(1).get_node("ort") as Node3D; p.add_child(telefon); telefon.rotation = Vector3(PI * 0.5, 0, 0)
	helm = Ort.teil("helm_elias"); var kopf := BoneAttachment3D.new(); elias.skel.add_child(kopf); kopf.bone_idx = elias._bones["head"]; kopf.add_child(helm); var e: Vector3 = (elias._o("eye.L") + elias._o("eye.R")) * 0.5; helm.transform = (elias._rest["head"] as Transform3D).affine_inverse() * Transform3D(Basis.IDENTITY, e + Vector3(0, -0.112, 0.085)); helm.visible = false
	add_child(_faust); add_child(_er); rad.add_child(_halt); _halt.transform = Transform3D(Basis.looking_at(Vector3(0.5, 0.1, 1), Vector3(-1, 0, 0)), Vector3(-0.15, 0.0, -0.05))


func _process(delta: float) -> void:
	super(delta); if band == null: return
	if wickel.getan: band.lage = 1.0
	else: band.lage = wickel.winkel / wickel.grad; band.ende = _faust
	_faust.global_position = wickel.griff(wickel.hand).origin
	if _er_wickelt: # Elias hält Schritt mit dem Spieler, damit beide zusammen fertig werden
		band_er.lage = move_toward(band_er.lage, maxf(wickel.wert * 0.7 + (0.3 if _er_fertig else 0.0), 0.04), delta * 0.16); var w := band_er.lage * RUNDEN * TAU; _er.global_position = rad.global_transform * (Band.MITTE + Vector3(cos(w) * 0.075, 0.03 - 0.06 * (1.0 - band_er.lage), -sin(w) * 0.06))
	if klopf.aktiv: klopf.global_position = elias.eyes() + Vector3(0, 0.09, 0)


# ------------------------------------------------------------ Ablauf
func spiel() -> void: _menge.play(); _halle.play(); await _post(); await _wickeln(); await _einsteigen(); await _klopfer(); await dunkel(2.5); ergebnis.merge({"band": true})


## Elias steht mit dem Rücken zu dir am Tor und spricht leise ins Telefon
func _post() -> void:
	var ohr := Node3D.new(); add_child(ohr); ohr.global_transform = elias.global_transform * Transform3D(Basis.looking_at(Vector3(-0.1, 1, 0.1), Vector3(1, 0, 0)), Vector3(0.13, 1.56, -0.06)); elias.reach(1, ohr, 0.6); elias.look_at_point = Vector3(0.5, 0.6, -8.0); _schau = elias.global_position + Vector3(0, 1.3, 0)
	await warte(1.2); hell(2.5); await warte(2.2); await sag("zw_1", elias); await warte(0.8); elias.reach(1, null, 0.5); await elias.turn(PI + 0.35); telefon.visible = false; elias.look_to = sp.kopf; await sag("zw_2", elias); await warte(1.0); talk.say("zw_3", elias)
	await elias.walk(Vector3(1.15, 0, -0.5)); await elias.walk(Vector3(0.24, 0, -0.10), PI); _schau = brief.global_position; await beim([brief], [["zw_4", elias]], [], "Mach Noras Post auf"); elias.look_to = brief; await sag("zw_5", elias); elias.smile(0.4); await warte(1.6)


func _wickeln() -> void:
	brief.aktiv = false; elias.mood = {}; elias.look_to = null; elias.look_at_point = DRUEBEN; elias.reach(0, _er, 0.9); elias.reach(1, _halt, 0.8); _er_wickelt = true; _schau = STAND
	await beim([wickel], [["zw_6", elias], ["zw_7", elias]], [["zw_10", elias]], "Wickel das Band um sein Lenkrad")
	_er_fertig = true; await beim([fest], [["zw_8a" if ctx.memory.call("geheimnis", false) else "zw_8b", elias], ["zw_9", elias], ["zw_17", elias]], [], "Streich das Band fest")
	await bis(func() -> bool: return band_er.lage >= 0.999, 6.0); _er_wickelt = false; elias.reach(0, null, 0.4); elias.look_to = sp.kopf; elias.look_at_point = Vector3.INF; await warte(0.8); await sag("zw_11", elias); await warte(1.2); mila.turn(0.0); mila.look_to = elias; await sag("zw_12", mila); await warte(0.6)


## Im Auto. Elias hockt daneben, das Rad mit seinem Band liegt in seinen Händen
func _einsteigen() -> void:
	await dunkel(0.8); var wo := autos[0].position; var a := Wagen.auge(); sp.stell(wo + Vector3(a.x, 0, a.z), 0.0, a.y); sp.grenze = 1.9; rad_er.visible = false; elias.reach(1, null, 0.4); elias.look_to = null
	elias.global_position = wo + Vector3(1.02, 0, -0.30); elias.rotation.y = PI * 0.5; elias.snap("hocke"); helm.visible = true; rad.global_transform = Transform3D(Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, -0.5), wo + Vector3(0.42, 0.84, -0.40)); rad.heim = rad.global_transform; elias.reach(1, _halt, 0.8); elias.look_to = sp.kopf; _schau = rad.global_position
	Tat.ton(nabe, "gurt", -10.0, 0.8); await warte(0.6); await hell(1.4); await warte(0.6); rad.gegriffen.connect(func() -> void: elias.reach(1, null, 0.4), CONNECT_ONE_SHOT); nabe.aktiv = true
	await beim([rad], [["zw_13", elias]], [], "Steck dein Lenkrad auf"); nabe.aktiv = false; rad.aktiv = false; await warte(1.0); await sag("zw_14", elias); await warte(1.2)


## Zwei auf seinen Helm, zwei auf deinen
func _klopfer() -> void:
	klopf.global_position = elias.eyes(); _schau = elias.eyes(); elias.take("gebeugt", 2.5); await warte(0.7); _schau = elias.eyes(); await beim([klopf], [["zw_15", elias]], [], "Klopf zweimal auf seinen Helm"); await warte(0.7)
	var z := Node3D.new(); add_child(z); var k := sp.kopf.global_position; z.global_transform = Transform3D(Basis.looking_at(Vector3(-1, -0.1, 0), Vector3.UP), k + Vector3(0.34, 0.10, -0.12)); elias.reach(0, z, 0.95); await warte(0.6)
	for i in 2: var t := create_tween(); t.tween_property(z, "global_position", k + Vector3(0.20, 0.09, -0.08), 0.09); await t.finished; Tat.ton(z, "klopfer", 4.0, 0.7); sp.schuettel(0.5); for h: Hand in Hand.alle: h.ruck(0.5, 0.05); t = create_tween(); t.tween_property(z, "global_position", k + Vector3(0.34, 0.10, -0.12), 0.16); await t.finished; await warte(0.18)
	elias.reach(0, null, 0.4); await warte(0.9); await sag("zw_16", elias); await warte(0.5); elias.take("stand", 2.5); await warte(0.9); elias.look_to = null; _schau = autos[1].position + Vector3(0, 1.0, 0); await elias.walk(autos[1].position + Vector3(-1.0, 0, 0.1)); await warte(1.0)
