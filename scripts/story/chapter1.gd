class_name Chapter1 extends Node
## Kapitel 1 "Spatz": Limo-Rennen, Rolf, drei Lektionen, das Kartrennen, Ruth. Sätze: data/story/kapitel1.json

const POINTS: Array[String] = ["", "rolf", "linie", "bremsen", "windschatten", "rennen", "ende"]
const NAMES := {"": "Limo-Rennen", "rolf": "Der Mann mit der Stoppuhr", "linie": "Lektion 1: Linie", "bremsen": "Lektion 2: Bremsen", "windschatten": "Lektion 3: Windschatten", "rennen": "Das Rennen", "ende": "Danach"}
const YELLOW := Color(0.88, 0.56, 0.05)
const BRAKE_AT := 54.0 ## rote Reifen, Meter nach der Startlinie
const BOX := Vector2(80.0, 88.0) ## Kreidekasten
var g: Story
var rolf: Person
var mila: Person
var jojo: Person
var ruth: Person
var marks: Array[Node3D] = []


func run(from: String) -> void:
	var i := maxi(POINTS.find(from), 0); g.take_seat(g.add_kart(Kart.new("Du", YELLOW, Color(0.20, 0.24, 0.32), 27, 0.80), g.track.start - 3.0, -1.7)); g.people(false); g._air.play(); _cast()
	if i == 0: await _prologue()
	for k in range(i, POINTS.size()):
		if k: g.save(POINTS[k])
		await call(["_soda", "_meet", "_line", "_brake", "_tow", "_race", "_after"][k])
	g.save("fertig"); g.leave()


func _cast() -> void:
	rolf = g.put(Person.new(Color(0.10, 0.16, 0.25), 1.02, "rolf"), g.yard(5.0, 1.0), g.yard(5.0, -8.0)); rolf.base = Person.watch(); rolf.look_to = g.me
	mila = Person.new(Color(0.10, 0.42, 0.36), 0.83); jojo = Person.new(Color(0.12, 0.26, 0.62), 0.80); ruth = Person.new(Color(0.30, 0.05, 0.08), 0.96, "ruth")


## Karts außer dem eigenen wegräumen
func _clear() -> void:
	for k: Kart in g.karts.duplicate(): if k != g.me: g.karts.erase(k); g.field.cars.erase(k); k.queue_free()
	for m in marks: m.queue_free()
	marks.clear(); g.on_step = Callable(); g.ui.goal(""); g.ui.hud(""); g.me.gone = 0.0


func _seat(s: float, x := 0.0) -> void: g.release(false); g.me.place(g.track.start + s, x); g._aim = Quaternion.IDENTITY; g.cam.global_transform = g._eye()


# ------------------------------------------------------------ Prolog
func _prologue() -> void:
	g._air.volume_db = -60.0; var b := AudioStreamPlayer.new(); b.stream = Story.sound("atem"); b.bus = "Stimmen"; add_child(b); b.play(); await g.wait(3.2)
	var r := AudioStreamPlayer.new(); r.stream = Story.sound("rauschen"); r.bus = "Stimmen"; r.volume_db = -14.0; add_child(r); r.play(); await g.wait(0.8); await g.say("p1"); await g.wait(0.7); b.queue_free(); r.queue_free(); await g.wait(1.2)
	await g.ui.card("WINDSCHATTEN", "", 1.6 if not g.fast else 0.0); await g.ui.card("Kapitel 1: Spatz", "Dreizehn Jahre vorher. Ein Abend im August.", 2.0 if not g.fast else 0.0); create_tween().tween_property(g._air, "volume_db", -15.0, 2.5)


