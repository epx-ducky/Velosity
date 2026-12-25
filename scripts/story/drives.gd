class_name StoryDrive extends Node
## Regie für alle Fahrten der Kapitel 2 bis 6 in der normalen Rennwelt. Eine Funktion je Teil, der Name ist die Kennung aus ablauf.json.
## Immer aus dem Cockpit, geredet wird nur über Funk während der Fahrt. Sätze: data/story/fahrten.json

signal finished ## du bist im Ziel

var main: Node3D
var ui := StoryUi.new()
var talk := StoryTalk.new(ui)
var panel: StoryPanel
var strength := 0.93 ## Können der Gegner
var elias: Rival
var car: Car
var track: Track
var part := {}
var on_step := Callable()
var _over := false ## Teil ist zu Ende, Unfälle zählen nicht mehr
var _told := {}
var _rain: MultiMeshInstance3D
signal never ## wartet, bis die Szene abgeräumt ist
var _wet := AudioStreamPlayer.new()
var _roll := 0.0
var _dark_on := false


func _ready() -> void:
	process_priority = 2; part = StoryBook.now; car = main.car; track = main.track; elias = main.rivals[-1]; main.view = 0; main.menu.at_home = false; add_child(talk)
	if main.vr: talk.head = main.goggles.head; panel = StoryPanel.new(ui, main.goggles.head); add_child(panel)
	else: var l := CanvasLayer.new(); l.layer = 5; main.add_child.call_deferred(l); l.add_child(ui)
	car.bump.connect(func(v: float) -> void: if v > 0.25 and _near(elias) < 9.0: StorySave.put("elias_gerammt", int(StorySave.get_("elias_gerammt", 0)) + 1); once("n9") if part.id == "k2_nacht" else null)
	strength = part.get("staerke", 0.93); main._strength(); main.mode = "frei"; main._timed = false; main.map.visible = false; _alone(); _play.call_deferred()


func _play() -> void:
	if int(part.kapitel) > 2 and main._fade: main._fade.kill(); main._help.modulate.a = 0.0 # die Tasten kennst du längst, H zeigt sie wieder
	await call(part.id)
	if not _over: _done()


func _done(result := {}) -> void: _over = true; await ui.dark(1.0, _sec(1.4)); StoryBook.finish(get_tree(), result)
func _sec(t: float) -> float: return 0.0 if talk.fast else t


# ------------------------------------------------------------ Bausteine
## Alle Gegner weg, nur du
func _alone(with: Array = []) -> void:
	main.field.cars.assign([car]); for r: Rival in main.rivals: r.visible = r in with; if r in with: main.field.cars.append(r); r.go = true; r.held = false


## Auto hinstellen und losrollen lassen. s: Meter ab der Linie
func _put(c: Vehicle, s: float, x := 0.0, v := 0.0) -> void:
	c.mend(); c.held = false; c.pilot = Callable(); c.place(track.start + s, x, v); c.gone = s


func here(c: Vehicle = null) -> float: return fposmod((c if c else car).s - track.start, track.length)
## so viele Meter ist das andere Auto voraus
func ahead(c: Vehicle) -> float: return wrapf(c.s - car.s, -track.length * 0.5, track.length * 0.5)
func _near(c: Vehicle) -> float: return absf(ahead(c))
func kmh() -> float: return car.vel.length() * 3.6
func until(cond: Callable) -> void:
	while not cond.call():
		if not is_inside_tree(): await never
		await get_tree().process_frame
func wait(t: float) -> void:
	if not is_inside_tree(): await never
	await get_tree().create_timer(t, false).timeout
func say(id: String) -> void: await talk.say(id)
func once(id: String) -> void: if not _told.has(id): _told[id] = true; talk.say(id)


## Elias fährt vor dir und passt sein Tempo an. gap: Wunschabstand, quick: Können 0 bis 1
var _gap := 28.0
var _quick := 0.8
func _lead(c: Vehicle, _dt: float) -> void:
	var g := ahead(c); var plan := (c as Rival).planned(c.s, 0.0) * _quick; var top := car.vel.length() + (_gap - g) * 0.45
	if g < _gap * 0.6: top = maxf(top, plan) # du bist dran, er zieht
	c.follow(0.0, clampf(top, 9.0, plan))


