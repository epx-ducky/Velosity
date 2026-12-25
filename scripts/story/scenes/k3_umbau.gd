extends Szene
## Nachts am Auto. Spatz und Elias bauen den Kühler ein, entlüften die Bremse und putzen das Lenkrad. Danach klopfen zum ersten Mal beide.

const RATSCHE := Vector3(0.42, 0.04, -2.12) ## liegt beim Schrauben vor dem Rahmen am Boden
var elias: Mensch
var kuehler: Taten.Ding
var ratsche: Taten.Ding
var lappen: Taten.Ding
var drehs: Array[Taten.Dreh] = []
var plaetze: Array[Taten.Platz] = []
var auf := Taten.Dreh.new()
var zu := Taten.Dreh.new()
var klopf := Taten.Klopf.new()
var dach := Taten.Klopf.new()
var schnur := Taten.Zug.new()
var wisch := Taten.Wisch.new()
var lampe: Node3D
var kurve := Curve3D.new()
var blasen: Array[MeshInstance3D] = []
var laeuft := 0.0 ## Öl im Schlauch
var luft := 0 ## so oft zu spät zugedreht
var _raumton := AudioStreamPlayer.new()
var _blase_t := 0.0
var _werkzeugplatz: Taten.Platz


func baue() -> void:
	ort = Ort.new("werkstatt", ctx.quest); add_child(ort); sp.stell(Vector3(0.55, 0, -3.05), PI); sp.raum = [Rect2(-0.7, -3.7, 1.6, 1.25)]
	elias = mensch("elias", Vector3(-1.12, 0, -0.62), -PI * 0.5, "gebeugt"); _schau = Vector3(0, 0.8, -1.4)
	var sch := Ort.teil("platzschild"); add_child(sch); sch.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.75, 2.25, 4.17))
	_raumton.stream = StoryTalk.sound("werkstatt"); if _raumton.stream: (_raumton.stream as AudioStreamOggVorbis).loop = true
	_raumton.bus = "Effekte"; _raumton.volume_db = -20.0; add_child(_raumton); _baue_kuehler(); _baue_bremse(); _baue_lenkrad(); _baue_schluss()


func _baue_kuehler() -> void:
	var g := func(x: float) -> Transform3D: var s := signf(x); return Transform3D(Basis(Vector3(0, s, 0), Vector3(s, 0, 0), Vector3(0, 0, -1)), Vector3(x, 0, 0))
	var liegt := Transform3D(Basis(Vector3.UP, 0.12) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(1.35, 0.648, -2.85)); kuehler = ding("kuehler", Ort.teil("kuehler"), liegt, [g.call(-0.34), g.call(0.34)]); kuehler.vor = Vector3(0.36, -0.36, -0.62); kuehler.weite = 0.24
	plaetze.append(platz("am_auto", Transform3D(Basis.IDENTITY, ort.punkt("kuehler")), ["kuehler"], 0.30)); plaetze[0].klang = "metall"; plaetze[0].fern = 2.3; kuehler.fern = 2.0; plaetze[0].hinweis = "einsetzen"
	_ratsche_bau(Transform3D(Basis(Vector3.UP, 0.7), Vector3(1.12, 0.665, -2.98)))
	for i in 4:
		var p := ort.punkt("schraube%d" % i); var d := Taten.Dreh.new(); d.ratsche = true; d.quer = true; d.arm = 0.19; d.grad = -420.0; d.klick = 24.0; d.hub = -0.018; d.selbst = true; d.griffwinkel = [205.0, -25.0, 25.0, 155.0][i]
		var s := Ort.teil("schraube"); s.position = Vector3(0, -0.036, 0); d.add_child(s); d.teil = s; var w := Node3D.new(); var r := Ort.teil("ratsche"); r.rotation.y = PI * 0.5; w.add_child(r); d.add_child(w); d.werkzeug = w; w.visible = false
		stell_auf(d, "schraube%d" % i, lage(p - Vector3(0, 0, 0.055), Vector3.FORWARD, Vector3.DOWN), "Ratsche hin und her ziehen"); drehs.append(d); s.visible = false
		var z := platz("ansatz%d" % i, d.global_transform, ["ratsche"], 0.20); z.klang = "metall"; z.hinweis = "Ratsche ansetzen"; plaetze.append(z); z.belegt.connect(_angesetzt.bind(i)); d.fertig.connect(_fest.bind(i))


