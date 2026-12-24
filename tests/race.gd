extends Node
## Rennen im Zeitraffer: -- --novr --day --test=race [--runden=5] [--seed=1] [--autopilot] [--stoesse]. Ohne --autopilot fahren nur die Gegner.
## Zählt Überholungen, Berührungen, Fehler und Stillstand.
var main: Node3D


func _ready() -> void:
	main.set_process(false); var f: Field = main.field; var t: Track = main.track; var car: Car = main.car; var laps := 5; var args := OS.get_cmdline_user_args(); var sum := 0; var most := 0
	for a in args: if a.begins_with("--runden="): laps = int(a.get_slice("=", 1))
	if not "--autopilot" in args: f.cars.erase(car); car.position.y -= 500.0
	car.set_process(false); var n := f.cars.size(); var slow: Array = f.cars.map(func(_c: Vehicle) -> float: return 0.0); var stuck := 0.0; var time := 0.0; var ends := {}; var marks := {}; var laptimes := {}; var last := f.order(); var passes := 0; var early := 0; var close := 0.0; var log_n := 0
	for r: Rival in main.rivals: r.go = true
	for c in f.cars: marks[c] = 0.0; laptimes[c] = []
	var all := f.cars.duplicate(); var gone_: Array = []
	while time < laps * 140.0 and ends.size() + gone_.size() < n:
		var t0 := Time.get_ticks_usec(); if car in f.cars: car._drive()
		f.advance(1.0 / 60.0); var us := Time.get_ticks_usec() - t0; sum += us; most = maxi(most, us); time += 1.0 / 60.0
		for i in n:
			var c: Vehicle = all[i]; if c in gone_: continue
			if c.out and c.out_t > Vehicle.H.bergen_nach and not ends.has(c): gone_.append(c); f.cars.erase(c); last.erase(c); c.position.y -= 500.0; print("  AUSFALL %s in Runde %d" % [_name(c), laptimes[c].size() + 1]); continue
			slow[i] = slow[i] + 1.0 / 60.0 if c.vel.length() < 3.0 and not c.out else 0.0; stuck = maxf(stuck, slow[i])
			if c.gone > t.length * (laptimes[c].size() + 1): laptimes[c].append(time - marks[c]); marks[c] = time
			if c.gone > t.length * laps and not ends.has(c): ends[c] = time
		while log_n < f.log_.size():
			var q: Array = f.log_[log_n]; log_n += 1
			if "--stoesse" in args: print("STOSS %.1f s bei %d m: %s an %s, %.1f m/s | %s" % [time, q[0].s, _name(q[0]), _name(q[1]), q[2], [q[0], q[1]].map(func(c: Vehicle) -> String: return "x %.1f v %.0f Ziel %.1f Grenze %.0f Fehler %.1f lose %s" % [c.x, c.vel.length(), c.get("aim") if c is Rival else 0.0, c.get("_limit") if c is Rival else 0.0, c.get("_slip_t") if c is Rival else 0.0, c.loose])])
		var now := f.order()
		for i in now.size() - 1: # Überholung zählt, wenn der neue Vordermann 4 m Vorsprung hat
			for k in range(i + 1, now.size()):
				if last.find(now[i]) > last.find(now[k]) and now[i].gone - now[k].gone > 4.0 and now[k].vel.length() > 20.0:
					if time > 15.0: passes += 1
					else: early += 1
					last.erase(now[i]); last.insert(last.find(now[k]), now[i])
			if now[i].gone - now[i + 1].gone < 25.0: close += 1.0 / 60.0 / (n - 1)
	var hard := f.log_.filter(func(q: Array) -> bool: return q[2] > 2.0).size(); var saved := 0; var wrong := 0
	for r: Rival in main.rivals: saved += r.rescues; wrong += r.mistakes
	for c in f.order(): var l: Array = laptimes[c]; print("  %-16s Ziel %s  beste Runde %s  letzte %s" % [_name(c), Car.clock(ends.get(c, 0.0)), Car.clock(l.min() if l else 0.0), Car.clock(l[-1] if l else 0.0)])
	var ok: bool = f.worst < 0.03 and stuck < 25.0 and ends.size() + gone_.size() == n and gone_.size() <= 2
	print("RENNEN %d Runden, %d von %d im Ziel, Schaden an %d, Überholungen %d (Start %d), Kontakte %d (hart %d), Fehler %d, Notlösungen %d, längster Stillstand %.1f s, dicht beisammen %d %%, Rest %.1f mm, Rechenzeit %.2f ms je Bild (max %.1f)  %s" % [laps, ends.size(), n, all.filter(func(c: Vehicle) -> bool: return c.worn > 0.0).size(), passes, early, f.contacts, hard, wrong, saved, stuck, close / time * 100.0, f.worst * 1000.0, sum / 1000.0 / (time * 60.0), most / 1000.0, "OK" if ok else "FEHLER"])
	await get_tree().process_frame; get_tree().quit(0 if ok else 1)


func _name(c: Vehicle) -> String: return c.who.name if c is Rival else "Autopilot"
