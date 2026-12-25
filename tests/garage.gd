extends Node
## Garage: Spielstand, Freischalten, Werte, Runden mit Tuning, Menüweg: --headless -- --novr --test=garage [--nur=werte|menue]
var main: Node3D
var _bad := 0

func _check(n: String, ok: bool) -> void: print("%s %s" % ["OK    " if ok else "FEHLER", n]); _bad += int(not ok)
func _wait(t: float) -> void: await get_tree().create_timer(t).timeout


## Zwei Autopilotrunden, die zweite zählt
func _lap(c: Dictionary) -> float:
	var car: Car = main.car; var laps := []; var time := 0.0; var f := func(t: float, _b: bool) -> void: laps.append(t)
	Tuning.apply(car, c); car.mend(); car.hits = 0; car.autopilot = true; car.place(main.track.start - 10.5, -3.1); car.lap_on = false; car.lap_done.connect(f)
	var was: Field = car.field; car.field = null
	while laps.size() < 2 and time < 300.0: car._drive(); car.step(1.0 / 120.0); car.step(1.0 / 120.0); time += 1.0 / 60.0 # ohne Bild und Ton: tausende Töne in einem Bild halten Godot danach minutenlang auf
	car.field = was; car.lap_done.disconnect(f); car.autopilot = false; return laps[1] if laps.size() > 1 and car.hits == 0 else INF


