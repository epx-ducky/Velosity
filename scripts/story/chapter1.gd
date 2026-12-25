class_name Chapter1 extends Node
## Kapitel 1 "Spatz": Limo-Rennen, Rolf, drei Lektionen, das Kartrennen, Ruth. Sätze: data/story/kapitel1.json
## Es gibt keinen Moment ohne Aufgabe: Gesprochen wird beim Fahren oder während man neben jemandem herrollt.

const YELLOW := Color(0.88, 0.56, 0.05)
const BRAKE_AT := 54.0 ## rote Reifen, Meter nach der Startlinie
const BOX := Vector2(80.0, 88.0) ## Kreidekasten
const WALK := 1.35 ## Rolfs Tempo in m/s
var g: Story
var rolf: Person
var mila: Person
var jojo: Person
var ruth: Person
var marks: Array[Node3D] = []
var _tries := 0 ## verlorene Kartrennen, die anderen werden jedes Mal etwas langsamer


func run() -> void:
	g.take_seat(g.add_kart(Kart.new("Du", YELLOW, Color(0.20, 0.24, 0.32), 27, 0.80), g.track.start - 3.0, -1.7)); g.people(false); g._air.play()
	rolf = Person.new(Color(0.10, 0.16, 0.25), 1.02, "rolf"); ruth = Person.new(Color(0.30, 0.05, 0.08), 0.96, "ruth"); mila = Person.new(Color(0.10, 0.42, 0.36), 0.83); jojo = Person.new(Color(0.12, 0.26, 0.62), 0.80)
	while true:
		var id: String = StoryBook.now.id; await call(id.replace("k1_", "_")); var p := StoryBook.after(id)
		if p.get("art") != "kart": StoryBook.finish(get_tree()); return
		StoryBook.now = p; StorySave.put("punkt", p.id) # gleiche Bahn, kein Neuladen


func _fast(sec: float) -> float: return 0.0 if g.talk.fast else sec


## Karts außer dem eigenen wegräumen, das eigene hinstellen und gleich losrollen lassen. top: Höchsttempo, solange geredet wird
func _open(s: float, x := 0.0, top := INF) -> void:
	for k: Kart in g.karts.duplicate(): if k != g.me: g.karts.erase(k); g.field.cars.erase(k); k.queue_free()
	for m in marks: m.queue_free()
	marks.clear(); g.on_step = Callable(); g.ui.goal(""); g.ui.hud(""); g.people(false); for p: Person in [rolf, ruth, mila, jojo]: p.visible = false; p.look_to = null; p.base = Person.stand()
	g.me.place(g.track.start + s, x, minf(top, 4.0)); g.me.gone = s; g.me.cap = top; g.me.limit = top; g._aim = Quaternion.IDENTITY; g.release(true)


func _dark(to: float, sec: float) -> void: await g.ui.dark(to, _fast(sec))