# ------------------------------------------------------------ Um eine Limo
func _soda() -> void:
	_clear(); _seat(-3.0, -1.7); var m := g.add_kart(Kart.new("Mila", Color(0.05, 0.40, 0.33), Color(0.10, 0.42, 0.36), 8, 0.83), g.track.start - 3.0, 1.0); var j := g.add_kart(Kart.new("Jojo", Color(0.06, 0.19, 0.58), Color(0.12, 0.26, 0.62), 3, 0.80), g.track.start - 6.4, -0.2)
	m.skill = 0.86; j.skill = 0.80; m.power = 0.90; j.power = 0.86; m.lane = 0.3; j.lane = -0.4; for k: Kart in [m, j]: k._plan = g.track.plan(k.lane, k.skill, 0.5)
	g.ui.dark(0.0, 2.5); await g.wait(1.8); await g.say("jojo1", j.person); await g.say("mila1", m.person); await g.say("jojo2", j.person); await g.say("mila2", m.person)
	var a := await g.ask(["Ein Kissen reicht. Dich seh ich nachher eh nur im Rückspiegel.", "Ich bin nicht klein. Das Kart ist zu groß."]); StorySave.put("kissen", a); await g.say("mila3a" if a == 0 else "mila3b", m.person); g.watch = null; await g.say("jojo3", j.person)
	var won := await _duel(3); g.release(false); await g.wait(0.6)
	StorySave.put("limo", won); if won: await g.say("jojo4", j.person); await g.say("mila4", m.person)
	else: await g.say("mila4b", m.person)
	await g.ui.dark(1.0, 1.2 if not g.fast else 0.0)


## Rennen über so viele Runden, gibt zurück, ob du gewonnen hast. Alle rollen danach aus.
func _duel(laps: int, talk := Callable()) -> bool:
	for k in g.karts: k.gone = k.s - g.track.start if k.s <= g.track.start else 0.0
	g.release(true); var first := [null]; g.ui.goal("Gewinne das Rennen")
	while g.me.gone < laps * g.track.length:
		for k in g.karts: if first[0] == null and k.gone >= laps * g.track.length: first[0] = k
		g.ui.hud("Platz %d von %d     Runde %d von %d" % [g.rank(), g.karts.size(), clampi(int(g.me.gone / g.track.length) + 1, 1, laps), laps]); if talk: talk.call()
		await get_tree().process_frame
	var place := 1; for k in g.karts: if k != g.me and k.gone > g.me.gone: place += 1
	g.set_meta("platz", place); g.ui.goal(""); g.ui.hud("Platz %d" % place); var t := 0.0
	while t < 2.2: t += get_process_delta_time(); g.me.throttle = 0.0; g.me.brake = 0.55; await get_tree().process_frame
	g.ui.hud(""); return place == 1


# ------------------------------------------------------------ Der Mann mit der Stoppuhr
func _meet() -> void:
	_clear(); _seat(9.0, 2.0); g.put(rolf, g.yard(12.5, 1.0), g.me.global_position); rolf.base = Person.lean(); rolf.look_to = g.cam if g.headset == null else g.headset.head
	g.put(mila, g.yard(21.0, 3.2), g.yard(12, 0)); await g.wait(0.4); g.ui.dark(0.0, 1.8); await g.wait(1.6); await g.say("rolf1", rolf); rolf.base = Person.watch(); await g.say("rolf2", rolf); await g.say("rolf3", rolf)
	var a := await g.ask(["Und? Ist sie kaputt?", "War ich zu langsam?"]); await g.say("rolf4a" if a == 0 else "rolf4b", rolf); await g.say("rolf5", rolf)
	a = await g.ask(["Niemand.", "Ich schau den Großen zu. Vom Zaun aus."]); StorySave.put("gelernt", a); await g.say("rolf6a" if a == 0 else "rolf6b", rolf); await g.say("rolf7", rolf); g.walk(rolf, g.yard(-20.0, 9.0), g.yard(-24.5, 14.0)); await g.wait(2.0)
	await g.say("mila5", mila); await g.ui.dark(1.0, 1.4 if not g.fast else 0.0); mila.visible = false


# ------------------------------------------------------------ Lektionen
func _chalk(s: float, x: float, size: Vector2, c := Color(0.93, 0.92, 0.88), round_ := true) -> Node3D:
	var n := MeshInstance3D.new(); if round_: var d := CylinderMesh.new(); d.top_radius = size.x; d.bottom_radius = size.x; d.height = 0.004; d.radial_segments = 24; n.mesh = d
	else: var b := BoxMesh.new(); b.size = Vector3(size.x, 0.004, size.y); n.mesh = b
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 1.0; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 0.25; n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(n)
	var h := g.track.heading(s); n.position = g.track.point(s, x) + Vector3(0, 0.012, 0); n.rotation.y = -h - PI * 0.5; marks.append(n); return n


func _coach(at: float, out := 1.0) -> void: g.put(rolf, g.yard(at, out), g.me.global_position); rolf.visible = true; rolf.base = Person.lean(); rolf.look_to = g.cam if g.headset == null else g.headset.head


