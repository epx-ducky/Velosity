extends Node
## Rennen im Zeitraffer: -- --novr --day --autopilot --test=race [--runden=3]. Prüft, dass niemand hängen bleibt und nichts ineinander steckt.
var main: Node3D


func _ready() -> void:
	main.set_process(false); var f: Field = main.field; var t: Track = main.track; var car: Car = main.car; car.set_process(false); var laps := 3; var worst_ms := 0.0; var sum := 0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--runden="): laps = int(a.get_slice("=", 1))
	var gone: Array = f.cars.map(func(_c: Vehicle) -> float: return 0.0); var slow: Array = gone.duplicate(); var stuck := 0.0; var time := 0.0
	for r: Rival in main.rivals: r.go = true
	while time < laps * 130.0 and gone.max() < laps * t.length:
		var old: Array = f.cars.map(func(c: Vehicle) -> float: return c.s)
		var t0 := Time.get_ticks_usec(); car._drive(); f.advance(1.0 / 60.0); var us := Time.get_ticks_usec() - t0; sum += us; worst_ms = maxf(worst_ms, us / 1000.0); time += 1.0 / 60.0
		for r: Rival in main.rivals: if r._stuck > 3.0 and int(time * 60.0) % 90 == 0: print('STECKT %d %.0f s: s %.0f x %.1f Winkel %d v %.1f Richtung %.0f Zug %.1f Gas %.1f Bremse %.1f Boden %d frei %s Abstand %s' % [f.cars.find(r), time, r.s, r.x, rad_to_deg(angle_difference(t.heading(r.s), r.yaw)), r.vel.length(), r._dir, r._turn, r.throttle, r.brake, r.ground, not r._busy(), f.cars.map(func(c: Vehicle) -> int: return int(wrapf(c.s - r.s, -2000, 2000)))])
		for i in f.cars.size():
			gone[i] += wrapf(f.cars[i].s - old[i], -t.length * 0.5, t.length * 0.5); slow[i] = slow[i] + 1.0 / 60.0 if f.cars[i].vel.length() < 3.0 else 0.0; stuck = maxf(stuck, slow[i])
	for q: Array in f.log_: print("STOSS %s an %s, %.1f m/s" % [f.cars.find(q[0]), f.cars.find(q[1]), q[2]])
	var hard := f.log_.filter(func(q: Array) -> bool: return q[2] > 2.0).size(); var saved := 0
	for r: Rival in main.rivals: saved += r.rescues
	var ok: bool = f.worst < 0.03 and stuck < 25.0 and gone.min() > (laps - 1) * t.length
	print("RENNEN %d Runden in %.0f s, Runden je Auto %s, Kontakte %d (hart %d), Notlösungen %d, längster Stillstand %.1f s, Restüberschneidung %.1f mm, Rechenzeit je Bild %.2f ms (höchstens %.1f)" % [laps, time, gone.map(func(g: float) -> String: return "%.2f" % (g / t.length)), f.contacts, hard, saved, stuck, f.worst * 1000.0, sum / 1000.0 / (time * 60.0), worst_ms])
	print("RENNEN ", "OK" if ok else "FEHLER"); await get_tree().process_frame; get_tree().quit(0 if ok else 1)