## Neben dir bleiben, auf Abstand zur Seite. Vor und hinter dir gleicht er sanft aus.
var _side := 3.4
var _hand := 1.0 ## auf welcher Seite er neben dir fährt, wechselt nur hinter dir
func _beside(c: Vehicle, _dt: float) -> void:
	var g := ahead(c); if part.id == "k6_finale": _keep_close(g)
	if g < -8.0: _hand = 1.0 if car.x < 0.5 else -1.0
	var v := car.vel.length(); var x := clampf(car.x + _side * _hand, -track.half + 1.4, track.half - 1.4); var tight := absf(x - car.x) < 2.4 # du machst zu, er steckt zurück
	var want := clampf(v - (g + (9.0 if tight else 0.0)) * 0.6, 8.0, maxf((c as Rival).planned(c.s, 0.0) * 1.10, v + clampf(-g * 0.6, 1.0, 9.0)))
	if g < -6.0 and g > -14.0 and absf(c.x - car.x) < 2.2: want = minf(want, v) # erst die Spur wechseln, dann vorziehen
	c.steer_to(10.0 + v * 0.22, lerpf(c.x, x, 0.35), want)


## Ganz normales Rennen aus der normalen Technik: Startplatz, Ampel, Runden. Gibt deinen Platz zurück. Du startest auf Platz place, Elias auf Platz mate
func _race(place: int, before := Callable(), live := Callable(), mate := 7) -> int:
	main.mode = "rennen"; main._timed = true; main._field(true); main._grid(); main.laps = int(part.runden); main._clock = 0.0; main._finish.clear(); main._helped = false; Vehicle.harm = 1.0
	var row: Array[Vehicle] = []; row.assign(main.rivals); row.erase(elias); row.insert(mini(place, mate) - 1, car if place < mate else elias); row.insert(maxi(place, mate) - 1, elias if place < mate else car); for i in row.size(): main._slot(row[i], i); if row[i] is Rival: row[i].go = false
	car.next_tyre = "regen" if Vehicle.nass > 0.0 else "mittel"; main.pit.begin(row, car, main.laps); main.form.begin(row, car, false); main.form.panel.visible = false
	for c in row:
		if Vehicle.nass > 0.0: c.tyres.fit("regen", 1.0)
		c.tyres.fill(Tyres.D.warm)
	main.form._off_at = INF; ui.dark(0.0, _sec(1.6)); if before: await before.call() # die Ampel wartet, bis alles gesagt ist
	main.form._t = 0.0; main.form._off_at = 6.4; main.form.panel.visible = true; ui.goal("Gas, wenn die roten Lichter ausgehen"); await until(func() -> bool: return main.form.phase == "los"); ui.goal("")
	on_step = func(_d: float) -> void:
		ui.hud("Platz %d von %d     Runde %d von %d" % [main.field.rank(car), main.field.cars.size(), clampi(int(car.gone / track.length) + 1, 1, int(part.runden)), int(part.runden)]); if live: live.call(main.field.rank(car), car.gone / track.length)
	await finished; on_step = Callable(); var got := 1
	for c: Vehicle in main._finish: if c != car and main._finish[c] <= main._finish[car]: got += 1
	ui.hud("Platz %d" % got); ui.goal("Ausrollen"); car.cap = 45.0; get_tree().create_timer(4.0, false).timeout.connect(ui.hud.bind("")); return got


