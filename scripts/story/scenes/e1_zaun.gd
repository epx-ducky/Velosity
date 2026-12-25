extends Szene
## Ende 1, viele Jahre später. Rolfs Kartbahn, Rolfs Stoppuhr, daneben sein leerer Klappstuhl. Zeit stoppen, zwei Becher einschenken, das alte Kissen weitergeben, zweimal klopfen.

var uhr: Uhr
var krone := Krone.new()
var kart: AltesKart
var kind: Mensch
var nora: Mensch
var kanne: Taten.Ding
var guss: Array[Taten.Platz] = []
var becher: Array[MeshInstance3D] = []
var strahl := MeshInstance3D.new()
var kissen: Taten.Ding
var sitz: Taten.Platz
var helm: MeshInstance3D
var helmziel := Taten.Klopf.new()
var _abend := AudioStreamPlayer.new()
var _links := false

const RUNDE := [Vector3(-64, 0, -6.4), Vector3(-30, 0, -5.6), Vector3(-10, 0, -4.7), Vector3(-2, 0, -4.6), Vector3(8, 0, -5.2), Vector3(30, 0, -6.4), Vector3(64, 0, -6.6)]
const HEREIN := [Vector3(-64, 0, -6.4), Vector3(-30, 0, -5.6), Vector3(-10, 0, -4.9), Vector3(-2, 0, -5.0), Vector3(2.4, 0, -5.2), Vector3(4.9, 0, -4.2), Vector3(4.7, 0, -2.1), Vector3(3.0, 0, -1.05), Vector3(1.4, 0, -0.93), Vector3(0.0, 0, -0.92)]
const HINAUS := [Vector3(0.0, 0, -0.92), Vector3(-1.6, 0, -0.95), Vector3(-3.4, 0, -1.25), Vector3(-4.7, 0, -2.6), Vector3(-4.7, 0, -4.2), Vector3(-3.3, 0, -5.0), Vector3(-1.4, 0, -5.0), Vector3(6, 0, -5.2), Vector3(26, 0, -6.2), Vector3(64, 0, -6.6)]
const LINIE := -1.8


## Rolfs Stoppuhr liegt die ganze Zeit in der linken Hand. Am Bildschirm hält die Hand sie vor die Augen
class Uhr extends Taten.Ding:
	var sp: Spieler
	var hoch := 1.0 ## 1 = vor den Augen, 0 = neben dem Körper
	var nah := 0.0 ## 1 = mitten im Blick
	var laeuft := false
	var zeit := 0.0
	var zeiger := Node3D.new()
	var klein := Node3D.new()
	var ticken := AudioStreamPlayer3D.new()

	func _init() -> void:
		super(); add_child(Ort.teil("stoppuhr")); griff_form = 0.42; stumm = true; var b := MeshInstance3D.new(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 48: for k: int in [-1, i + 1, i]: var p := Vector2.ZERO if k < 0 else Vector2.from_angle(TAU * k / 48.0); st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5, 0.5) + p * 0.5); st.add_vertex(Vector3(p.x, 0, p.y) * 0.0240)
		b.mesh = st.commit(); var s := StandardMaterial3D.new(); s.albedo_texture = load(Ort.DIR + "t_uhr.jpg"); s.roughness = 0.35; s.cull_mode = BaseMaterial3D.CULL_DISABLED; b.material_override = s; b.position.y = 0.0048; add_child(b)
		for a: Array in [[zeiger, 0.0225, 0.0009, Vector3(0, 0.0058, 0), Color(0.55, 0.05, 0.03)], [klein, 0.0036, 0.0006, Vector3(0, 0.0053, 0.0080), Color(0.05, 0.05, 0.05)]]:
			var m := MeshInstance3D.new(); var q := BoxMesh.new(); q.size = Vector3(a[2], 0.0004, a[1] * 1.22); m.mesh = q; m.position.z = -a[1] * 0.39; var c := StandardMaterial3D.new(); c.albedo_color = a[4]; m.material_override = c; (a[0] as Node3D).add_child(m); add_child(a[0]); (a[0] as Node3D).position = a[3]
		ticken.stream = StoryTalk.sound("ticken"); if ticken.stream is AudioStreamOggVorbis: (ticken.stream as AudioStreamOggVorbis).loop = true
		ticken.bus = "Effekte"; ticken.unit_size = 1.2; ticken.volume_db = -10.0; add_child(ticken)
	const LAGE := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)), Vector3(0, -0.006, -0.030)) ## im Handteller, Zifferblatt nach außen, Krone zu den Fingern
	func _ort(h: Hand) -> Transform3D:
		if sp.vr: return h.zeiger
		var k := sp.kopf.global_transform.orthonormalized(); var auf := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)).rotated(Vector3.RIGHT, -0.35).rotated(Vector3.BACK, -0.10), Vector3(-0.150, -0.145, -0.42)); auf.origin = auf.origin.lerp(Vector3(-0.035, -0.055, -0.36), nah); return k * auf.interpolate_with(Transform3D(auf.basis.rotated(Vector3.RIGHT, -0.8), Vector3(-0.26, -0.36, -0.36)), 1.0 - hoch)
	func sitz(h: Hand) -> Transform3D: return _ort(h)
	func griff(h: Hand) -> Transform3D: return global_transform.orthonormalized() if h == null else _ort(h)
	func nimm(_h: Hand) -> void: pass
	func lass(_h: Hand) -> void: pass
	func halte(_h: Hand, _delta: float) -> void: pass
	func _process(delta: float) -> void:
		var h := sp.haende[0]; if not sp.vr and h.haelt == null: h.haelt = self; hand = h
		global_transform = h._sicht * LAGE; if laeuft: zeit += delta
		zeiger.rotation.y = -TAU * zeit / 60.0; klein.rotation.y = -TAU * zeit / 900.0
	func druecke() -> void:
		laeuft = not laeuft; if laeuft: zeit = 0.0; ticken.play()
		else: ticken.stop()
		sp.haende[0].ruck(0.5, 0.05)