func _ratsche_bau(wo: Transform3D) -> void: ratsche = ding("ratsche", Ort.teil("ratsche"), wo, [Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(0, 0, 0.20))]); ratsche.weite = 0.2


## Die Ratsche sitzt auf der Schraube: Ab jetzt wird gedreht statt getragen
func _angesetzt(_d: Taten.Ding, i: int) -> void:
	ratsche.aktiv = false; ratsche.visible = false; drehs[i].werkzeug.visible = true; drehs[i].aktiv = true; for p in plaetze.slice(1): p.aktiv = false
	if not sp.vr or sp.auto: return
	var a := sp.haende[0]; var b := sp.haende[1]; var h := a if a.ort().distance_to(drehs[i].griff(a).origin) < b.ort().distance_to(drehs[i].griff(b).origin) else b
	if sp._war[h.seite]: h.nimm.call_deferred(drehs[i]) # wer noch zugreift, dreht gleich weiter


func _fest(i: int) -> void:
	var d := drehs[i]; Tat.ton(d, "knopf", -2.0, 0.7); d.aktiv = false; d.werkzeug.visible = false; ratsche.global_transform = d.werkzeug.global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO); ratsche.visible = true; ratsche.neu(); if ratsche.platz: ratsche.platz.ding = null; ratsche.platz = null
	if drehs.all(func(x: Taten.Dreh) -> bool: return x.getan): var t := create_tween(); t.tween_property(ratsche, "global_transform", Transform3D(Basis(Vector3.UP, 0.7), RATSCHE), 0.5); return
	ratsche.heim = ratsche.global_transform; ratsche.aktiv = true; for k in 4: plaetze[k + 1].aktiv = not drehs[k].getan


func _baue_bremse() -> void:
	var p := Vector3(-0.932, 0.655, -1.22); var l := lage(p, Vector3(-0.86, 0.5, 0), Vector3(0.0, 0.2, 1)); var n := Ort.teil("nippel"); add_child(n); n.global_transform = l
	var w := Ort.teil("ringschluessel"); w.position.y = 0.008; var dreher := Node3D.new(); add_child(dreher); dreher.global_transform = l; dreher.add_child(w); dreher.name = "Schlüssel"; dreher.set_meta("w", 0.0); auf.teil = null
	for d: Taten.Dreh in [auf, zu]: d.arm = 0.155; d.quer = true; d.selbst = true; d.ende = false; d.klick = 14.0; d.klang = ""; d.weite = 0.2
	stell_auf(auf, "auf", l, "Schlüssel aufdrehen"); stell_auf(zu, "zu", l, "Schlüssel zudrehen"); auf.griffwinkel = -70.0; auf.werkzeug = dreher; dreher.reparent(auf); dreher.transform = Transform3D.IDENTITY
	lampe = Ort.teil("handlampe"); add_child(lampe); lampe.global_transform = Transform3D(Basis.IDENTITY, Vector3(-1.42, 0.027, -1.72)).looking_at(p + Vector3(0, -0.12, 0), Vector3.UP); var s := SpotLight3D.new(); s.spot_range = 3.2; s.spot_angle = 34.0; s.spot_angle_attenuation = 0.7; s.light_energy = 0.9; s.light_color = Color(1, 0.90, 0.74); s.position.z = -0.075; s.shadow_enabled = not ctx.quest; lampe.add_child(s); lampe.visible = false
	var f := Ort.teil("flasche"); add_child(f); f.global_position = Vector3(-1.16, 0, -1.02); f.name = "Flasche"
	kurve.add_point(l * Vector3(0, 0.034, 0), Vector3.ZERO, l.basis.y * 0.10); kurve.add_point(Vector3(-1.17, 0.42, -1.10), Vector3(0.0, 0.14, -0.03), Vector3(0, -0.12, 0.02)); kurve.add_point(Vector3(-1.16, 0.045, -1.02), Vector3(0, 0.10, 0))
	var g := StandardMaterial3D.new(); g.albedo_color = Color(0.86, 0.72, 0.42, 0.55); g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; g.roughness = 0.15; schlauch(kurve, 0.0042, g)
	var b := StandardMaterial3D.new(); b.albedo_color = Color(1, 0.97, 0.88); b.roughness = 0.1; b.emission_enabled = true; b.emission = Color(0.35, 0.32, 0.26); var k := SphereMesh.new(); k.radius = 0.0040; k.height = 0.010; k.radial_segments = 8; k.rings = 4
	for i in 14: var m := MeshInstance3D.new(); m.mesh = k; m.material_override = b; m.visible = false; m.set_meta("s", randf()); add_child(m); blasen.append(m)
	klopf.zahl = 3; klopf.klang = "metall"; stell_auf(klopf, "sattel", Transform3D(Basis.IDENTITY, Vector3(-0.935, 0.60, -1.13)), "auf den Sattel klopfen")


