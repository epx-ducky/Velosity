extends Szene
## Fahrerzimmer nach dem Überschlag. Elias klopft an die Wand, seine Hände zittern, und nur du merkst es. Dann fragt Mila dich.

const DRECK := """shader_type spatial; uniform sampler2D maske : filter_linear; uniform sampler2D schmutz : filter_linear_mipmap;
void fragment() { float r = texture(schmutz, UV * vec2(2.2, 0.6)).r; float f = texture(schmutz, UV * vec2(5.0, 1.4) + 0.3).r; float a = texture(maske, UV).r; ALBEDO = mix(vec3(0.10, 0.075, 0.05), vec3(0.25, 0.20, 0.15), f); ROUGHNESS = 0.9; ALPHA = smoothstep(0.1, 0.6, a) * clamp(0.35 + 1.6 * (r - 0.62) + step(0.93, f) * 0.6, 0.0, 0.95); }"""
const ANFANG := 6.2 ## Stelle im Lied, an der er hängen bleibt, s
var elias: Mensch
var mila: Mensch
var visier := Taten.Wisch.new()
var lappen: Taten.Ding
var wand := Taten.Klopf.new()
var tuer := Node3D.new()
var band := Taten.Zug.new()
var arm := Node3D.new() ## hier hält er dir die Hand hin
var flasche: Taten.Ding
var deckel := Taten.Dreh.new()
var seine := Taten.Platz.new()
var tisch: Taten.Platz
var ja := Taten.Knopf.new()
var nein := Taten.Knopf.new()
var brett := Node3D.new()
const MUEDE := {"trauer": 0.16} ## Mund zu, die Augen erledigt
var helm_e: Node3D
var lied := AudioStreamPlayer3D.new()
var wind: AudioStreamPlayer3D
var _t := 0.0
var _arm := Transform3D.IDENTITY
var _bricht := true


func baue() -> void:
	ort = Ort.new("zimmer", ctx.quest); add_child(ort); var a := ort.punkt("spieler"); sp.stell(Vector3(a.x, 0, a.z), -0.25, a.y); sp.grenze = 1.9; ort.umgebung.ambient_light_color = Color(0.60, 0.53, 0.47); sp.gesichtslicht.light_energy = 0.75 if ctx.quest else 0.42; sp.nahlicht.visible = false
	elias = mensch("elias", Vector3(0.68, 0, -2.45), PI, "stand"); elias.visible = false; mila = mensch("mila", Vector3(0.68, 0, -2.5), PI, "stand"); mila.visible = false; _schau = ort.punkt("helm") + Vector3(0, 0.1, 0)
	lied.stream = StoryTalk.sound("lied"); lied.bus = "Stimmen"; lied.unit_size = 2.0; lied.volume_db = -13.0; lied.attenuation_filter_cutoff_hz = 900.0; lied.attenuation_filter_db = -26.0; add_child(lied); lied.position = ort.punkt("wand") + Vector3(-0.9, 0, 0)
	wind = AudioStreamPlayer3D.new(); wind.stream = StoryTalk.sound("wald"); if wind.stream: (wind.stream as AudioStreamOggVorbis).loop = true
	wind.volume_db = -26.0; wind.bus = "Effekte"; add_child(wind); wind.position = Vector3(-0.7, 1.5, -2.0); _baue_tisch(); _baue_tuer(); _baue_elias(); _baue_mila()