## Am Bildschirm hängt die Uhr am Blick, zielen ginge nicht: Der Klick drückt sie, egal wohin man schaut
class Krone extends Taten.Knopf:
	var sp: Spieler
	func griff(h: Hand) -> Transform3D: return global_transform if h or sp.vr else sp.kopf.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.5))


func baue() -> void:
	ort = Ort.new("kartplatz", ctx.quest); add_child(ort); var a := ort.punkt("spieler"); sp.stell(Vector3(a.x, 0, a.z), 0.0, 1.20); sp.grenze = 2.1
	for h: Hand in Hand.alle: h.aermel(Color(0.045, 0.06, 0.085))
	kart = AltesKart.new(Color(0.88, 0.56, 0.05), 27); add_child(kart); kart.position = RUNDE[0]; kind = mensch("kind", Vector3.ZERO); kart.fahrer(kind); kind.look_to = null
	helm = Ort.teil("helm"); _farbe(helm, "helm_orange", Color(0.72, 0.73, 0.70)); _farbe(helm, "streifen_hell", Color(0.10, 0.32, 0.20)); kind.helm(helm, 0.94)
	var n := ort.punkt("nora"); nora = mensch("nora_gross", n, 0.25, "gebeugt"); _farbe_mensch(nora, Color(0.36, 0.13, 0.08)); nora.look_to = null; nora.snap("arme"); nora.look_at_point = Vector3(-8, 0.6, -6)
	_baue_uhr(); _baue_kanne(); _baue_kissen(); helmziel.zahl = 2; helmziel.klang = "klopfer"; helmziel.weite = 0.19; stell_auf(helmziel, "helm", Transform3D.IDENTITY, "auf den Helm klopfen")
	_abend.stream = StoryTalk.sound("abend"); if _abend.stream is AudioStreamOggVorbis: (_abend.stream as AudioStreamOggVorbis).loop = true
	_abend.bus = "Effekte"; _abend.volume_db = -13.0; add_child(_abend)


func _farbe(m: MeshInstance3D, was: String, c: Color) -> void: for i in m.mesh.get_surface_count(): if m.mesh.surface_get_material(i).resource_name.get_slice(".", 0) == was: var s: StandardMaterial3D = m.get_surface_override_material(i).duplicate(); s.albedo_color = c; m.set_surface_override_material(i, s)
func _farbe_mensch(p: Mensch, c: Color) -> void: for m: MeshInstance3D in p.find_children("huelle*", "MeshInstance3D", true, false): var s: StandardMaterial3D = m.get_surface_override_material(0).duplicate(); s.albedo_texture = null; s.albedo_color = c; m.set_surface_override_material(0, s)


