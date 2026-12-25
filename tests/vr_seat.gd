extends Node
## Sitzposition in der Brille: egal wo der Kopf wirklich ist, im Spiel sitzt er richtig: --headless -- --quest --brille --solo --test=vr_seat
var main: Node3D
var _bad := 0
var v: Vr

func _check(n: String, ok: bool) -> void: print("%s %s" % ["OK    " if ok else "FEHLER", n]); _bad += int(not ok)
func _head(p: Vector3, deg: float, tilt := 0.0) -> void: v.head.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(deg)) * Basis(Vector3.RIGHT, deg_to_rad(tilt)), p)
func _run(sec: float) -> void: for i in int(sec * 72.0): v._process(1.0 / 72.0)
## Augen im Auto, vom Sollpunkt aus gemessen, und Blickrichtung in Grad, 0 = geradeaus
func _eye() -> Vector3: return main.car.global_transform.affine_inverse() * v.head.global_position - Vr.EYE
func _look() -> float: return rad_to_deg(VrSeat._yaw(main.car.global_transform.affine_inverse() * v.head.global_transform))
func _good() -> bool: return _eye().length() < 0.004 and absf(_look()) < 0.5

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; for i in 5: await get_tree().process_frame
	v = main.goggles; v.set_process(false); main.menu.close(); main.form.stop(); main.set_process(false); main.car.set_process(false); main.car.buzz = Vector3.ZERO; _run(0.5); _check("Start: Augen am Sollpunkt", _good())
	for a: Array in [["steht im Zimmer, nach hinten gedreht", Vector3(1.4, 0.9, -2.0), 160.0, 0.0], ["liegt fast auf dem Sofa", Vector3(-0.6, -0.7, 0.8), -70.0, 35.0], ["schaut auf den Boden", Vector3(0.2, 0.1, 0.3), 100.0, -75.0]]:
		_head(a[1], a[2], a[3]); _run(2.0); v.recenter(); _run(1.6); _check("%s, dann zentriert: %.1f cm daneben, %.1f Grad" % [a[0], _eye().length() * 100.0, _look()], _good())
	# Meta-Taste: erst das Signal, die neue Messung kommt drei Bilder später
	_head(Vector3(0.5, 0.3, 0.4), 50.0); v.recenter(); _run(1.0); v.seat.ask(true, 0.3); _run(0.05); _head(Vector3.ZERO, 0.0); _run(1.0); _check("Meta-Taste mit verspäteter Messung: %.1f cm, %.1f Grad" % [_eye().length() * 100.0, _look()], _good())
	_head(Vector3(-0.8, 1.2, 0.3), -120.0); _run(1.0); _check("Brille misst plötzlich von woanders, ohne Signal: %.1f cm, %.1f Grad" % [_eye().length() * 100.0, _look()], _good())
	# mehrmals hintereinander drücken, der Kopf bewegt sich dabei ständig
	var off := 0.0; var out := 0.0; var t := 0.0; _head(Vector3(0.3, 0.2, -0.5), 30.0); _run(1.0)
	for push in 12:
		v.recenter()
		for i in 25 + push * 9:
			t += 1.0 / 72.0; _head(Vector3(0.3, 0.2, -0.5) + Vector3(sin(t * 2.1) * 0.10, sin(t * 1.3) * 0.06, sin(t * 1.7) * 0.15), 30.0 + sin(t * 1.1) * 20.0, sin(t * 0.9) * 25.0); var was := v.seat.count; _run(0.014)
			var e := _eye(); out = maxf(out, (e - e.clamp(VrSeat.ROOM.position, VrSeat.ROOM.end)).length())
			if v.seat.count > was: off = maxf(off, e.length())
	_check("zwölfmal zentriert mit bewegtem Kopf, %d Mal gesetzt: höchstens %.1f cm daneben, nie in Sitz oder Lenkrad (%.1f mm)" % [v.seat.count, off * 100.0, out * 1000.0], off < 0.004 and out < 0.002)
	for push in 6: v.recenter(); _run(0.05)
	_run(1.5); _check("sechsmal schnell hintereinander, dann ruhig: %.1f cm, %.1f Grad" % [_eye().length() * 100.0, _look()], _good())
	# Losfahren: im Menü schaut man auf die Tafel, das darf die Richtung nicht verdrehen
	_head(Vector3.ZERO, 0.0); _run(1.0); for i in 60: _head(Vector3(0.2, -0.15, 0.1) * i / 60.0, 14.0 * i / 60.0); _run(0.014)
	v._spot = "strecke0"
	_run(1.0); _check("Losfahren mit Blick zur Tafel: Kopf sitzt, Richtung bleibt, %.1f Grad" % _look(), _eye().length() < 0.004 and absf(_look() - 13.8) < 0.5)
	# Bewegen im Cockpit
	var from := v.head.position; var n := v.seat.count
	for i in 40: _head(from + Vector3(0.0, 0.0, -0.20) * i / 40.0, 0.0); _run(0.014)
	_check("Vorbeugen bleibt möglich: %.0f cm nach vorn" % (-_eye().z * 100.0), absf(_eye().z + 0.195) < 0.01 and v.seat.count == n)
	var worst := 0.0
	for d: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.DOWN, Vector3.UP, Vector3.FORWARD, Vector3.BACK, Vector3(1, -1, 1), Vector3(-1, -1, -1)]:
		for i in 60: _head(from + d * (0.5 * sin(PI * i / 60.0)), 0.0); _run(0.014); var e := _eye(); worst = maxf(worst, (e - e.clamp(VrSeat.ROOM.position, VrSeat.ROOM.end)).length())
		_head(from, 0.0); _run(0.1)
	_check("50 cm in jede Richtung: Augen bleiben im freien Raum, höchstens %.1f mm daneben" % (worst * 1000.0), worst < 0.002); _run(0.2); _check("  danach wieder richtig: %.1f cm" % (_eye().length() * 100.0), _eye().length() < 0.01)
	for i in 72: _head(from + Vector3(0.1, 0.5, 0.2) * (i + 1) / 72.0, 0.0); _run(0.014)
	_run(1.6); _check("aufgestanden: setzt sich von selbst neu, %.1f cm" % (_eye().length() * 100.0), _eye().length() < 0.004)
	_run(1.0); _check("danach hell und ruhig", v._fade == 0.0 and not v.seat.waiting)
	print("SITZ ", "FEHLER" if _bad else "OK"); get_tree().quit(_bad)