func _baue_tisch() -> void:
	var h := ort.punkt("helm"); var n := Ort.teil("helm"); add_child(n); n.global_transform = Transform3D(Basis(Vector3.UP, PI - 0.25), h)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES) # gewölbte Schicht auf dem Visier
	for j in 9:
		for i in 25: var w := lerpf(-1.15, 1.15, i / 24.0); var y := lerpf(0.100, 0.176, j / 8.0); var r := sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, y - 0.098) / 0.152, 2.0))); st.set_uv(Vector2(i / 24.0, 1.0 - j / 8.0)); st.set_normal(Vector3(sin(w), 0.1, cos(w)).normalized()); st.add_vertex(Vector3(0.1285 * r * sin(w), y, 0.1555 * r * cos(w) - 0.008))
	for j in 8: for i in 24: var q := j * 25 + i; for x: int in [q, q + 25, q + 1, q + 1, q + 25, q + 26]: st.add_index(x)
	var m := MeshInstance3D.new(); m.mesh = st.commit(); m.layers = 2; var s := ShaderMaterial.new(); s.shader = Shader.new(); s.shader.code = DRECK; s.set_shader_parameter("maske", visier.maske()); s.set_shader_parameter("schmutz", load(Ort.DIR + "t_schmutz.jpg")); m.material_override = s; add_child(m); m.global_transform = Transform3D(Basis(Vector3.UP, 0.25 * -1.0) * Basis(Vector3.UP, 0.0), h)
	n.rotation.y = PI - 0.25; visier.flaeche = Vector2(0.24, 0.085); visier.breite = 0.055; visier.mit = "lappen"; visier.weite = 0.2; visier.genug = 0.8; stell_auf(visier, "visier", Transform3D(Basis(Vector3.UP, -0.25), h) * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.138, 0.150)), "Visier putzen")
	lappen = ding("lappen", Ort.teil("lappen"), Transform3D(Basis(Vector3.UP, 0.4), ort.punkt("lappen") + Vector3(0.0, 0.0, 0.10)), [Transform3D(Basis.IDENTITY, Vector3(0, 0.035, 0))], "Lappen nehmen"); lappen.vor = Vector3(0.14, -0.17, -0.44)
	wand.zahl = 2; wand.klang = "klopfer"; wand.weite = 0.17; stell_auf(wand, "wand", Transform3D(Basis(Vector3.BACK, -PI * 0.5), ort.punkt("wand") + Vector3(0.01, 0, 0)), "an die Wand klopfen")
	var b := MeshInstance3D.new(); var q2 := QuadMesh.new(); q2.size = Vector2(0.30, 0.1875); b.mesh = q2; var bm := StandardMaterial3D.new(); bm.albedo_texture = load(Ort.DIR + "t_spatz.jpg"); bm.roughness = 0.9; b.material_override = bm; b.layers = 2; add_child(b); b.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, 0.05), ort.punkt("bild")) # Noras Bild


func _baue_tuer() -> void: add_child(tuer); tuer.global_position = ort.punkt("tuer"); tuer.add_child(Ort.teil("tuer"))


func _baue_elias() -> void:
	helm_e = Ort.teil("helm_elias"); var p := elias.palm(0).get_node("ort") as Node3D; p.add_child(helm_e); helm_e.transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)), Vector3(-0.02, -0.16, -0.02))
	add_child(arm); _arm = Transform3D(Basis.looking_at(Vector3(-0.9, -0.05, 0.42), Vector3(0.1, 1, 0)), Vector3(-0.12, 0.93, -0.16)); arm.global_transform = _arm
	var n := Ort.teil("armband"); n.rotation.x = PI * 0.5; band.teil = Node3D.new(); band.add_child(band.teil); band.teil.add_child(n); band.richtung = Vector3(0, 0, -1); band.weg = 0.16; band.weite = 0.16; band.zurueck = 0.35; band.schwer = 0.35; band.klang = "wischen"; band.name = "armband"; band.hinweis = "Band abziehen"; band.griffpunkt = Transform3D(Basis(Vector3.UP, 0.9) * Basis(Vector3.RIGHT, -0.25), Vector3(-0.03, 0.045, 0.02)); arm.add_child(band); band.visible = false
	flasche = ding("flasche", Ort.teil("wasser"), Transform3D(Basis.IDENTITY, ort.punkt("flasche")), [Transform3D(Basis.IDENTITY.rotated(Vector3.BACK, -PI * 0.5), Vector3(0.0, 0.12, 0.0))], "Wasser nehmen"); flasche.vor = Vector3(0.12, -0.20, -0.44)
	var d := Ort.teil("deckel"); deckel.teil = d; deckel.add_child(d); deckel.grad = 540.0; deckel.gerade = true; deckel.arm = 0.03; deckel.weite = 0.12; deckel.klang = ""; deckel.name = "deckel"; deckel.hinweis = "Deckel drehen"; flasche.add_child(deckel); deckel.position = Vector3(0, 0.192, 0)
	seine = platz("seine", Transform3D(Basis.IDENTITY, Vector3(-0.02, 0.83, -0.28)), ["flasche"], 0.28); seine.hinweis = "geben"; seine.selbst = true; seine.klang = "ablegen"; tisch = platz("tisch", Transform3D(Basis.IDENTITY, ort.punkt("flasche") + Vector3(0.0, 0.0, 0.03)), ["flasche"], 0.22); tisch.selbst = true; tisch.hinweis = "abstellen"