func _line() -> void:
	_clear(); _seat(-6.0); _coach(-2.6, 0.9); await g.ui.card("Drei Wochen lang", "jeden Abend, wenn die anderen weg sind", 1.6 if not g.fast else 0.0); g.ui.dark(0.0, 1.6); await g.wait(1.0); await g.say("rolf10", rolf); await g.say("rolf8", rolf); await g.say("rolf9", rolf)
	var spots: Array = []
	for c: Dictionary in g.track.d.corners:
		for off: float in [-13.0, 0.0, 13.0]: var s: float = c.s + off; spots.append([fposmod(s - g.track.start, g.track.length), s, g.track.at(g.track.d.line, s), _chalk(s, g.track.at(g.track.d.line, s), Vector2(0.42, 0)), 0])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	while true:
		for q: Array in spots: q[4] = 0; (q[3].material_override as StandardMaterial3D).albedo_color = Color(0.93, 0.92, 0.88); (q[3].material_override as StandardMaterial3D).emission = Color(0.93, 0.92, 0.88)
		var got := [0]; g.me.gone = -6.0; g.release(true); g.ui.goal("Fahr eine Runde über die Kreidepunkte")
		g.on_step = func(_d: float) -> void:
			for q: Array in spots:
				if q[4] == 0 and g.me.gone >= q[0]:
					var hit: bool = absf(g.me.x - q[2]) < 1.05; q[4] = 1; got[0] += int(hit); if hit: (q[3].material_override as StandardMaterial3D).albedo_color = Color(0.30, 0.85, 0.42); (q[3].material_override as StandardMaterial3D).emission = Color(0.30, 0.85, 0.42); g._beep(900.0)
			g.ui.hud("%d von %d Punkten" % [got[0], spots.size()])
		await g.until(func() -> bool: return g.me.gone >= g.track.length - 4.0); g.on_step = Callable(); g.ui.goal("")
		if got[0] >= roundi(spots.size() * 0.6): break
		g.say("rolf12"); g.me.gone -= g.track.length; await g.until(func() -> bool: return g.me.gone >= -2.0)
	await _roll_out(); _coach(_here() + 3.4, 0.9); await g.say("rolf11", rolf); await g.ui.dark(1.0, 1.0 if not g.fast else 0.0)


func _here() -> float: return wrapf(g.me.s - g.track.start, -g.track.length * 0.5, g.track.length * 0.5)


func _roll_out() -> void:
	var t := 0.0
	while g.me.vel.length() > 0.4 and t < 6.0: t += get_process_delta_time(); g.me.throttle = 0.0; g.me.brake = 0.7; await get_tree().process_frame
	g.release(false); g.ui.hud("")


func _brake() -> void:
	_clear(); _seat(-24.0); _coach(-20.0, 0.9); g.ui.dark(0.0, 1.4); await g.wait(1.0); await g.say("rolf13", rolf)
	for side: float in [-3.6, 3.6]:
		for k in 3: var r := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.29; c.bottom_radius = 0.29; c.height = 0.2; r.mesh = c; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.72, 0.05, 0.03); m.roughness = 0.8; r.material_override = m; g.add_child(r); r.position = g.track.point(g.track.start + BRAKE_AT, side) + Vector3(0, 0.1 + 0.205 * k, 0); marks.append(r)
	for e: float in [BOX.x, BOX.y]: _chalk(g.track.start + e, 0.0, Vector2(5.0, 0.14), Color(0.93, 0.92, 0.88), false)
	for e: float in [-2.5, 2.5]: _chalk(g.track.start + (BOX.x + BOX.y) * 0.5, e, Vector2(0.14, BOX.y - BOX.x), Color(0.93, 0.92, 0.88), false)
	while true:
		g.release(true); g.ui.goal("Vollgas bis zu den roten Reifen, dann im Kreidekasten anhalten"); var fast_ := [0.0]
		await g.until(func() -> bool: fast_[0] = maxf(fast_[0], g.me.vel.length()); g.ui.hud("%d km/h" % roundi(g.me.vel.length() * 3.6)); var at := _here(); return at > BOX.y + 14.0 or at > BRAKE_AT - 25.0 and g.me.vel.length() < 0.5)
		var at := _here(); var good := at > BOX.x and at < BOX.y and fast_[0] > 17.0; await _roll_out(); g.ui.goal(""); if good: break
		await g.say("rolf14" if at < BOX.x + 0.1 or fast_[0] <= 17.0 else "rolf15"); await g.ui.dark(1.0, 0.35); _seat(-24.0); await g.ui.dark(0.0, 0.35)
	_coach(_here() + 3.2, 0.9); await g.say("rolf16", rolf); var a := await g.ask(["Wer ist Anton?", "Noch mal!"]); StorySave.put("anton_gefragt", a == 0)
	if a == 0: rolf.look_to = null; await g.wait(1.6)
	await g.say("rolf17a" if a == 0 else "rolf17b", rolf); await g.ui.dark(1.0, 1.4 if not g.fast else 0.0)