func _row(t: String) -> MenuRow:
	for r in main.menu._list.get_children(): if r is MenuRow and r.title == t: return r
	return null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; main.set_process(false); main.car.set_process(false); var t: Track = main.track; var car: Car = main.car; var none := {}; var full := {}; var all := not ("--nur=werte" in OS.get_cmdline_user_args() or "--nur=menue" in OS.get_cmdline_user_args())
	for p: Dictionary in Tuning.D.teile: none[p.id] = 0; full[p.id] = Tuning.TOP
	# Startwagen = bisheriges Auto
	var b := Tuning.car(none, 0, 0); Tuning.apply(car, b); _check("Startwagen fährt wie bisher", absf(car.hold(50.0) - Track.grip(50.0) * car.tyres.grip()) < 0.001 and absf(car.air - Drivetrain.DRAG) < 1e-7 and absf(car.gears.force(60.0, 5) - Drivetrain.pull(60.0, 5)) < 0.001 and car.gears.lo[3] == Drivetrain.yellow[3])
	# Freischalten
	Tuning.read(false); Tuning.unlimited = true; _check("unbegrenzt: jede Stufe ohne Sieg", Tuning.points() == 24 and Tuning.buy("motor") and Tuning.fitted.motor == 1); Tuning.buy_all(); _check("unbegrenzt: alles voll", Tuning.fitted.values().all(func(v: int) -> bool: return v == Tuning.TOP) and Tuning.points() == 0 and Tuning.wins == 0); Tuning.unlimited = false
	Tuning.read(false); _check("ohne Sieg kein Teil", Tuning.points() == 0 and not Tuning.buy("motor")); Tuning.win(); _check("ein Sieg bringt 2 Upgrades", Tuning.points() == 2 and Tuning.fresh == 2)
	_check("kaufen, umbauen, Grenze", Tuning.buy("motor") and Tuning.buy("motor") and not Tuning.buy("motor") and Tuning.fit("motor", 1) and not Tuning.fit("motor", 3) and Tuning.fitted.motor == 1 and Tuning.owned.motor == 2)
	Tuning.paint.nummer = 44; Tuning.wing = -3; Tuning.file = "user://garage_test.cfg"; Tuning.save(true); Tuning.read(false); Tuning.read(true); _check("speichern und laden", Tuning.wins == 1 and Tuning.owned.motor == 2 and Tuning.fitted.motor == 1 and Tuning.paint.nummer == 44 and Tuning.wing == -3)
	var f := FileAccess.open(Tuning.file, FileAccess.WRITE); f.store_string("[stand]\nsiege=\"x\"\n[frei]\nmotor=99\n[lack]\ngrund=500\n"); f.close(); Tuning.read(true); _check("kaputte Datei schadet nicht", Tuning.wins == 0 and Tuning.owned.motor == 4 and Tuning.points() == 0 and Tuning.paint.grund == Tuning.D.lack.farben.size() - 1); DirAccess.remove_absolute(ProjectSettings.globalize_path(Tuning.file)); Tuning.read(false)
	for i in 30:
		Tuning.win()
		while Tuning.points(): for k: String in Tuning.owned: Tuning.buy(k)
	_check("nach %d Siegen ist alles frei" % int(Tuning.D.regeln.siege_bis_voll), Tuning.owned.values().all(func(v: int) -> bool: return v == Tuning.TOP) and Tuning.D.regeln.siege_bis_voll * Tuning.D.regeln.upgrades_pro_sieg == Tuning.owned.size() * Tuning.TOP); Tuning.read(false)
	if all or "--nur=werte" in OS.get_cmdline_user_args():
		# jede Stufe macht schneller
		var tick := Time.get_ticks_usec(); var s0 := Tuning.specs(b, t); print("Werte rechnen: %.1f ms" % ((Time.get_ticks_usec() - tick) / 1000.0)); var s1 := Tuning.specs(Tuning.car(full, 0, 0), t); var weak := []
		for p: Dictionary in Tuning.D.teile:
			var last: float = s0.runde; var line := []
			for i in range(1, 5):
				var l := none.duplicate(); l[p.id] = i; var r: float = Tuning.specs(Tuning.car(l, 0, 0), t).runde; line.append("%.2f" % (last - r))
				if r > last - 0.02: weak.append(p.id)
				last = r
			print("  %-12s Gewinn je Stufe %s s" % [p.name, ", ".join(line)])
		_check("jede Stufe macht schneller %s" % [weak], weak.is_empty())
		for q: Array in [["Start", s0], ["Voll", s1], ["Voll, flach", Tuning.specs(Tuning.car(full, -5, 0), t)], ["Voll, steil", Tuning.specs(Tuning.car(full, 5, 0), t)], ["Voll, kurz", Tuning.specs(Tuning.car(full, 0, -5), t)], ["Voll, lang", Tuning.specs(Tuning.car(full, 0, 5), t)]]: var s: Dictionary = q[1]; print("  %-12s %.0f km/h, %.0f PS, %.0f kg, 0-100 %.2f, 0-200 %.2f, Bremsen %.1f m, %.2f g, Runde %.2f" % [q[0], s.spitze, s.ps, s.kg, s.auf100, s.auf200, s.bremsweg, s.kurve, s.runde])
		# echte Runden
		var laps := {}
		for q: Array in [["Start", none, 0, 0], ["Voll", full, 0, 0]]: laps[q[0]] = _lap(Tuning.car(q[1], q[2], q[3])); print("  gefahren %-12s %s, höchste Reifentemperatur %.0f" % [q[0], Car.clock(laps[q[0]]), car.tyres.heat.max()])
		_check("volles Tuning bringt gefahren %.2f s" % (laps.Start - laps.Voll), laps.Start - laps.Voll > 3.0 and laps.values().max() < INF); _check("Rechnung nah am Fahren (%.2f und %.2f)" % [s0.runde, laps.Start], absf(s0.runde - laps.Start) < 2.5)
	if all or "--nur=menue" in OS.get_cmdline_user_args():
		# Gegner
		var r0: Rival = main.rivals[0]; for k: String in Tuning.owned: Tuning.owned[k] = Tuning.TOP; Tuning.fitted[k] = Tuning.TOP
		Tuning.wing = 5; main._strength(); main._strength(); var c := Tuning.car(Tuning.fitted, 0, 0); _check("Gegner haben denselben Ausbau, ohne deine Regler", is_equal_approx(r0.traction, c.antritt) and is_equal_approx(r0.hold_flat, c.halt) and is_equal_approx(r0.stop_flat, c.bremse) and is_equal_approx(r0.hold_wing, c.abtrieb / c.masse) and r0.traction > 15.0)
		Tuning.read(false); main._strength(); _check("ohne Ausbau wie bisher", is_equal_approx(r0.traction, 12.5) and is_equal_approx(r0.hold_flat, 17.0) and r0.stop_flat == 18.0)
		# Menüweg
		main.set_process(true); var m: Menu = main.menu; main._to_menu(); m.home(); await _wait(0.3); _row("Garage").pressed.emit(); await _wait(1.0); _check("Garage offen", m.garage.open and m._page.get_meta("titel") == "Garage" and not main.world.visible and get_viewport().get_camera_3d() == m.garage.room.cam)
		Tuning.unlimited = true; m.garage.parts(); _row("Alles voll ausbauen").pressed.emit(); _check("Knopf baut alles voll aus", Tuning.fitted.aero == Tuning.TOP and Tuning.fitted.gewicht == Tuning.TOP); Tuning.unlimited = false; Tuning.read(false)
		Tuning.wins = 1; m.garage.parts(); _row("Aerodynamik").grab_focus(); _row("Aerodynamik")._pressed(); _check("Enter schaltet frei", Tuning.fitted.aero == 1 and m.garage.room.shot == "aero" and "1 Upgrade frei" in m._sub.text); m.garage.setup(); _row("Flügel").step(2); m.garage.paint(); _row("Grundfarbe").step(4); _row("Startnummer").step(16)
		m.garage.home(); _row("Fertig").pressed.emit(); await _wait(1.0); m.garage.home(); _row("Fertig").pressed.emit(); await _wait(1.0); _check("zurück mit Tuning und Farbe am Auto", not m.garage.open and main.world.visible and m.at_home and get_viewport().get_camera_3d() == main.cam and car.hold_wing > 0.0049 and car.skin.tint[0].is_equal_approx(Tuning.colour(4)) and (car._body.get_node("nummer1") as Label3D).text == "23")
		# Sieg im Rennen
		Prefs.put("aufwaermrunde", false); main.begin("rennen"); m.close(); main.form.stop(); car.held = false; main._clock = 200.0; main._helped = false; var was := Tuning.wins; car.gone = t.length * 3.0; main._race(0.01); _check("Sieg zählt: " + str(m._page.get_meta("titel")), Tuning.wins == was + 1 and _row("In die Garage") != null)
		main.restart(); m.close(); main.form.stop(); main._clock = 200.0; main._helped = true; car.gone = t.length * 3.0; main._race(0.01); _check("Autopilot gewinnt nichts", Tuning.wins == was + 1 and _row("In die Garage") == null)
		main.restart(); m.close(); main.form.stop(); main._clock = 200.0; main._finish[main.rivals[0]] = 150.0; car.gone = t.length * 3.0; main._race(0.01); _check("Platz 2 gewinnt nichts", Tuning.wins == was + 1 and m._page.get_meta("titel") == "Platz 2")
	print("GARAGE ", "FEHLER" if _bad else "OK"); await get_tree().process_frame; get_tree().quit(_bad)