# ------------------------------------------------------------ Um eine Limo
func _limo() -> void:
	g.me.held = true; g._air.volume_db = -60.0; var b := AudioStreamPlayer.new(); b.stream = StoryTalk.sound("atem"); b.bus = "Stimmen"; add_child(b); b.play(); await g.wait(3.2)
	var r := AudioStreamPlayer.new(); r.stream = StoryTalk.sound("rauschen"); r.bus = "Stimmen"; r.volume_db = -14.0; add_child(r); r.play(); await g.wait(0.8); await g.say("p1"); await g.wait(0.7); b.queue_free(); r.queue_free(); await g.wait(1.2)
	await g.ui.card("WINDSCHATTEN", "", _fast(1.6)); await g.ui.card("Kapitel 1: Spatz", "Dreizehn Jahre vorher. Ein Abend im August.", _fast(2.0)); create_tween().tween_property(g._air, "volume_db", -15.0, 2.5)
	_open(-215.0, 0.6, 9.0); var m := g.add_kart(Kart.new("Mila", Color(0.05, 0.40, 0.33), Color(0.10, 0.42, 0.36), 8, 0.83), g.track.start - 210.0, -1.6); var j := g.add_kart(Kart.new("Jojo", Color(0.06, 0.19, 0.58), Color(0.12, 0.26, 0.62), 3, 0.80), g.track.start - 219.0, -1.2)
	for k: Kart in [m, j]: k.skill = 0.86 if k == m else 0.80; k.power = 0.90 if k == m else 0.86; k.lane = 0.3 if k == m else -0.4; k._plan = g.track.plan(k.lane, k.skill, 0.5); k.gone = g.here(k); k.held = false; k.go = true; k.vel = Vector2.from_angle(k.yaw) * 4.0
	g.ui.goal("Roll mit den anderen zur Startlinie"); g.on_step = func(_d: float) -> void: # nebeneinander zur Linie, die anderen warten auf dich
		m.limit = clampf(7.6 - g.ahead(m) * 0.5 + 1.0, 0.0, 10.0); j.limit = clampf(7.6 - g.ahead(j) * 0.5 - 1.5, 0.0, 10.0)
	_dark(0.0, 2.5); await g.wait(1.0); await g.say("jojo1", j.person); await g.say("mila1", m.person); await g.say("jojo2", j.person); await g.say("mila2", m.person)
	var t := 0.0; while t < _fast(3.0) and g.ahead(m) > -1.5: t += get_process_delta_time(); await get_tree().process_frame
	var cheeky := g.ahead(m) <= -1.5; StorySave.put("kissen", int(cheeky)); g.say("mila3a" if cheeky else "mila3b", m.person) # frech vorbeigezogen ist auch eine Antwort
	await g.until(func() -> bool: return g.here() > -42.0 and g.here() < 100.0); g.say("jojo3", j.person); await g.until(func() -> bool: return g.here() > -4.0 and g.here() < 100.0)
	for k in g.karts: k.gone = g.here(k); k.limit = INF; k.cap = INF
	g.on_step = Callable(); g._beep(1240.0); var won := await _duel(3); StorySave.put("limo", won); g.ui.goal("Ausrollen")
	if won: await g.say("jojo4", j.person); await g.say("mila4", m.person)
	else: await g.say("mila4b", m.person)
	await _dark(1.0, 1.2)


## Rennen über so viele Runden, true = gewonnen. Danach rollen alle aus und du behältst das Lenkrad.
func _duel(laps: int, live := Callable()) -> bool:
	var first := [null]; g.ui.goal("Gewinne das Rennen")
	while g.me.gone < laps * g.track.length:
		for k in g.karts: if first[0] == null and k.gone >= laps * g.track.length: first[0] = k
		g.ui.hud("Platz %d von %d     Runde %d von %d" % [g.rank(), g.karts.size(), clampi(int(g.me.gone / g.track.length) + 1, 1, laps), laps]); if live: live.call()
		await get_tree().process_frame
	var place := 1; for k in g.karts: if k != g.me and k.gone > g.me.gone: place += 1
	g.ui.goal(""); g.ui.hud("Platz %d" % place); g.me.cap = 8.0
	for k in g.karts: k.limit = 7.0 if k != g.me else 8.0
	g.get_tree().create_timer(3.0, false).timeout.connect(g.ui.hud.bind("")); return place == 1