## Regen: Tropfen um das Auto, nasse Straße, Geräusch
func _raining() -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = QuadMesh.new(); mm.instance_count = 1800 if CarSkin.quest else 3600; for i in mm.instance_count: mm.set_instance_transform(i, Transform3D())
	_rain = MultiMeshInstance3D.new(); _rain.multimesh = mm; var m := ShaderMaterial.new(); m.shader = load("res://shaders/rain.gdshader"); _rain.material_override = m; _rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _rain.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4); main.add_child(_rain)
	(main.world._mats.asphalt as ShaderMaterial).set_shader_parameter("wet", 1.0)
	main.world.env.fog_density *= 2.6; main.world.env.fog_light_color = main.world.env.fog_light_color.lerp(Color(0.42, 0.45, 0.50), 0.6); if StoryTalk.sound("regen"): _wet.stream = StoryTalk.sound("regen"); (_wet.stream as AudioStreamOggVorbis).loop = true; _wet.bus = "Effekte"; _wet.volume_db = -9.0; add_child(_wet); _wet.play()
	Vehicle.nass = 1.0; car.regen = 1.0


## Elias fällt im Finale nie weit zurück: Er ist so gut wie du. Weit hinten, wo ihn keiner sieht, rückt er auf.
func _keep_close(gap: float, far := 120.0) -> void:
	elias.grip_k = 1.0 + 0.30 * clampf((-gap - 4.0) / 30.0, 0.0, 1.0); if gap < -1.5 and gap > -far: elias.vel += elias.vel.normalized() * 6.0 * get_process_delta_time() * clampf(-gap / 20.0, 0.0, 1.0) # Schub, den man im Spiegel nicht sieht
	if gap < -far or elias.out: elias.mend(); var was := elias.pilot; elias.place(car.s - 60.0, track.at(track.d.line, car.s - 60.0), car.vel.length() + 3.0); elias.pilot = was; elias.gone = car.gone - 60.0; elias.go = true; if elias not in main.field.cars: main.field.cars.append(elias); elias.visible = true


# ------------------------------------------------------------ jedes Bild
func _process(delta: float) -> void:
	main.map.visible = part.has("runden") and Prefs.get_("minikarte"); if panel: panel.follow(car.global_transform, main.EYE)
	if on_step: on_step.call(delta)
	if _rain: var m: ShaderMaterial = _rain.material_override; m.set_shader_parameter("center", get_viewport().get_camera_3d().global_position); m.set_shader_parameter("speed", Vector3(car.vel.x, 0, car.vel.y))
	if _dark_on:
		for q: Array in [["beam_a", car], ["beam_b", elias]]: var c: Vehicle = q[1]; var f := -c.global_basis.z; RenderingServer.global_shader_parameter_set(q[0], Vector4(c.global_position.x + f.x * 2.2, c.global_position.z + f.z * 2.2, f.x, f.z))
	if car.out and not _over: _crashed()


## Totalschaden mitten im Kapitel: alles schwarz, dann ab dem Kontrollpunkt. Kein Knopf, kein Menü.
func _crashed() -> void:
	_over = true; on_step = Callable(); if car.dead: ui.darkness = 1.0; ui.queue_redraw(); await wait(2.4)
	else: await wait(2.2); await ui.dark(1.0, 1.0)
	StoryBook.again(get_tree())


