extends Node
## Bedienung in der Brille ohne Headset durchspielen: -- --quest --brille --test=vr [--bilder]. Controller werden vorgetäuscht.
var main: Node3D
var _bad := 0
var v: Vr

func _check(n: String, ok: bool) -> void: print("%s %s" % ["OK    " if ok else "FEHLER", n]); _bad += int(not ok)
## Beide Controller frei in der Luft, um deg nach rechts gedreht
func _air(deg: float) -> void: for i in 2: v.hands[i].position = Vector3(0, -0.3, -0.35) + Vector3(0.17 * (2 * i - 1), 0, 0).rotated(Vector3.BACK, -deg_to_rad(deg))
func _frames(n := 3) -> void: for i in n: await get_tree().process_frame
func _wait(t: float) -> void: await get_tree().create_timer(t).timeout
func _page() -> String: return main.menu._page.get_meta("titel", "")
func _on() -> String: var f := v.screen.gui_get_focus_owner(); return f.title if f is MenuRow else str(f)
func _row(t: String) -> MenuRow:
	for r in main.menu._list.get_children(): if r is MenuRow and r.title == t: return r
	return null
func _press(b: String, hand := 1) -> void: v.press(b, hand); await _frames()
func _push(d: Vector2) -> void: await _frames(1); v.said["r_primary"] = d; await _frames(1); v.said.erase("r_primary"); await _frames(2)

## Knopf oder Griff eine Weile halten
func _hold(b: String, hand: int, sec := 0.05) -> void: var k := v._name(b, hand); v.said[k] = 1.0; await _wait(sec); await _frames(); v.said[k] = 0.0; await _frames()

## Mit dem Strahl auf eine Stelle der Tafel zeigen und klicken
func _click(r: Control, at: Vector2, pull := true) -> void:
	var px := r.get_global_transform_with_canvas() * at / Vector2(Vr.PANEL) - Vector2(0.5, 0.5); var size := (v._panel.mesh as QuadMesh).size; var w := v._panel.global_transform * Vector3(px.x * size.x, -px.y * size.y, 0)
	v.hands[1].global_position = v.origin.global_transform * Vector3(0.22, -0.38, -0.25); v.hands[1].look_at(w); await _frames()
	if pull: v.said["r_trigger"] = 1.0; await _frames(); v.said["r_trigger"] = 0.0; await _frames()

