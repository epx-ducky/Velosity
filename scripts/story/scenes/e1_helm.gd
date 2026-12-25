extends Szene
## Ende 1, das Fahrerzimmer. Zweimal an die Wand klopfen und warten. Noras Band nehmen. Die Handschuhe auf Ruths Vertrag legen, ihr ins Gesicht sehen, Licht aus.

const Kiste := preload("res://scripts/story/scenes/k6_box.gd") ## von dort kommt das Lenkradband
const LEER := {"trauer": 0.18, "staunen": 0.22} ## müde und leer, die Brauen entspannt
var nora: Mensch
var ruth: Mensch
var tuer := Node3D.new()
var wand := Taten.Klopf.new()
var band: Taten.Ding
var am_helm: Taten.Platz
var blatt := Node3D.new()
var paar: Taten.Ding
var drauf: Taten.Platz
var schalter := Taten.Knopf.new()
var _raus := false
var _wind := AudioStreamPlayer3D.new()


func baue() -> void:
	ort = Ort.new("zimmer", ctx.quest); add_child(ort); ort.licht(0.80, 0.80); var a := ort.punkt("spieler"); sp.stell(Vector3(a.x, 0, a.z), 0.45, a.y); sp.grenze = 1.9; ort.umgebung.ambient_light_color = Color(0.55, 0.52, 0.50); sp.gesichtslicht.light_energy = 0.65 if ctx.quest else 0.38; sp.nahlicht.visible = false
	for h: Hand in Hand.alle: h.handschuh(true); h.aermel(Color(0.012, 0.012, 0.014))
	nora = mensch("nora_gross", Vector3(0.68, 0, -2.45), PI, "stand"); ruth = mensch("ruth", Vector3(0.68, 0, -2.5), PI, "stand"); for m: Mensch in [nora, ruth]: m.visible = false; m.mood = {"trauer": 0.35}
	nora.mood = LEER
	_wind.stream = StoryTalk.sound("wald"); if _wind.stream: (_wind.stream as AudioStreamOggVorbis).loop = true
	_wind.volume_db = -27.0; _wind.bus = "Effekte"; add_child(_wind); _wind.position = Vector3(-0.7, 1.5, -2.0)
	add_child(tuer); tuer.global_position = ort.punkt("tuer"); tuer.add_child(Ort.teil("tuer")); var h := ort.punkt("helm"); var n := Ort.teil("helm"); add_child(n); n.global_transform = Transform3D(Basis(Vector3.UP, PI - 0.25), h)
	var bild := _bogen("t_spatz.jpg", Vector2(0.30, 0.1875)); add_child(bild); bild.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, 0.05), ort.punkt("bild"))
	wand.zahl = 2; wand.klang = "klopfer"; wand.weite = 0.17; stell_auf(wand, "wand", Transform3D(Basis(Vector3.BACK, -PI * 0.5), ort.punkt("wand") + Vector3(0.01, 0, 0)), "an die Wand klopfen")
	_baue_band(); _baue_vertrag(); schalter.weite = 0.10; schalter.klang = "knopf"; var k := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.036, 0.036, 0.010); k.mesh = b; var s := StandardMaterial3D.new(); s.albedo_color = Color(0.75, 0.74, 0.70); s.roughness = 0.5; k.material_override = s; k.rotation.x = -PI * 0.5; schalter.teil = k; schalter.add_child(k); var r := MeshInstance3D.new(); var rb := BoxMesh.new(); rb.size = Vector3(0.080, 0.080, 0.008); r.mesh = rb; r.material_override = s; r.rotation.x = -PI * 0.5; r.position.y = -0.005; schalter.add_child(r)
	stell_auf(schalter, "schalter", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.12, 1.18, -1.540)), "Licht aus")


func _bogen(bild: String, gr: Vector2) -> MeshInstance3D: var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = gr; m.mesh = q; m.layers = 2; var s := StandardMaterial3D.new(); s.albedo_texture = load(Ort.DIR + bild); s.roughness = 0.85; m.material_override = s; return m


## Das Band von seinem Lenkrad: noch in der Form des Griffs, an einer Seite angesengt
func _baue_band() -> void:
	var n := Node3D.new(); var b: Node3D = Kiste.Band.new(false); n.add_child(b); b.position = -Kiste.Band.MITTE; b.set("lage", 1.0); var g := Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3.ZERO)
	band = ding("band", n, Transform3D.IDENTITY, [Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3(-0.030, 0, 0)), Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(0.030, 0, 0))], "Band nehmen"); band.visible = false; band.weite = 0.18; band.vor = Vector3(0.05, -0.09, -0.34)
	am_helm = platz("am_helm", Transform3D(Basis(Vector3.UP, 0.7), Vector3.ZERO) * g, ["band"], 0.24); am_helm.global_position = ort.punkt("helm") + Vector3(0.24, 0.026, 0.02); am_helm.selbst = true; am_helm.hinweis = "neben den Helm legen"


func _baue_vertrag() -> void:
	add_child(blatt); var b := _bogen("t_vertrag2.jpg", Vector2(0.21, 0.27)); blatt.add_child(b); b.rotation.x = -PI * 0.5; blatt.visible = false
	paar = ding("handschuhe", Ort.teil("handschuhe"), Transform3D.IDENTITY, [Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0.04))], "Handschuhe"); paar.visible = false; paar.vor = Vector3(0.10, -0.18, -0.42)


func _process(delta: float) -> void: super(delta); if blatt.visible and drauf: drauf.global_position = blatt.global_position + Vector3(0, 0.004, 0.02)
func _auf(an: bool) -> void: Tat.ton(tuer, "knopf", -4.0, 0.7); var t := create_tween(); t.tween_property(tuer, "rotation:y", 1.75 if an else 0.0, 0.9).set_trans(Tween.TRANS_SINE); await t.finished