func _baue_uhr() -> void:
	uhr = Uhr.new(); uhr.sp = sp; uhr.name = "uhr"; uhr.process_priority = 5; add_child(uhr); krone.sp = sp; krone.stumm = not sp.vr; krone.weite = 0.07; krone.klang = "knopf"; krone.zahl = 1; krone.name = "krone"; krone.hinweis = "Stoppuhr drücken"; uhr.add_child(krone); krone.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, -0.040)); krone.gedrueckt.connect(func() -> void: uhr.druecke())


## Die Kanne steht auf der Kiste zwischen den Stühlen, dazu zwei Becher
func _baue_kanne() -> void:
	var k := ort.punkt("kiste"); kanne = ding("kanne", Ort.teil("thermos"), Transform3D(Basis.IDENTITY, k + Vector3(-0.115, 0, 0.075)), [Transform3D(Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)).orthonormalized(), Vector3(-0.045, 0.12, 0))], "Kanne nehmen"); kanne.griffe[0] = Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(-0.045, 0.12, 0.0)); kanne.in_hand = kanne.griffe[0].affine_inverse(); kanne.weite = 0.20; kanne.vor = Vector3(0.14, -0.20, -0.46)
	var d := Ort.teil("thermosdeckel"); add_child(d); d.position = k + Vector3(-0.13, 0.0, -0.09)
	for i in 2:
		var o := k + [Vector3(-0.015, 0, -0.045), Vector3(0.125, 0, 0.005)][i] as Vector3; var b := Ort.teil("becher"); add_child(b); b.position = o; b.rotation.y = [2.6, 0.5][i]; becher.append(b); _voll(b, false); var r := Vector3(0.93, -0.37, 0.0).normalized()
		var p := platz("guss%d" % i, Transform3D(Basis(Vector3(r.y, -r.x, 0), r, Vector3(0, 0, 1)), o + Vector3(-0.012, 0.150, 0) - r * 0.232), ["kanne"], 0.30); p.selbst = true; p.klang = ""; p.hinweis = "einschenken"; guss.append(p)
	var z := CylinderMesh.new(); z.top_radius = 0.0045; z.bottom_radius = 0.003; z.height = 0.10; strahl.mesh = z; var s := StandardMaterial3D.new(); s.albedo_color = Color(0.09, 0.045, 0.02); s.roughness = 0.1; strahl.material_override = s; add_child(strahl); strahl.visible = false


func _voll(b: MeshInstance3D, an: bool) -> void:
	for i in b.mesh.get_surface_count(): if b.mesh.surface_get_material(i).resource_name.get_slice(".", 0) == "oel": var s := StandardMaterial3D.new(); s.albedo_color = Color(0.05, 0.026, 0.012) if an else Color(0, 0, 0, 0); s.roughness = 0.08; s.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if an else BaseMaterial3D.TRANSPARENCY_ALPHA; b.set_surface_override_material(i, s)


func _baue_kissen() -> void:
	var s := ort.punkt("stuhl"); var wo := Transform3D(Basis(Vector3.UP, -0.10) * Basis(Vector3.RIGHT, 0.06), s + Vector3(0, 0.045, 0.0)); kissen = ding("kissen", Ort.teil("kissen"), wo, [Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(-0.19, 0, 0.03)), Transform3D(Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)), Vector3(0.19, 0, 0.03))], "Kissen nehmen"); kissen.weite = 0.28; kissen.vor = Vector3(0.18, -0.26, -0.52)
	sitz = platz("sitz", Transform3D.IDENTITY, ["kissen"], 0.45); sitz.fern = 2.3; sitz.selbst = true; sitz.klang = "wischen"; sitz.hinweis = "in den Sitz legen"


func _process(delta: float) -> void:
	super(delta); if kart == null: return
	if helmziel.aktiv: helmziel.global_position = (kind.skel.get_node("Helm") as Node3D).global_position + Vector3(0, 0.13, 0.03)
	var z := sp.haende[0].ctl != null and sp.haende[0].ctl.get_float("trigger") > 0.6; if z and not _links and krone.aktiv: krone.druck() # Daumen der linken Hand
	_links = z


# ------------------------------------------------------------ Ablauf
func spiel() -> void:
	_abend.play(); await _erste(); await _kaffee(); await _zweite(); await _kissen(); await _klopfen(); await _los(); ergebnis.merge({"zaun": true})


