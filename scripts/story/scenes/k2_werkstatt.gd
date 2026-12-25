extends Szene
## Der erste Tag bei Adler Motorsport. Alle halten Spatz für den Praktikanten, unter dem Auto liegt ein Paar Beine, das summt.

const HAND := Vector3(1.02, 0.31, -0.32) ## Handgelenk von Elias, der unter dem Auto liegt
var uwe: Mensch
var mila: Mensch
var elias: Mensch
var ruth: Mensch
var kartons: Array[Taten.Ding] = []
var fach: Array[Taten.Platz] = []
var schluessel := {}
var hand_elias := Node3D.new()
var hand_ruth := Node3D.new()
var gib: Taten.Platz
var zettel := Taten.Zug.new()
var schuetteln := Taten.Zug.new()
var kissen: Taten.Ding
var sitz: Taten.Platz
var falsch := 0
var _raumton := AudioStreamPlayer.new()
var _summt := AudioStreamPlayer3D.new()


func baue() -> void:
	ort = Ort.new("werkstatt", ctx.quest); add_child(ort); sp.stell(Vector3(-2.90, 0, -2.10), 0.10); sp.raum = [Rect2(-3.35, -2.95, 1.0, 2.1)]; sp.haende.map(func(h: Hand) -> void: h.aermel(Color(0.16, 0.20, 0.27)))
	uwe = mensch("mechaniker", Vector3(-3.32, 0, 0.62), PI * 0.5, "gebeugt"); uwe.look_to = null; mila = mensch("mila", Vector3(-1.45, 0, 2.55), 0.2); mila.look_to = sp.kopf; ruth = mensch("ruth", Vector3(0.96, 0, 2.55), -PI * 0.5, "stand"); ruth.visible = false; _schau = uwe.global_position + Vector3(0, 1.3, 0)
	_raumton.stream = StoryTalk.sound("werkstatt"); if _raumton.stream: (_raumton.stream as AudioStreamOggVorbis).loop = true
	_raumton.bus = "Effekte"; _raumton.volume_db = -20.0; add_child(_raumton); _baue_kartons(); _baue_elias(); _baue_schluss()


func _baue_kartons() -> void:
	var seiten := [Transform3D(Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)), Vector3(0.215, 0, 0.02)), Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(-0.215, 0, 0.02))]
	for i in 2:
		var k := ding("karton%d" % i, Ort.teil("karton"), Transform3D(Basis(Vector3.UP, [0.25, -0.35][i]), [Vector3(-2.72, 0.14, -3.40), Vector3(-3.25, 0.14, -3.30)][i]), seiten); k.vor = Vector3(0.24, -0.34, -0.60); k.weite = 0.24; kartons.append(k)
		var p := platz("fach%d" % i, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-4.12, 0.376, [-1.72, -1.16][i])), [], 0.32); p.nur.assign(["karton0", "karton1"]); p.fern = 2.7; p.hinweis = "abstellen"; p.selbst = true; fach.append(p)


## Er liegt auf dem Rücken unter dem Auto, die Beine schauen rechts heraus
func _baue_elias() -> void:
	elias = mensch("elias", Vector3(1.78, 0.15, 0.12)); elias.global_basis = Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0)); elias.look_to = null; (elias.get_node("Fleck") as Node3D).visible = false
	add_child(hand_elias); hand_elias.global_transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, -1, 0), Vector3(-1, 0, 0)), HAND + Vector3(-0.45, 0, 0.1)); elias.reach(0, hand_elias, 0.25)
	_summt.stream = StoryTalk.sound("lied"); _summt.volume_db = -14.0; _summt.unit_size = 2.0; _summt.bus = "Stimmen"; add_child(_summt); _summt.global_position = Vector3(0.1, 0.3, 0.1)
	var tuch := Ort.teil("lappen"); add_child(tuch); tuch.global_transform = Transform3D(Basis(Vector3.UP, 0.2).scaled(Vector3(2.4, 0.12, 2.5)), Vector3(1.42, 0.004, -0.98))
	for i in 3:
		var z: int = [13, 17, 19][i]; var o := Vector3(1.24 + 0.18 * i, 0.014, -0.95); var m := Ort.teil("schluessel"); m.scale = Vector3.ONE * [0.80, 1.0, 1.14][i]; var h := Node3D.new(); h.add_child(m); var d := ding("s%d" % z, h, Transform3D(Basis.IDENTITY, o), [Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), Vector3(0, 0.01, 0.02))], "%der Schlüssel" % z); d.weite = 0.13; d.selbst = true; schluessel[z] = d
		var n := Ort.teil("nr%d" % z); add_child(n); n.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), o + Vector3(0, -0.002, 0.155))
	gib = platz("hand", Transform3D(Basis(Vector3.UP, PI * 0.5), HAND + Vector3(0.10, 0.045, 0)), ["s13", "s17", "s19"], 0.24); gib.selbst = true; gib.klang = ""; gib.hinweis = "in die Hand geben"; gib.belegt.connect(_gegeben)


