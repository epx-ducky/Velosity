extends Node
## Lenken, Pedale und Schalten mit den Controllern messen: --headless -- --quest --brille --solo --test=vr_drive
var main: Node3D
var _bad := 0
const DT := 1.0 / 72.0

func _check(n: String, ok: bool) -> void: print("%s %s" % ["OK    " if ok else "FEHLER", n]); _bad += int(not ok)

## Zeit in ms, bis der Einschlag 90 % des Ziels erreicht, und wie weit er darüber hinausgeht
func _jump(d: VrDrive, from: float, to: float, v: float, way: String, dt := DT) -> Array:
	d.clear(); for i in 80: d.stick(from, v, way, dt)
	var a := d.steer; var b := VrDrive.bend(to, v, way); var t := 0.0; var ms := -1.0; var over := 0.0
	for i in int(1.5 / dt):
		d.stick(to, v, way, dt); t += dt; var k := (d.steer - a) / (b - a); over = maxf(over, k - 1.0)
		if ms < 0.0 and k >= 0.9: ms = t * 1000.0
	return [ms, over]

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; for i in 3: await get_tree().process_frame
	var d := VrDrive.new(); print("Halber Stick lenkt bei 80 / 300 km/h: ", VrDrive.WAYS.keys().slice(0, 3).map(func(w: String) -> String: return "%s %.2f / %.2f" % [w, VrDrive.bend(0.5, 22.0, w), VrDrive.bend(0.5, 83.0, w)]))
	for w: String in ["ruhig", "normal", "direkt"]:
		var slow := _jump(d, 0.0, 1.0, 22.0, w); var fast := _jump(d, 0.0, 1.0, 83.0, w); var part := _jump(d, 0.0, 0.5, 83.0, w); var back := _jump(d, 1.0, 0.0, 83.0, w)
		print("%s: voll 80 km/h %d ms, voll 300 km/h %d ms, halb 300 km/h %d ms, loslassen %d ms" % [w, slow[0], fast[0], part[0], back[0]]); _check(w + " ohne Überschwingen", maxf(maxf(slow[1], fast[1]), maxf(part[1], back[1])) < 0.001 and part[0] > 0.0 and part[0] < 130.0 and back[0] < 300.0)
	var f72 := _jump(d, 0.0, 0.6, 83.0, "normal"); var f36 := _jump(d, 0.0, 0.6, 83.0, "normal", DT * 2.0); _check("mit halber Bildrate gleich schnell: %d und %d ms" % [f72[0], f36[0]], absf(f72[0] - f36[0]) < 30.0)
	d.clear(); for i in 100: d.stick(0.08, 83.0, "normal", DT)
	_check("schiefer Stick in Ruhe: geradeaus", d.steer == 0.0)
	seed(3); d.clear(); var lo := 1.0; var hi := -1.0; var rlo := 1.0; var rhi := -1.0
	for i in 400:
		var x := 0.45 + randf_range(-0.015, 0.015); d.stick(x, 83.0, "normal", DT)
		if i > 60: lo = minf(lo, d.steer); hi = maxf(hi, d.steer); rlo = minf(rlo, VrDrive.bend(x, 83.0, "normal")); rhi = maxf(rhi, VrDrive.bend(x, 83.0, "normal"))
	_check("zittriger Daumen: %.4f statt %.4f" % [hi - lo, rhi - rlo], hi - lo < (rhi - rlo) * 0.7)
	var hold := func(deg: float, n := 60, seen := true) -> float:
		var a := deg_to_rad(deg); var o := Vector3(cos(a), -sin(a), 0.0) * 0.17
		for i in n: d.hands(Vector3(0, -0.3, -0.35) - o, Vector3(0, -0.3, -0.35) + o, seen, 60.0, DT)
		return d.steer
	d.clear(); var h: Array = [0.0, 1.0, 15.0, 30.0, 65.0, 95.0].map(func(g: float) -> float: return hold.call(g)); print("Hände 0, 1, 15, 30, 65, 95 Grad: ", h.map(func(q: float) -> String: return "%.2f" % q))
	_check("Hände: Mitte ruhig, steigt an, voll ab 65 Grad", h[0] == 0.0 and h[1] == 0.0 and h[2] > 0.05 and h[3] > h[2] and h[4] > 0.99 and h[5] > 0.99); hold.call(150.0); _check("Hände über Kopf: bleibt rechts", hold.call(190.0) > 0.99); d.clear(); _check("Hände nach links: links", hold.call(-30.0) < -0.2)
	var kept: float = hold.call(0.0, 12, false); _check("Controller kurz verdeckt: Einschlag bleibt", kept < -0.2); _check("länger verdeckt: geradeaus", absf(hold.call(0.0, 120, false)) < 0.001)
	d.clear(); var full := 0; while d.brake < 0.95 and full < 50: d.pedals(1.0, 1.0, DT); full += 1
	_check("Trigger voll nach %d ms, aufgelegter Finger zählt nicht" % (full * DT * 1000.0), full * DT < 0.08); d.clear(); d.pedals(0.04, 0.04, DT); _check("  Finger aufgelegt: 0", d.gas == 0.0 and d.brake == 0.0)
	var g: Vr = main.goggles; var out := 0.0; var odd := 0; var last := 0.0; var frame := 0
	for i in 2000: # Bilder kommen gleichmäßig, nur die Messung zittert, ab und zu fällt eins aus
		frame += 2 if i % 97 == 0 else 1; var now := frame / 72.0 + randf_range(-0.002, 0.002); var e := g.even(now - last); last = now; out += e; odd += int(absf(e * 72.0 - roundf(e * 72.0)) > 0.001)
	_check("Bilddauer geglättet, Uhr stimmt auf %.1f ms" % (absf(last - out) * 1000.0), odd == 0 and absf(last - out) < 0.02)
	# im Auto
	main.menu.close(); main.form.stop(); main.mode = "frei"; main.laps = 0; var car: Car = main.car; var tr: Track = main.track; Vehicle.harm = 0.0; car.set_process(false); car.place(tr.start + 40.0, 0.0); car.vel = Vector2.from_angle(car.yaw) * 83.0; car.gears.gear = 7; g.said = {"r_trigger": 0.6, "r_primary": Vector2(0.5, 0.35)}
	var t := 0.0; var half := -1.0; var top := 0.0; var end := VrDrive.bend(0.5, 83.0, "normal") * car.max_yaw(83.0); var jerk := 0.0; var was := 0.0; var wd := 0.0
	for i in 43:
		car._process(DT); t += DT; top = maxf(top, car.yaw_rate); var q := (car.yaw_rate - was) / DT; if i > 0: jerk = maxf(jerk, absf(q - wd) / DT)
		wd = q; was = car.yaw_rate
		if half < 0.0 and car.yaw_rate > end * 0.63: half = t * 1000.0
	print("Auto bei 300 km/h, halber Stick: nach %d ms zu 63 %% eingelenkt, %.1f Grad je Sekunde" % [half, rad_to_deg(top)]); _check("Auto folgt zügig", half > 0.0 and half < 190.0)
	g.said = {}; for i in 36: car._process(DT)
	_check("losgelassen: nach einer halben Sekunde geradeaus", absf(car.yaw_rate) < 0.004)
	var pull := func(k: String, n: int, off: int) -> void:
		g.said[k] = 1.0; for i in n: car._process(DT)
		g.said[k] = 0.0; for i in off: car._process(DT)
	car.place(tr.start + 40.0, 0.0); car.vel = Vector2.from_angle(car.yaw) * 30.0; car.gears.gear = 6; pull.call("l_grip", 2, 2); pull.call("l_grip", 2, 2); pull.call("l_grip", 2, 6); _check("dreimal schnell runter: Gang %d" % car.gears.gear, car.gears.gear == 3)
	pull.call("r_grip", 40, 2); _check("Griff gehalten: nur ein Gang, %d" % car.gears.gear, car.gears.gear == 4)
	car.gears.gear = 3; car.vel = Vector2.from_angle(car.yaw) * (float(Drivetrain.GEARS[1]) * Drivetrain.OVERREV / Drivetrain.LIMIT + 2.0); g.said["l_trigger"] = 1.0; pull.call("l_grip", 2, 30); _check("etwas zu früh runter beim Bremsen: kommt nach, Gang %d" % car.gears.gear, car.gears.gear == 2)
	print("LENKEN ", "FEHLER" if _bad else "OK"); get_tree().quit(_bad)
