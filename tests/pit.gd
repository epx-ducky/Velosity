extends Node
## Boxenstopp: -- --novr --test=pit [--runden=5] [--seed=1]. Eigener Stopp, Strafe, dann lohnt sich ein Stopp?, dann ein Rennen, in dem alle Gegner stoppen.
var main: Node3D
var _bad := 0
var _wet := Tyres.suited() ## bei Regen fahren alle mit dem passenden Regenreifen
var said := ""

func _check(n: String, ok: bool) -> void: print("%s %s" % ["OK    " if ok else "FEHLER", n]); _bad += int(not ok)

func _ready() -> void:
	main.set_process(false); var c: Car = main.car; var f: Field = main.field; var pit: Pit = main.pit; var t: Track = main.track; c.set_process(false); Vehicle.harm = 0.0; pit.told.connect(func(x: String, _g: bool) -> void: said = x)
	for r: Rival in main.rivals: r.position.y -= 500.0
	f.cars.assign([c]); c.autopilot = true
	if "--bilder" in OS.get_cmdline_user_args(): await _photos(c, f, pit, t); get_tree().quit(); return
	# eigener Stopp mit kaputtem Flügel
	var free := _through(c, f, pit, false, true); var stop := _through(c, f, pit, true, true)
	_check("Stopp mit Flügeltausch: neue Reifen %s, Flügel heil, %.1f s Standzeit" % [c.tyres.kind, stop[1]], c.tyres.kind == (_wet if _wet else "hart") and c.wing == [0.0, 0.0, 0.0] and c.tyres.wear.max() < 0.1 and stop[1] > 6.3 and stop[1] < 7.0 and c.penalty == 0.0 and "Los" in said)
	_through(c, f, pit, true, false); _check("ohne Begrenzer: %s" % said, c.penalty == 5.0); var plain: Array = _through(c, f, pit, true, true, false); _check("einfacher Stopp %.1f s" % plain[1], plain[1] > 2.4 and plain[1] < 2.8)
	var cost: float = plain[0] - free[0]; print("Ein Stopp kostet %.1f s gegen Durchfahren auf der Strecke" % cost)
	# Rundenzeit nach Verschleiß, daraus die beste Strategie
	var times: Array = []; _lap(c, -0.001)
	for w: float in [0.0, 0.5, 1.0, 1.4]: times.append(_lap(c, w))
	print("Rundenzeit bei Verschleiß 0, 50, 100, 140 %%: %s" % [times.map(Car.clock)])
	for n: int in [3, 5, 10]:
		var none := INF; var one := INF; var how := ""
		for a: String in Pit.D.sorten:
			none = minf(none, _stint(times, n, n, a))
			for b: String in Pit.D.sorten:
				for k in range(1, n): var sum := _stint(times, n, k, a) + _stint(times, n, n - k, b) + cost; if sum < one: one = sum; how = "%s, nach Runde %d %s" % [a, k, b]
		print("%2d Runden: ohne Stopp %.1f s, mit Stopp %.1f s (%s), Gewinn %.1f s" % [n, none, one, how, none - one])
		if n > 3 and not _wet: _check("Stopp lohnt sich bei %d Runden" % n, one < none - 2.0)
	await _race(c, f, pit, t); print("BOXEN ", "FEHLER" if _bad else "OK"); get_tree().quit(_bad)