# ------------------------------------------------------------ Der Mann mit der Stoppuhr
## Jemand geht neben dem Kart her, solange lines laufen. Er richtet sich nach dir: Bleibst du zurück, wartet er, ziehst du davon, ruft er.
func _stroll(who: Array, from: float, talk: Callable) -> void:
	var at := [from]; var far := [0.0]; var told := [0.0]; var pace := [0.0]; var side := [g.me.x + 1.8 if g.me.x < 1.6 else g.me.x - 1.8]
	for i in who.size(): g.put(who[i], g.road(from + 0.3 - i * 0.9, side[0] + i * 0.75), g.road(from + 5.0, side[0])); who[i].look_to = g.eye()
	g.me.cap = 2.6; g.me.limit = 1.45; var was := g.on_step
	g.on_step = func(d: float) -> void:
		var gap: float = at[0] - g.here(); var want := 0.0 if gap > 3.4 else WALK if gap > -1.5 else WALK * 1.25; pace[0] = move_toward(pace[0], want, d * 2.0); at[0] += pace[0] * d; far[0] += pace[0] * d; told[0] -= d
		if gap < -6.5 and told[0] <= 0.0: told[0] = 18.0; g.say("rolf41", rolf)
		if gap < -9.0: g.me.cap = 0.9 # er ruft dich zurück, das Kart rollt nur noch aus
		elif gap > -5.0: g.me.cap = 2.6
		g.me.limit = clampf(1.45 + (gap - 0.9) * 0.5, 0.0, 2.2); var beside: float = g.me.x + 1.8 * signf(side[0] - g.me.x); side[0] = move_toward(side[0], clampf(beside, -3.6, 3.6), d * 0.9) # er hält Abstand zum Kart, auch wenn du schlenkerst
		for i in who.size():
			var p: Person = who[i]; var out: float = side[0] + i * 0.75 * signf(side[0] - g.me.x); var pt := g.road(at[0] + 0.3 - i * 0.9, out); p.global_position = pt; var to := g.road(at[0] + 6.0, out); to.y = pt.y; p.look_at(to, Vector3.UP); p.base = Story.stride(far[0] + i * 0.4) if pace[0] > 0.15 else Person.stand()
	await talk.call(); g.on_step = was


func _rolf() -> void:
	_open(-128.0, -0.8, 9.0); g.put(rolf, g.road(-78.0, 1.9), g.road(-100.0, -0.8)); rolf.base = Person.watch(); rolf.look_to = g.eye(); _dark(0.0, 1.8); g.ui.goal("Halt bei dem Mann mit der Stoppuhr")
	g.on_step = func(_d: float) -> void: var left := maxf(-79.0 - g.here(), 0.0); g.me.cap = clampf(0.5 + left * 0.35, 1.2, 9.0); g.me.limit = g.me.cap
	await g.until(func() -> bool: return g.here() > -98.0); g.say("rolf1", rolf); await g.until(func() -> bool: return g.here() > -82.0 and g.talk.quiet()); g.ui.goal("Roll neben ihm her")
	await _stroll([rolf], -78.0, func() -> void:
		await g.say("rolf40", rolf); await g.say("rolf2", rolf); await g.say("rolf3", rolf); var a := await g.talk.gesture(5.0); await g.say("rolf4a" if a > 0 else "rolf4b" if a < 0 else "rolf4c", rolf)
		await g.say("rolf5", rolf); a = await g.talk.gesture(5.0); StorySave.put("gelernt", a); await g.say("rolf6b" if a > 0 else "rolf6a", rolf); await g.say("rolf7", rolf))
	rolf.base = Person.stand(); rolf.look_to = null; g.put(rolf, rolf.global_position, g.yard(-24.5, 14.0)); g.ui.goal("Fahr nach Hause"); g.me.cap = 7.0; g.me.limit = 6.0
	var m := g.add_kart(Kart.new("Mila", Color(0.05, 0.40, 0.33), Color(0.10, 0.42, 0.36), 8, 0.83), g.me.s - 14.0, -1.8); m.held = false; m.go = true; m.limit = 8.0; g.on_step = func(_d: float) -> void: m.limit = clampf(g.me.vel.length() + 1.0 - g.ahead(m) * 0.8, 0.0, 9.0)
	await g.wait(2.5); await g.say("mila5", m.person); await _dark(1.0, 1.4)


# ------------------------------------------------------------ Lektionen
func _chalk(s: float, x: float, size: Vector2, round_ := true) -> StandardMaterial3D:
	var n := MeshInstance3D.new(); var c := Color(0.93, 0.92, 0.88); var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 1.0; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 0.25; n.material_override = m
	if round_: var d := CylinderMesh.new(); d.top_radius = size.x; d.bottom_radius = size.x; d.height = 0.004; d.radial_segments = 24; n.mesh = d
	else: var b := BoxMesh.new(); b.size = Vector3(size.x, 0.004, size.y); n.mesh = b
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(n); n.position = g.track.point(s, x) + Vector3(0, 0.012, 0); n.rotation.y = -g.track.heading(s) - PI * 0.5; marks.append(n); return m