# ------------------------------------------------------------ Kapitel 2: Die Gurke
func k2_training() -> void:
	var e: Environment = main.world.env; e.fog_enabled = true; e.fog_mode = Environment.FOG_MODE_EXPONENTIAL; e.fog_density = 0.0045; e.fog_light_color = Color(0.70, 0.72, 0.74); e.fog_sky_affect = 0.75 # Morgennebel, wie nachher an der Wand
	const FAIL := 0.52 # so weit kommt man, dann ist die Bremse weg
	Vehicle.harm = 0.6; _put(car, -60.0, 0.0, 12.0); _alone([elias]); _put(elias, -260.0, 0.0, 20.0); ui.dark(0.0, _sec(1.6)); ui.goal("Fahr dich ein"); talk.say("t1"); talk.say("t2"); var pumps := [0, false]
	var worst := track.length * FAIL; for i in 60: var at := track.length * FAIL + i * 12.0; if track.speed[int(fposmod(track.start + at, track.length) / track.length * track.n)] < 45.0: worst = at; break # vor der nächsten echten Kurve
	on_step = func(_d: float) -> void:
		var way := car.gone / worst; if way > 0.16 and ahead(elias) > 0.0: once("t3")
		if way > 0.40: once("t4")
		if way > 0.60 and not _told.has("t5"): once("t5"); ui.goal("Bremse zweimal kurz treten")
		if way > 0.60: car.brake_k = 0.5 if pumps[0] < 4 else 0.8; var down := car.brake > 0.5; if down != pumps[1]: pumps[1] = down; pumps[0] += 1
		if pumps[0] >= 4 and not _told.has("t6"): once("t6"); ui.goal("")
	await until(func() -> bool: return car.gone > worst - 150.0 or car.hits > 0 and car.worn > 6.0); ui.goal(""); once("t7")
	var hit := [false]; car.bump.connect(func(v: float) -> void: if v > 0.3: hit[0] = true); var t := [0.0]
	on_step = func(d: float) -> void: car.brake_k = 0.02; t[0] += d; if t[0] > 2.6: car.pull = 0.9 * (1.0 if car.x >= 0.0 else -1.0); car.steer = car.pull # die Lenkung hilft auch nicht mehr
	await until(func() -> bool: return hit[0] or car.out or t[0] > 9.0); _over = true; on_step = Callable(); ui.darkness = 0.0; await wait(0.9); await ui.dark(1.0, 0.5); StoryBook.finish(get_tree(), {"gecrasht": true})


## Masten aus: Es leuchten nur noch die Scheinwerfer der beiden Autos und Elias' Rücklichter. Gilt bis zum Ende der Fahrt.
func _darkness() -> void:
	RenderingServer.global_shader_parameter_set("night_k", 0.03); elias.tail.power(1.5); _dark_on = true; var e: Environment = main.world.env; e.background_energy_multiplier *= 0.35; e.fog_light_color *= 0.25; e.fog_light_color.a = 1.0
	if CarSkin.quest: return
	main.world.LAMP.x *= 0.03
	for l in main.world.get_children(): if l is SpotLight3D: l.light_energy *= 0.03; l.light_volumetric_fog_energy = 0.0
	for c: Vehicle in [car, elias]:
		for x in [-0.66, 0.66]: var l := SpotLight3D.new(); l.position = Vector3(x, 0.62, -2.25); l.rotation.x = -0.035; l.light_energy = 16.0; l.spot_range = 130.0; l.spot_angle = 24.0; l.spot_attenuation = 0.7; l.light_color = Color(1.0, 0.95, 0.86); l.light_volumetric_fog_energy = 0.4; c.add_child(l)


func _exit_tree() -> void: RenderingServer.global_shader_parameter_set("night_k", 1.0)


func k2_nacht() -> void:
	_darkness()
	Vehicle.harm = 0.6; _alone([elias]); _put(car, -120.0, 0.0, 18.0); _put(elias, -92.0, 0.0, 18.0); elias.pilot = _lead; _gap = 24.0; _quick = 0.62; ui.dark(0.0, _sec(2.0)); ui.goal("Bleib an Elias' Rücklichtern"); var lost := [0.0]
	var beats: Array = [[0.0, "n1"], [0.0, "n2"], [0.10, "n3"], [0.24, "n4"], [0.34, "n5"], [0.50, "n6"]]
	on_step = func(d: float) -> void:
		var way := car.gone / track.length; var gap := ahead(elias); ui.hud("%d m" % maxi(0, roundi(gap - 5.0)))
		for b: Array in beats: if way > b[0]: once(b[1])
		if _told.has("n6") and talk.quiet() and not _told.has("lied"): _told.lied = true; talk.music("summen")
		if way > 0.72: once("n7"); _quick = move_toward(_quick, 0.84, d * 0.03); _gap = 20.0
		lost[0] = lost[0] + d if gap > 95.0 else 0.0; if lost[0] > 4.0: lost[0] = -20.0; talk.say("n8")
	await until(func() -> bool: return car.gone > track.length * 1.72); on_step = Callable(); ui.hud(""); ui.goal("Ausrollen"); _quick = 0.5; await say("n10"); await say("n11"); talk.music("", 4.0)


