extends Szene
## Nach dem Einschlag. Der Spieler sitzt noch im Auto: Funk, Strom, Gurt, Lenkrad. Elias holt ihn heraus und sagt fast nichts.

const ORT := Vector3(0, -0.02, -0.20) ## so steht das Auto in der Mauer
const TEILE := {"spiegel": Vector3(-1.62, 0.07, -1.62), "scheinwerfer": Vector3(-2.35, 0.09, -1.72), "blech": Vector3(-1.72, 0.06, -0.62), "blech_er": Vector3(-1.30, 0.06, -1.05), "leitblech": Vector3(-2.02, 0.05, -1.15)}
var elias: Mensch
var auto: Auto
var lenkrad: Taten.Ding
var ablage: Taten.Platz
var knopf := Taten.Knopf.new()
var schalter := Taten.Dreh.new()
var schloss := Taten.Knopf.new()
var gurte: Node3D
var ziehen := Taten.Zug.new()
var hand_elias := Node3D.new()
var kissen: Taten.Ding
var teile: Array[Taten.Ding] = []
var kiste: Array[Taten.Platz] = []
var funk := Funkgeraet.new()
var dampf: CPUParticles3D
var _pumpe: AudioStreamPlayer3D
var _zisch: AudioStreamPlayer3D
var _tick := 1.0
var _wald := AudioStreamPlayer.new()


## Stimme aus dem Funkgerät am Gürtel von Elias
class Funkgeraet extends Node3D:
	var ton := AudioStreamPlayer3D.new()
	func _ready() -> void: ton.bus = "Stimmen"; ton.unit_size = 2.2; ton.attenuation_filter_cutoff_hz = 3200.0; add_child(ton); add_child(Ort.teil("funkgeraet"))
	func say(st: AudioStream) -> void: ton.stream = st; if st: ton.play()
	func quiet() -> void: pass


func baue() -> void:
	ort = Ort.new("wand", ctx.quest); add_child(ort); sp.gesichtslicht.light_energy = 0.12; sp.nahlicht.visible = false; var h: Dictionary = ort.info.himmel; var ne := Vector3(h.nebel[0], h.nebel[1], h.nebel[2]); var so := Vector3(h.sonne[0], h.sonne[1], h.sonne[2]).normalized()
	auto = Auto.new(0, {"sunlit": 1.0, "dusk": 0.0, "sky_top": ne, "sky_hor": ne * 0.95, "sun_dir": so, "sun_col": Vector3.ONE * 0.35, "flood_on": 0.0}); add_child(auto); auto.position = ORT; var n := Vector3(-sin(0.30), 0, cos(0.30)); auto.zerdruecken(Vector3(0.4, 0, -1.93) - ORT, n)
	var a := Wagen.auge() + ORT; sp.stell(Vector3(a.x, 0, a.z), 0.0, a.y); sp.grenze = 1.9; _schau = Vector3(-0.2, 0.9, -1.4)
	elias = mensch("elias", Vector3(-1.50, 0, 0.10), -PI * 0.5, "hocke"); elias.visible = false; elias.reach(0, null)
	_wald.stream = _endlos("wald"); _wald.volume_db = -16.0; _wald.bus = "Effekte"; add_child(_wald); _pumpe = _quelle("pumpe", Vector3(0.1, 0.4, 1.3), -20.0); _zisch = _quelle("dampf", Vector3(0.1, 0.8, -1.5), -12.0)
	_baue_auto(); _baue_dampf(); _baue_draussen(); for q: Hand in Hand.alle: q.handschuh(true)


func _endlos(n: String) -> AudioStream:
	var s := StoryTalk.sound(n); if s: (s as AudioStreamOggVorbis).loop = true
	return s


func _quelle(n: String, at: Vector3, db: float) -> AudioStreamPlayer3D: var p := AudioStreamPlayer3D.new(); p.stream = _endlos(n); p.volume_db = db; p.unit_size = 2.0; p.bus = "Effekte"; add_child(p); p.position = at; return p