func _baue_schluss() -> void:
	var z := Ort.teil("zettel"); zettel.teil = z; zettel.add_child(z); zettel.richtung = Vector3(0, -0.45, 1); zettel.weg = 0.16; zettel.klang = "wischen"; zettel.griffpunkt = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)) * Basis(Vector3.RIGHT, 0.6), Vector3(0.05, 0.015, 0.03)); stell_auf(zettel, "zettel", Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, 0.05), Vector3(2.39, 1.42, 3.705)), "abziehen")
	schuetteln.richtung = Vector3.DOWN; schuetteln.weg = 0.075; schuetteln.huebe = 3; schuetteln.weite = 0.2; schuetteln.griffpunkt = Transform3D(Basis(Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)), Vector3(0.095, 0, 0.0)); schuetteln.teil = hand_ruth; schuetteln.add_child(hand_ruth); hand_ruth.transform = Transform3D(Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)), Vector3(0, 0, 0.012)); stell_auf(schuetteln, "hand_ruth", Transform3D(Basis.IDENTITY, Vector3(1.40, 1.04, 2.52)), "schütteln")
	kissen = ding("kissen", Ort.teil("kissen"), Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(-1.18, 1.08, 1.02)), [Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(-0.19, 0, 0.03)), Transform3D(Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)), Vector3(0.19, 0, 0.03))]); kissen.visible = false; kissen.weite = 0.24; kissen.vor = Vector3(0.22, -0.28, -0.52)
	sitz = platz("sitz", Transform3D(Basis.IDENTITY, Vector3(-0.27, 0.53, 0.17)), ["kissen"], 0.36); sitz.fern = 2.2; sitz.selbst = true; sitz.klang = "schritt"; sitz.hinweis = "auf den Sitz legen"


# ------------------------------------------------------------ Ablauf
func spiel() -> void:
	_raumton.play(); hell(2.0); await _kartons(); await _siebzehner(); await _spind(); await _handschlag(); await _kissen(); await dunkel(2.0); ergebnis.merge({"schluessel_falsch": falsch})


func _kartons() -> void:
	uwe.look_to = sp.kopf; for p in fach: p.aktiv = true
	sag("we_1", uwe); await beim(kartons, [["we_2", uwe], func() -> void: uwe.look_to = null, ["we_3", uwe], ["we_4", uwe]], [["we_5", uwe]], "Stell die Kartons unter die Werkbank"); for p in fach: p.aktiv = false
	_schau = mila.global_position + Vector3(0, 1.4, 0); mila.walk(Vector3(-1.72, 0, 0.55), 0.35); await sag("we_6", mila); uwe.look_to = mila; await sag("we_7", uwe); await sag("we_8", mila); uwe.take("stand"); uwe.look_to = sp.kopf; uwe.mood = {"staunen": 0.8}; uwe.turn(0.9); await sag("we_9", uwe); mila.smile(0.8); await sag("we_10", mila)


func _siebzehner() -> void:
	await dunkel(0.6); sp.raum = []; sp.stell(Vector3(1.86, 0, -0.72), PI * 0.5 - 0.12, 1.06); mila.global_position = Vector3(2.62, 0, 0.75); mila.rotation.y = 0.75; mila.snap("hueften"); _summt.play(); _schau = HAND; await hell(0.7); sag("we_11", mila)
	await warte(1.6); _reicht(true); await bis(talk.quiet, 8.0); sag("we_12", elias); for d: Taten.Ding in schluessel.values(): d.aktiv = true
	gib.aktiv = true; var t := gib; ui.goal("Gib Elias den Siebzehner"); var still := 0.0
	while not t.has_meta("fertig"):
		await get_tree().process_frame; still = 0.0 if fleiss > 0.0 else still + get_process_delta_time(); if still > 13.0 and talk.quiet(): still = 0.0; sag("we_18", elias)
	ui.goal(""); for d: Taten.Ding in schluessel.values(): d.aktiv = false
	await sag("we_15", elias); mila.smile(); await sag("we_16", mila); await sag("we_17", elias); _summt.stop()