func k2_rennen() -> void:
	var was := [8]; var got := await _race(8, func() -> void: await say("r1"); await say("r2"), func(p: int, way: float) -> void:
		if way > 0.12 and p < was[0]: once("r3")
		if way > 0.55 and _near(elias) < 60.0: once("r4")
		if way > 1.02: once("r5"))
	await say("r6"); StorySave.put("k2_platz", got); await say("r7")


# ------------------------------------------------------------ Kapitel 3: Zwei Klopfer
func k3_probe() -> void:
	_alone([elias]); _put(car, -200.0, 2.0, 20.0); _put(elias, -185.0, -2.5, 20.0); elias.pilot = _lead; _gap = 14.0; _quick = 0.7; ui.dark(0.0, _sec(1.6)); talk.say("b1"); ui.goal("Fahr dich warm"); await until(func() -> bool: return talk.quiet() and car.gone > 250.0)
	_told.frei = true; _gap = 70.0; _quick = 1.0; talk.say("b2"); ui.goal("Beschleunige über 150 und brems, so fest du kannst"); var top := [0.0]
	await until(func() -> bool: top[0] = maxf(top[0], kmh()) if car.brake < 0.3 else top[0]; ui.hud("%d km/h" % roundi(kmh())); return top[0] > 150.0 and car.brake > 0.7 and kmh() < top[0] - 65.0)
	ui.hud(""); ui.goal(""); await say("b3"); talk.say("b4"); await until(func() -> bool: return talk.quiet()); elias.pilot = Callable(); elias.go = true; var from := car.gone; elias.gone = from + ahead(elias); ui.goal("Eine Runde gegen Elias")
	on_step = func(_d: float) -> void: ui.hud("Platz %d     noch %.1f km" % [1 if car.gone > elias.gone else 2, maxf(0.0, (from + track.length - car.gone) / 1000.0)]); if car.gone > from + track.length * 0.45: once("b7")
	await until(func() -> bool: return maxf(car.gone, elias.gone) > from + track.length); var won := car.gone > elias.gone; on_step = Callable(); ui.hud(""); ui.goal("Ausrollen"); StorySave.put("felgen", won); await say("b5" if won else "b6")


func k3_regen() -> void:
	_raining(); strength = part.get("staerke", 0.86); main._strength(); elias.drive_as(elias.who, 0.95, 7)
	var got := await _race(6, func() -> void: await say("g1"); await say("g2"), func(p: int, way: float) -> void:
		var gap := ahead(elias); elias.grip_k = 1.0 + 0.25 * clampf((-gap - 15.0) / 40.0, 0.0, 1.0); elias.power_k = 1.0 + 0.3 * clampf((-gap - 15.0) / 40.0, 0.0, 1.0); elias.cap = maxf(car.vel.length() + 2.0, 20.0) if gap > 60.0 else INF # er bleibt in deiner Nähe
		var his: int = main.field.rank(elias); if way > 0.4 and p <= 5: once("g3")
		if way > 0.8 and _near(elias) < 90.0: once("g4")
		if p <= 2 and his <= 2 and way > 1.2: once("g5"); once("g6"), 5)
	if got > 2 and not talk.fast: await say("g11"); _over = true; await ui.dark(1.0, 1.0); StoryBook.again(get_tree()); return
	talk.music("lied"); StorySave.put("regen_sieg", got == 1); await say("g7" if got == 1 else "g8"); await say("g9"); await say("g10"); await wait(_sec(2.0)); talk.music("", 3.0)