func _baue_auto() -> void:
	var g := func(q: float) -> Transform3D: return Transform3D(Basis(Vector3(0, q, 0), Vector3(0, 0, 1), Vector3(q, 0, 0)), Vector3(0.147 * q, 0.0, 0.0))
	var l := auto.lenkrad.global_transform; var netz := Node3D.new(); auto.lenkrad.get_parent().remove_child(auto.lenkrad); auto.lenkrad.owner = null; netz.add_child(auto.lenkrad); auto.lenkrad.transform = Transform3D.IDENTITY
	lenkrad = ding("lenkrad", netz, l, [g.call(1.0), g.call(-1.0)], "abziehen"); lenkrad.vor = Vector3(0.16, -0.22, -0.42); lenkrad.weite = 0.2
	knopf.name = "funkknopf"; knopf.zahl = 2; knopf.klang = "funk"; knopf.hinweis = "Funkknopf"; lenkrad.add_child(knopf); knopf.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.104, 0.050, 0.021)); knopf.teil = _kappe(0.0105, 0.008, Color(0.95, 0.72, 0.03)); knopf.add_child(knopf.teil)
	ablage = platz("ablage", Transform3D(Basis(Vector3.UP, -0.25) * Basis(Vector3.RIGHT, -0.95), ORT + Vector3(0.10, 0.955, -0.40)), ["lenkrad"], 0.30); ablage.klang = "metall"; ablage.hinweis = "ablegen"
	var h := Ort.teil("hauptschalter"); schalter.teil = h; schalter.add_child(h); schalter.arm = 0.05; schalter.grad = -90.0; schalter.klick = 200.0; schalter.klang = ""; schalter.weite = 0.14; stell_auf(schalter, "hauptschalter", lage(ORT + Auto.tafel(0.105, -0.022, 0.010), Auto.tafel_lage().z, Auto.tafel_lage().y), "Schalter drehen")
	var c := ORT + Auto.schloss_ort(); gurte = Node3D.new(); add_child(gurte); gurte.global_position = c; auto.gurte.reparent(gurte)
	stell_auf(schloss, "gurtschloss", Transform3D(Basis(Vector3.RIGHT, 0.34), c + Vector3(0, 0.02, -0.01)), "Gurt öffnen"); schloss.klang = "gurt"; schloss.weite = 0.12; var s := Node3D.new(); schloss.add_child(s); schloss.teil = s; auto.schloss.reparent(s)
	add_child(hand_elias); ziehen.richtung = Vector3(-1.0, 0.35, 0.1); ziehen.weg = 0.22; ziehen.weite = 0.2; ziehen.klang = "wischen"; ziehen.teil = hand_elias; hand_elias.reparent(ziehen); hand_elias.transform = Transform3D(Basis.looking_at(Vector3(1, 0.1, -0.15), Vector3(0, 0, 1)), Vector3(-0.10, 0, 0))
	ziehen.griffpunkt = Transform3D(Basis.looking_at(Vector3(-1, 0.0, -0.1), Vector3(0, 0.2, 1)), Vector3(0.02, 0, 0.0)); stell_auf(ziehen, "hand_elias", Transform3D(Basis.IDENTITY, ORT + Vector3(-0.70, 0.985, 0.20)), "hochziehen")


func _kappe(r: float, hoch: float, c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var z := CylinderMesh.new(); z.top_radius = r * 0.85; z.bottom_radius = r; z.height = hoch; z.radial_segments = 24; var s := StandardMaterial3D.new(); s.albedo_color = c; s.roughness = 0.45; m.mesh = z; m.material_override = s; return m


## Dampf aus der gefalteten Haube
func _baue_dampf() -> void:
	dampf = CPUParticles3D.new(); dampf.amount = 26 if ctx.quest else 46; dampf.lifetime = 3.4; dampf.preprocess = 3.0; dampf.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; dampf.emission_box_extents = Vector3(0.30, 0.03, 0.10); dampf.direction = Vector3(0.25, 1, 0.12); dampf.spread = 16.0; dampf.initial_velocity_min = 0.35; dampf.initial_velocity_max = 0.8; dampf.gravity = Vector3(0.10, 0.10, 0.05); dampf.scale_amount_min = 0.35; dampf.scale_amount_max = 0.7; dampf.angle_max = 360.0; dampf.angular_velocity_max = 22.0
	var c := Curve.new(); c.max_value = 3.0; c.add_point(Vector2(0, 0.3)); c.add_point(Vector2(1, 2.4)); dampf.scale_amount_curve = c; var g := Gradient.new(); g.colors = PackedColorArray([Color(0.86, 0.88, 0.90, 0.0), Color(0.86, 0.88, 0.90, 0.20), Color(0.80, 0.83, 0.86, 0.0)]); g.offsets = PackedFloat32Array([0.0, 0.18, 1.0]); dampf.color_ramp = g
	var t := GradientTexture2D.new(); var r := Gradient.new(); r.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)]); r.offsets = PackedFloat32Array([0.0, 0.45, 1.0]); t.gradient = r; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5); t.width = 64; t.height = 64
	var q := QuadMesh.new(); q.size = Vector2(0.5, 0.5); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.vertex_color_use_as_albedo = true; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.albedo_texture = t; m.albedo_color = Color(0.86, 0.89, 0.92); q.material = m; dampf.mesh = q; add_child(dampf); dampf.position = Vector3(0.10, 0.95, -1.45)


