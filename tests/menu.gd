extends Node
## Menü mit Tastatur, Gamepad und Maus durchspielen, mit --bilder jeden Schirm als Bild: -- --novr --test=menu [--bilder]
var main: Node3D
var _bad := 0

func _check(n: String, ok: bool) -> void: print("%s %s" % ["OK    " if ok else "FEHLER", n]); _bad += int(not ok)
func _wait(t: float) -> void: await get_tree().create_timer(t).timeout
func _send(e: InputEvent) -> void: Input.parse_input_event(e); await get_tree().process_frame; await get_tree().process_frame
func _tap(k: Key) -> void:
	for d: bool in [true, false]: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = d; await _send(e)
func _pad(b: JoyButton) -> void:
	for d: bool in [true, false]: var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = d; await _send(e)
func _click(c: Control, at: Vector2) -> void:
	var p := get_viewport().get_final_transform() * c.get_global_transform_with_canvas() * at; var m := InputEventMouseMotion.new(); m.position = p; m.global_position = p; await _send(m)
	for d: bool in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = p; e.global_position = p; e.pressed = d; await _send(e)
func _row(t: String) -> MenuRow:
	for r in main.menu._list.get_children(): if r is MenuRow and r.title == t: return r
	return null
func _on() -> String: var f := get_viewport().gui_get_focus_owner(); return f.title if f is MenuRow else str(f)