# ------------------------------------------------------------ Kapitel 4: Ein Platz
func k4_rennen() -> void:
	elias.drive_as(elias.who, 1.08, 3); var behind := [0.0, 0.0]
	var got := await _race(4, func() -> void: await say("f1"); await say("f2"), func(_p: int, way: float) -> void:
		if way > 0.35: once("f3")
		var gap := ahead(elias)
		var up := clampf((38.0 - gap) / 25.0, 0.0, 1.0) * float(way < 0.95 or gap < 0.0 and way < 1.25 and not _told.has("f6")); elias.grip_k = 1.0 + 0.35 * up; elias.power_k = 1.0 + 0.6 * up # bis zur Hälfte bleibt er vor dir
		if gap > 160.0: elias.cap = INF # du bist weit zurück, er fährt sein Rennen
		elif gap > 90.0 and way < 0.8: elias.cap = maxf(car.vel.length() + 4.0, 20.0)
		elif way > 0.8 and gap > 0.0 and not _told.has("f6"): elias.cap = maxf(car.vel.length() - 1.5 + clampf(12.0 - gap, -4.0, 8.0) * 0.8, 20.0) # er bleibt in Reichweite, du bist schneller
		else: elias.cap = INF
		if way > 1.0 and gap > 0.0 and gap < 60.0: once("f4"); behind[0] += get_process_delta_time()
		if behind[0] > 14.0: once("f5")
		if _told.has("f4") and gap < -6.0: once("f6"), 2)
	elias.cap = INF; var let: bool = _told.has("f4") and not _told.has("f6"); StorySave.put("k4_platz", got); StorySave.put("gewinnen_lassen", let); await wait(_sec(1.5)); await say("f7" if let else "f8")


# ------------------------------------------------------------ Kapitel 5: Ganz oben
func k5_punkte() -> void:
	var got := await _race(8, func() -> void:
		await say("u1"); await say("u2"); await talk.knock_back(8.0); talk.knock(); await wait(_sec(1.0)), func(_p: int, way: float) -> void: if way > 0.4: once("u3"))
	StorySave.put("k5_platz", got); await say("u4" if got <= 6 else "u6"); await say("u5")


func k5_tormenta() -> void:
	_alone([elias]); _put(car, -300.0, 0.0, 45.0); _put(elias, -262.0, 0.0, 45.0); elias.pilot = _lead; _gap = 34.0; _quick = 0.97; ui.dark(0.0, _sec(1.6)); ui.goal("Bleib an Elias dran"); talk.say("o1"); talk.say("o2")
	on_step = func(_d: float) -> void: car.cap = maxf(elias.vel.length() - 8.0, 16.0) if ahead(elias) < 7.0 and car.gone > 200.0 else INF # er bleibt vor dir, sonst siehst du es nicht
	await until(func() -> bool: return car.gone > track.length * 0.30); talk.say("o3"); await until(func() -> bool: return elias.gone > track.length * 0.62 and ahead(elias) > 6.0 or elias.out or car.gone > track.length * 0.9)
	# Überschlag: Rad weg, das Auto dreht sich um die Längsachse und rutscht auf die Wiese. Du siehst es von hinten.
	elias.pilot = func(c: Vehicle, dt: float) -> void: c.throttle = 0.0; c.brake = 0.35; c.steer = 0.25; c.vel = c.vel.move_toward(Vector2.ZERO, 9.0 * dt)
	elias.lost = 3; elias.bent = 1.0; elias.broke.emit("rad", Vector3(0.8, 0.36, 1.75), 14.0); elias.broke.emit("vorn", Vector3(0.6, 0.2, -2.7), 14.0); elias.broke.emit("hinten", Vector3(0, 0.85, 2.4), 14.0); elias.broke.emit("aus", Vector3(0, 0.3, 1.0), 14.0); var spin := [0.0]
	on_step = func(d: float) -> void: spin[0] += d * clampf(elias.vel.length() * 0.22, 0.0, 9.0); _roll = spin[0] if elias.vel.length() > 3.0 else lerpf(_roll, roundf(_roll / TAU) * TAU, 1.0 - exp(-d * 5.0)); elias.basis *= Basis(Vector3.BACK, _roll); elias.position += Vector3.UP * absf(sin(_roll * 0.5)) * 1.1
	ui.goal(""); await wait(_sec(0.7)); talk.say("o4"); await wait(_sec(2.5)); car.cap = 30.0; ui.goal("Langsam zur Unfallstelle"); talk.say("o5"); await wait(_sec(4.0)); talk.say("o6")
	var him := Person.new(Color(0.05, 0.08, 0.26), 1.0); him.man.scale = Vector3.ONE; var there := [false]; var base := on_step
	on_step = func(d: float) -> void:
		base.call(d); var gap := ahead(elias); car.cap = clampf(4.0 + maxf(gap - 14.0, 0.0) * 0.25, 4.0, 30.0) if gap > -6.0 else 10.0
		if gap < 70.0 and elias.vel.length() < 0.5 and not there[0]: there[0] = true; main.add_child(him); var side := -1.0 if elias.x > 0.0 else 1.0; him.global_position = track.point(elias.s - 3.5, elias.x + side * 2.2); him.look_at(car.global_position * Vector3(1, 0, 1) + Vector3(0, him.global_position.y, 0), Vector3.UP); him.look_to = car
		if there[0]: var p := Person.stand(); p[Mechanic.HAND_R] = Vector3(0.34 + sin(talk_time() * 6.0) * 0.12, 1.92, -0.08); p[Mechanic.FING_R] = Vector3(0, 1, 0); p[Mechanic.PALM_R] = Vector3(0, 0, -1); him.base = p
	await until(func() -> bool: return ahead(elias) < 42.0 and there[0]); talk.say("o7"); await until(func() -> bool: return ahead(elias) < 4.0); await say("o8"); await wait(_sec(1.5))


