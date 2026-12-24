extends Node
## Auffahren von hinten: -- --novr --day --test=rear [--strecke=..]. Das eigene Auto fährt langsam, bremst zu früh, verschaltet sich oder kommt schlecht aus der Kurve, 3 bis 7 Gegner dicht dahinter.
## Gut nur ohne Auffahrunfall ab 2 m/s, und die Gegner müssen trotzdem vorbeikommen. Seitliche Berührungen gibt es, weil das eigene Auto hier blind quer über die Bahn zieht.
## Danach Stöße von hinten: Gegner trifft mit 2, 5 und 10 m/s Unterschied, das eigene Auto darf bis 5 m/s nicht herausdrehen.
var main: Node3D
var car: Car
var t: Track
var ok := true
var _trail: Array = [] ## mit --spur: Verlauf vor harten Treffern


func _ready() -> void:
	main.set_process(false); car = main.car; car.set_process(false); t = main.track; car.hand = true
	for q: Array in _cases([["geht vom Gas", 1], ["bremst 50 bis 100 m zu früh", 2], ["60 bis 80 % in Kurven, enge Linie", 3], ["60 bis 80 % in Kurven, weite Linie", 4], ["verschaltet, beschleunigt kaum", 5], ["kommt schlecht aus der Kurve", 6], ["Flügelschaden", 7], ["kalte Reifen", 8], ["bremst auf der Geraden voll", 9], ["Schlangenlinien mit 85 %", 10]]): _run(q[0], q[1])
	if "--ohnestoss" not in OS.get_cmdline_user_args(): _push()
	print("VON HINTEN ", "OK" if ok else "FEHLER"); await get_tree().process_frame; get_tree().quit(0 if ok else 1)


## --fall=N: nur diesen
func _cases(l: Array) -> Array:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--fall="): return [l[int(a.get_slice("=", 1)) - 1]]
	return l


func _run(what: String, mode: int) -> void:
	var f: Field = main.field; var hits := 0; var hard := 0.0; var strong := 0; var rear := 0; var spins := 0; var passed := 0; var goes := 0; var rng := RandomNumberGenerator.new(); rng.seed = mode; var notes := ""
	for k in 12:
		f.log_.clear(); f._touching.clear(); for c in f.cars: c.mend()
		var at := t.length * (k + 0.5) / 12.0; var v0: float = t.speed[int(at / t.length * t.n)] * 0.85; var pack := 3 + k % 5; car.place(at, t.lane(at, 0.0), v0); car.gone = 0.0; car.autopilot = false
		if mode == 7: car.wing = [1.0, 1.0, 0.6]
		if mode == 8: car.tyres.fill(Tyres.D.kalt)
		for i in main.rivals.size():
			var r: Rival = main.rivals[(i + k) % main.rivals.size()]; r.drive_as(r.who, 0.95, k); var back: float = 13.0 + 12.0 * i if i < pack else 900.0 + 30.0 * i; r.place(at - back, t.lane(at - back, 0.0), v0); r.gone = -back; r.go = true
		var pace := rng.randf_range(0.6, 0.8); var lift := rng.randf_range(1.0, 3.0); var early := rng.randf_range(50.0, 100.0); var spun := false; var log_n := 0
		for n in 60 * 26:
			var time := n / 60.0; var i := int(car.s / t.length * t.n); var plan: float = t.speed[(i + 1) % t.n]; var v := car.vel.length(); var want := plan * 0.97; var off := 0.0; var beat := fmod(time, 6.0)
			match mode:
				1: if beat > lift and beat < lift + 2.0: want = -1.0
				2: want = minf(plan, t.speed[int((car.s + early) / t.length * t.n) % t.n]) * 0.97
				3, 4: want = plan * (pace if plan < 60.0 else 0.95); off = _inside(car.s) * (3.0 if mode == 3 else -3.0)
				5: if beat > lift and beat < lift + 2.5: want = minf(want, v)
				6: if t.speed[(i + 20) % t.n] > plan + 1.0 and plan < 55.0: want = plan * 0.75
				9: if beat > lift and beat < lift + 1.3 and plan > 50.0: want = 0.0
				10: want = plan * 0.85; off = sin(time * 1.3) * 4.5
			car.follow(off, maxf(want * (car.pace(maxf(want, 5.0)) if mode in [7, 8] else 1.0), 0.0))
			if mode == 1 and want < 0.0 or mode == 5 and want == v: car.throttle = 0.0 if mode == 1 else 0.15; car.brake = 0.0
			for r: Rival in main.rivals: # fährt selbst niemandem hinten drauf
				var g := r.gone - car.gone - 6.5; var near := v - r.vel.length()
				if g > -2.0 and g < 60.0 and near > 0.0 and absf(r.x - car.x) < 2.2 and near * near / 30.0 + near * 0.2 + 1.0 > g: car.throttle = 0.0; car.brake = 1.0
			var gaps := {}; for r: Rival in main.rivals: gaps[r] = [car.gone - r.gone, r.vel.length() - v]
			if "--spur" in OS.get_cmdline_user_args() and n % 6 == 0: _trail.append("%.1f ich %.0f x%.1f |" % [time, v, car.x] + "".join(main.rivals.filter(func(r: Rival) -> bool: return absf(car.gone - r.gone) < 40.0).map(func(r: Rival) -> String: return " %s %.0fm v%.0f x%.1f z%.0f o%.1f g%.0f b%.1f" % [r.who.name.left(2), car.gone - r.gone, r.vel.length(), r.x, r.aim, r.offset, r._limit, r.brake])))
			f.advance(1.0 / 60.0); spun = spun or car.loose
			while log_n < f.log_.size():
				var q: Array = f.log_[log_n]; log_n += 1
				if car not in [q[0], q[1]]: continue
				if _trail and q[2] >= 2.0: print("\n".join(_trail.slice(-16))); _trail.clear()
				var r: Rival = q[1] if q[0] == car else q[0]; hits += 1; hard = maxf(hard, q[2]); strong += int(q[2] >= 2.0 and gaps[r][0] > 3.4 and gaps[r][1] > 0.0); rear += int(gaps[r][0] > 3.4 and gaps[r][1] > 0.0); notes += "\n     Fahrt %d, %.1f s, %s %.1f m/s bei %d m, Lücke %.1f, %.0f schneller, ich x %.1f, er x %.1f Ziel %.1f Spur %.1f Grenze %.0f Bremse %.1f unruhig %.1f" % [k, time, r.who.name.get_slice(" ", 0), q[2], car.s, gaps[r][0], gaps[r][1], car.x, r.x, r.aim, r.offset, r._limit, r.brake, r.get("_wild") if r.get("_wild") != null else 0.0]
		goes += pack; spins += int(spun); for r: Rival in main.rivals: passed += int(r.gone > car.gone)
	var good := strong == 0 and hits <= 8 and passed >= goes * (0.2 if mode == 10 else 0.6); ok = ok and good
	print("HINTEN %-36s 12 Fahrten: Kontakte %d, davon aufgefahren %d, ab 2 m/s aufgefahren %d, stärkster %.1f, Dreher %d, vorbei %d von %d  %s%s" % [what, hits, rear, strong, hard, spins, passed, goes, "gut" if good else "FEHLER", notes])