func _shot(n: String) -> void:
	if "--bilder" not in OS.get_cmdline_user_args(): return
	await _wait(2.2); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://build/menu/%s.png" % n)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/menu")); get_window().borderless = true; get_window().size = Vector2i(1920, 1080); await _wait(0.3)
	var m: Menu = main.menu; main._to_menu(); m.home(); await _wait(0.5); _check("Hauptmenü hält das Spiel an", m.visible and get_tree().paused and _on() == "Rennen"); await _shot("1_hauptmenue")
	await _tap(KEY_DOWN); _check("Pfeil runter: " + _on(), _on() == "Freies Fahren"); await _tap(KEY_DOWN); await _tap(KEY_ENTER); await _wait(1.0); _check("Garage öffnet", m.garage.open and m._page.get_meta("titel") == "Garage"); await _tap(KEY_ESCAPE); await _wait(1.0); _check("Esc: zurück aus der Garage", not m.garage.open and m._page.get_meta("titel") == ""); _row("Garage").grab_focus()
	await _tap(KEY_UP); await _tap(KEY_UP); await _tap(KEY_ENTER); await _wait(0.4); _check("Rennen offen: " + _on(), _on() == "Runden"); await _shot("2_rennen")
	await _tap(KEY_RIGHT); _check("Runden rechts: 5", Prefs.get_("runden") == 5.0); await _tap(KEY_LEFT); _check("Runden links: 3", Prefs.get_("runden") == 3.0)
	await _pad(JOY_BUTTON_DPAD_DOWN); _check("Gamepad runter: " + _on(), _on() == "Gegnerstärke"); await _pad(JOY_BUTTON_A); _check("Gamepad A: schwer", Prefs.get_("gegner_staerke") == "schwer"); await _pad(JOY_BUTTON_DPAD_LEFT); _check("Gamepad links: mittel", Prefs.get_("gegner_staerke") == "mittel")
	await _click(_row("Runden"), Vector2(600, 25)); _check("Maus rechter Pfeil: 5", Prefs.get_("runden") == 5.0); await _click(_row("Runden"), Vector2(360, 25)); _check("Maus linker Pfeil: 3", Prefs.get_("runden") == 3.0)
	await _click(_row("Strecke"), Vector2(100, 25)); await _wait(0.4); _check("Streckenwahl", m._page.get_meta("titel") == "Strecke"); await _shot("3_strecken"); var cards := m._list.get_child(0).get_children(); var draft := TrackInfo.all().map(func(d: Dictionary) -> bool: return d.fertig).find(false)
	if draft >= 0: await _click(cards[draft], Vector2(100, 200)); _check("Entwurf nicht wählbar", m._page.get_meta("titel") == "Strecke" and Prefs.get_("strecke") == "monte_velora")
	await _tap(KEY_ESCAPE); await _wait(0.3); _check("Esc zurück", m._page.get_meta("titel") == "Rennen"); await _click(_row("Starterliste"), Vector2(100, 25)); await _wait(0.4); _check("Starterliste: " + _on(), _on() == "Milo Kestrand"); await _shot("4_starter_1"); await _tap(KEY_DOWN); await _tap(KEY_DOWN); await _tap(KEY_DOWN); _check("Kamera beim vierten Fahrer", m.driver == 3); await _shot("4_starter_4")
	await _pad(JOY_BUTTON_B); await _pad(JOY_BUTTON_B); await _wait(0.3); _check("Gamepad B zurück", m._page.get_meta("titel") == ""); m.settings(); await _shot("5_einstellungen")
	var bus := AudioServer.get_bus_volume_db(0); _row("Lautstärke gesamt").step(-1); _check("Lautstärke wirkt", AudioServer.get_bus_volume_db(0) < bus - 0.5); _row("Lautstärke gesamt").step(1)
	_row("Grafik").step(1); _check("Grafik wirkt", get_viewport().scaling_3d_scale < 0.9); _row("Grafik").step(-1); _check("Grafik zurück", get_viewport().scaling_3d_scale == 1.0)
	m.bind(); await _shot("6_tasten"); await _tap(KEY_ESCAPE); await _wait(0.3); _check("Belegung abbrechen", m._page.get_meta("titel") == "Einstellungen" and m.binding == -1)
	var real := FileAccess.get_file_as_string(Keys.FILE); Keys.map = Keys.defaults(); Keys.apply(); await _click(_row("Tasten belegen"), Vector2(100, 25)); await _wait(0.4); _check("Tastenliste mit %s" % _row("Heckflügel (DRS)").note, _row("Heckflügel (DRS)").note == Keys.label("k%d" % KEY_SPACE)); await _shot("6b_tastenliste")
	await _click(_row("Heckflügel (DRS)"), Vector2(100, 25)); await _wait(0.2); _check("fragt nur nach DRS", Keys.ACTIONS[m.binding][0] == "drs"); await _shot("6c_drs"); await _tap(KEY_ENTER); _check("Enter wird abgelehnt", m.binding >= 0 and Keys.map.drs == "k%d" % KEY_SPACE); await _tap(KEY_F); await _wait(0.2); _check("DRS liegt auf F", Keys.map.drs == "k%d" % KEY_F and InputMap.event_is_action(Keys.to_event("k%d" % KEY_F), "drs") and _row("Heckflügel (DRS)").note == "F")
	await _click(_row("Heckflügel (DRS)"), Vector2(100, 25)); await _wait(0.2); await _tap(KEY_E); await _wait(0.2); _check("DRS auf E tauscht mit Hochschalten", Keys.map.drs == "k%d" % KEY_E and Keys.map.shift_up == "k%d" % KEY_F)
	if real: var f := FileAccess.open(Keys.FILE, FileAccess.WRITE); f.store_string(real); f.close() # die Belegung des Spielers bleibt
	else: DirAccess.remove_absolute(ProjectSettings.globalize_path(Keys.FILE))
	Keys.map = Keys.defaults(); Keys.apply(); await _tap(KEY_ESCAPE); await _wait(0.3); _check("zurück zu den Einstellungen", m._page.get_meta("titel") == "Einstellungen"); m.home(); await _wait(0.2)
	await _tap(KEY_DOWN); await _tap(KEY_ENTER); await _wait(0.4); _check("Freies Fahren: erst die Strecke wählen", m._page.get_meta("titel") == "Freies Fahren" and get_viewport().gui_get_focus_owner() is TrackCard); await _shot("6d_frei"); await _tap(KEY_ESCAPE); await _wait(0.3); _check("Esc: zurück ins Hauptmenü", m._page.get_meta("titel") == ""); await _tap(KEY_DOWN); await _tap(KEY_ENTER); await _wait(0.4); await _tap(KEY_ENTER); await _wait(1.0); _check("Freies Fahren läuft ohne Gegner", not m.visible and not get_tree().paused and main.field.cars.size() == 1 and not main.rivals[0].visible); await _tap(KEY_ESCAPE); await _wait(0.2); _check("Esc: Pause", m.visible and get_tree().paused); await _shot("7_pause")
	_row("Hauptmenü").pressed.emit(); await _wait(1.0); _check("zurück im Hauptmenü mit Feld", m.at_home and main.field.cars.size() == 8 and main.rivals[0].visible)
	m.race(); _row("Rennen starten").grab_focus(); await _tap(KEY_ENTER); await _wait(1.0); _check("Rennen läuft: 3 Runden, Platz 8", not m.visible and main.laps == 3 and main.field.rank(main.car) == 8)
	_check("Aufwärmrunde läuft", main.form.phase == "runde"); Prefs.put("aufwaermrunde", false); main.form.stop(); main._clock = 251.3; for i in 7: main.rivals[i].gone = main.track.length * 3.0 - 20.0 - 31.0 * i
	main.car.gone = main.track.length * 3.0; main.car.best_lap = 81.234; main._finish[main.rivals[2]] = 247.9; main._finish[main.rivals[0]] = 249.4; await _wait(0.2); _check("Ziel: %s" % m._page.get_meta("titel"), m._page.get_meta("titel") == "Platz 3" and get_tree().paused); await _shot("8_ergebnis")
	_row("Noch einmal").pressed.emit(); await _wait(1.0); _check("noch einmal: 3 Runden", main.laps == 3 and not m.visible and main._finish.is_empty())
	_check("Schaden wirkt ab Start", Vehicle.harm == 1.0); main._test = false; main.form.stop(); Vehicle.mild = -INF; main.car.struck(22.0, true, Vector2.from_angle(main.car.yaw)); await _wait(3.4); _check("Totalschaden: Ausfallseite", m._page.get_meta("titel") == "Ausgeschieden" and get_tree().paused); await _shot("9_ausgeschieden")
	_row("Neu starten").pressed.emit(); await _wait(1.0); _check("neu gestartet mit heilem Auto", not main.car.out and main.car.lost == -1 and not m.visible and main.car._wheels.all(func(w: Node3D) -> bool: return w.visible)); Vehicle.mild = -INF; main.rivals[3].struck(22.0, true, Vector2.RIGHT); main.rivals[3].out_t = 20.0; await _wait(0.3); _check("ausgefallener Gegner geborgen", main.field.cars.size() == 7 and not main.rivals[3].visible)
	main.restart(); _check("Neustart bringt ihn zurück", main.field.cars.size() == 8 and main.rivals[3].visible and not main.rivals[3].out)
	print("MENUE ", "FEHLER" if _bad else "OK"); get_tree().quit(_bad)