func talk_time() -> float: return Time.get_ticks_msec() / 1000.0


# ------------------------------------------------------------ Kapitel 6: Windschatten
func k6_finale() -> void:
	var length := track.length; strength = 0.86; main._strength(); elias.drive_as(elias.who, 0.95, 5)
	if StorySave.get_("band", true): var tape: Node3D = load("res://scripts/story/scenes/k6_box.gd").Band.new(true); car.find_child("steer", true, false).add_child(tape); tape.set("lage", 1.0) # das Band, das Elias dir gewickelt hat
	var knocks := func() -> void: await say("w1"); await say("w2"); await say("w3"); talk.knock(); await talk.knock_back(8.0)
	main.mode = "rennen"; _race.call(2, knocks, func(_p: int, way: float) -> void: # die beiden ziehen dem Feld davon, Elias bleibt immer in deiner Nähe
		var gap := ahead(elias); elias.cap = INF if gap < 10.0 else maxf(car.vel.length() + (30.0 - gap) * 0.4, 25.0); _keep_close(gap)
		for r: Rival in main.rivals: if r != elias and way > 0.15: r.cap = 62.0
		if way > 0.55: once("w4")
		if way > 1.1: once("w5" if gap > 0.0 else "w6")
		if way > 2.0: once("w7"), 1)
	while car.gone < length * (int(part.runden) - 1) + 260.0: await get_tree().process_frame
	talk.say("w8"); talk.music("summen")
	# Letzte Kurve: ein überrundetes Auto steht quer. Kein Hinweis, keine Auswahl.
	var last := 0.0; for c: Dictionary in track.d.corners: last = maxf(last, fposmod(c.s - track.start, length))
	var dead: Rival = main.rivals[5]; var line := track.at(track.d.line, track.start + last); var mine := [1.0]; var laps_ := length * (int(part.runden) - 1)
	await until(func() -> bool: return car.gone > laps_ + last - 900.0 or car.out)
	if ahead(elias) < -45.0: elias.mend(); elias.place(car.s - 40.0, track.at(track.d.line, car.s - 40.0), car.vel.length() + 3.0)
	_side = 3.4; elias.pilot = _beside; elias.cap = INF; elias.gone = car.gone + ahead(elias) # erst auf dem letzten Stück Rad an Rad, vorher fährt er sein eigenes Rennen um dich herum
	await until(func() -> bool: return car.gone > laps_ + last - 420.0 or car.out)
	main.field.cars.erase(dead); dead.pilot = Callable(); dead.held = true; dead.cap = INF; dead.visible = true; dead.place(track.start + last - 12.0, line * 0.2); dead.yaw += 1.35; dead.out = true; main.wreck._trail(dead); dead.show_pose(1.0)
	await until(func() -> bool: return car.gone > laps_ + last - 235.0 or car.out); if car.out: await never
	mine[0] = signf(car.x - elias.x) if absf(car.x - elias.x) > 0.4 else -1.0; dead.place(track.start + last - 12.0, mine[0] * 3.4); dead.yaw += 1.35; dead.show_pose(1.0); talk.cut("w9"); talk.music("", 0.4)
	var held := 0.0; var t := 0.0
	while t < 1.15 and not car.out: var d := get_process_delta_time(); t += d; held += d * float(car.throttle > 0.45 and car.brake < 0.25); await get_tree().process_frame
	_over = true; on_step = Callable(); main.laps = 0
	if "--test=story_drive" in OS.get_cmdline_user_args(): print("  Entscheidung: %.2f von %.2f s auf dem Gas, Elias %.0f m, seitlich %.1f m" % [held, t, ahead(elias), elias.x - car.x])
	if held > t * 0.6 and not car.out: await _stays(last, laps_, mine[0])
	else: await _lifts()


