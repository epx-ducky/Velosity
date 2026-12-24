extends Node
## Getriebe, Schaltleuchten und Tastenbelegung: godot --headless --path . -- --novr --solo --test=gears
## Schreibt mit --json auch export/unreal/tuning/drivetrain.json.
var main: Node3D
var _bad := 0
const DT := 1.0 / 120.0

func _check(n: String, ok: bool) -> void: print("%s %s" % ["OK    " if ok else "FEHLER", n]); _bad += int(not ok)

## Geradeausfahrt ohne Strecke: nur Motor, Getriebe, Luft
func _run(g: Drivetrain, v: float, t: float, gas := 1.0) -> float:
	while t > 0.0: v += (g.step(DT, v, gas, Drivetrain.TRACTION) - Drivetrain.DRAG * v * absf(v)) * DT; t -= DT
	return v

func _ready() -> void:
	main.set_process(false); main.car.set_process(false); var car: Car = main.car; var g := Drivetrain.new(); var v := 0.0; var log_ := []; var t := 0.0; var worst := 9.0; var bad_shift := [0]; g.denied.connect(func() -> void: bad_shift[0] += 1)
	for n in range(1, 8): # durch alle Gänge, Gelb und Zeit bis zum Begrenzer messen
		var first := 0.0; var lit := 0; var stay := Drivetrain.new(); var limit := -1.0; var w := 0.0
		while first == 0.0 and t < 60.0:
			v = _run(g, v, DT); t += DT; lit = g.dots()
			if lit > 10: first = Drivetrain.revs(v, n)
		stay.gear = n; stay.rpm = g.rpm; w = v; var q := 0.0
		while stay.bounces == 0 and q < 5.0: w = _run(stay, w, DT); q += DT
		limit = q; worst = minf(worst, limit); log_.append({"gang": n, "gelb_ab": roundi(first), "sekunden_bis_begrenzer": snappedf(limit, 0.01), "tempo_kmh": roundi(v * 3.6)})
		print("Gang %d  Gelb ab %d U/min bei %d km/h, Begrenzer nach %.2f s" % [n, first, v * 3.6, limit]); g.shift(true, v)
		if g.gear != n + 1: _check("Hochschalten in Gang %d" % (n + 1), false)
	_check("alle acht Gänge, mindestens 0,25 s Reaktionszeit", g.gear == 8 and worst >= 0.25)
	v = _run(g, v, 25.0); _check("Gang 8 ohne Gelb, Spitze %d km/h" % (v * 3.6), g.dots() <= 10 and v * 3.6 > 290.0)
	var lim := Drivetrain.new(); lim.gear = 3; var a := _run(lim, 35.0, 4.0); _check("Begrenzer stottert (%d-mal), %d U/min" % [lim.bounces, Drivetrain.revs(a, 3)], lim.bounces > 15 and Drivetrain.revs(a, 3) < 9750.0 and lim.dots() == 15)
	var low := Drivetrain.new(); low.gear = 7; var ok := Drivetrain.new(); ok.gear = 2; _check("zu hoher Gang zieht schlecht", _run(low, 20.0, 1.0) - 20.0 < 0.5 * (_run(ok, 20.0, 1.0) - 20.0))
	var d := Drivetrain.new(); d.gear = 6; var no := [0]; d.denied.connect(func() -> void: no[0] += 1); d.shift(false, 70.0); _check("Runterschalten über 10.000 verweigert", d.gear == 6 and no[0] == 1); d.shift(false, 60.0); _check("Runterschalten erlaubt", d.gear == 5)
	var c := Drivetrain.new(); c.shift(true, 15.0); _check("Zugunterbrechung 60 ms", c.step(0.03, 15.0, 1.0, 12.5) <= 0.0 and c.step(0.02, 15.0, 1.0, 12.5) <= 0.0 and c.step(0.02, 15.0, 1.0, 12.5) > 5.0)
	var r := Drivetrain.new(); r.shift(false, 20.0); _check("Rückwärts nur im Stand", r.gear == 1); r.shift(false, 0.0); _check("Rückwärtsgang", r.gear == -1 and _run(r, 0.0, 1.5) < -2.0)
	# Belegung
	var real := FileAccess.get_file_as_string(Keys.FILE); Keys.map = Keys.defaults(); var m: Menu = main.menu; m.bind(); _check("Belegung hält das Spiel an", get_tree().paused and m.binding == 0)
	var key := func(k: Key) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = true; m._input(e)
	key.call(KEY_I); key.call(KEY_I); _check("doppelte Taste abgelehnt: " + m._msg.text, m.binding == 1 and "schon" in m._msg.text); key.call(KEY_ESCAPE); _check("Esc reserviert: " + m._msg.text, m.binding == 1 and "fest" in m._msg.text)
	for k: Key in [KEY_K, KEY_J, KEY_L]: key.call(k)
	var pad := InputEventJoypadButton.new(); pad.button_index = JOY_BUTTON_RIGHT_SHOULDER; pad.pressed = true; m._input(pad)
	for k: Key in [KEY_SHIFT, KEY_C, KEY_R]: key.call(k)
	_check("Belegung fertig", not m.visible and not get_tree().paused); var want := Keys.map.duplicate(); Keys.map = {}; _check("speichern und laden: " + ", ".join(want.values().map(Keys.label)), Keys.read() and Keys.map == want and want.shift_up == "b10")
	Keys.apply(); var e := InputEventKey.new(); e.physical_keycode = KEY_I; _check("neue Taste wirkt, alte nicht", InputMap.event_is_action(e, "gas") and not InputMap.event_is_action(Keys.to_event("k%d" % KEY_W), "gas"))
	var f := FileAccess.open(Keys.FILE, FileAccess.WRITE); f.store_string("[tasten]\ngas=\"x\"\n"); f.close(); _check("kaputte Datei führt zur Vorgabe", not Keys.read() and Keys.map == Keys.defaults())
	if real: f = FileAccess.open(Keys.FILE, FileAccess.WRITE); f.store_string(real); f.close()
	else: DirAccess.remove_absolute(ProjectSettings.globalize_path(Keys.FILE))
	if "--json" in OS.get_cmdline_user_args():
		var o := {"einheit": "Tempo in m/s, Drehzahl in U/min, Beschleunigung in m/s²", "leistung_w_kg": Drivetrain.POWER, "drehmoment": Drivetrain.TORQUE.map(func(p: Vector2) -> Array: return [p.x, snappedf(p.y, 0.001)]), "gang_tempo_bei_9600": Drivetrain.GEARS, "rueckwaerts_tempo": Drivetrain.REVERSE, "leerlauf": Drivetrain.IDLE, "roter_bereich": Drivetrain.RED, "begrenzer": Drivetrain.LIMIT, "runterschalten_verweigert_ueber": Drivetrain.OVERREV, "zugunterbrechung_hoch_s": Drivetrain.CUT_UP, "zugunterbrechung_runter_s": Drivetrain.CUT_DOWN, "begrenzer_aussetzer_s": Drivetrain.BOUNCE, "reifen_beschleunigung_max": Drivetrain.TRACTION, "luftwiderstand": Drivetrain.DRAG,
			"schaltpunkt_regel": "Erstes gelbes Licht bei gleicher Zugkraft im nächsten Gang, spätestens 0,3 s vor dem Begrenzer", "schaltpunkte": log_, "leuchten": {"anzahl": 15, "ab_drehzahl": Drivetrain.LIGHTS_FROM, "gruen": [1, 5], "rot": [6, 10], "gelb": [11, 15], "am_begrenzer": "alle 15 blinken gelb, 10 Hz", "gang_8": "kein Gelb", "seite_links": "blau bei durchdrehenden oder blockierenden Rädern", "seite_rechts": "gelb bei Aufprall oder ungültiger Runde"}}
		f = FileAccess.open("res://export/unreal/tuning/drivetrain.json", FileAccess.WRITE); f.store_string(JSON.stringify(o, " ", false) + "\n"); f.close()
	print("GETRIEBE ", "FEHLER" if _bad else "OK"); get_tree().quit(_bad)
