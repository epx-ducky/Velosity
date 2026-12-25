extends Szene
## Ende 2, dieselbe Box, nur ohne dich. Du siehst alles und kannst nichts anfassen. Das Telefon, sein Helm, zwei Klopfer ohne Ton.

const Kiste := preload("res://scripts/story/scenes/k6_box.gd") ## Farben und Licht für das Auto
var mila: Mensch
var ruth: Mensch
var mech: Mensch
var auto: Node3D
var kopf := Kopf.new() ## Drehpunkt seines Helms im Nacken
var telefon := Node3D.new()
var anruf := Leer.new()
var klopf := Taten.Klopf.new()
var _schirm := Node3D.new()
var _summt := false
var _neigung := -0.42
var _dreh := 0.0
var _menge := AudioStreamPlayer.new()
var _halle := AudioStreamPlayer.new()


## Seine Stimme kommt dumpf durch den Helm
class Kopf extends Node3D:
	var ton := AudioStreamPlayer3D.new()
	func _ready() -> void: ton.bus = "Stimmen"; ton.unit_size = 2.4; ton.attenuation_filter_cutoff_hz = 2600.0; ton.position.y = 0.12; add_child(ton)
	func say(st: AudioStream) -> void: ton.stream = st; if st: ton.play()


## Zugreifen, ohne dass etwas geschieht: Die Hand schließt sich und ist leer
class Leer extends Tat:
	var zahl := 3
	var n := 0
	func _init() -> void: fest = false; griff_form = 0.9
	func nimm(h: Hand) -> void:
		n += 1; Tat.ton(self, "wischen", -22.0, 0.6); weiter(float(n) / zahl); if h.maus: h.stups(global_position)
	func halte(h: Hand, _d: float) -> void: if h.maus or h._seit > 0.35: h.lass()


func baue() -> void:
	ort = Ort.new("box", ctx.quest); add_child(ort); ort.licht(0.55, 0.75); ort.umgebung.background_color = Color(0.008, 0.011, 0.022); sp.stell(Vector3(-0.60, 0, 0.30), -2.62, 1.66); sp.grenze = 2.2; sp.gesichtslicht.light_energy = 0.18; sp.nahlicht.visible = false
	for h: Hand in Hand.alle: h.handschuh(true); h.geist = true; h.durchsichtig(0.42)
	mila = mensch("mila", Vector3(0.95, 0, 2.62), PI, "stand"); ruth = mensch("ruth", Vector3(1.25, 0, -3.0), PI - 0.30, "stand"); mech = mensch("mechaniker", Vector3(-3.05, 0, 2.55), PI - 0.2, "stand")
	for m: Mensch in [mila, ruth, mech]: m.look_to = null; m.mood = {"trauer": 0.45}
	mila.look_at_point = Vector3(0.95, 1.62, 3.6); mech.look_at_point = Vector3(-3.0, 0.5, 3.4); ruth.look_at_point = Vector3(2.35, 0.8, -0.2)
	Wagen.waehle("f1"); World.car_light = Kiste.LICHT; _baue_auto(); _baue_telefon(); klopf.klang = ""; klopf.zahl = 2; klopf.weite = 0.21; stell_auf(klopf, "klopf", Transform3D(Basis.IDENTITY, Vector3(0, 3, 0)), "auf seinen Helm klopfen")
	for x: Array in [[_menge, "menge", -25.0], [_halle, "werkstatt", -27.0]]: var t: AudioStreamPlayer = x[0]; t.stream = StoryTalk.sound(x[1]); t.bus = "Effekte"; t.volume_db = x[2]; add_child(t); if t.stream is AudioStreamOggVorbis: (t.stream as AudioStreamOggVorbis).loop = true


## Elias ist noch nicht ausgestiegen: sein Auto mit Fahrer, der Helm lässt sich bewegen
func _baue_auto() -> void:
	auto = load("res://assets/generated/%s.glb" % Wagen.D.modell["quest" if CarSkin.quest else "auto"]).instantiate(); Wagen.ruesten(auto); add_child(auto); var s := CarSkin.new(auto, true, Kiste.MARIN, Kiste.ORANGE); auto.set_meta("skin", s); auto.position = ort.punkt("wagen_r"); s.tail.emission_energy_multiplier = 0.0
	for m: MeshInstance3D in auto.find_children("*", "MeshInstance3D", true, false): m.layers = 1
	if CarSkin.quest: for m in s.mats: m.set_shader_parameter("hall", 1.0); m.set_shader_parameter("sunlit", 0.0)
	var h := auto.find_child("helmet") as Node3D; auto.add_child(kopf); kopf.position = Vector3(0, 0.62, 0.18); h.reparent(kopf)


## Dein Telefon liegt auf dem Tisch
func _baue_telefon() -> void:
	add_child(telefon); telefon.position = ort.punkt("tisch") + Vector3(-0.20, 0.006, -0.02); telefon.rotation.y = PI + 0.35; telefon.add_child(Ort.teil("handy")); telefon.add_child(_schirm); var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.064, 0.138); m.mesh = q; m.rotation.x = -PI * 0.5; m.position.y = 0.0057
	var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.albedo_color = Color(0.10, 0.13, 0.20); m.material_override = s; _schirm.add_child(m)
	for z: Array in [["Rolf", 64, -0.036, Color(0.95, 0.95, 0.93)], ["ruft an", 30, -0.012, Color(0.65, 0.68, 0.74)], ["7 verpasste Anrufe", 22, 0.046, Color(0.85, 0.50, 0.30)]]:
		var l := Label3D.new(); l.text = z[0]; l.font = Look.bold; l.font_size = z[1]; l.pixel_size = 0.00030; l.outline_size = 0; l.modulate = z[3]; l.shaded = false; l.rotation.x = -PI * 0.5; l.position = Vector3(0, 0.0062, z[2]); _schirm.add_child(l)
	var li := OmniLight3D.new(); li.light_color = Color(0.6, 0.7, 1.0); li.light_energy = 0.10; li.omni_range = 0.9; li.position.y = 0.12; _schirm.add_child(li); anruf.weite = 0.17; stell_auf(anruf, "telefon", telefon.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0)), "rangehen"); _schirm.visible = false