func _baue_draussen() -> void:
	var dreh := {"spiegel": Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, -1.1), "scheinwerfer": Basis(Vector3.UP, 1.9) * Basis(Vector3.RIGHT, 1.2), "blech": Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.12), "blech_er": Basis(Vector3.UP, -0.5), "leitblech": Basis(Vector3.UP, 1.2)}; var gr := {"spiegel": Vector3(0, 0.03, 0), "scheinwerfer": Vector3(0, 0.05, -0.08), "blech": Vector3(0.22, 0.02, 0), "blech_er": Vector3(0.15, 0.02, 0), "leitblech": Vector3(0.22, 0.03, 0)}
	for n: String in TEILE:
		var d := ding(n, Ort.teil(n), Transform3D(dreh[n], TEILE[n]), [Transform3D((dreh[n] as Basis).inverse(), gr[n])], {"spiegel": "Spiegel", "scheinwerfer": "Scheinwerfer", "blech": "Blech", "blech_er": "Blech", "leitblech": "Leitblech"}[n]); d.weite = 0.24; d.fern = 3.0; d.selbst = true; teile.append(d)
		var k := teile.size() - 1; var p := platz("kiste%d" % k, Transform3D(Basis(Vector3.UP, 0.8 * k) * Basis(Vector3.BACK, 0.35 - 0.2 * k), ort.punkt("kiste") + Vector3([-0.18, 0.16, 0.0, 0.08, -0.08][k], 0.09 + 0.04 * k, [0.02, -0.04, 0.02, 0.05, -0.03][k])), [], 0.36); p.nur.assign(TEILE.keys()); p.fern = 3.0; p.selbst = true; p.klang = "metall"; p.hinweis = "in die Kiste"; kiste.append(p)
	kissen = ding("kissen", Ort.teil("kissen"), Transform3D(Basis(Vector3.UP, 0.1), Vector3(-0.36, 0.42, 0.10)), [Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(-0.19, 0, 0.03)), Transform3D(Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)), Vector3(0.19, 0, 0.03))]); kissen.visible = false; kissen.weite = 0.26; kissen.vor = Vector3(0.22, -0.28, -0.52); kissen.frei = true; kissen.nur_nehmen = true; kissen.boden = 0.06
	add_child(funk); funk.visible = false


func _process(delta: float) -> void:
	super(delta); _tick -= delta; if _tick < 0.0: _tick = randf_range(0.5, 2.6); Tat.ton(_zisch, "ticken", randf_range(-22.0, -12.0), randf_range(0.8, 1.25))
	if funk.visible: funk.global_transform = elias.palm(0).global_transform * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, 0.02))


# ------------------------------------------------------------ Ablauf
func spiel() -> void:
	_wald.play(); _pumpe.play(); _zisch.play(); await _im_auto(); await _heraus(); await _teile(); await _morgen(); await dunkel(2.5); ergebnis.merge({"wand": true})


func _im_auto() -> void:
	sp.schuettel(1.0); await warte(1.2); hell(3.0); await warte(1.6); await sag("wa_1"); _schau = knopf.global_position
	await beim([knopf], [["wa_2"]], [["wa_3"], ["wa_3"]], "Funkknopf zweimal drücken"); await sag("wa_4"); _schau = schalter.global_position
	await beim([schalter], [["wa_5"]], [["wa_6"], ["wa_6"]], "Hauptschalter umdrehen"); Tat.ton(schalter, "gurt", -4.0, 0.6); _pumpe.stop(); auto.aus(); create_tween().tween_property(_zisch, "volume_db", -26.0, 6.0); dampf.amount = maxi(8, dampf.amount / 3)
	await warte(1.8); await beim([schloss], [], [], "Gurt öffnen"); var t := create_tween().set_parallel(); t.tween_property(gurte, "scale", Vector3(1.6, 0.25, 0.6), 0.35).set_ease(Tween.EASE_IN); t.tween_property(gurte, "position:y", gurte.position.y - 0.10, 0.35); t.tween_property(schloss, "position", schloss.position + Vector3(0.20, -0.16, 0.10), 0.35); await t.finished; gurte.visible = false; schloss.visible = false
	ablage.aktiv = true; ablage.selbst = true; await beim([lenkrad], [], [], "Lenkrad abnehmen"); ablage.aktiv = false