func _tow() -> void:
	_clear(); _seat(-10.0, 0.0); rolf.visible = false; var r := g.add_kart(Kart.new("Rolf", Color(0.42, 0.40, 0.36), Color(0.10, 0.16, 0.25), 1, 0.98, "rolf"), g.track.start - 3.0, 0.4); r.skill = 0.80; r._plan = g.track.plan(0.0, 0.80, 0.45); r.limit = 15.0; r.others = []
	g.ui.dark(0.0, 1.6); await g.wait(1.0); await g.say("rolf18", r.person); await g.say("rolf19", r.person); g.release(true); g.ui.goal("Bleib zehn Sekunden dicht hinter Rolf"); var near := [0.0, false]
	g.on_step = func(d: float) -> void:
		var gap := wrapf(r.s - g.me.s, -g.track.length * 0.5, g.track.length * 0.5) - 1.9; if gap > -0.3 and gap < 6.0: near[0] += d
		r.limit = 15.0 if gap < 9.0 else 9.0 if gap < 60.0 else 5.0; if gap < -0.3: r.limit = 26.0
		g.ui.hud("%d m Abstand     %d von 10 Sekunden" % [maxi(0, roundi(gap)), mini(10, int(near[0]))]); if near[0] > 4.0 and not near[1]: near[1] = true; g.say("rolf20")
	await g.until(func() -> bool: return near[0] >= 10.0 and near[1] and not g._busy)
	g.ui.goal("Jetzt vorbei!"); g.ui.hud(""); g.on_step = func(_d: float) -> void: r.limit = 13.0
	g.say("rolf21"); await g.until(func() -> bool: return wrapf(g.me.s - r.s, -g.track.length * 0.5, g.track.length * 0.5) > 2.5); g.ui.goal(""); g.music(true); await g.wait(0.6); await g.say("rolf22"); await g.wait(4.0); g.on_step = Callable()
	await _roll_out(); await g.ui.dark(1.0, 1.6 if not g.fast else 0.0); g.music(false)