func _coach(at: float, out := 1.0) -> void: g.put(rolf, g.yard(at, out), g.me.global_position); rolf.base = Person.watch(); rolf.look_to = g.me


func _linie() -> void:
	_open(-150.0, 0.0, 5.5); _coach(-2.6, 0.9); await g.ui.card("Drei Wochen lang", "jeden Abend, wenn die anderen weg sind", _fast(1.6)); _dark(0.0, 1.6); g.ui.goal("Roll zur Startlinie"); g.say("rolf10"); g.say("rolf8"); g.say("rolf9")
	var spots: Array = [] # [Meter nach der Linie, Querlage, Material, schon vorbei]
	for c: Dictionary in g.track.d.corners:
		for off: float in [-13.0, 0.0, 13.0]: var s: float = c.s + off; var x := g.track.at(g.track.d.line, s); spots.append([fposmod(s - g.track.start, g.track.length), x, _chalk(s, x, Vector2(0.42, 0)), false])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0]); await g.until(func() -> bool: return g.here() > -30.0 and g.here() < 100.0 and g.talk.quiet() or g.here() > -2.0 and g.here() < 100.0); g.me.cap = INF; g.me.limit = INF; g.me.gone = g.here()
	while true:
		for q: Array in spots: q[3] = false; q[2].albedo_color = Color(0.93, 0.92, 0.88); q[2].emission = q[2].albedo_color
		var got := [0]; g.ui.goal("Fahr eine Runde über die Kreidepunkte"); g.on_step = func(_d: float) -> void:
			for q: Array in spots:
				if not q[3] and g.me.gone >= q[0]: q[3] = true; if absf(g.me.x - q[1]) < 1.05: got[0] += 1; q[2].albedo_color = Color(0.30, 0.85, 0.42); q[2].emission = q[2].albedo_color; g._beep(900.0)
			g.ui.hud("%d von %d Punkten" % [got[0], spots.size()])
		await g.until(func() -> bool: return g.me.gone >= g.track.length - 2.0); if got[0] >= roundi(spots.size() * 0.6): break
		g.say("rolf12"); g.me.gone -= g.track.length
	g.on_step = Callable(); g.ui.goal("Ausrollen"); g.ui.hud(""); g.me.cap = 9.0; g.me.limit = 9.0; await g.say("rolf11"); await _dark(1.0, 1.0)


func _bremsen() -> void:
	_open(-128.0, 0.0, 7.0); _coach(-20.0, 0.9); _dark(0.0, 1.4); g.ui.goal("Roll zur Startlinie"); g.say("rolf13")
	for side: float in [-3.6, 3.6]:
		for k in 3: var r := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.29; c.bottom_radius = 0.29; c.height = 0.2; r.mesh = c; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.72, 0.05, 0.03); m.roughness = 0.8; r.material_override = m; g.add_child(r); r.position = g.track.point(g.track.start + BRAKE_AT, side) + Vector3(0, 0.1 + 0.205 * k, 0); marks.append(r)
	for e: float in [BOX.x, BOX.y]: _chalk(g.track.start + e, 0.0, Vector2(5.0, 0.14), false)
	for e: float in [-2.5, 2.5]: _chalk(g.track.start + (BOX.x + BOX.y) * 0.5, e, Vector2(0.14, BOX.y - BOX.x), false)
	await g.until(func() -> bool: return g.here() > -26.0)
	while true:
		g.me.cap = INF; g.me.limit = INF; g.ui.goal("Vollgas bis zu den roten Reifen, dann im Kreidekasten anhalten"); var top := [0.0]
		await g.until(func() -> bool:
			top[0] = maxf(top[0], g.me.vel.length()); g.ui.hud("%d km/h" % roundi(g.me.vel.length() * 3.6)); return g.here() > BOX.y + 10.0 or g.here() > BRAKE_AT - 25.0 and g.me.vel.length() < 0.5)
		var at := g.here(); if at > BOX.x and at < BOX.y and top[0] > 17.0: break
		g.say("rolf14" if at < BOX.x + 0.1 or top[0] <= 17.0 else "rolf15"); await _dark(1.0, 0.35); g.me.place(g.track.start - 40.0, 0.0, 6.0); _dark(0.0, 0.35)
	g.ui.hud(""); g.ui.goal(""); g.me.cap = 9.0; await g.say("rolf16"); g.ui.goal("Dreh um und fahr zurück zu Rolf"); var t := 0.0; var more := false
	while t < _fast(4.0): t += get_process_delta_time(); more = more or g.me.vel.length() > 7.5; await get_tree().process_frame
	StorySave.put("mehr", more); await g.say("rolf17b" if more else "rolf17a"); await _dark(1.0, 1.4)