## Zweimal Klopfen auf dem Dach, dann ein Gesicht im Fenster und eine Hand
func _heraus() -> void:
	await warte(1.2); for i in 4: Tat.ton(ziehen, "kies", -14.0 + 3.0 * i); await warte(0.27)
	var dach := Node3D.new(); add_child(dach); dach.position = ort.punkt("dach"); for i in 2: Tat.ton(dach, "klopfer", 2.0); sp.schuettel(0.35); await warte(0.42)
	elias.visible = true; _schau = elias.global_position + Vector3(0, 1.15, 0); elias.mood = {"staunen": 0.45, "trauer": 0.35}; Tat.ton(elias, "atem", -8.0); await warte(2.4); elias.reach(0, hand_elias, 0.3); await warte(0.7)
	ziehen.gegriffen.connect(func() -> void: elias.reach(0, hand_elias, 0.75)); await beim([ziehen], [], [], "Nimm seine Hand"); await dunkel(0.5); elias.reach(0, null)


func _teile() -> void:
	Tat.ton(sp, "kies", -4.0); sp.grenze = 0.0; auto.koerper.visible = false; kissen.visible = true; sp.raum = [Rect2(-2.55, -1.15, 1.45, 2.3)]; sp.stell(Vector3(-1.95, 0, 0.45), 0.10); elias.global_position = Vector3(-3.18, 0, -0.62); elias.rotation.y = -PI * 0.5; elias.snap("knie"); elias.mood = {}; funk.visible = true; elias.fingers(0, 0.6)
	var halt := Node3D.new(); add_child(halt); halt.global_transform = Transform3D(Basis.looking_at(Vector3(0.35, 0.7, 0.1), Vector3(-0.5, 0.4, 0)), Vector3(-2.84, 0.93, -0.80)); elias.reach(0, halt, 0.8); _schau = Vector3(-1.3, 0.5, -1.5); await warte(0.8); await hell(1.0); await warte(1.2)
	sag("wa_8", funk); await bis(talk.quiet, 9.0); _schau = elias.global_position + Vector3(0, 1.0, 0); for i in 2: Tat.ton(funk, "funk", -2.0); await warte(0.34)
	for p in kiste: p.aktiv = true
	for d in teile: d.aktiv = true; d.gelegt.connect(func(_p: Taten.Platz) -> void: elias.look_to = sp.kopf)
	sag("wa_9", funk); await beim(teile, [["wa_7", funk], ["wa_10", funk], ["wa_11", funk], ["wa_12", funk]], [["wa_13", funk]], "Leg die Teile in die Kiste"); for p in kiste: p.aktiv = false
	for d in teile: d.aktiv = false
	Tat.ton(funk, "funk", -2.0); await warte(0.5); funk.visible = false; elias.reach(0, null, 0.3); await warte(1.0)


## Er holt das Kissen aus dem Auto. Ein Satz, mehr gibt es heute nicht.
func _morgen() -> void:
	elias.take("stand", 3.0); await warte(1.0); elias.look_to = null; _schau = elias.global_position + Vector3(0, 1.4, 0); await dunkel(0.5); sp.raum = []; sp.stell(Vector3(-2.05, 0, 0.55), -0.9); elias.global_position = Vector3(-1.25, 0, -0.10); elias.rotation.y = 0.0; elias.rotation.y = atan2(-(-2.05 + 1.25), -(0.55 + 0.10)); elias.snap("stand"); elias.look_to = sp.kopf
	kissen.global_transform = elias.global_transform * Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, 1.06, -0.36)); kissen.heim = kissen.global_transform; for i in 2: var n := Node3D.new(); kissen.add_child(n); var s := 1.0 if i else -1.0; n.transform = Transform3D(Basis.looking_at(Vector3(0, 0, -1), Vector3(-s, 0, 0)), Vector3(0.20 * s, -0.01, 0.10)); elias.reach(i, n, 0.45)
	kissen.gegriffen.connect(_kissen_genommen, CONNECT_ONE_SHOT); await hell(0.8); await beim([kissen], [], [], "Nimm das Kissen"); await warte(1.6); _schau = elias.global_position + Vector3(0, 1.6, 0); await sag("wa_14", elias); await warte(1.1)
	kissen.aktiv = true; var lied := AudioStreamPlayer3D.new(); lied.stream = StoryTalk.sound("lied"); lied.volume_db = -12.0; lied.unit_size = 2.5; lied.bus = "Stimmen"; elias.add_child(lied); lied.position.y = 1.6; elias.look_to = null; elias.walk(Vector3(-4.6, 0, 6.5), INF, 1.25); lied.play(); await warte(5.5)


func _kissen_genommen() -> void:
	for i in 2: elias.reach(i, null, 0.2)