## Von 700 m vor bis 700 m nach der Startlinie, mit oder ohne Stopp: [Zeit, Standzeit]
func _through(c: Car, f: Field, pit: Pit, stop: bool, limit: bool, broken := true) -> Array:
	var t: Track = main.track; c.mend(); pit.begin([c] as Array[Vehicle], c, 5); c.next_tyre = _wet if _wet else "hart"; if _wet: c.tyres.fit(_wet, INF)
	if broken: c.wing[0] = 0.7
	if not stop: c.mend()
	c.place(t.start - 700.0, t.lane(t.start - 700.0, 0.0), minf(60.0, t.speed[int(fposmod(t.start - 700.0, t.length) / t.length * t.n)])); c.gone = -700.0; c.hits = 0; var hits := 0; var sec := 0.0; var still := 0.0; var p: Dictionary = pit.plans[c]; p.from = c.x
	while c.gone < 700.0 and sec < 120.0:
		var r := pit._rel(c.s); c.autopilot = not stop
		if not c.pilot.is_valid():
			if not stop or r > pit._out + 230.0: c._drive()
			elif r > pit._out + 110.0: # allmählich auf die Ideallinie einfädeln
				var v := c.vel.length(); var to := c.s + 4.0 + v * 0.3; c.gears.auto = true; c.limiter = false; c.steer_to(4.0 + v * 0.3, lerpf(pit.D.aus[2], t.at(t.d.line, to), smoothstep(pit._out + 110.0, pit._out + 230.0, pit._rel(to))), t.speed[int(fposmod(c.s, t.length) / t.length * t.n)])
			else: # wie ein Spieler: rechts in die Gasse, bremsen, Begrenzer an
				var v := c.vel.length(); p.phase = "ein" if r < 0.0 else "raus"; var side := pit._path(r + 4.0 + v * 0.16, p) if r > pit._in - 240.0 else c.x; p.phase = ""; var want := 90.0 if r > pit.D.zone[1] else sqrt(22.0 ** 2 + 30.0 * maxf(pit.D.zone[0] - r, 0.0)) if limit else 34.0
				c.gears.auto = true; c.steer_to(4.0 + v * 0.16, side, minf(want, t.speed[int(c.s / t.length * t.n)])); c.limiter = limit and r > pit._in and r < pit.D.zone[1]
		f.advance(1.0 / 60.0); pit.advance(1.0 / 60.0); sec += 1.0 / 60.0; still += float(c.held) / 60.0
		if c.hits > hits: hits = c.hits; print("  Wand bei %d m, x %.1f, %.0f m/s" % [pit._rel(c.s), c.x, c.vel.length()])
	if stop: _check("Durchfahrt %.1f s, Wandkontakte %d" % [sec, c.hits], c.hits == 0)
	c.autopilot = true; c.gears.auto = false; return [sec, still]


func _lap(c: Car, w: float) -> float:
	var usual := _wet if _wet else "mittel"; c.mend(); c.tyres.fit(usual, INF); c.tyres.wear.fill(w); c.place(main.track.start - 300.0, main.track.lane(main.track.start - 300.0, 0.0), 70.0); c.lap_on = false; c.last_lap = 0.0; var sec := 0.0
	if w < 0.0: c.tyres.fit(usual, main.track.length / Tyres.last(usual))
	while c.last_lap == 0.0 and sec < 200.0: c._drive(); c.step(1.0 / 120.0); sec += 1.0 / 120.0
	if w < 0.0: print("Verschleiß je Rad auf 1,06 Runden: %s" % [c.tyres.wear])
	return c.last_lap


## Summe der Rundenzeiten eines Satzes über k Runden in einem Rennen über n
func _stint(times: Array, n: int, k: int, kind: String) -> float:
	var sum := 0.0; var q: Dictionary = Pit.D.sorten[kind]; var at := [0.0, 0.5, 1.0, 1.4]
	for i in k:
		var w: float = (i + 0.5) / (maxi(n, 5) * Tyres.last(kind)); var j := 0 if w < 0.5 else 1 if w < 1.0 else 2; sum += remap(w, at[j], at[j + 1], times[j], times[j + 1]) - (float(q.halt) * Tyres.wet(kind) - 1.0) * (times[2] - times[0]) / float(Pit.D.verlust)
	return sum


func _race(c: Car, f: Field, pit: Pit, t: Track) -> void:
	var laps := 5; var seed_ := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runden="): laps = int(a.get_slice("=", 1))
		if a.begins_with("--seed="): seed_ = int(a.get_slice("=", 1))
	pit.stop(); main._field(true); main._grid(); f.cars.erase(c); c.position.y -= 500.0; Vehicle.harm = 1.0; pit.begin(f.cars, c, laps, seed_); pit.player = null; f.contacts = 0; f.log_.clear(); var ends := {}; var sec := 0.0; var stops := {}; var fines := 0.0; var worst := 0.0; var where: Array = []
	var dead: Array = []
	for r: Rival in main.rivals: r.go = true; r.broke.connect(func(w: String, _a: Vector3, dv: float) -> void: if w == "aus": dead.append("%s bei %d m, x %.0f, %.0f m/s, Reifen %d %%, zuvor %.1f" % [r.who.name, pit._rel(r.s), r.x, dv, r.tyres.wear.max() * 100.0, r.worn]))
	while sec < laps * 130.0 and ends.size() + dead.size() < f.cars.size():
		f.advance(1.0 / 60.0); pit.advance(1.0 / 60.0); sec += 1.0 / 60.0
		for r: Rival in main.rivals:
			if r.held and not stops.has(r): stops[r] = "%s Runde %d: %s > %s (%d %%)" % [r.who.name.get_slice(" ", 0), int(r.gone / t.length) + 1, r.tyres.kind, pit.plans[r].next, roundi(100.0 * r.tyres.wear.max())]
			if r.gone >= laps * t.length and not ends.has(r): ends[r] = sec; worst = maxf(worst, r.tyres.wear.max())
		while where.size() < f.contacts: var q: Array = f.log_[where.size()]; where.append("%d m, x %.0f, %.1f m/s" % [pit._rel(q[0].s), q[0].x, q[2]])
	for r: Rival in main.rivals: fines += r.penalty
	print("  " + "\n  ".join(stops.values())); print("  Ausfälle: %s, Reifen im Ziel %s" % [dead, main.rivals.map(func(r: Rival) -> String: return "%s %d" % [r.tyres.kind, r.tyres.wear.max() * 100.0])]); print("  Kontakte: %s" % [where])
	_check("%d Runden: %d von 7 im Ziel, %d Stopps, Strafen %.0f s, abgefahrenster Reifen im Ziel %d %%, Rechenschritt bis Runde %.0f s" % [laps, ends.size(), stops.size(), fines, roundi(worst * 100.0), sec], ends.size() >= 6 and (stops.size() >= ends.size() if laps >= 5 and not _wet else true) and fines == 0.0)