func _windschatten() -> void:
	_open(-240.0, 0.0, 8.5); var r := g.add_kart(Kart.new("Rolf", Color(0.42, 0.40, 0.36), Color(0.10, 0.16, 0.25), 1, 0.98, "rolf"), g.track.start - 230.0, 0.4); r.skill = 0.80; r._plan = g.track.plan(0.0, 0.80, 0.45); r.others = []; r.held = false; r.go = true
	var near := [0.0, false, false]; _dark(0.0, 1.6); g.ui.goal("Fahr Rolf hinterher"); g.say("rolf18", r.person); g.say("rolf19", r.person)
	g.on_step = func(d: float) -> void:
		var gap := g.ahead(r) - 1.9; var top := 7.5 if not near[2] else 15.0
		r.limit = top if gap < 9.0 else top * 0.6 if gap < 40.0 else 4.0; if gap < -0.3: r.limit = 26.0
		if not near[2]: near[2] = g.talk.quiet(); g.me.cap = INF if near[2] else 9.5; g.me.limit = maxf(r.vel.length() + (gap - 2.5) * 0.8, 0.0); g.ui.goal("Bleib zehn Sekunden dicht hinter Rolf" if near[2] else "Fahr Rolf hinterher")
		else:
			if gap > -0.3 and gap < 6.0: near[0] += d
			g.me.limit = maxf(r.vel.length() + (gap - 2.5) * 0.8, 0.0); g.ui.hud("%d m Abstand     %d von 10 Sekunden" % [maxi(0, roundi(gap)), mini(10, int(near[0]))]); if near[0] > 4.0 and not near[1]: near[1] = true; g.say("rolf20")
	await g.until(func() -> bool: return near[0] >= 10.0 and near[1] and g.talk.quiet())
	g.ui.goal("Jetzt vorbei!"); g.ui.hud(""); g.me.limit = INF; r.others = g.karts; g.on_step = func(_d: float) -> void: r.limit = 13.0 if g.ahead(r) > -2.5 else 11.0
	g.say("rolf21"); await g.until(func() -> bool: return g.ahead(r) < -2.5); g.ui.goal("Fahr noch ein Stück vorne"); g.talk.music("lied"); await g.wait(0.6); await g.say("rolf22"); await g.wait(7.0)
	await _dark(1.0, 1.6); g.talk.music("")