func _baue_lenkrad() -> void:
	var l := Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -0.95), Vector3(-3.96, 1.06, -0.55)); var r := Ort.teil("lenkrad"); add_child(r); r.global_transform = l; var band := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.112, 0.070); band.mesh = q; var m := StandardMaterial3D.new(); m.albedo_texture = load(Ort.DIR + "t_spatz.jpg"); m.roughness = 0.8; band.material_override = m; add_child(band); band.global_transform = l * Transform3D(Basis.IDENTITY, Vector3(0, 0.012, 0.0118))
	wisch.flaeche = Vector2(0.118, 0.080); wisch.breite = 0.044; wisch.mit = "lappen"; wisch.genug = 0.86; wisch.weite = 0.15; stell_auf(wisch, "band", l * Transform3D(Basis.IDENTITY, Vector3(0, 0.012, 0.0130)), "wischen")
	var d := MeshInstance3D.new(); var q2 := QuadMesh.new(); q2.size = wisch.flaeche; d.mesh = q2; var s := Shader.new(); s.code = """shader_type spatial; uniform sampler2D maske : filter_linear; uniform sampler2D schmutz : filter_linear_mipmap;
void fragment() { float r = texture(schmutz, UV).r; float a = texture(maske, UV).r; ALBEDO = mix(vec3(0.020, 0.015, 0.011), vec3(0.075, 0.052, 0.034), smoothstep(0.80, 0.98, r)); ROUGHNESS = mix(0.25, 0.85, r); ALPHA = smoothstep(0.05, 0.55, a - (1.0 - r) * 0.25) * 0.97; }"""
	var sm := ShaderMaterial.new(); sm.shader = s; sm.set_shader_parameter("maske", wisch.maske()); sm.set_shader_parameter("schmutz", load(Ort.DIR + "t_schmutz.jpg")); d.material_override = sm; wisch.add_child(d)
	lappen = ding("lappen", Ort.teil("lappen"), Transform3D(Basis(Vector3.UP, 0.4), Vector3(-3.94, 0.935, -0.86)), [Transform3D(Basis.IDENTITY, Vector3(0, 0.035, 0))]); lappen.vor = Vector3(0.14, -0.17, -0.44)


func _baue_schluss() -> void:
	dach.zahl = 2; dach.weite = 0.15; stell_auf(dach, "dach", Transform3D(Basis.IDENTITY, Vector3(-0.44, 1.465, 0.10)), "aufs Dach klopfen")
	var z := Ort.teil("schnur"); schnur.teil = z; schnur.add_child(z); schnur.richtung = Vector3.DOWN; schnur.weg = 0.11; schnur.zurueck = 0.5; schnur.weite = 0.18; schnur.griffpunkt = Transform3D(Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)), Vector3.ZERO); stell_auf(schnur, "schnur", Transform3D(Basis.IDENTITY, Vector3(-0.95, 1.64, -0.50)), "ziehen")


