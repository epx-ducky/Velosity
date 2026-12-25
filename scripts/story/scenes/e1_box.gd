extends Szene
## Ende 1, die Box danach. Alle stehen mit dem Rücken zu dir. Helm abnehmen, Reuss Wasser geben, das Rauschen auf Elias' Kanal ausdrehen.

const RUSS := Color(0.020, 0.018, 0.017)
var mila: Mensch
var ruth: Mensch
var mech: Mensch
var reuss: Mensch
var helm: Taten.Ding
var tisch: Taten.Platz
var flasche: Taten.Ding
var seine: Taten.Platz
var regler := Taten.Dreh.new()
var funk: Node3D
var rausch := AudioStreamPlayer3D.new()
var _visier := StandardMaterial3D.new()
var _stoffe: Array[Material] = []
var _auf := true ## Helm sitzt noch auf dem Kopf
var _laut := -9.0
var _atem := AudioStreamPlayer.new()


func baue() -> void:
	ort = Ort.new("box", ctx.quest); add_child(ort); ort.licht(0.42, 0.62); ort.umgebung.background_color = Color(0.006, 0.008, 0.016); sp.stell(Vector3(0, 0, -0.36), PI, 1.66); sp.grenze = 1.9; sp.gesichtslicht.light_energy = 0.16; sp.nahlicht.visible = false; for h: Hand in Hand.alle: h.handschuh(true)
	mila = mensch("mila", Vector3(0.42, 0, 2.62), PI, "stand"); ruth = mensch("ruth", Vector3(-1.05, 0, 2.30), PI + 0.25, "stand"); mech = mensch("mechaniker", Vector3(-3.0, 0, 2.55), PI - 0.2, "stand"); reuss = mensch("reuss", Vector3(3.55, 0, 2.86), 0.25, "boden")
	for m: Mensch in [mila, ruth, mech]: m.look_to = null; m.look_at_point = Vector3(m.position.x * 0.5, 1.15, 3.6); m.mood = {"trauer": 0.5}
	reuss.look_to = null; reuss.look_at_point = Vector3(4.12, 0.05, 2.58); reuss.mood = {"trauer": 0.45}; reuss.tremble = 0.5; _verbrannt()
	_baue_helm(); _baue_wasser(); _baue_funk(); _atem.stream = StoryTalk.sound("atem"); _atem.bus = "Effekte"; _atem.volume_db = -14.0; add_child(_atem)


## Seine Handschuhe liegen verbrannt neben ihm auf dem hellen Boden
func _verbrannt() -> void:
	var n := Ort.teil("handschuhe"); add_child(n); n.position = Vector3(4.12, 0.004, 2.58); n.rotation.y = 2.5; var s := StandardMaterial3D.new(); s.albedo_color = RUSS; s.roughness = 1.0
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []): m.material_override = s
	var fleck := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.62, 0.50); fleck.mesh = q; fleck.rotation.x = -PI * 0.5; fleck.position = Vector3(4.12, 0.003, 2.58); var g := GradientTexture2D.new(); g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5); var v := Gradient.new(); v.set_color(0, Color(0.01, 0.009, 0.008, 0.75)); v.set_color(1, Color(0.01, 0.009, 0.008, 0.0)); g.gradient = v; var f := StandardMaterial3D.new(); f.albedo_texture = g; f.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; f.roughness = 1.0; fleck.material_override = f; add_child(fleck)


## Der Helm sitzt auf dem Kopf des Spielers, das Visier macht alles dunkel. Wer ihn nimmt, hört plötzlich den Raum
func _baue_helm() -> void:
	var n := Ort.teil("helm"); helm = ding("helm", n, _kopf(), [Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)).rotated(Vector3.UP, PI * 0.5), Vector3(0.115, 0.07, -0.02)), Transform3D(Basis.IDENTITY, Vector3(-0.115, 0.07, -0.02))], "Helm abnehmen"); if not sp.vr: helm.griffe.push_front(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.122, -0.30))) # am Bildschirm liegt der Griff mitten im Blick
	helm.weite = 0.26; helm.vor = Vector3(0.10, -0.24, -0.50)
	_visier.albedo_color = Color(0.01, 0.01, 0.012, 0.55); _visier.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _visier.roughness = 0.2; _visier.cull_mode = BaseMaterial3D.CULL_DISABLED
	var m := n as MeshInstance3D; for i in m.mesh.get_surface_count(): if m.mesh.surface_get_material(i).resource_name == "visier": m.set_surface_override_material(i, _visier)
	for i in m.mesh.get_surface_count(): _stoffe.append(m.get_surface_override_material(i))
	_innen(m, true)
	tisch = platz("tisch", Transform3D(Basis(Vector3.UP, 0.5), ort.punkt("tisch")), ["helm"], 0.34); tisch.selbst = true; tisch.hinweis = "abstellen"


## Solange er sitzt, sieht man nur das dunkle Futter
func _innen(m: MeshInstance3D, an: bool) -> void:
	var s := StandardMaterial3D.new(); s.albedo_color = Color(0.008, 0.008, 0.010); s.roughness = 1.0; s.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in m.mesh.get_surface_count(): if m.mesh.surface_get_material(i).resource_name != "visier": m.set_surface_override_material(i, s if an else _stoffe[i])


func _kopf() -> Transform3D: return sp.kopf.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, Vector3(0, -0.122, 0.075))