# ------------------------------------------------------------ Das Rennen
func _rennen() -> void:
	const GAP := 3.4; var again := _tries > 0; _open(-396.0 if not again else -120.0, 1.2, 9.5); g.people(true); var grid: Array = [["Konstantin", Color(0.02, 0.16, 0.62), Color(0.05, 0.20, 0.66), 1, 0.885, 0.97], ["Finn", Color(0.70, 0.05, 0.03), Color(0.62, 0.08, 0.06), 12, 0.845, 0.93], ["Aylin", Color(0.80, 0.78, 0.74), Color(0.55, 0.55, 0.56), 44, 0.85, 0.93], ["Marek", Color(0.05, 0.33, 0.12), Color(0.08, 0.34, 0.14), 5, 0.84, 0.92], ["Lena", Color(0.42, 0.08, 0.46), Color(0.40, 0.12, 0.46), 61, 0.83, 0.91], ["Theo", Color(0.82, 0.30, 0.03), Color(0.76, 0.30, 0.06), 9, 0.82, 0.90], ["Jojo", Color(0.06, 0.19, 0.58), Color(0.12, 0.26, 0.62), 3, 0.80, 0.89]]
	for i in grid.size(): var q: Array = grid[i]; var k := g.add_kart(Kart.new(q[0], q[1], q[2], q[3], 0.78 + 0.012 * (i % 4)), g.me.s + 6.0 + (6 - i) * 5.0, -0.9 if i % 2 == 0 else 0.9); k.skill = q[4] - 0.02 * _tries; k.power = q[5]; k.lane = 0.0; k._plan = g.track.plan(0.0, k.skill, 0.5); k.held = false; k.go = true; k.vel = Vector2.from_angle(k.yaw) * 4.0; k.others = []
	g.put(rolf, g.road(-3.0 - 7 * GAP + 0.4, 3.3), g.road(-40.0, 0.0)); rolf.base = Person.watch(); rolf.look_to = g.eye(); g.put(mila, g.yard(-24.0, 0.9), g.road(-30.0, 0.0)); mila.look_to = g.me
	# Einführungsrunde: alle rollen in der Reihe, jeder hält auf seinem Platz
	g.on_step = func(_d: float) -> void:
		for i in grid.size():
			var k := g.karts[i + 1]; var left := -3.0 - i * GAP - g.here(k); k.limit = clampf(left * 0.45, 0.0, 8.0) if left > -20.0 and left < 200.0 else 8.0; k.lane = (-1.7 if i % 2 == 0 else 1.7) - g.track.at(g.track.d.line, k.s) if left < 45.0 and left > -20.0 else 0.0
			if left < 0.4 and left > -20.0: k.held = true
			if i > 0 and not k.held: var f := g.karts[i]; var gap := wrapf(f.s - k.s, -g.track.length * 0.5, g.track.length * 0.5); if gap < 4.4: k.limit = minf(k.limit, maxf(f.vel.length() + (gap - 3.0), 0.0))
		var mine := -3.0 - 7 * GAP - g.here(); g.me.limit = clampf(mine * 0.45, 0.0, 8.0) if mine > -20.0 else 8.0; var last := g.ahead(g.karts[7]); if last > 0.0 and mine > 24.0: g.me.limit = minf(g.me.limit, maxf(g.karts[7].vel.length() + last - 4.0, 0.0))
		if mine < 30.0: g.me.lane = 1.7 - g.track.at(g.track.d.line, g.me.s); g.me.cap = clampf(mine * 0.8, 1.2, 9.5)
		if last < -1.0 and mine > 30.0: g.me.cap = 5.0
	_dark(0.0, 1.6); g.ui.goal("Einführungsrunde: bleib hinter Jojo"); if not again: g.ui.card("Sonntag", "Dein erstes Rennen", _fast(1.6)); g.say("rolf42"); g.say("rolf23"); g.say("mila6"); g.say("rolf24")
	await g.until(func() -> bool: return g.here() > -70.0); g.ui.goal("Halt auf deinem Startplatz, ganz hinten rechts"); await g.until(func() -> bool: return g.here() > -29.0 and (g.me.vel.length() < 0.6 or g.here() > -25.6)); await g.until(func() -> bool: return g.talk.quiet())
	g.on_step = Callable(); for k in g.karts: k.held = true; k.vel = Vector2.ZERO; k.lane = 0.0
	g.me.place(g.track.start - 3.0 - 7 * GAP, 1.7); g.me.held = true; g.ui.goal(""); g.put(rolf, g.me.global_transform * Vector3(1.05, 0, -0.25), g.me.global_position); rolf.base = Person.reach(rolf.man.global_transform.affine_inverse() * (g._eye() * Vector3(0.12, 0.16, 0.0)))
	await g.wait(0.6); g.talk.knock(); if g.headset: g.headset.knock(0.6)
	await g.wait(1.0); if not again: g.say("rolf25", rolf)
	await g.talk.knock_back(); await g.until(func() -> bool: return g.talk.quiet()); rolf.base = Person.stand(); await g.wait(0.4); g.put(rolf, g.yard(-24.0, 2.1), g.me.global_position); rolf.base = Person.watch(); rolf.look_to = g.me
	var lanes: Array[float] = [0.0, 0.5, -0.4, 0.3, -0.6, 0.2, 0.0]
	for i in 7: var k := g.karts[i + 1]; k.lane = lanes[i]; k._plan = g.track.plan(k.lane, k.skill, 0.5); k.others = g.karts; k.limit = INF; k.gone = g.here(k)
	g.me.lane = 0.0; g.me.cap = INF; g.me.limit = INF; g.me.gone = g.here(); await g.count_down(); g.release(true)
	var told := {}; var tell := func(id: String) -> void: if not told.has(id): told[id] = true; g.say(id)
	var live := func() -> void:
		var p := g.rank(); var done := g.me.gone / g.track.length; if not g.talk.quiet(): return
		if done > 0.45 and p > 2: tell.call("rolf26")
		if p == 2 and done > 0.5: tell.call("rolf27")
		if p == 1 and done > 1.0: tell.call("rolf28")
		if done > 4.02: tell.call("mila7"); tell.call("rolf29")
	var won := await _duel(5, live)
	if won: await g.wait(3.0); await _dark(1.0, 1.6); return
	_tries += 1; await g.say("rolf30"); await _dark(1.0, 0.8); await _rennen()