# ------------------------------------------------------------ Das Rennen
func _race() -> void:
	_clear(); _seat(-27.0, 1.7); g.people(true); var grid: Array = [["Konstantin", Color(0.02, 0.16, 0.62), Color(0.05, 0.20, 0.66), 1, 0.945, 1.0], ["Finn", Color(0.70, 0.05, 0.03), Color(0.62, 0.08, 0.06), 12, 0.895, 0.965], ["Aylin", Color(0.80, 0.78, 0.74), Color(0.55, 0.55, 0.56), 44, 0.885, 0.96], ["Marek", Color(0.05, 0.33, 0.12), Color(0.08, 0.34, 0.14), 5, 0.865, 0.95], ["Lena", Color(0.42, 0.08, 0.46), Color(0.40, 0.12, 0.46), 61, 0.855, 0.94], ["Theo", Color(0.82, 0.30, 0.03), Color(0.76, 0.30, 0.06), 9, 0.84, 0.93], ["Jojo", Color(0.06, 0.19, 0.58), Color(0.12, 0.26, 0.62), 3, 0.82, 0.92]]
	for i in grid.size(): var q: Array = grid[i]; var k := g.add_kart(Kart.new(q[0], q[1], q[2], q[3], 0.78 + 0.012 * (i % 4)), g.track.start - 3.0 - i * 3.4, -1.7 if i % 2 == 0 else 1.7); k.skill = q[4]; k.power = q[5]; k.lane = [0.0, 0.5, -0.4, 0.3, -0.6, 0.2, 0.0][i]; k._plan = g.track.plan(k.lane, k.skill, 0.5)
	rolf.visible = true; g.put(rolf, g.me.global_transform * Vector3(1.05, 0, -0.25), g.me.global_position); rolf.global_position.y = g.track.height(g.me.s, g.me.x + 1.0); rolf.base = Person.watch(); rolf.look_to = g.cam if g.headset == null else g.headset.head
	mila.visible = true; g.put(mila, g.me.global_transform * Vector3(-1.25, 0, -0.75), g.me.global_position)
	await g.ui.card("Sonntag", "Dein erstes Rennen", 1.6 if not g.fast else 0.0); g.ui.dark(0.0, 1.6); await g.wait(1.4); await g.say("rolf23", rolf); await g.say("mila6", mila); await g.say("rolf24", rolf)
	rolf.base = Person.reach(rolf.man.global_transform.affine_inverse() * (g._eye() * Vector3(0.12, 0.16, 0.0))); await g.wait(0.7); g.knock_twice(); await g.wait(1.1); rolf.base = Person.watch(); await g.say("rolf25", rolf); await g.wait(0.5); await g.ui.dark(1.0, 0.5); _coach(4.0); g.put(mila, g.yard(6.2, 1.3), g.yard(6.2, -5)); mila.look_to = g.me; rolf.look_to = g.me; await g.ui.dark(0.0, 0.6); g.watch = null; await g.count_down()
	var told := {}; var tell := func(id: String) -> void: if not told.has(id): told[id] = true; g.say(id)
	var talk := func() -> void:
		var p := g.rank(); if g._busy: return
		if g.me.gone > g.track.length * 0.45 and p > 2: tell.call("rolf26")
		if p == 2 and g.me.gone > g.track.length * 0.5: tell.call("rolf27")
		if p == 1 and g.me.gone > g.track.length: tell.call("rolf28")
		if g.me.gone > g.track.length * 4.02: if told.has("mila7"): tell.call("rolf29")
			else: tell.call("mila7")
	var won := await _duel(5, talk)
	if won: await g.wait(0.5); await g.ui.dark(1.0, 1.6 if not g.fast else 0.0); return
	await g.say("rolf30"); await g.ui.dark(1.0, 0.8); g.restart_from("rennen"); await g.wait(1e6)


# ------------------------------------------------------------ Danach
func _after() -> void:
	_clear(); g.people(false); _seat(9.0, 2.0); g.me.held = true; var eye: Node3D = g.cam if g.headset == null else g.headset.head; rolf.visible = true; mila.visible = true
	g.put(rolf, g.yard(12.4, 1.0), g.me.global_position); rolf.base = Person.lean(); rolf.look_to = eye; g.put(jojo, g.yard(17.0, 3.6), g.yard(12, 0)); g.put(mila, g.yard(18.6, 4.0), g.yard(16.5, 3)); g.put(ruth, g.yard(26.0, 5.5), g.yard(14, 1)); ruth.visible = true
	g.ui.dark(0.0, 2.0); await g.wait(1.6); await g.say("jojo5", jojo); g.watch = ruth; await g.walk(ruth, g.yard(14.6, 1.05), g.me.global_position); rolf.look_to = ruth; ruth.look_to = rolf
	await g.say("ruth1", ruth); await g.say("rolf31", rolf); await g.say("ruth2", ruth); await g.say("rolf32", rolf); ruth.look_to = eye; await g.say("ruth3", ruth); rolf.look_to = eye; await g.say("ruth4", ruth)
	var a := await g.ask(["Spatz.", "(zu Rolf schauen)"]); StorySave.put("name_selbst", a == 0); if a: await g.say("rolf33", rolf)
	await g.say("ruth5", ruth); g.walk(ruth, g.yard(38.0, 6.0), g.yard(60, 8)); await g.wait(2.2); await g.say("rolf34", rolf); g.music(true); await g.wait(1.0); rolf.look_to = null; g.put(rolf, rolf.global_position, g.yard(-12.0, 12.0)); await g.say("rolf35", rolf); rolf.look_to = eye; g.put(rolf, rolf.global_position, g.me.global_position); await g.say("rolf36", rolf); g.watch = null; await g.wait(2.5)
	await g.ui.dark(1.0, 3.0 if not g.fast else 0.0); await g.ui.card("Sechs Jahre später klingelt das Telefon.", "", 2.6 if not g.fast else 0.0); await g.ui.card("Ende von Kapitel 1", "Kapitel 2: Die Gurke", 2.6 if not g.fast else 0.0); await g.wait(1.0)