func _baue_wasser() -> void:
	flasche = ding("flasche", Ort.teil("wasser"), Transform3D(Basis.IDENTITY, Vector3(3.05, 0.975, 3.22)), [Transform3D(Basis.IDENTITY.rotated(Vector3.BACK, -PI * 0.5), Vector3(0.0, 0.12, 0.0))], "Wasser nehmen"); flasche.vor = Vector3(0.12, -0.20, -0.44); var d := Ort.teil("deckel"); flasche.add_child(d); d.position = Vector3(0, 0.192, 0)
	seine = platz("seine", Transform3D(Basis.IDENTITY, Vector3(3.08, 0.0, 2.45)), ["flasche"], 0.40); seine.selbst = true; seine.hinweis = "neben ihn stellen"


func _baue_funk() -> void:
	funk = Node3D.new(); add_child(funk); funk.position = Vector3(-0.46, 0.945, 3.22); funk.rotation.y = PI - 0.15; var g := Ort.teil("funkgeraet"); g.scale = Vector3.ONE * 1.7; funk.add_child(g); g.position.y = 0.1; var k := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.017; c.bottom_radius = 0.019; c.height = 0.022; k.mesh = c; var s := StandardMaterial3D.new(); s.albedo_color = Color(0.05, 0.05, 0.055); s.roughness = 0.5; k.material_override = s; var strich := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.003, 0.002, 0.014); strich.mesh = b; strich.position = Vector3(0, 0.012, -0.009); var w := StandardMaterial3D.new(); w.albedo_color = Color(0.85, 0.35, 0.05); strich.material_override = w; k.add_child(strich)
	regler.teil = k; regler.add_child(k); regler.grad = -300.0; regler.arm = 0.035; regler.weite = 0.13; regler.gerade = true; regler.klick = 40.0; regler.klang = "knopf"; stell_auf(regler, "regler", funk.global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.022, 0.208, 0)), "zudrehen")
	rausch.stream = StoryTalk.sound("rauschen"); if rausch.stream is AudioStreamOggVorbis: (rausch.stream as AudioStreamOggVorbis).loop = true
	rausch.bus = "Effekte"; rausch.unit_size = 2.0; rausch.attenuation_filter_cutoff_hz = 600.0; rausch.attenuation_filter_db = -30.0; funk.add_child(rausch)


func _process(delta: float) -> void:
	super(delta); if helm == null: return
	if _auf: helm.heim = _kopf(); if helm.hand == null and helm.platz == null: helm.global_transform = helm.heim
	rausch.volume_db = lerpf(rausch.volume_db, (_laut if not regler.getan else -80.0) - 34.0 * regler.wert * regler.wert, 1.0 - exp(-delta * 8.0))


# ------------------------------------------------------------ Ablauf
func spiel() -> void: rausch.play(); _atem.play(); await _helm_ab(); await _reuss(); await _rauschen(); await dunkel(3.0); ergebnis.merge({"box": true})


func _helm_ab() -> void:
	_schau = Vector3(0, 1.35, 2.6); await warte(1.0); hell(3.5); await warte(5.0); tisch.aktiv = true; helm.gegriffen.connect(func() -> void: _auf = false; _innen(helm.get_child(0) as MeshInstance3D, false); _atem.stop(); rausch.attenuation_filter_cutoff_hz = 9000.0; _laut = -3.0, CONNECT_ONE_SHOT)
	await beim([helm], [], [], "Nimm den Helm ab"); tisch.aktiv = false; helm.aktiv = false; _schau = ruth.eyes(); await warte(2.5); await ruth.turn(0.35); ruth.look_to = sp.kopf; await warte(1.6); await sag("bx_1", ruth); await warte(2.2); ruth.look_to = null; ruth.look_at_point = Vector3(-0.6, 0.2, 0.6); await warte(1.5)


## Reuss sitzt am Boden. Er nimmt das Wasser nicht, er schüttelt nur den Kopf
func _reuss() -> void:
	await dunkel(0.7); ruth.rotation.y = PI + 0.25; ruth.look_at_point = Vector3(-0.5, 1.15, 3.6); sp.stell(Vector3(2.92, 0, 1.92), PI + 0.45, 1.30); sp.grenze = 1.9; _schau = reuss.eyes(); await warte(0.4); await hell(1.2); await warte(2.4)
	flasche.gegriffen.connect(func() -> void: reuss.look_to = sp.kopf, CONNECT_ONE_SHOT); seine.aktiv = true; await beim([flasche], [], [], "Bring ihm Wasser"); seine.aktiv = false; flasche.aktiv = false; _schau = reuss.eyes(); reuss.look_to = sp.kopf; await warte(2.6)
	reuss.look_to = null; var g := reuss.eyes(); var hin := sp.kopf.global_position - g; for i in 5: reuss.look_at_point = g + hin.rotated(Vector3.UP, (0.42 if i % 2 else -0.42) * (1.0 - i * 0.12)); await warte(0.55)
	reuss.look_at_point = Vector3(4.12, 0.05, 2.58); await warte(1.8); await sag("bx_2", mila); await warte(2.0)


## Sein Kanal rauscht noch
func _rauschen() -> void:
	await dunkel(0.7); sp.stell(Vector3(-0.40, 0, 2.66), PI, 1.66); mila.position = Vector3(0.55, 0, 2.70); ruth.position = Vector3(-1.45, 0, 2.55); ruth.rotation.y = PI - 0.35; for m: Mensch in [mila, ruth]: m.look_at_point = funk.global_position
	_schau = funk.global_position; await warte(0.4); await hell(1.2); await warte(1.2); await beim([regler], [["bx_3", ruth]], [["bx_4", mila]], "Dreh sein Rauschen aus"); await warte(3.5)
	mila.look_to = sp.kopf; await mila.turn(PI * 0.62); _schau = mila.eyes(); await warte(1.4); await sag("bx_5", mila); await warte(3.0)