# ------------------------------------------------------------ Ablauf
func spiel() -> void:
	_raumton.play(); hell(2.5); await warte(1.0); await _kuehler_teil(); await _bremse_teil(); await _lenkrad_teil(); await _schluss_teil()
	ergebnis.merge({"bremse_luft": luft, "umbau": true})


func _kuehler_teil() -> void:
	plaetze[0].aktiv = true; plaetze[0].selbst = true; kuehler.gegriffen.connect(func() -> void: elias.take("stand"), CONNECT_ONE_SHOT)
	await beim([kuehler], [["um_1", elias], ["um_2", elias], ["um_3", elias]], [["um_11", elias]], "Setz den Kühler vorn ins Auto"); plaetze[0].aktiv = false
	for d in drehs: d.teil.visible = true
	sag("um_4", elias); await dunkel(0.5); sp.raum = []; sp.stell(Vector3(0.02, 0, -2.44), PI, 1.10); ratsche.global_position = RATSCHE; ratsche.heim = ratsche.global_transform; hell(0.7)
	ratsche.aktiv = true; ratsche.selbst = true; for i in 4: plaetze[i + 1].aktiv = true
	elias.take("gebeugt")
	await beim(drehs, [["um_5", elias], ["um_6", elias], func() -> void: elias.smile(0.8), ["um_7", elias], ["um_8", elias], func() -> void: elias.mood = {}, ["um_9", elias], ["um_10", elias]], [["um_11", elias], ["um_12", elias]], "Zieh die vier Schrauben an"); ratsche.aktiv = false


func _bremse_teil() -> void:
	sag("um_13", elias); await warte(1.2); await dunkel(0.7); sp.raum = []; sp.stell(Vector3(-1.62, 0, -1.38), -PI * 0.5 - 0.08, 1.02); lampe.visible = true; elias.global_position = Vector3(-0.27, 0.41, 0.22); elias.rotation.y = 0.0; elias.snap("rennsitz"); (elias.get_node("Fleck") as Node3D).visible = false; _schau = Vector3(-0.92, 0.6, -1.2); await hell(0.8); await sag("um_14", elias)
	await _runde("um_15", "um_16"); await _dabei([["um_17", elias], ["um_20", elias]]); await _runde("um_18", "um_19"); await _dabei([["um_21", elias], ["um_22", elias]]); await _runde("um_23", "um_24"); elias.smile(); ui.goal(""); await sag("um_25", elias); elias.mood = {}


## Reden, während der Spieler den Sattel klopft, damit die Blasen steigen
func _dabei(s: Array) -> void: klopf.neu(); await beim([klopf], s, [], "Klopf die Luft aus dem Sattel")


## Einmal entlüften: auf, laufen lassen, rechtzeitig zu. Wer zu langsam ist, zieht Luft und macht es noch mal.
func _runde(halt: String, schluss: String) -> void:
	for versuch in 3:
		ui.goal("Halt: aufdrehen. Zu: zudrehen."); for i in 3: Tat.ton(auf, "pedal", -8.0, 1.1); await warte(0.5)
		sag(halt, elias); _halter(auf, 62.0, auf.griffwinkel); if not await bis(func() -> bool: return auf.getan, 9.0): sag("um_28", elias); await bis(func() -> bool: return auf.getan)
		laeuft = 1.0; Tat.ton(auf, "pedal", -2.0, 0.6); await warte(1.7); talk.cut(schluss); _halter(zu, -62.0, auf.griffwinkel); var gut := await bis(func() -> bool: return zu.getan, 3.6)
		if not gut: luft += 1; sag("um_26" if luft % 2 else "um_27", elias); laeuft = 1.6; await bis(func() -> bool: return zu.getan)
		laeuft = 0.0; auf.griffwinkel = zu.griffwinkel; auf.aktiv = false; zu.aktiv = false; Tat.ton(zu, "metall", -10.0, 0.8); if gut: return
		await bis(talk.quiet, 6.0)