func _inside(s: float) -> float: return signf(angle_difference(t.heading(s), t.heading(s + 25.0))) if absf(angle_difference(t.heading(s), t.heading(s + 25.0))) > 0.06 else 0.0


func _push() -> void:
	var f: Field = main.field; var r: Rival = main.rivals[0]; for o: Rival in main.rivals: o.go = false; o.place(car.s + 700.0 + 20.0 * o.who.nummer, 0.0)
	var straight := 0; var bend := 0
	for i in t.n:
		if t.speed[i] > t.speed[straight]: straight = i
		if t.speed[i] < 50.0 and t.speed[i] > 38.0 and absf(angle_difference(t.heading(i * t.length / t.n), t.heading(i * t.length / t.n + 20.0))) > absf(angle_difference(t.heading(bend * t.length / t.n), t.heading(bend * t.length / t.n + 20.0))): bend = i
	for where: Array in [["Gerade", straight * t.length / t.n], ["Kurve", bend * t.length / t.n]]:
		for dv: float in [2.0, 5.0, 10.0]:
			var line := ""; var worst := 0
			for side: float in [-1.2, -0.6, 0.0, 0.6, 1.2]:
				f.log_.clear(); f._touching.clear(); car.mend(); r.mend(); var v: float = minf(t.speed[int(where[1] / t.length * t.n)] * 0.9, 62.0); car.place(where[1], t.lane(where[1], 0.0), v); r.place(where[1] - 6.3, t.lane(where[1], 0.0) + side, v + dv); r.go = true; r.pilot = func(c: Vehicle, _d: float) -> void: c.follow(side, v + dv)
				var turn := 0.0; var spun := false
				for n in 150: car.follow(0.0, v); f.advance(1.0 / 60.0); spun = spun or car.loose; turn = maxf(turn, absf(angle_difference(car.vel.angle(), car.yaw))); if f.log_.size() > 0: r.pilot = func(c: Vehicle, _d: float) -> void: c.throttle = 0.0; c.brake = 1.0
				r.pilot = Callable(); worst += int(spun); line += " %+.1f m: %s%.0f°" % [side, "DREHER " if spun else "" if f.log_ else "kein Kontakt ", rad_to_deg(turn)]
			var good := worst == 0 or dv > 5.0; ok = ok and good; print("STOSS %-6s %2d m/s %s  %s" % [where[0], dv, line, "gut" if good else "FEHLER"])