## Die Hand kommt unter dem Auto hervor oder verschwindet
func _reicht(raus: bool) -> void: var t := create_tween(); t.tween_property(hand_elias, "global_position", HAND if raus else HAND + Vector3(-0.50, -0.02, 0.10), 0.7).set_trans(Tween.TRANS_SINE); await t.finished


func _gegeben(d: Taten.Ding) -> void:
	gib.aktiv = false; var liegt: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.24 + 0.18 * schluessel.values().find(d), 0.014, -0.95)); elias.reach(0, hand_elias, 0.8); await warte(0.25); var fest := d.global_transform; var von := hand_elias.global_position; d.aktiv = false; Tat.ton(gib, "metall", -8.0); var weg := _reicht
	var mit := func() -> void: d.global_position = fest.origin + hand_elias.global_position - von
	get_tree().process_frame.connect(mit); await weg.call(false); get_tree().process_frame.disconnect(mit)
	if d.name == "s17": d.visible = false; gib.set_meta("fertig", true); return
	falsch += 1; await sag("we_13" if d.name == "s19" else "we_14", elias); get_tree().process_frame.connect(mit); await _reicht(true); get_tree().process_frame.disconnect(mit); elias.reach(0, hand_elias, 0.25); var t := create_tween(); t.tween_property(d, "global_transform", liegt, 0.5); await t.finished
	d.platz = null; gib.ding = null; d.heim = liegt; d.neu(); d.wahl = true; gib.neu(); d.aktiv = true; gib.aktiv = true


func _spind() -> void:
	await dunkel(0.6); sp.stell(Vector3(2.36, 0, 3.08), PI, 1.66); mila.global_position = Vector3(1.55, 0, 2.86); mila.rotation.y = -PI * 0.62; mila.snap("arme"); mila.mood = {}; _schau = zettel.global_position; await hell(0.7)
	await beim([zettel], [["we_19", mila]], [["we_19", mila]], "Zieh den Zettel ab"); var t := create_tween(); t.tween_property(zettel, "global_transform", Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(2.30, 0.01, 3.30)), 0.6).set_ease(Tween.EASE_IN); mila.smile(); await sag("we_20", mila)


func _handschlag() -> void:
	await dunkel(0.6); mila.global_position = Vector3(0.35, 0, 3.0); mila.rotation.y = -PI * 0.5; ruth.visible = true; elias.visible = false; sp.stell(Vector3(1.93, 0, 2.50), PI * 0.5, 1.66); _schau = ruth.global_position + Vector3(0, 1.5, 0); await hell(0.7); await sag("we_21", ruth); ruth.reach(1, hand_ruth, 0.35)
	schuetteln.gegriffen.connect(func() -> void: ruth.reach(1, hand_ruth, 0.7)); schuetteln.losgelassen.connect(func() -> void: ruth.reach(1, hand_ruth, 0.35)); await beim([schuetteln], [["we_22", ruth]], [["we_22", ruth]], "Gib Ruth die Hand"); ruth.smile(0.4); await sag("we_23", ruth); ruth.reach(1, null, 0.2); await sag("we_24", ruth)


func _kissen() -> void:
	await dunkel(0.6); ruth.visible = false; mila.global_position = Vector3(-1.35, 0, 1.46); mila.rotation.y = 0.12; mila.snap("stand"); mila.mood = {}; sp.stell(Vector3(-1.32, 0, 0.18), PI + 0.15, 1.66); sp.raum = [Rect2(-1.75, -0.35, 0.90, 0.85)]; kissen.visible = true; _schau = kissen.global_position
	var h: Array[Node3D] = []; for i in 2: var n := Node3D.new(); kissen.add_child(n); var s := 1.0 if i else -1.0; n.transform = Transform3D(Basis(Vector3(0, s, 0), Vector3(s, 0, 0), Vector3(0, 0, -1)).orthonormalized(), Vector3(-0.20 * s, -0.01, 0.10)); n.basis = Basis.looking_at(Vector3(0, 0, -1), Vector3(-s, 0, 0)); h.append(n); mila.reach(i, n, 0.45)
	kissen.gegriffen.connect(func() -> void: for i in 2: mila.reach(i, null, 0.2), CONNECT_ONE_SHOT); await hell(0.7); sitz.aktiv = true
	await beim([kissen], [["we_25", mila], ["we_26", mila], func() -> void: mila.mood = {"trauer": 0.4, "lachen": 0.3}, ["we_27", mila]], [["we_27", mila]], "Leg das Kissen auf den Sitz"); mila.turn(-0.5); mila.smile(0.7); _schau = kissen.global_position; await sag("we_28", mila); await warte(1.0)
