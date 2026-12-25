extends Szene
## Ende 1, die Daten der letzten Kurve. Der Spieler schiebt die Zeit mit der Hand vor und zurück, Mila sagt, was die Kurven zeigen.

var mila: Mensch
var zeit := Taten.Zug.new()
var aus := Taten.Knopf.new()
var bild := Bild.new()
var licht := OmniLight3D.new()
var _netz := MeshInstance3D.new()
var _stoff := StandardMaterial3D.new()
var _luefter := AudioStreamPlayer.new()


## Zwei Lenkkurven und darunter die Kurve von oben. t = gezeigte Zeit, weit = so weit war der Spieler schon
class Bild extends Control:
	const GR := Vector2(1400, 420)
	const ER := Color(0.25, 0.55, 1.0)
	const DU := Color(1.0, 0.45, 0.08)
	const GRAU := Color(0.42, 0.47, 0.53)
	const ENDE := 0.885 ## hier hört seine Kurve auf
	var t := 0.0
	var weit := 0.0
	var _font: Font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf") if ResourceLoader.exists("res://assets/fonts/BarlowCondensed-SemiBold.ttf") else ThemeDB.fallback_font

	static func lenk(u: float, er: bool) -> float:
		var x := 0.10 * sin(u * 31.0 + (1.3 if er else 0.0)) * (1.0 - smoothstep(0.55, 0.62, u)) + 0.05 * sin(u * 83.0 + (0.4 if er else 2.0)) + 0.18 * smoothstep(0.30, 0.45, u)
		return x + (0.95 * smoothstep(0.640, 0.672, u) * (1.0 - 0.25 * smoothstep(0.75, 0.88, u)) if er else 0.62 * smoothstep(0.715, 0.76, u) * (1.0 - 1.35 * smoothstep(0.83, 0.93, u)))
	static func quer(u: float, er: bool) -> float: return (-17.0 - 62.0 * smoothstep(0.655, 0.885, u)) if er else (17.0 - 34.0 * smoothstep(0.73, 0.86, u) + 20.0 * smoothstep(0.90, 1.0, u))
	func _process(_d: float) -> void: queue_redraw()
	func _wort(s: String, p: Vector2, px: int, c: Color) -> void: draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
	func _strasse(u: float, q: float) -> Vector2: var w := -0.55 * smoothstep(0.25, 1.0, u); return Vector2(90 + u * 1220, 330 + 70.0 * w * u + q * cos(w * 0.5))
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, GR), Color(0.010, 0.013, 0.018)); for i in 13: draw_line(Vector2(90 + i * 101.6, 40), Vector2(90 + i * 101.6, 225), Color(0.07, 0.085, 0.10), 1.0)
		draw_line(Vector2(90, 160), Vector2(1310, 160), Color(0.13, 0.15, 0.18), 1.5); _wort("LENKWINKEL", Vector2(90, 30), 22, GRAU); _wort("SPATZ", Vector2(250, 30), 24, DU); _wort("VARGA", Vector2(330, 30), 24, ER)
		_wort("MONTE VELORA   LETZTE RUNDE   LETZTE KURVE", Vector2(860, 30), 22, GRAU)
		for er: bool in [false, true]:
			var p := PackedVector2Array(); var h := minf(weit, ENDE) if er else weit
			for i in 401: var u := i / 400.0; if u <= h: p.append(Vector2(90 + u * 1220, 160 - 88.0 * lenk(u, er)))
			if p.size() > 1: draw_polyline(p, ER if er else DU, 3.5, true)
		var x := 90 + t * 1220; draw_line(Vector2(x, 40), Vector2(x, 225), Color(0.9, 0.92, 0.95, 0.8), 2.0)
		if weit > 0.76: draw_line(Vector2(90 + 0.645 * 1220, 205), Vector2(90 + 0.720 * 1220, 205), Color.WHITE, 2.0); for u: float in [0.645, 0.720]: draw_line(Vector2(90 + u * 1220, 196), Vector2(90 + u * 1220, 214), Color.WHITE, 2.0)
		if weit > 0.76: _wort("0,3 s", Vector2(90 + 0.735 * 1220, 212), 24, Color.WHITE)
		for q: float in [-92.0, 58.0]: draw_polyline(PackedVector2Array(range(61).map(func(i: int) -> Vector2: return _strasse(i / 60.0, q))), Color(0.30, 0.33, 0.37), 3.0, true)
		if t > 0.52: var w := _strasse(0.875, 14.0); draw_set_transform(w, 1.1); draw_rect(Rect2(-20, -8, 40, 16), Color(0.75, 0.70, 0.15) if fmod(Time.get_ticks_msec() * 0.001, 0.8) < 0.5 else Color(0.35, 0.33, 0.10)); draw_set_transform(Vector2.ZERO)
		for er: bool in [false, true]:
			var u := minf(t, ENDE) if er else t; var spur := PackedVector2Array(); for i in 121: var v := i / 120.0 * u; spur.append(_strasse(v, quer(v, er)))
			if spur.size() > 1 and u > 0.01: draw_polyline(spur, (ER if er else DU) * Color(1, 1, 1, 0.45), 2.0, true)
			var o := _strasse(u, quer(u, er)); var r := (_strasse(u + 0.01, quer(u + 0.01, er)) - o).angle(); draw_set_transform(o, r); draw_rect(Rect2(-17, -6, 34, 12), ER if er else DU); draw_set_transform(Vector2.ZERO)


