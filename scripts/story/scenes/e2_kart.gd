extends Szene
## Ende 2, das alte Kart auf Rolfs Bahn. Du sitzt darin wie mit zehn. Elias wickelt dein Band ums Lenkrad, klopft zweimal und geht.

const Ohne := preload("res://scripts/story/scenes/e2_box.gd") ## Zugreifen ins Leere
const Kiste := preload("res://scripts/story/scenes/k6_box.gd") ## das Band
const PLATZ := Vector3(-3.2, 0.0, 0.7)
const DREH := 1.22 ## Nase nach Westen, die Sonne steht links vorn
const AUGE := Vector3(0.0, 0.86, 0.40)
const RAND := Vector3(0.150, 0.470, -0.235) ## rechter Rand des Lenkrads
const KNIET := Vector3(0.84, 0.0, -0.30)
var elias: Mensch
var rolf: Mensch
var kart: AltesKart
var rad := Ohne.Leer.new()
var halten := Ohne.Leer.new()
var schulter := Ohne.Leer.new()
var klopf := Taten.Klopf.new()
var band: Node3D
var _er := Node3D.new() ## seine Hand am losen Ende
var _halt := Node3D.new() ## seine andere Hand am Lenkrad
var _wickelt := false
var _abend := AudioStreamPlayer.new()


func baue() -> void:
	ort = Ort.new("kartplatz", ctx.quest); add_child(ort); kart = AltesKart.new(Color(0.88, 0.56, 0.05), 27); add_child(kart); kart.motor = false; kart._aus = 0.0; kart.position = PLATZ; kart.rotation.y = DREH
	var k := kart.global_transform; var a := k * AUGE; sp.stell(Vector3(a.x, 0, a.z), DREH, a.y); sp.grenze = 1.9; for h: Hand in Hand.alle: h.aermel(Color(0.045, 0.06, 0.085)); h.geist = true; h.durchsichtig(0.40)
	rolf = mensch("rolf", Vector3(-7.4, 0, -1.05), 0.30, "stand"); elias = mensch("elias_zivil", Vector3(-6.5, 0, -0.95), 0.10, "stand"); for m: Mensch in [rolf, elias]: m.look_to = null; m.look_at_point = Vector3(-7.0, 0.8, -7.0); m.mood = {"trauer": 0.4}
	stell_auf(rad, "lenkrad", k * Transform3D(Basis.IDENTITY, Vector3(0, 0.50, -0.14)), "ans Lenkrad fassen"); rad.weite = 0.24; stell_auf(halten, "band", k * Transform3D(Basis.IDENTITY, RAND), "Band festhalten"); halten.weite = 0.16; halten.zahl = 99
	klopf.klang = ""; klopf.zahl = 2; klopf.weite = 0.20; stell_auf(klopf, "klopf", k * Transform3D(Basis.IDENTITY, Vector3(-0.10, 0.52, -0.14)), "aufs Lenkrad klopfen"); stell_auf(schulter, "schulter", Transform3D(Basis.IDENTITY, Vector3(0, 1, 0)), "festhalten"); schulter.weite = 0.30; schulter.zahl = 99
	band = Kiste.Band.new(false); kart.lenkrad().add_child(band); band.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5).scaled(Vector3.ONE * 0.8), Vector3(0.150, 0, 0)) * Transform3D(Basis.IDENTITY, -Kiste.Band.MITTE); band.visible = false; add_child(_er); add_child(_halt); _halt.global_transform = k * Transform3D(Mensch._hand_frame(Vector3(-0.6, 0.0, -0.4), Vector3(0, -1, 0)), Vector3(0.17, 0.63, -0.20))
	_abend.stream = StoryTalk.sound("abend"); if _abend.stream is AudioStreamOggVorbis: (_abend.stream as AudioStreamOggVorbis).loop = true
	_abend.bus = "Effekte"; _abend.volume_db = -13.0; add_child(_abend)


func _process(delta: float) -> void:
	super(delta); if band == null or elias == null: return
	var k := kart.global_transform
	if _wickelt: # Hand kreist mit dem losen Ende um den Kranz
		band.lage = move_toward(band.lage, 1.0, delta / 13.0)
	var w: float = band.lage * Kiste.RUNDEN * TAU; var mitte := k * RAND; _er.global_transform = Transform3D(k.basis * Mensch._hand_frame(Vector3(-0.9, -0.15, 0.1), Vector3(0, -0.3, 1)), mitte + k.basis * Vector3(0.11 + cos(w) * 0.05, 0.03 + sin(w) * 0.03, sin(w) * 0.05)); band.ende = _er if band.lage < 1.0 else null
	if schulter.aktiv: schulter.global_position = elias.global_position + Vector3(0, 1.25, 0)


