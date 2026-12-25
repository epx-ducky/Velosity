extends Node
## Controller wie auf der echten Brille über den XRServer melden, nicht über vorgetäuschte Werte: --headless -- --quest --brille --solo --test=vr_real
## Posen heißen dort "default", "aim" und "grip". Ein falscher Name fällt in den anderen Tests nicht auf.
var main: Node3D
var _bad := 0
var v: Vr
var pads: Array[XRControllerTracker] = []

func _check(n: String, ok: bool) -> void: print("%s %s" % ["OK    " if ok else "FEHLER", n]); _bad += int(not ok)
func _run(sec: float) -> void: await get_tree().create_timer(sec).timeout
func _put(k: String, h: int, x: Variant) -> void: pads[h].set_input(k, x)
func _tap(k: String, h: int) -> void: _put(k, h, 1.0); await _run(0.12); _put(k, h, 0.0); await _run(0.25)

## Hände wie an einem Lenkrad, um deg nach rechts gedreht, Mitte at vor dem Kopf
func _hold(deg: float, at := Vector3(0, -0.35, -0.35), seen := true) -> void:
	for i in 2:
		var p := at + Vector3(0.17 * (2 * i - 1), 0, 0).rotated(Vector3.BACK, -deg_to_rad(deg))
		for n: String in ["default", "aim", "grip"]:
			if seen: pads[i].set_pose(n, Transform3D(Basis(), p), Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
			else: pads[i].invalidate_pose(n)

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; for i in 3: await get_tree().process_frame
	v = main.goggles
	for h: String in ["left_hand", "right_hand"]: var t := XRControllerTracker.new(); t.name = h; t.hand = XRPositionalTracker.TRACKER_HAND_LEFT if h == "left_hand" else XRPositionalTracker.TRACKER_HAND_RIGHT; XRServer.add_tracker(t); pads.append(t)
	_hold(0.0); await _run(0.3); Vr.fake = false
	_check("Standard: Hände in der Luft", Prefs.get_("vr_lenkart") == "haende")
	for way: String in ["haende", "normal", "lenkrad"]:
		main.menu.close(); main.form.stop(); main.mode = "frei"; Prefs.put("vr_lenkart", way); var car: Car = main.car; car.place(main.track.start + 40.0, 0.0); car.gears.gear = 1; await _run(0.6)
		_put("trigger", 1, 1.0); await _run(1.0); _check("%s: Trigger gibt Gas, %.0f km/h, Pedal %.2f" % [way, car.vel.length() * 3.6, car.throttle], car.throttle > 0.9 and car.vel.length() > 5.0)
		_put("trigger", 1, 0.0); _put("trigger", 0, 1.0); await _run(0.3); _check(way + ": Trigger bremst", car.brake > 0.9); _put("trigger", 0, 0.0); await _run(0.2)
		car.gears.gear = 2; car.vel = Vector2.from_angle(car.yaw) * 25.0; await _tap("grip", 1); var up := car.gears.gear; await _tap("grip", 0); _check(way + ": Griffe schalten hoch und runter, %d, %d" % [up, car.gears.gear], up == 3 and car.gears.gear == 2)
		if way == "normal": continue
		car.place(main.track.start + 40.0, 0.0); car.vel = Vector2.from_angle(car.yaw) * 20.0; var at := Vector3(0, -0.35, -0.35)
		if way == "lenkrad": v.hold(0.0); at = (v.fists[0].position + v.fists[1].position) * 0.5
		_hold(0.0, at); await _run(0.3); _hold(40.0, at); await _run(0.3); var right := car.steer; _hold(-40.0, at); await _run(0.4); _check("%s: Drehen lenkt, rechts %.2f, links %.2f" % [way, right, car.steer], right > 0.3 and car.steer < -0.3)
		_hold(0.0, at); await _run(0.3); _hold(0.0, at, false); _put("trigger", 1, 1.0); await _run(0.5); _check(way + ": Gas geht auch, wenn die Brille die Hände nicht sieht", car.throttle > 0.9); _put("trigger", 1, 0.0); _hold(0.0, at); await _run(0.2)
	print("ECHT ", "FEHLER" if _bad else "OK"); get_tree().quit(_bad)