func _baue_mila() -> void:
	brett.add_child(Ort.teil("klemmbrett")); var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.21, 0.27); m.mesh = q; var s := StandardMaterial3D.new(); s.albedo_texture = load(Ort.DIR + "t_fahrtauglich.jpg"); s.roughness = 0.8; m.material_override = s; m.layers = 2; brett.add_child(m); m.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.0045, 0.012)); add_child(brett); brett.visible = false
	for z: Array in [[ja, -0.048, "ja", "Ja"], [nein, 0.048, "nein", "Nein"]]:
		var k: Taten.Knopf = z[0]; k.name = z[2]; k.hinweis = z[3]; k.klang = "knopf"; k.weite = 0.07; brett.add_child(k); k.position = Vector3(z[1], 0.007, 0.088); var x := MeshInstance3D.new(); var g := QuadMesh.new(); g.size = Vector2(0.036, 0.036); x.mesh = g; var t := StandardMaterial3D.new(); t.albedo_texture = load(Ort.DIR + "t_kreuz.png"); t.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; t.roughness = 0.7; x.material_override = t; x.rotation.x = -PI * 0.5; x.name = "Kreuz"; x.visible = false; k.add_child(x); k.gedrueckt.connect(func() -> void: x.visible = true; ja.aktiv = false; nein.aktiv = false) # das erste Kreuz gilt, auch während sie noch redet


func _process(delta: float) -> void:
	super(delta); _t += delta; var z := 0.0022 * (sin(_t * 47.0) + 0.7 * sin(_t * 61.0 + 1.0)) * (0.7 + 0.5 * sin(_t * 1.7)) # Zittern, spürbar in der Hand
	arm.global_transform = _arm.translated(Vector3(z * 0.6, z, z * 0.4)); if band.hand: band.hand.ruck(0.10 + 0.10 * absf(sin(_t * 23.0)), 0.03)
	if _bricht and lied.playing and lied.get_playback_position() > ANFANG: lied.stop()


# ------------------------------------------------------------ Ablauf
func spiel() -> void:
	wind.play(); await _visier(); await _band(); await _wasser(); await _kreuz(); await _wand(); await dunkel(3.0); ergebnis.merge({"geheimnis": ja.getan})


func _visier() -> void:
	await warte(0.8); hell(2.5); await warte(1.2); var l := func() -> void: lied.play()
	lappen.aktiv = true; await beim([visier], [l, func() -> void: pass, l], [], "Putz dein Visier"); lappen.aktiv = false; await warte(2.2); _schau = wand.global_position; for i in 2: Tat.ton(wand, "klopfer", -5.0, 0.82); await warte(0.42)
	await beim([wand], [], [], "Klopf zurück"); await warte(1.4); _schau = tuer.global_position + Vector3(0.4, 1.4, 0); elias.visible = true; await _auf(true); elias.take("stand", 3.0); await warte(0.5); await sag("an_1", elias)


