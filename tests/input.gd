extends Node
## Eingabe: godot --headless --path . -- --novr --solo --test=input
var main: Node3D
var _bad := 0

func _press(k: Key, down: bool) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e)

func _wait(t: float) -> void: await get_tree().create_timer(t).timeout

func _check(name_: String, ok: bool) -> void: print("%s %s" % ["OK    " if ok else "FEHLER", name_]); _bad += int(not ok)

func _ready() -> void:
	Keys.map = Keys.defaults(); Keys.apply(); var car: Car = main.car; _press(KEY_W, true); await _wait(2.0); _check("Gas", car.vel.length() > 10.0)
	_press(KEY_D, true); await _wait(0.4); _check("rechts lenken", car.yaw_rate > 0.05); _press(KEY_D, false)
	_press(KEY_A, true); await _wait(0.6); _check("links lenken", car.yaw_rate < -0.05); _press(KEY_A, false); _press(KEY_W, false)
	var v := car.vel.length(); _press(KEY_S, true); await _wait(0.5); _check("Bremse", car.vel.length() < v - 5.0); await _wait(3.0); _press(KEY_S, false)
	_check("Bremse hält im Stand", car.vel.length() < 0.3); _press(KEY_Q, true); await _wait(0.2); _press(KEY_Q, false); _press(KEY_W, true); await _wait(1.0); _press(KEY_W, false)
	_check("Rückwärtsgang", car.vel.dot(Vector2.from_angle(car.yaw)) < -1.0)
	_press(KEY_R, true); await _wait(0.2); _press(KEY_R, false); _check("Zurücksetzen", car.vel.length() < 0.5 and absf(car.x) <= 4.0)
	_press(KEY_BACKSPACE, true); await _wait(0.2); _check("Neustart", absf(fposmod(main.track.start - car.s, main.track.length) - 10.5) < 1.0)
	var old: int = main.view; _press(KEY_C, true); await _wait(0.2); _check("immer Cockpit, keine Kamerataste", main.view == old and main.view == 0)
	_check("Start im Cockpit", old == 0); await _wait(1.5); _check("Tastenhilfe weg", main._help.modulate.a < 0.05); _press(KEY_H, true); await _wait(0.2); _check("Tastenhilfe", main._help.modulate.a > 0.9)
	_press(KEY_W, true); await _wait(2.6); _press(KEY_E, true); await _wait(0.1); _press(KEY_E, false); _check("Hochschalten mit E", car.gears.gear == 2); await _wait(1.2); var on: int = 0
	for p: AudioStreamPlayer in car.sound.get_children(): on += int(p.playing and p.volume_db > -40.0)
	_check("Motorklang", on >= 2 and car.gears.rpm > 4500.0); print("Drehzahl %d, hörbare Spuren %d" % [car.gears.rpm, on])
	print("EINGABE ", "FEHLER" if _bad else "OK"); get_tree().quit(_bad)