## Du bleibst auf dem Gas. Das Auto steht auf deiner Seite, Elias hat zuerst gelenkt: Er gibt dir seinen Platz und fährt nach außen.
func _stays(last: float, from: float, side: float) -> void:
	elias.pilot = func(c: Vehicle, _dt: float) -> void: c.throttle = 0.0; c.brake = 0.0; c.steer = clampf(-side * 0.55, -1.0, 1.0)
	car.pilot = func(c: Vehicle, _dt: float) -> void: c.steer_to(16.0 + c.vel.length() * 0.2, -side * 2.2, minf(car.track.speed[int(car.s / track.length * track.n)] * 1.02, 60.0)) # zwei Sekunden lang führt das Auto dich durch die Lücke
	Vehicle.harm = 1.0; var hit := [false]; var t := 0.0; elias.broke.connect(func(_w: String, _a: Vector3, _d: float) -> void: hit[0] = true)
	while t < 2.6 and car.gone < from + last + 40.0: t += get_process_delta_time(); await get_tree().process_frame
	if not elias.burnt: elias._blast(26.0, 62.0, 0.9, Vector2(track.right[int(elias.s / track.length * track.n) % track.n]) * -side)
	if "--test=story_drive" in OS.get_cmdline_user_args(): print("  Entscheidung danach: du %.1f m quer mit %.0f km/h, gerammt %s, Elias %.1f m quer, das Auto %.1f m, Schaden %.2f" % [car.x, car.vel.length() * 3.6, car.out, elias.x, side * 3.4, car.bent if "bent" in car else -1.0])
	elias.vel *= 0.2; elias.pilot = Callable(); car.pilot = Callable(); ui.hud(""); for b: String in ["Motor", "Effekte"]: create_tween().tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b), v), 0.0, -26.0, 2.5)
	await wait(_sec(3.0)); await say("w10"); await wait(_sec(2.5)); talk.say("w11"); await until(func() -> bool: return car.gone > from + track.length - 2.0 or car.out)
	car.cap = 30.0; await wait(_sec(5.0)); await ui.dark(1.0, _sec(3.0)); CarSound.levels(); StoryBook.finish(get_tree(), {"ende": 1})


## Du gehst vom Gas. Elias kommt durch.
func _lifts() -> void:
	elias.pilot = Callable(); await wait(0.45); ui.darkness = 1.0; ui.queue_redraw(); car.held = true
	for b: String in ["Motor", "Effekte"]: AudioServer.set_bus_mute(AudioServer.get_bus_index(b), true)
	if main.vr: main.goggles.blackout(60.0)
	await wait(_sec(4.0)); await say("x1"); await wait(_sec(2.2)); await say("x2"); await wait(_sec(2.5)); await say("p1"); await wait(_sec(4.0)); StoryBook.finish(get_tree(), {"ende": 2})