## Schlüssel in die andere Richtung, ohne dass die Hand loslassen muss
func _halter(d: Taten.Dreh, grad: float, bei: float) -> void:
	var alt := zu if d == auf else auf; var h := alt.hand; d.fang_an(grad, bei); if alt.werkzeug: var w := alt.werkzeug; alt.werkzeug = null; w.reparent(d); w.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(bei)), Vector3.ZERO); d.werkzeug = w
	if h: h.lass()
	alt.aktiv = false; d.aktiv = true; if h and not sp.auto: h.nimm(d)


func _lenkrad_teil() -> void:
	await dunkel(0.7); lampe.visible = false; sp.stell(Vector3(-3.56, 0, -0.58), PI * 0.5, 1.62); elias.global_position = Vector3(-3.50, 0, 0.22); elias.rotation.y = PI * 0.5 - 0.7; elias.snap("stand"); (elias.get_node("Fleck") as Node3D).visible = true; _schau = wisch.global_position; await hell(0.8)
	lappen.selbst = true; lappen.aktiv = true; var liest := func() -> void: elias.look_to = wisch
	await beim([wisch], [["um_29", elias], ["um_30", elias], liest, func() -> void: elias.mood = {"staunen": 0.5}, ["um_31", elias], ["um_32", elias]], [["um_11", elias]], "Mach das Lenkrad sauber"); lappen.aktiv = false # Hand weg, sonst sieht man die Vögel nicht
	elias.mood = {"trauer": 0.35, "lachen": 0.3}
	await sag("um_33", elias); elias.smile(0.6); await sag("um_34", elias); elias.look_to = sp.kopf; await sag("um_35", elias); var g := await talk.gesture(6.0)
	await sag("um_36" if g > 0 else "um_37" if g < 0 else "um_38", elias); ergebnis["geheimnis_mila"] = g


func _schluss_teil() -> void:
	await dunkel(0.7); sp.stell(Vector3(-1.18, 0, 0.12), -PI * 0.5, 1.66); elias.global_position = Vector3(1.05, 0, 0.16); elias.rotation.y = PI * 0.5; elias.snap("stand"); elias.look_to = sp.kopf; elias.mood = {}; _schau = dach.global_position; await hell(0.8)
	await sag("um_39", elias); await beim([dach], [["um_40", elias]], [["um_41", elias]], "Klopf zweimal aufs Dach"); await warte(0.5); await _elias_klopft(); await sag("um_42", elias); elias.look_to = null; elias.walk(Vector3(1.3, 0, -3.3), 0.0)
	await beim([schnur], [["um_43", elias]], [["um_12", elias]], "Zieh an der Schnur"); Tat.ton(schnur, "knopf", 2.0); ort.licht(0.11, 0.0); sp.gesichtslicht.visible = false; sp.nahlicht.visible = false; talk.music("lied"); await warte(5.0); talk.music(""); await dunkel(2.0)


func _elias_klopft() -> void:
	var z := Node3D.new(); add_child(z); var oben := Vector3(0.44, 1.59, 0.14); z.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -0.35), oben); elias.reach(1, z, 0.95); await warte(0.7)
	for i in 2: var t := create_tween(); t.tween_property(z, "global_position", oben + Vector3(0, -0.075, 0), 0.10); t.tween_callback(func() -> void: Tat.ton(dach, "klopfer", 0.0)); t.tween_property(z, "global_position", oben, 0.16); await t.finished
	await warte(0.4); elias.reach(1, null, 0.2)


func _process(delta: float) -> void:
	super(delta); _blase_t += delta * (0.30 if laeuft > 0.0 else 0.0); var l := kurve.get_baked_length()
	for i in blasen.size(): var f := fmod(float(blasen[i].get_meta("s")) + _blase_t * 1.3, 1.0); blasen[i].visible = laeuft > 0.0 and i < 9 * laeuft; blasen[i].global_position = kurve.sample_baked(f * l)