# ------------------------------------------------------------ Ablauf
func spiel() -> void: _abend.play(); await _sitzen(); await _kommt(); await _wickeln(); await _sagt(); await _geht(); ergebnis.merge({"kart": true})


func _weg(v: Vector3) -> Vector3: var p := kart.global_transform * v; p.y = 0.0; return p


## Niemand sieht her. Das Lenkrad ist da, wo es immer war
func _sitzen() -> void:
	_schau = kart.global_transform * Vector3(0.5, 0.9, -5.0); await warte(1.0); hell(4.5); await warte(6.0); _schau = rad.global_position; rad.aktiv = true; ui.goal("Fass ans Lenkrad"); await bis(func() -> bool: return rad.getan, 16.0); ui.goal(""); rad.aktiv = false; await warte(0.8)


func _kommt() -> void:
	_schau = elias.eyes(); await warte(0.6); elias.look_at_point = kart.global_position + Vector3(0, 0.4, 0); await warte(1.2); await elias.turn(DREH + PI + 0.5); await elias.walk(_weg(Vector3(1.15, 0, -1.7)), DREH + PI * 0.75); _schau = elias.eyes(); await warte(1.4); await sag("ek_1", elias); await warte(1.6)
	await elias.walk(_weg(KNIET), DREH + PI * 0.5); elias.take("hocke", 2.2); elias.base[Mensch.CHEST] = Vector3(0, 0.76, -0.66); elias.base[Mensch.HIP] = Vector3(0, 0.44, 0.06); await warte(1.6)


## Dein Band. Festhalten geht nicht
func _wickeln() -> void:
	_schau = kart.global_transform * RAND; elias.look_at_point = _schau; band.lage = 0.02; band.visible = true; elias.reach(1, _er, 0.85); elias.reach(0, _halt, 0.6); await warte(1.4); await sag("ek_2", elias); _wickelt = true; halten.aktiv = true; ui.goal("Halt das Band fest")
	await bis(func() -> bool: return band.lage >= 1.0, 20.0); _wickelt = false; ui.goal(""); halten.aktiv = false; Tat.ton(halten, "wischen", -8.0); elias.reach(1, null, 0.5); await warte(1.6); await sag("ek_3", elias); await warte(2.4)


func _sagt() -> void:
	elias.look_at_point = kart.global_transform * Vector3(0, 0.45, -0.9); _schau = elias.eyes(); await sag("ek_4", elias); await warte(2.6); await sag("ek_5", elias); await warte(2.4)
	var z := Node3D.new(); add_child(z); var auf := kart.global_transform * Transform3D(Mensch._hand_frame(Vector3(-0.9, -0.1, -0.1), Vector3(0, -1, 0)), RAND + Vector3(-0.02, 0.17, -0.02)); z.global_transform = auf; elias.look_at_point = kart.global_transform * RAND; elias.reach(1, z, 0.95); _schau = z.global_position; await warte(0.9)
	for i in 2: var t := create_tween(); t.tween_property(z, "global_position", auf.origin - Vector3(0, 0.095, 0), 0.09); await t.finished; Tat.ton(z, "klopfer", 0.0, 0.85); t = create_tween(); t.tween_property(z, "global_position", auf.origin, 0.16); await t.finished; await warte(0.18)
	elias.reach(1, null, 0.4); await warte(1.0); klopf.aktiv = true; ui.goal("Klopf zurück"); await bis(func() -> bool: return klopf.getan, 14.0); ui.goal(""); klopf.aktiv = false; await warte(2.8)


## Er steht auf und geht zurück zu Rolf
func _geht() -> void:
	elias.reach(0, null, 0.4); elias.take("stand", 2.2); _schau = elias.eyes() + Vector3(0, 0.5, 0); await warte(1.8); _schau = elias.eyes(); elias.look_at_point = kart.global_transform * Vector3(0, 0.6, 0.2); await warte(0.8); await sag("ek_6", elias); await warte(1.0)
	elias.look_at_point = Vector3.INF; schulter.aktiv = true; ui.goal("Halt ihn fest"); elias.walk(Vector3(-6.6, 0, -0.95), 0.10, 0.8); await bis(func() -> bool: _schau = elias.eyes(); return elias.global_position.distance_to(sp.kopf.global_position) > 3.4, 9.0); ui.goal(""); schulter.aktiv = false; rolf.look_to = elias
	create_tween().tween_property(_abend, "volume_db", -60.0, 9.0); await bis(func() -> bool: _schau = elias.eyes(); return false, 2.5); await dunkel(6.0); await warte(2.0)