func _auf(an: bool) -> void: Tat.ton(tuer, "knopf", -4.0, 0.7); var t := create_tween(); t.tween_property(tuer, "rotation:y", 1.75 if an else 0.0, 0.9).set_trans(Tween.TRANS_SINE); await t.finished


## Er hält dir das Handgelenk hin. Wer das Band anfasst, spürt das Zittern
func _band() -> void:
	elias.mood = MUEDE; await elias.walk(Vector3(0.68, 0, -1.0)); _auf(false); await elias.walk(Vector3(0.40, 0, -0.52), PI * 0.62); elias.global_position = Vector3(0.40, 0, -0.42); elias.take("sitz", 3.5); elias.tremble = 0.6; await warte(1.0)
	helm_e.reparent(self); var t := create_tween(); t.tween_property(helm_e, "global_transform", Transform3D(Basis(Vector3.UP, 2.55), Vector3(0.02, 0.0, -0.80)), 0.7).set_trans(Tween.TRANS_SINE); Tat.ton(elias, "ablegen", -8.0); await sag("an_2", elias); band.visible = true; elias.reach(1, arm, 0.15); elias.look_to = sp.kopf; await warte(0.6)
	await beim([band], [["an_3", elias], ["an_4", elias]], [["an_3", elias]], "Zieh ihm das Band ab"); band.visible = false; elias.look_to = null; elias.look_at_point = arm.global_position; await warte(1.6); await sag("an_5", elias); await warte(1.0); await sag("an_6", elias); elias.reach(1, null, 0.4); elias.take("sitz_vor", 2.5); await warte(0.8)


func _wasser() -> void:
	elias.look_to = sp.kopf; seine.aktiv = true; _schau = flasche.global_position; await beim([seine, flasche], [["an_7", elias]], [], "Gib ihm das Wasser"); _halten(true); await warte(1.0); elias.look_to = flasche; Tat.ton(flasche, "wischen", -12.0); await warte(1.6); await sag("an_8", elias)
	flasche.neu(); seine.aktiv = false; flasche.aktiv = false; deckel.aktiv = true; elias.look_to = sp.kopf; await beim([deckel], [["an_9", elias], ["an_10", elias]], [["an_8", elias]], "Dreh den Deckel auf"); deckel.visible = false; Tat.ton(flasche, "ablegen", -14.0, 1.6); await warte(0.7)
	elias.look_to = null; elias.look_at_point = Vector3(-0.1, 0.0, -0.3); await warte(1.8); await sag("an_11", elias); await warte(3.0); elias.look_to = sp.kopf; elias.smile(0.25); await sag("an_12", elias); await warte(0.8); elias.mood = MUEDE


func _halten(an: bool) -> void:
	for i in 2: var h := Node3D.new(); flasche.add_child(h); var s := -1.0 if i == 0 else 1.0; h.transform = Transform3D(Basis.looking_at(Vector3(-0.8, -0.1, 0.6 - 0.5 * i), Vector3(0, 1, 0)), Vector3(0.09, 0.08 + 0.05 * i, -0.05 * s - 0.03)); elias.reach(i, h if an else null, 0.6)