func _shot(n: String) -> void: await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://build/menu/%s.png" % n)


## Bilder: Einfahrt im Cockpit, Radwechsel von außen und innen, Gegner am Start mit Schrift und stehenden Rädern
func _photos(c: Car, f: Field, pit: Pit, t: Track) -> void:
	get_window().borderless = true; get_window().size = Vector2i(1920, 1080); main.mode = "rennen"; main.laps = 5; main._field(true); main._grid(); c.autopilot = false; main._help.modulate.a = 0.0; var cam: Camera3D = main.cam; var look := func(p: Vector3, at: Vector3, fov: float) -> void:
		cam.global_position = p; cam.look_at(at); cam.fov = fov; main.world.follow(p)
		for i in 20: c._pose(0.016); c._feedback(0.016); main.world.shade_car(c.position, 0.016); main.world.post(cam, c, main.rivals, 0.016); await get_tree().process_frame
	main._layer.visible = false; c.show_helmet(true); var g: Transform3D = main.rivals[0].global_transform
	for r: Rival in main.rivals: r.show_pose(0.016)
	await look.call(g * Vector3(-3.0, 1.3, 5.6), g * Vector3(0, 0.6, 1.2), 42.0); await _shot("heck_links"); await look.call(g * Vector3(3.0, 1.3, 5.6), g * Vector3(0, 0.6, 1.2), 42.0); await _shot("heck_rechts")
	await look.call(g * Vector3(-3.6, 1.0, -4.0), g * Vector3(0, 0.4, -0.6), 42.0); await _shot("raeder_stehen")
	pit.begin(f.cars, c, 5, 1); c.next_tyre = "weich"; c.wing[0] = 0.7; c.skin.wounds(c, c._wheels); var p: Dictionary = pit.plans[c]; c.place(t.start + pit.box(7) - 90.0, pit.lane, 20.0); c.gone = -20.0; c.limiter = true; var seen := 0
	var at := [-1.0, 0.3, 0.75, 1.1, 1.6, 2.2, 6.45]
	for i in 60 * 18:
		if not c.pilot.is_valid(): c.steer_to(8.0, pit.lane, 21.0)
		for r: Rival in main.rivals: r.held = true
		f.advance(1.0 / 60.0); pit.advance(1.0 / 60.0); c._pose(1.0 / 60.0); c._feedback(1.0 / 60.0)
		var t_now: float = -1.0 if p.phase == "" and i < 120 else p.t
		if i > 40 and seen < at.size() and t_now >= at[seen]:
			seen += 1; c.show_helmet(false); main._layer.visible = true; main._camera(0.016); main.view = 0; main.world.follow(c.position); main.world.post(cam, c, main.rivals, 0.016); main._process(0.0); await _shot("box_cockpit_%d" % seen); main._layer.visible = false; c.show_helmet(true)
			if seen > 1: var q := c.global_transform; await look.call(q * Vector3(-4.6, 1.75, -4.4), q * Vector3(-0.3, 0.5, -0.2), 50.0); await _shot("box_%d" % seen)
			if seen == 3: var q := c.global_transform; await look.call(q * Vector3(-3.1, 1.3, -3.2), q * Vector3(-1.6, 0.6, -1.7), 45.0); await _shot("box_nah"); await look.call(q * Vector3(1.6, 1.5, -6.6), q * Vector3(0, 0.9, -4.2), 40.0); await _shot("box_heber")
	pit.stop()
