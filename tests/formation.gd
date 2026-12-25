extends Node
## Aufwärmrunde, Einparken, Ampel, Start: --fixed-fps 60 -- --novr --test=formation [--bilder]. Das eigene Auto folgt mit dem Autopiloten hinter dem Feld.
var main: Node3D
var _bad := 0

func _check(n: String, ok: bool) -> void: print("%s %s" % ["OK    " if ok else "FEHLER", n]); _bad += int(not ok)
func _shot(n: String) -> void:
	if "--bilder" not in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://build/menu/%s.png" % n)

func _ready() -> void:
	Prefs.put("aufwaermrunde", true); if Tyres.suited(): Prefs.put("startreifen", Tyres.suited())
	get_window().borderless = true; get_window().size = Vector2i(1920, 1080); main.begin("rennen"); main.car.autopilot = true; var f: Formation = main.form; var c: Car = main.car; var t := 0.0; var top := 0.0; var near := INF; var hits: int = main.field.contacts; var said := 0; var passed := false; var seen := 0
	_check("beginnt mit kalten Reifen", f.phase == "runde" and c.tyres.heat[0] == 60.0)
	while f.phase == "runde" and t < 300.0:
		await get_tree().process_frame; t += get_process_delta_time(); top = maxf(top, c.vel.length()); near = minf(near, f.row[6].gone - c.gone); passed = passed or main.field.rank(c) != 8
		if int(t / 20.0) > said: said += 1; print("%3d s  Tempo %s  Lücken %s  Reifen %s / vorn %s" % [t, f.row.map(func(a: Vehicle) -> int: return int(a.vel.length() * 3.6)), range(1, 8).map(func(i: int) -> int: return int(f.row[i - 1].gone - f.row[i].gone)), c.tyres.heat.map(func(h: float) -> int: return int(h)), f.row[0].tyres.heat.map(func(h: float) -> int: return int(h))])
		if said == 2 and seen == 0: seen = 1; await _shot("start_1_runde")
	_check("Runde dauert %.0f s, höchstens %.0f km/h, nie vor dem Feld (engste Lücke %.1f m)" % [t, top * 3.6, near], t > 90.0 and t < 200.0 and top < 53.0 and not passed and near > 5.0)
	_check("keine Berührungen: %d, kein Schaden: %s" % [main.field.contacts - hits, f.row.map(func(a: Vehicle) -> String: return "%.2f" % a.worn)], main.field.contacts == hits and f.row.all(func(a: Vehicle) -> bool: return a.worn == 0.0))
	_check("Reifen aller Autos warm: Halt %s" % [f.row.map(func(a: Vehicle) -> String: return "%.2f" % a.tyres.grip())], f.row.all(func(a: Vehicle) -> bool: return a.tyres.grip() > 0.93 * Tyres.base()))
	_check("alle auf ihrem Platz", range(8).all(func(i: int) -> bool: return absf(f.row[i].gone - f.slot(i)) < 0.2 and absf(f.row[i].x - f.side(i)) < 0.2)); c.throttle = 1.0; t = 0.0; var most := 0; var moved := false
	while f.phase == "ampel" and t < 12.0:
		await get_tree().process_frame; t += get_process_delta_time(); most = maxi(most, f.lit); moved = moved or f.row.any(func(a: Vehicle) -> bool: return a.vel.length() > 0.01)
		if f.lit == 4 and seen == 1: seen = 2; await _shot("start_2_ampel")
	_check("fünf Lichter, aus nach %.1f s, niemand rollt vorher" % t, most == 5 and t > 6.0 and t < 9.0 and not moved)
	_check("eigenes Auto ist frei", not c.held and not c.pilot.is_valid() and c.cap == INF); c.held = true; hits = main.field.contacts; t = 0.0 # der Autopilot weicht nicht aus, hier zählt der Start der Gegner
	while t < 3.0: await get_tree().process_frame; t += get_process_delta_time()
	_check("nach 3 s fahren alle Gegner, Berührungen %d: %s km/h" % [main.field.contacts - hits, f.row.map(func(a: Vehicle) -> int: return int(a.vel.length() * 3.6))], main.field.contacts == hits and main.rivals.all(func(a: Vehicle) -> bool: return a.vel.length() > 20.0 * Tyres.base())); _check("Rennuhr läuft: %.1f s, Runde 1" % main._clock, main._clock > 2.5 and main._clock < 3.5 and int(c.gone / main.track.length) == 0)
	Prefs.put("aufwaermrunde", false); main.restart(); _check("ohne Aufwärmrunde: gleich die Ampel, Reifen kalt", f.phase == "ampel" and c.tyres.heat[0] == 60.0 and c.held); main._to_menu(); _check("zurück im Menü: alles gelöst", f.phase == "" and not c.held and f.lit == 5)
	print("START ", "FEHLER" if _bad else "OK"); get_tree().quit(_bad)