func baue() -> void:
	ort = Ort.new("box", ctx.quest); add_child(ort); ort.licht(0.16, 0.10); ort.umgebung.background_color = Color(0.004, 0.005, 0.010); sp.stell(Vector3(0.0, 0, 2.52), PI, 1.60); sp.grenze = 1.6; sp.gesichtslicht.light_energy = 0.10; sp.nahlicht.visible = false
	mila = mensch("mila", Vector3(0.86, 0, 2.62), PI - 0.45, "stand"); mila.look_to = null; mila.look_at_point = Vector3(0, 1.6, 3.5); mila.mood = {"trauer": 0.5}
	var v := SubViewport.new(); v.size = Vector2i(Bild.GR); v.disable_3d = true; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(v); bild.size = Bild.GR; v.add_child(bild)
	var r := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(2.44, 0.76, 0.05); r.mesh = b; r.layers = 2; var s := StandardMaterial3D.new(); s.albedo_color = Color(0.02, 0.02, 0.023); s.roughness = 0.4; r.material_override = s; add_child(r); r.position = Vector3(0, 1.62, 3.50)
	var q := QuadMesh.new(); q.size = Vector2(2.38, 0.714); _netz.mesh = q; _netz.layers = 2; _stoff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _stoff.albedo_texture = v.get_texture(); _netz.material_override = _stoff; add_child(_netz); _netz.position = Vector3(0, 1.62, 3.472); _netz.rotation.y = PI
	licht.light_color = Color(0.60, 0.74, 1.0); licht.light_energy = 0.55; licht.omni_range = 4.0; licht.position = Vector3(0.1, 1.55, 3.15); add_child(licht)
	_luefter.stream = StoryTalk.sound("werkstatt"); _luefter.bus = "Effekte"; _luefter.volume_db = -30.0; add_child(_luefter); if _luefter.stream is AudioStreamOggVorbis: (_luefter.stream as AudioStreamOggVorbis).loop = true
	_baue_regler()


## Schieber auf der Werkbank, dazu ein Knopf für den Bildschirm
func _baue_regler() -> void:
	var dunkel_ := StandardMaterial3D.new(); dunkel_.albedo_color = Color(0.03, 0.03, 0.034); dunkel_.roughness = 0.5; var hell_ := StandardMaterial3D.new(); hell_.albedo_color = Color(0.55, 0.56, 0.58); hell_.metallic = 0.7; hell_.roughness = 0.35; var rot := StandardMaterial3D.new(); rot.albedo_color = Color(0.5, 0.03, 0.02); rot.roughness = 0.4
	for z: Array in [[Vector3(0.78, 0.035, 0.13), Vector3(0, 0.9625, 3.10), dunkel_], [Vector3(0.66, 0.004, 0.012), Vector3(0, 0.982, 3.10), hell_]]: var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = z[0]; m.mesh = b; m.material_override = z[2]; m.layers = 2; add_child(m); m.position = z[1]
	var g := Node3D.new(); for z: Array in [[Vector3(0.010, 0.03, 0.008), Vector3(0, 0.0, 0), hell_], [Vector3(0.026, 0.020, 0.055), Vector3(0, 0.022, 0), dunkel_], [Vector3(0.003, 0.021, 0.056), Vector3(0, 0.0225, 0), hell_]]: var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = z[0]; m.mesh = b; m.material_override = z[2]; m.layers = 2; g.add_child(m); m.position = z[1]
	zeit.teil = g; zeit.add_child(g); zeit.richtung = Vector3(-1, 0, 0); zeit.weg = 0.60; zeit.weite = 0.18; zeit.schwer = 0.22; zeit.griffpunkt = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.5), Vector3(0, 0.035, -0.02)); stell_auf(zeit, "zeit", Transform3D(Basis.IDENTITY, Vector3(0.30, 0.984, 3.10)), "Zeit schieben")
	var k := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.014; c.bottom_radius = 0.015; c.height = 0.014; k.mesh = c; k.material_override = rot; k.layers = 2; aus.teil = k; aus.add_child(k); aus.weite = 0.08; stell_auf(aus, "aus", Transform3D(Basis.IDENTITY, Vector3(-0.355, 0.986, 3.10)), "ausschalten")


func _process(delta: float) -> void:
	super(delta); bild.t = lerpf(bild.t, zeit.lage, 1.0 - exp(-delta * 14.0)); bild.weit = maxf(bild.weit, bild.t); mila.look_at_point = Vector3(1.0 - 2.0 * bild.t, 1.6, 3.5)


# ------------------------------------------------------------ Ablauf
func spiel() -> void:
	_luefter.play(); _schau = Vector3(0, 1.5, 3.4); await warte(1.0); hell(2.5); await warte(2.2); await sag("da_1", mila)
	await beim([zeit], [["da_2", mila], ["da_3", mila], func() -> void: await bis(func() -> bool: return bild.weit > 0.55 or zeit.getan), ["da_4", mila], ["da_5", mila]], [["da_1", mila]], "Schieb die Zeit weiter")
	await warte(2.0); await sag("da_6", mila); await warte(1.6); zeit.neu(); zeit.wahl = true; zeit.aktiv = true; talk.say("da_7", mila); await warte(8.0); mila.look_to = null; await sag("da_8", mila)
	aus.gedrueckt.connect(_dunkler, CONNECT_ONE_SHOT); await beim([aus], [], [], "Schalt es aus"); zeit.aktiv = false; await warte(3.0); await dunkel(2.5); ergebnis.merge({"daten": true})


func _dunkler() -> void: _stoff.albedo_color = Color.BLACK; licht.visible = false; _luefter.stop()