func _stoppen(ziel: String) -> void: krone.neu(); krone.aktiv = true; ui.goal(ziel); await bis(func() -> bool: return krone.getan); krone.aktiv = false; ui.goal("")
func _kommt(x: float) -> bool: return kart.position.x > x


func _erste() -> void:
	kart.fahr(RUNDE, 13.5, false, 13.5); _schau = Vector3(-5.0, 0.7, -5.0); hell(3.5); kart.wunsch = 9.0; await bis(func() -> bool: return _kommt(-34.0), 12.0); kart.wunsch = 13.5; await bis(func() -> bool: return _kommt(-20.0), 12.0); await _stoppen("Stopp die Zeit"); await warte(1.6)


## Zwei Becher. Einer davon steht vor dem leeren Stuhl
func _kaffee() -> void:
	_schau = kanne.global_position; create_tween().tween_property(uhr, "hoch", 0.0, 0.8)
	for i in 2:
		guss[i].aktiv = true; kanne.neu(); await beim([kanne], [], [], "Schenk ein" if i == 0 else "Noch einer"); guss[i].aktiv = false; kanne.aktiv = false; await warte(0.25)
		strahl.position = becher[i].position + Vector3(0.006, 0.105, 0); strahl.visible = true; Tat.ton(becher[i], "einschenken", -4.0); await warte(0.9); _voll(becher[i], true); await warte(0.9); strahl.visible = false; guss[i].ding = null; kanne.platz = null
		if i == 0: kanne.heim = kanne.global_transform
	var k := ort.punkt("kiste") + Vector3(-0.115, 0, 0.075); var t := create_tween(); t.tween_property(kanne, "global_transform", Transform3D(Basis.IDENTITY, k), 0.7).set_trans(Tween.TRANS_SINE); await t.finished; Tat.ton(kanne, "ablegen", -8.0); _schau = becher[1].global_position; await warte(1.4)


func _zweite() -> void:
	kart.fahr(HEREIN, 13.5, true, 13.5); _schau = Vector3(-5.0, 0.7, -5.0); create_tween().tween_property(uhr, "hoch", 1.0, 0.8); await bis(func() -> bool: return _kommt(-22.0), 12.0); kart.wunsch = 9.0; await _stoppen("Stopp die Zeit"); kart.wunsch = 4.2
	_schau = Vector3(3.0, 0.7, -3.0); if kart.kurve: await bis(func() -> bool: return kart.kurve == null, 25.0)
	kart.motor = false; kind.look_to = sp.kopf; await warte(1.0); await _helm_ab(); _schau = kind.eyes(); await sag("za_1", kind)
	if sp.vr: _schau = uhr.global_position; ui.goal("Sieh auf die Uhr"); var seit := [0.0]; await bis(func() -> bool: seit[0] += get_process_delta_time() if (-sp.kopf.global_basis.z).angle_to(uhr.global_position - sp.kopf.global_position) < 0.36 else 0.0; return seit[0] > 1.6, 15.0)
	else: for i in 2: create_tween().tween_property(uhr, "nah", 1.0, 0.45).set_trans(Tween.TRANS_SINE); await warte(1.5); create_tween().tween_property(uhr, "nah", 0.0, 0.45).set_trans(Tween.TRANS_SINE); await warte(0.7) # am Bildschirm sieht er wirklich zweimal hin
	ui.goal(""); _schau = kind.eyes(); kind.smile(0.35); await warte(0.6); await sag("za_2", kind); await warte(1.4); nora.look_to = kind; nora.smile(0.35); await nora.turn(1.1); await sag("za_3", nora); kind.mood = {}; await warte(0.8); await sag("za_4", kind); await warte(0.6)


## Helm vom Kopf auf den Schoß, mit beiden Händen
func _helm_ab() -> void:
	for i in 2: var n := Node3D.new(); helm.add_child(n); var s := 1.0 if i else -1.0; n.transform = Transform3D(Basis(Vector3(0, s, 0), Vector3(s, 0, 0), Vector3(0, 0, -1)).orthonormalized(), Vector3(0.135 * s, 0.06, 0.04)); n.name = "griff%d" % i; kind.reach(i, n, 0.35)
	await warte(0.55); helm.reparent(kart.koerper()); kind.helm(null); var t := create_tween(); t.tween_property(helm, "position", helm.position + Vector3(0, 0.24, -0.05), 0.5).set_trans(Tween.TRANS_SINE); t.tween_property(helm, "transform", _schoss(), 0.7).set_trans(Tween.TRANS_SINE); Tat.ton(helm, "wischen", -8.0); await t.finished