## Mila fragt nicht ihn, sondern dich
func _kreuz() -> void:
	await warte(1.2); for i in 3: Tat.ton(tuer, "klopfen", -2.0); await warte(0.22)
	elias.mood = MUEDE; elias.look_to = tuer; mila.visible = true; _schau = tuer.global_position + Vector3(0.4, 1.4, 0); await _auf(true); var p := mila.palm(0).get_node("ort") as Node3D; brett.reparent(p, false); brett.transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0)), Vector3(0.02, 0, -0.05)); brett.visible = true; talk.say("an_13", mila); await mila.walk(Vector3(0.40, 0, -1.22), PI * 0.80); await talk_still()
	brett.reparent(self); var t := create_tween(); t.tween_property(brett, "global_transform", Transform3D(Basis(Vector3.UP, -0.35) * Basis(Vector3.RIGHT, 0.65), Vector3(-0.42, 0.98, -0.24)), 0.8).set_trans(Tween.TRANS_SINE); mila.take("gebeugt", 2.5); mila.reach(1, null, 0.4); var h := Node3D.new(); brett.add_child(h); h.transform = Transform3D(Basis.looking_at(Vector3(-0.25, 0.0, 1), Vector3(0, 1, 0)), Vector3(0.03, -0.02, -0.24)); mila.reach(0, h, 0.7); await t.finished
	_schau = brett.global_position; elias.look_to = null; elias.look_at_point = Vector3(0.1, 0.0, -0.3); ja.aktiv = true; nein.aktiv = true; await sag("an_14", mila); ui.goal("Kreuz an: Ja oder Nein"); var stups := false; var t0 := 0.0
	while not ja.getan and not nein.getan and is_inside_tree():
		t0 += get_process_delta_time(); if t0 > (4.0 if talk.fast else 12.0) and not stups: stups = true; talk.say("an_15", mila)
		await get_tree().process_frame
	ja.aktiv = false; nein.aktiv = false; ui.goal(""); await warte(1.5); elias.look_to = sp.kopf if ja.getan else mila; if ja.getan: await _ja()
	else: await _nein()
	mila.reach(0, null, 0.4)


func talk_still() -> void: await bis(func() -> bool: return talk.quiet(), 12.0)


func _ja() -> void: await sag("an_16", mila); mila.look_to = elias; await warte(1.6); await _mila_geht(); await warte(1.4); await sag("an_17", elias)


func _nein() -> void:
	mila.look_to = elias; await sag("an_18", elias); await warte(0.4); await sag("an_19", mila); await warte(1.2); await sag("an_20", elias); await warte(1.0); await sag("an_16", mila); await _mila_geht(); await warte(2.2); elias.look_to = sp.kopf; await sag("an_21", elias)


func _mila_geht() -> void:
	mila.reach(0, null, 0.4); mila.take("stand", 4.0); var p := mila.palm(0).get_node("ort") as Node3D; brett.reparent(p); var t := create_tween(); t.tween_property(brett, "transform", Transform3D(Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0)), Vector3(0.02, 0, -0.05)), 0.6); await warte(0.7); mila.look_to = null; await mila.walk(Vector3(0.68, 0, -2.3)); await _auf(false); mila.visible = false


## Er geht wieder rüber. Das Lied bleibt an derselben Stelle hängen. Zwei Klopfer, dann geht es weiter
func _wand() -> void:
	await warte(1.0); await sag("an_22", elias); var ab := create_tween(); ab.tween_property(flasche, "global_transform", tisch.global_transform, 0.9).set_trans(Tween.TRANS_SINE); await ab.finished; Tat.ton(flasche, "ablegen", -8.0); for i in 2: elias.reach(i, null, 0.4)
	elias.take("stand", 3.0); elias.global_position.z -= 0.06; await warte(0.9); elias.look_to = null; await elias.walk(Vector3(0.68, 0, -1.05)); await _auf(true); await elias.walk(Vector3(0.68, 0, -2.4)); await _auf(false); elias.visible = false; _schau = wand.global_position
	await warte(3.0); lied.play(); await bis(func() -> bool: return not lied.playing, 9.0); await warte(1.5); wand.neu(); await beim([wand], [], [], "Klopf zweimal an die Wand"); _bricht = false; await warte(0.8); for i in 2: Tat.ton(wand, "klopfer", -5.0, 0.82); await warte(0.42)
	await warte(0.8); lied.play(maxf(0.0, ANFANG - 1.4)); await warte(7.0)
