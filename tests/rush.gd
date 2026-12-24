extends Node
## Tempogefühl messen: Sichtfeld, Zittern, Wind und Vibration bei 60, 180 und 320 km/h. Am Bildschirm -- --novr --solo --test=rush [--bilder], für die Brille -- --quest --brille --solo --test=rush
var main: Node3D
var _bad := 0
var _s := 0.0

func _check(n: String, ok: bool) -> void: print("%s %s" % ["OK    " if ok else "FEHLER", n]); _bad += int(not ok)

## Sekunden mit festem Tempo auf der Linie fahren. Zurück: [Sichtfeld, Zittern des Cockpits in mm, Kopf in mm, Neigung des Blicks in Grad, Wind, Vibration]
func _drive(kmh: float, sec := 1.2) -> Array[float]:
	var car: Car = main.car; var tr: Track = main.track; var v := kmh / 3.6; var out: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]; var t := 0.0; var eye := Vr.EYE if main.vr else Vector3(main.EYE)
	car.autopilot = true; car.place(_s, tr.at(tr.d.line, _s)); car.vel = Vector2.from_angle(car.yaw) * v
	while t < sec:
		if v == 0.0: car.vel = Vector2.ZERO
		else: car.vel = car.vel.normalized() * v
		await get_tree().process_frame; var dt := get_process_delta_time(); t += dt
		if t < sec * 0.5: continue
		var look: Transform3D = car.global_transform.affine_inverse() * (main.goggles.head if main.vr else main.cam).global_transform
		out[0] = main.cam.fov; out[1] = maxf(out[1], absf(car._body.position.y) * 1000.0); out[2] = maxf(out[2], look.origin.distance_to(eye) * 1000.0); out[3] = maxf(out[3], rad_to_deg(absf(look.basis.get_euler().z)))
		out[4] = db_to_linear(car.sound._wind.volume_db); if main.vr: out[5] = maxf(out[5], main.goggles.buzz)
	if "--bilder" in OS.get_cmdline_user_args(): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://build/spot/tempo_%d.jpg" % kmh, 0.92)
	return out

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; for i in 5: await get_tree().process_frame
	var car: Car = main.car; main.view = 0; main.form.stop(); main.mode = "frei"; _s = main.track.start + 30.0; var got: Array = []; car.set_process(true)
	for k: float in [0.0, 60.0, 180.0, 320.0]: var a := await _drive(k); got.append(a); print("%3d km/h  Sichtfeld %.1f  Cockpit %.2f mm  Kopf %.2f mm  Neigung %.3f Grad  Wind %.3f  Vibration %.2f" % ([k] as Array + a))
	var grows := func(i: int) -> bool: return got[1][i] < got[2][i] and got[2][i] < got[3][i]
	_check("Cockpit zittert mehr, je schneller", grows.call(1)); _check("Wind lauter, je schneller", grows.call(4)); _check("im Stand ruhig", got[0][2] < 0.05 and got[0][5] == 0.0)
	if main.vr:
		var g: Vr = main.goggles; _check("Controller vibrieren stärker, je schneller", grows.call(5) and got[1][5] > 0.04 and got[3][5] < 0.6)
		_check("Kopf höchstens 4 mm, Horizont gerade", got[3][2] < 4.0 and got[3][3] < 0.001); g.knock(1.0); await get_tree().process_frame; await get_tree().process_frame; _check("Stoß übertönt das Fahren: %.2f" % g.buzz, g.buzz > 0.85)
		main.menu.pause(); for i in 3: await get_tree().process_frame
		_check("in der Pause still", g.buzz == 0.0); main.menu.close(); await get_tree().create_timer(0.6).timeout; Prefs.put("vibration", "aus"); _check("Vibration aus", (await _drive(320.0))[5] == 0.0)
		Prefs.put("vibration", "normal"); car.dead = true; await _drive(200.0); _check("nach dem tödlichen Aufprall still", g.buzz == 0.0); car.mend()
	else: _check("Sichtfeld geht auf", grows.call(0) and got[3][0] > got[0][0] + 6.0)
	Prefs.put("ruetteln", "aus"); var still := await _drive(320.0, 2.0); _check("Tempogefühl aus: Kopf ruhig, %.2f mm" % still[2], still[2] < 0.1 and (main.vr or still[0] < 74.2))
	print("TEMPO ", "FEHLER" if _bad else "OK"); get_tree().quit(_bad)