func _schoss() -> Transform3D: return Transform3D(Basis(Vector3.UP, 0.15) * Basis(Vector3.RIGHT, -0.12), Vector3(0.0, 0.34, 0.10))


func _helm_auf() -> void:
	var a := kind.skel.get_node("Helm") as Node3D; var t := create_tween(); var oben := kart.koerper().global_transform.affine_inverse() * a.global_transform * kind.helmort(0.94); t.tween_property(helm, "transform", oben.translated(Vector3(0, 0.24, -0.03)), 0.7).set_trans(Tween.TRANS_SINE); t.tween_property(helm, "transform", oben, 0.45).set_trans(Tween.TRANS_SINE); await t.finished
	kind.helm(helm, 0.94); Tat.ton(helm, "ablegen", -8.0); await warte(0.3); kart.lenkt(kind)


func _kissen() -> void:
	await dunkel(0.7); for i in 2: kind.reach(i, null, 0.5)
	kind.reparent(self); kind.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.66), Vector3(1.55, 0, -0.95)); kind.snap("stand"); (kind.get_node("Fleck") as Node3D).visible = true; helm.transform = Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.0, 0.20, -0.45)); uhr.hoch = 0.0
	sp.stell(Vector3(-0.16, 0, -0.02), -0.25, 1.12); sitz.global_transform = kart.koerper().global_transform * Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, 0.215, 0.36)); _schau = kissen.global_position; await warte(0.3); await hell(0.9)
	kissen.gegriffen.connect(func() -> void: sag("za_5", kind), CONNECT_ONE_SHOT); sitz.aktiv = true; await beim([kissen], [], [], "Leg das Kissen in den Sitz"); sitz.aktiv = false; kissen.aktiv = false; _schau = kind.eyes(); kind.smile(0.5); await warte(1.6)
	await dunkel(0.7); kart.fahrer(kind); kind.position.y += 0.055; kissen.reparent(kart.koerper()); kind.mood = {}; helm.transform = _schoss(); for i in 2: kind.reach(i, helm.get_node("griff%d" % i) as Node3D, 0.35)
	kind.look_to = sp.kopf; _schau = kind.eyes(); await warte(0.4); await hell(0.9); await warte(1.2)


func _klopfen() -> void:
	await sag("za_6", kind); var g := await talk.gesture(7.0); ergebnis.kopf = g; await warte(0.5); await sag("za_7b" if g > 0 else "za_7a" if g < 0 else "za_7c", kind); await warte(0.8); kind.look_to = null; kind.look_at_point = kart.global_transform * Vector3(0, 0.6, -3.0); await _helm_auf(); await warte(0.6)
	helmziel.global_position = (kind.skel.get_node("Helm") as Node3D).global_position + Vector3(0, 0.13, 0.03); _schau = helmziel.global_position; await beim([helmziel], [], [], "Klopf zweimal auf den Helm"); kind.look_to = sp.kopf; await warte(1.6); await sag("za_8", kind)
	await warte(2.6); kind.look_to = null; kind.look_at_point = ort.punkt("stuhl") + Vector3(0, 0.3, 0); _schau = ort.punkt("stuhl"); await warte(3.0)


## Danach redet niemand mehr. Das Kind fährt los, der Spieler drückt die Uhr
func _los() -> void:
	kind.look_at_point = Vector3.INF; kind.look_to = null; kart.motor = true; await warte(1.2); _schau = kart.global_position; await dunkel(0.8); var a := ort.punkt("spieler"); sp.stell(Vector3(a.x, 0, a.z), 0.30, 1.20); nora.look_to = null; nora.look_at_point = Vector3(-4, 0.6, -5); uhr.hoch = 1.0; kart.fahr(HINAUS, 3.2, false, 1.5); _schau = Vector3(-4.0, 0.6, -3.0); await hell(0.8)
	await bis(func() -> bool: return kart.gefahren > 9.0, 14.0); kart.wunsch = 13.5; krone.neu(); krone.aktiv = true; ui.goal("Stopp die Zeit"); await bis(func() -> bool: return krone.getan or kart.kurve == null); krone.aktiv = false; ui.goal(""); _schau = Vector3(8, 0.7, -5.4); await warte(3.4); _schau = becher[1].global_position; await dunkel(4.5); await warte(2.5)