func _shot(n: String) -> void:
	if "--bilder" not in OS.get_cmdline_user_args(): return
	await _wait(1.2); v._fade = 0.0; v.head.fov = 84.0; await _frames(); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://build/vr/%s_%s.jpg" % [main.track.info.id, n], 0.92)
	print("BILD ", n, "  Dreiecke ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), "  Aufrufe ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/vr")); await _frames(5); v = main.goggles; var m: Menu = main.menu; main._test = false
	main._to_menu(); m.home(); await _wait(0.5); _check("Hauptmenü auf der Tafel, Spiel steht: " + _on(), v._panel.visible and get_tree().paused and _on() == "Rennen"); await _click(_row("Garage"), Vector2(400, 30), false); _check("Zeigen wählt aus: " + _on(), _on() == "Garage"); _row("Rennen").grab_focus(); await _shot("1_menue")
	await _push(Vector2(0, -1)); _check("Stick runter: " + _on(), _on() == "Freies Fahren"); await _push(Vector2(0, 1)); _check("Stick hoch: " + _on(), _on() == "Rennen")
	await _press("ax_button"); await _wait(0.4); _check("A öffnet Rennen", _page() == "Rennen"); await _push(Vector2(1, 0)); _check("Stick rechts: 5 Runden, %s, %s" % [Prefs.get_("runden"), _on()], Prefs.get_("runden") == 5.0); await _push(Vector2(-1, 0)); _check("Stick links: 3 Runden", Prefs.get_("runden") == 3.0)
	await _click(_row("Runden"), Vector2(600, 25)); _check("Trigger auf rechten Pfeil: 5, %s" % Prefs.get_("runden"), Prefs.get_("runden") == 5.0); await _click(_row("Runden"), Vector2(360, 25)); _check("Trigger auf linken Pfeil: 3", Prefs.get_("runden") == 3.0); await _shot("2_rennen")
	await _click(_row("Starterliste"), Vector2(100, 25)); await _wait(0.4); await _push(Vector2(0, -1)); _check("Starterliste: Fahrer 2, Standort wechselt, %s %d %s" % [_page(), m.driver, v._spot], _page() == "Starterliste" and m.driver == 1 and v._spot == "strecke1"); await _shot("3_starter"); await _press("by_button"); await _press("by_button"); await _wait(0.3); _check("B zurück ins Hauptmenü", _page() == "")
	await _click(_row("Garage"), Vector2(100, 30)); await _wait(1.0); _check("Garage offen, Kopf im Raum", m.garage.open and v.origin.global_position.y < -190.0); await _shot("4_garage"); await _click(_row("Lackierung"), Vector2(100, 30)); await _wait(0.4); _check("Lackierung", _page() == "Lackierung"); await _shot("5_lack"); await _press("by_button"); await _press("by_button"); await _wait(1.0); _check("zurück auf der Strecke", not m.garage.open and v.origin.global_position.y > -100.0 and v.head.environment == null)
	m.settings(); await _wait(0.3); _check("Einstellungen ohne Tasten und Vollbild", _row("Steuerung") and not _row("Vollbild") and not _row("Grafik") and not _row("Tasten belegen")); m.race(); await _wait(0.2)
	Prefs.put("vr_hilfe", false); await _click(_row("Rennen starten"), Vector2(100, 30)); await _wait(0.4); _check("vor der ersten Fahrt: Steuerung", _page() == "Steuerung"); await _shot("6_steuerung"); await _press("ax_button"); await _wait(1.0)
	_check("Aufwärmrunde läuft, Kopf im Cockpit", main.form.phase == "runde" and not m.visible and v._sign.visible and v.origin.global_position.distance_to(main.car.global_transform * Vr.EYE) < 0.05); await _shot("7_aufwaermrunde")
	main.form.stop(); v.said["r_trigger"] = 1.0; await _wait(0.8); _check("rechter Trigger gibt Gas: %.0f km/h" % (main.car.vel.length() * 3.6), main.car.throttle > 0.9 and main.car.vel.length() > 1.0); _air(-50.0); await _wait(0.4); _check("Hände in der Luft nach links gedreht: Auto lenkt links, %s" % Prefs.get_("vr_lenkart"), main.car.steer < -0.4 and Prefs.get_("vr_lenkart") == "haende"); _air(0.0); Prefs.put("vr_lenkart", "lenkrad"); await _frames(); v.hold(0.0); await _wait(0.1); v.hold(deg_to_rad(-60.0)); await _wait(0.4); _check("Lenkrad links gedreht: Auto lenkt links, Räder und Hände auch", main.car.steer < -0.5 and main.car._wheel.at < -0.9 and v.held == [true, true]); v.hold(0.0); v.said["r_primary"] = Vector2(1, 0); await _wait(0.4); _check("Stick lenkt dabei nicht", absf(main.car.steer) < 0.01); Prefs.put("vr_lenkart", "normal"); v.said = {"l_primary": Vector2(-1, 0)}; await _wait(0.4); _check("umgestellt: Stick lenkt links", main.car.steer < -0.5); Prefs.put("vr_lenkart", "haende"); v.said.clear(); await _wait(0.2)
	main.car.gears.gear = 1; main.car.vel = Vector2.from_angle(main.car.yaw) * 14.0; await _hold("grip", 1); _check("rechter Griff schaltet hoch", main.car.gears.gear == 2); await _wait(0.4); await _hold("grip", 0); _check("linker Griff schaltet runter", main.car.gears.gear == 1)
	await _hold("ax_button", 1, 0.5); _check("A halten bremst nicht mehr", not main.car.limiter and main.car.cap == INF); var was: String = main.car.next_tyre; await _press("ax_button", 0); _check("X: Reifen " + main.car.next_tyre, main.car.next_tyre != was)
	var z: Array = main.drs.zones.back(); main.drs.rule = "immer"; main.car.place(z[1] + 60.0, 0.0, 60.0); main.car.gears.gear = 5; v.said["r_trigger"] = 1.0; await _wait(0.3); v.said["r_ax_button"] = 1.0; await _press("ax_button"); await _wait(0.5); v.said.erase("r_ax_button"); await _frames(); _check("A bei Vollgas im Bereich: Heckflügel offen, ohne Tempolimit", main.car.flap_open and main.car.flap > 0.9 and not main.car.limiter)
	v.sound.back(); await _wait(0.2); _check("Ton: ohne Absetzen kein Neustart", v.sound.kicks == 0); v.sound.notification(NOTIFICATION_APPLICATION_PAUSED); v.sound.back(); await _wait(1.4); _check("Ton: nach dem Absetzen Ausgabe neu gestartet", v.sound.kicks >= 1)
	AudioServer.set_bus_mute(1, true); await _frames(); _check("Ton: lebendig nie stumm", not AudioServer.is_bus_mute(1))
	Prefs.put("vr_drs", "x"); was = main.car.next_tyre; await _press("ax_button", 0); _check("DRS auf X gelegt: X schließt, Reifen bleiben", not main.car.flap_open and main.car.next_tyre == was); await _press("primary_click", 0); _check("Reifen dann mit dem linken Stick", main.car.next_tyre != was and Vr.help()[7][0] == "Linker Stick drücken"); Prefs.put("vr_drs", "a"); main._flap()
	v.said["l_trigger"] = 1.0; await _wait(0.3); _check("Bremse schließt den Heckflügel", not main.car.flap_open and main.car.flap == 0.0); v.said.clear()
	await _press("by_button", 0); await _wait(0.3); _check("Y: Pause", _page() == "Pause" and get_tree().paused); await _shot("8_pause"); await _press("by_button", 1); await _wait(0.2); _check("B: weiter", not m.visible and not get_tree().paused)
	Prefs.put("aufwaermrunde", false); main.restart(); await _wait(4.4); _check("Ampel auf der Anzeige, %d Lichter" % main.form.lit, main.form.phase == "ampel" and main.form.panel.is_visible_in_tree() and main.form.lit >= 3); await _shot("9_ampel")
	main.form.stop(); Vehicle.mild = -INF; main.car.struck(22.0, true, Vector2.from_angle(main.car.yaw)); await _wait(3.6); _check("Totalschaden: Ausfallseite", _page() == "Ausgeschieden"); _row("Neu starten").pressed.emit(); await _wait(1.0); _check("heiles Auto", not main.car.out and not m.visible)
	main.form.stop(); main._clock = 251.3; for i in 7: main.rivals[i].gone = main.track.length * 3.0 - 20.0 - 31.0 * i
	main.car.gone = main.track.length * 3.0; main.car.best_lap = 81.234; await _wait(0.5); _check("Ergebnis: %s, %d Runden, Uhr %.1f, Strafe %.0f, %s, %d m" % [_page(), main.laps, main._clock, main.car.penalty, main.form.phase, main.car.gone], _page() == "Platz 1" and get_tree().paused); await _shot("A_ergebnis")
	_check("Bild beginnt mit der sicheren Größe, Stufe %d" % Vr.level, Vr.level == Vr.START); Vr.level = 2; v._calm = 0; v._wait = 5; v._slack = Vector2.ZERO
	for i in 72 * 21: v._ease(1.0 / 72.0)
	_check("nach 20 s mit voller Bildrate eine Stufe besser", Vr.level == 1)
	for i in 72 * 21: v._ease(1.0 / 72.0)
	_check("die nächste Rückkehr wartet doppelt so lang", Vr.level == 1)
	Vr._top = 1; v._wait = 1; for i in 72 * 20: v._ease(1.0 / 72.0)
	_check("ein Bild, das schon geruckelt hat, wird nicht noch einmal versucht", Vr.level == 1); Vr._top = 0
	Vr.level = 0; v._sharpness(); main.world.ease_(0)
	print("BRILLE ", "FEHLER" if _bad else "OK"); get_tree().quit(_bad)