var _t := 0.0
func _process(delta: float) -> void:
	super(delta); if auto == null: return
	_t += delta; kopf.rotation = Vector3(lerpf(kopf.rotation.x, _neigung + sin(_t * 1.5) * 0.012, 1.0 - exp(-delta * 4.0)), lerpf(kopf.rotation.y, _dreh, 1.0 - exp(-delta * 4.0)), 0.0); if klopf.aktiv: klopf.global_position = kopf.global_transform * Vector3(0, 0.27, -0.02)


# ------------------------------------------------------------ Ablauf
func spiel() -> void: _menge.play(); _halle.play(); await _telefon(); await _elias(); await _klopfer(); ergebnis.merge({"box": false})


func _summen() -> void:
	_summt = true; _schirm.visible = true
	while _summt and is_inside_tree():
		Tat.ton(telefon, "brummen", -1.0); var a := telefon.position; for i in 10: telefon.position = a + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.0011; await get_tree().process_frame
		telefon.position = a; await warte(1.7)


## Rolf ruft an. Du kommst nicht ran, sonst geht keiner
func _telefon() -> void:
	_schau = Vector3(0.2, 1.3, 2.6); await warte(1.0); hell(4.0); await warte(5.5); _summen(); _schau = telefon.global_position; await warte(1.4); mila.look_at_point = telefon.global_position
	anruf.aktiv = true; ui.goal("Geh ans Telefon"); await bis(func() -> bool: return anruf.getan, 16.0); ui.goal(""); anruf.aktiv = false; await warte(1.2)
	await mila.turn(0.4); await mila.walk(Vector3(0.24, 0, 1.18), 0.28); _schau = mila.eyes(); await warte(2.2); var z := Node3D.new(); add_child(z); z.global_transform = Transform3D(Basis.looking_at(Vector3(-0.5, -0.25, -1), Vector3.UP), telefon.global_position + Vector3(0.05, 0.05, 0.10)); mila.reach(1, z, 0.5); await warte(0.9)
	_summt = false; var t := create_tween(); t.tween_property(telefon, "position", telefon.position + Vector3(0, 0.05, 0), 0.2); t.tween_property(telefon, "rotation:z", PI, 0.35); t.tween_property(telefon, "position", telefon.position + Vector3(0, 0.004, 0), 0.2); await t.finished; Tat.ton(telefon, "ablegen", -10.0); await warte(0.5); mila.reach(1, null, 0.4); mila.look_at_point = Vector3(2.35, 0.8, -0.2); await warte(1.4)


## Er sitzt noch im Auto
func _elias() -> void:
	_schau = kopf.global_position + Vector3(0, 0.15, 0); talk.say("eb_1", ruth); await mila.walk(Vector3(1.05, 0, 1.70)); await mila.walk(Vector3(3.15, 0, 1.75)); await bis(func() -> bool: return talk.quiet(), 6.0); await warte(1.6); _schau = ruth.eyes(); await sag("eb_2", ruth); ruth.look_at_point = Vector3(0.5, 1.5, -9.0); ruth.turn(0.25)
	await dunkel(0.8); mila.global_position = Vector3(3.36, 0, 0.12); mila.rotation.y = 1.15; mila.look_at_point = kopf.global_position + Vector3(0, 0.2, 0); sp.stell(Vector3(1.60, 0, -0.10), -PI * 0.5, 1.42); sp.grenze = 1.9; _schau = kopf.global_position + Vector3(0, 0.2, 0); await warte(0.6); await hell(1.2); await warte(1.6); await sag("eb_3", mila); await warte(2.2); await sag("eb_4", kopf); await warte(1.8)


## Zwei Klopfer, kein Ton. Er hebt den Kopf
func _klopfer() -> void:
	klopf.aktiv = true; ui.goal("Klopf zweimal auf seinen Helm"); await bis(func() -> bool: return klopf.getan, 28.0); ui.goal(""); klopf.aktiv = false; await warte(0.9); _neigung = 0.10; _dreh = 0.55; await warte(1.5); _dreh = 0.15; await sag("eb_5", kopf); _dreh = -0.50; mila.look_to = null; await warte(0.4); await sag("eb_6", mila); await warte(2.6); await sag("eb_7", kopf)
	await warte(0.6); _dreh = 0.0; _neigung = -0.42; await warte(2.2); _schau = ruth.eyes(); await sag("eb_8", ruth); _schau = kopf.global_position; Tat.ton(ruth, "metall", -10.0, 0.6); create_tween().tween_method(func(k: float) -> void: ort.licht(0.55 * k, 0.75 * k), 1.0, 0.16, 5.0); create_tween().tween_property(_menge, "volume_db", -60.0, 5.0); await warte(5.0); await dunkel(4.0); await warte(1.5)