# ------------------------------------------------------------ Danach
func _ende() -> void:
	_open(-170.0, -0.4, 8.0); var j := g.add_kart(Kart.new("Jojo", Color(0.06, 0.19, 0.58), Color(0.12, 0.26, 0.62), 3, 0.80), g.track.start - 172.0, 1.6); var m := g.add_kart(Kart.new("Mila", Color(0.05, 0.40, 0.33), Color(0.10, 0.42, 0.36), 8, 0.83), g.track.start - 178.0, -2.0); g.people(true)
	for k: Kart in [j, m]: k.held = false; k.go = true; k.limit = 7.0; k.lane = 1.8 if k == j else -1.8
	g.on_step = func(_d: float) -> void:
		for k: Kart in [j, m]: k.limit = clampf(g.me.vel.length() + 0.6 - g.ahead(k) * 0.6, 0.0, 9.0) if g.here() < -112.0 else 0.0
		var left := maxf(-79.0 - g.here(), 0.0); g.me.cap = clampf(0.5 + left * 0.35, 1.2, 8.0); g.me.limit = g.me.cap
	g.put(rolf, g.road(-78.0, 1.75), g.road(-100.0, 0.0)); g.put(ruth, g.road(-78.9, 2.5), g.road(-100.0, 0.0)); rolf.look_to = ruth; ruth.look_to = rolf; ruth.base = Person.stand()
	_dark(0.0, 2.0); g.ui.goal("Roll zu Rolf"); await g.wait(1.0); g.say("jojo5", j.person); await g.until(func() -> bool: return g.here() > -83.0 and g.talk.quiet()); g.ui.goal("Roll neben den beiden her")
	await _stroll([rolf, ruth], -78.0, func() -> void:
		await g.say("ruth1", ruth); await g.say("rolf31", rolf); await g.say("ruth2", ruth); await g.say("rolf32", rolf); await g.say("ruth3", ruth); await g.say("ruth4", ruth); await g.talk.gesture(3.0); await g.say("rolf33", rolf); await g.say("ruth5", ruth))
	ruth.base = Person.stand(); g.people(false); g.ui.goal("Roll mit Rolf zur Halle"); g.talk.music("lied")
	await _stroll([rolf], g.here() + 1.0, func() -> void:
		await g.say("rolf34", rolf); await g.wait(1.5); rolf.look_to = null; await g.say("rolf35", rolf); rolf.look_to = g.eye(); await g.wait(1.0); await g.say("rolf36", rolf))
	g.me.cap = 2.6; await _dark(1.0, 3.0); await g.ui.card("Sechs Jahre später klingelt das Telefon.", "", _fast(2.6)); await g.ui.card("Ende von Kapitel 1", "", _fast(1.6))