# ------------------------------------------------------------ Ablauf
func spiel() -> void: _wind.play(); await _klopfen(); await _nora(); await _ruth(); await _licht(); ergebnis.merge({"vertrag": false})


## Zwei Klopfer. Danach passiert sehr lange nichts
func _klopfen() -> void:
	_schau = wand.global_position; await warte(1.0); hell(3.0); await warte(3.0); await beim([wand], [], [], "Klopf an die Wand"); await warte(9.0)


func _nora() -> void:
	_schau = tuer.global_position + Vector3(0.4, 1.2, 0); for i in 2: Tat.ton(tuer, "klopfen", -9.0); await warte(0.5)
	nora.visible = true; await _auf(true); nora.look_to = sp.kopf; await sag("he_1", nora); await nora.walk(Vector3(0.62, 0, -0.95)); _auf(false); await nora.walk(Vector3(-0.02, 0, -0.42), PI * 0.68)
	var p := nora.palm(1).get_node("ort") as Node3D; band.reparent(p, false); band.transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(0, 0.0, -0.01)); band.visible = true; var hin := Node3D.new(); add_child(hin); hin.global_transform = Transform3D(Basis.looking_at(Vector3(-0.9, 0.0, 0.4), Vector3(0.0, -1.0, 0.0)), Vector3(-0.42, 0.98, -0.16)); nora.reach(1, hin, 0.45); _schau = hin.global_position; await warte(1.2)
	band.reparent(self); band.heim = band.global_transform; am_helm.aktiv = true; band.gegriffen.connect(func() -> void: nora.reach(1, null, 0.4), CONNECT_ONE_SHOT); band.nur_nehmen = true
	await beim([band], [["he_2", nora]], [], "Nimm das Band"); await warte(1.4); await sag("he_3", nora); await warte(2.4); nora.mood = {"trauer": 0.12, "lachen": 0.22, "staunen": 0.12}; await sag("he_4", nora); await warte(1.2); nora.mood = LEER; band.nur_nehmen = false; band.neu(); band.selbst = true; band.aktiv = true
	if band.platz == null: await beim([band], [], [], "Leg es zu deinem Helm")
	band.aktiv = false; am_helm.aktiv = false; nora.look_to = band; await warte(2.0); nora.look_to = null; nora.look_at_point = Vector3(0.7, 1.0, -3.0); await nora.walk(Vector3(0.68, 0, -0.95)); await _auf(true); await nora.walk(Vector3(0.68, 0, -2.4)); nora.visible = false


## Ein Auto, eine Zeile. Punkt sechs steht noch drin
func _ruth() -> void:
	await warte(1.0); ruth.visible = true; _schau = tuer.global_position + Vector3(0.4, 1.4, 0); ruth.position = Vector3(0.68, 0, -2.4); blatt.visible = true; var p := ruth.palm(1).get_node("ort") as Node3D; blatt.reparent(p, false); blatt.transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0)), Vector3(0.02, 0, -0.06)); ruth.look_to = sp.kopf
	await ruth.walk(Vector3(0.66, 0, -0.95)); _auf(false); await ruth.walk(Vector3(-0.02, 0, -0.62), PI * 0.62); blatt.reparent(self); var ziel := Transform3D(Basis(Vector3.UP, 0.28), Vector3(-0.76, 0.758, -0.36)); var t := create_tween(); t.tween_property(blatt, "global_transform", ziel, 0.8).set_trans(Tween.TRANS_SINE); await sag("he_5", ruth); _schau = blatt.global_position; await warte(1.8); await sag("he_6", ruth); await warte(2.4)
	# Die Handschuhe kommen von den eigenen Händen
	drauf = platz("drauf", ziel * Transform3D(Basis(Vector3.UP, 0.3), Vector3(0, 0.004, 0.02)), ["handschuhe"], 0.24); drauf.selbst = true; drauf.hinweis = "auf den Vertrag legen"; drauf.klang = "wischen"; drauf.aktiv = true
	paar.global_transform = sp.kopf.global_transform.orthonormalized() * Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.02, -0.34, -0.36)); paar.heim = paar.global_transform; for h: Hand in Hand.alle: h.handschuh(false)
	Tat.ton(paar, "wischen", -4.0); paar.visible = true; await beim([paar], [], [], "Leg die Handschuhe auf den Vertrag"); drauf.aktiv = false; paar.aktiv = false; await warte(1.6); await sag("he_7", ruth); ui.goal("Sieh Ruth an"); _schau = ruth.eyes()
	var seit := [0.0]; await bis(func() -> bool: seit[0] = seit[0] + get_process_delta_time() if (-sp.kopf.global_basis.z).angle_to(ruth.eyes() - sp.kopf.global_position) < 0.24 else 0.0; return seit[0] > 2.4, 45.0); ui.goal("")
	await warte(0.6); await sag("he_8", ruth); await warte(1.4); ruth.look_to = null; ruth.look_at_point = Vector3(0.7, 1.4, -3.0); await ruth.walk(Vector3(0.68, 0, -0.95)); await _auf(true); ruth.look_at_point = Vector3.INF; await sag("he_9", ruth); await ruth.walk(Vector3(0.68, 0, -2.5)); ruth.visible = false


func _licht() -> void:
	await dunkel(0.7); sp.stell(Vector3(0.30, 0, -0.92), 0.12, 1.66); sp.grenze = 2.6; _schau = schalter.global_position; await hell(1.0); await beim([schalter], [], [], "Mach das Licht aus"); ort.licht(0.0); sp.gesichtslicht.visible = false; _wind.stop(); await warte(1.6); await dunkel(2.0); await warte(1.0)
