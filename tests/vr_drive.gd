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
	var d := VrDrive.new(); print("Halber Stick lenkt bei 80 / 300 km/h: ", VrDrive.FEEL.keys().map(func(w: String) -> String: return "%s %.2f / %.2f" % [w, VrDrive.bend(0.5, 22.0, w), VrDrive.bend(0.5, 83.0, w)]))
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
	var hold := func(deg: float, n := 60, mode := 3, v := 60.0) -> float:
		var o := Vector2.from_angle(-deg_to_rad(deg)) * 0.18
		for i in n: d.wheel(-o, o, mode, v, DT)
		return d.steer
	d.clear(); var h: Array = [0.0, 1.0, 10.0, 20.0, 40.0, 75.0, 95.0].map(func(g: float) -> float: return hold.call(g)); print("Lenkrad 0, 1, 10, 20, 40, 75, 95 Grad bei 216 km/h: ", h.map(func(q: float) -> String: return "%.2f" % q))
	_check("Lenkrad: Mitte ruhig, steigt an, voll ab 75 Grad", h[0] == 0.0 and h[1] == 0.0 and h[2] > 0.03 and h[3] > h[2] and h[4] > h[3] and h[5] > 0.99 and h[6] > 0.99)
	for g in range(100, 200, 10): hold.call(float(g), 8)
	_check("über Kopf: bleibt rechts, Rad steht auf %.0f Grad" % rad_to_deg(d.angle), d.steer > 0.99 and absf(d.angle - deg_to_rad(190.0)) < 0.1); d.clear(); _check("nach links: links", hold.call(-30.0) < -0.15)
	var kept: float = d.angle; hold.call(-30.0, 20, 1); var one := d.angle; hold.call(-60.0, 60, 1); var more := d.angle; hold.call(-60.0, 60, 2); hold.call(-20.0, 60, 2); _check("eine Hand lässt los, die andere dreht weiter, dann umgreifen: %.0f, %.0f, %.0f, %.0f Grad" % [rad_to_deg(kept), rad_to_deg(one), rad_to_deg(more), rad_to_deg(d.angle)], absf(one - kept) < 0.01 and absf(more + deg_to_rad(60.0)) < 0.02 and absf(d.angle + deg_to_rad(20.0)) < 0.02)
	d.clear(); hold.call(40.0, 60, 2); var leap := 0.0; var prev := d.angle
	for i in 60: hold.call(55.0, 1, 3); leap = maxf(leap, absf(d.angle - prev)); prev = d.angle
	_check("zweite Hand greift schief dazu: kein Sprung, höchstens %.1f Grad je Bild" % rad_to_deg(leap), leap < deg_to_rad(6.0) and absf(d.angle - deg_to_rad(55.0)) < 0.02); hold.call(0.0, 140, 0); _check("losgelassen: geradeaus", d.steer == 0.0)
	var late := 0.0; d.clear() # zügige Lenkbewegung: 60 Grad in 0,3 Sekunden
	for i in 40: var want := 60.0 * minf(i * DT / 0.3, 1.0); hold.call(want, 1); if want < 60.0: late = maxf(late, want - rad_to_deg(d.angle))
	_check("schnell gedreht: Rad hinkt höchstens %.1f Grad hinterher, das sind %d ms" % [late, late / 200.0 * 1000.0], late / 200.0 < 0.03)
	seed(5); d.clear(); lo = 1.0; hi = -1.0; rlo = 1.0; rhi = -1.0
	for i in 400:
		var a := 15.0 + randf_range(-0.6, 0.6); hold.call(a, 1); var raw := VrDrive.lock(deg_to_rad(a), 60.0)
		if i > 60: lo = minf(lo, d.steer); hi = maxf(hi, d.steer); rlo = minf(rlo, raw); rhi = maxf(rhi, raw)
	_check("zittrige Hände: %.4f statt %.4f" % [hi - lo, rhi - rlo], hi - lo < (rhi - rlo) * 0.7) # gleiche Grenze wie beim Daumen
	d.clear(); var full := 0; while d.brake < 0.95 and full < 50: d.pedals(1.0, 1.0, DT); full += 1
	_check("Trigger voll nach %d ms, aufgelegter Finger zählt nicht" % (full * DT * 1000.0), full * DT < 0.08); d.clear(); d.pedals(0.04, 0.04, DT); _check("  Finger aufgelegt: 0", d.gas == 0.0 and d.brake == 0.0)
	var g: Vr = main.goggles; var out := 0.0; var odd := 0; var last := 0.0; var frame := 0
	for i in 2000: # Bilder kommen gleichmäßig, nur die Messung zittert, ab und zu fällt eins aus
		frame += 2 if i % 97 == 0 else 1; var now := frame / 72.0 + randf_range(-0.002, 0.002); var e := g.even(now - last); last = now; out += e; odd += int(absf(e * 72.0 - roundf(e * 72.0)) > 0.001)
	_check("Bilddauer geglättet, Uhr stimmt auf %.1f ms" % (absf(last - out) * 1000.0), odd == 0 and absf(last - out) < 0.02)
	# im Auto
	Prefs.put("vr_lenkung", "normal")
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
	# Lenkrad im Auto greifen
	Prefs.put("vr_lenkung", "lenkrad"); Prefs.put("vr_schalten", "stick"); g.said = {}; car.place(tr.start + 40.0, 0.0); car.vel = Vector2.from_angle(car.yaw) * 40.0; car.gears.gear = 5; var arms: DriverArms = car._body.get_meta("arms")
	g.hold(0.0); for i in 20: car._process(DT)
	_check("Hände am Lenkrad: geradeaus, beide halten", g.held == [true, true] and absf(car.steer) < 0.001 and car.away == [0.0, 0.0])
	for i in 20: g.hold(deg_to_rad(2.0 * i)); car._process(DT)
	for i in 20: car._process(DT)
	_check("38 Grad gedreht: Rad im Auto steht auf %.1f Grad, Einschlag %.2f" % [rad_to_deg(car._wheel.at), car.steer], absf(rad_to_deg(car._wheel.at) - 38.0) < 0.5 and car.steer > 0.3)
	var gap := func(i: int) -> float: return (Transform3D(Basis(), g.EYE) * g.seat.eyes() * g.fists[i].position).distance_to(arms._skel.get_bone_global_pose(arms._sides[i].hand) * ((arms._sides[i].hand_rest as Transform3D).affine_inverse() * arms.palm(i)))
	_check("Hände im Spiel sitzen, wo die echten sind: %.1f und %.1f mm" % [gap.call(0) * 1000.0, gap.call(1) * 1000.0], gap.call(0) < 0.004 and gap.call(1) < 0.004)
	g.hold(0.0, 3, Vector3(0.03, -0.08, 0.06)); for i in 40: car._process(DT)
	_check("neben dem Rad gegriffen: trotzdem geradeaus, %.3f" % car.steer, g.held == [true, true] and absf(car.steer) < 0.01)
	g.said["r_grip"] = 1.0; g.said["l_grip"] = 1.0; for i in 20: car._process(DT)
	_check("Griffe fest gedrückt: schaltet nicht, Gang %d" % car.gears.gear, car.gears.gear == 5); g.said = {}
	g.hold(deg_to_rad(20.0)); g.said["r_primary"] = Vector2(0.2, 0.9); for i in 30: car._process(DT)
	_check("rechter Stick angetippt: hoch auf %d, Einschlag bleibt %.2f" % [car.gears.gear, car.steer], car.gears.gear == 6 and car.steer > 0.05); g.said = {}; for i in 3: car._process(DT)
	g.said["l_primary"] = Vector2(0.9, 0.0); for i in 30: car._process(DT)
	_check("linker Stick angetippt: runter auf %d" % car.gears.gear, car.gears.gear == 5); g.said = {"r_primary": Vector2(0.9, 0.0), "r_primary_click": 1.0}; for i in 30: car._process(DT)
	_check("rechter Stick gedrückt (DRS): schaltet nicht", car.gears.gear == 5); g.said = {}; Prefs.put("vr_schalten", "griff"); for i in 3: car._process(DT)
	g.said["r_grip"] = 1.0; for i in 30: car._process(DT)
	_check("Einstellung Griffe: hoch auf %d" % car.gears.gear, car.gears.gear == 6); g.said = {}; Prefs.put("vr_schalten", "stick")
	g.hold(0.0, 3, Vector3(0, -0.2, 0.45)); for i in 10: car._process(DT)
	_check("Hände weggenommen: nicht mehr am Rad, Hand im Spiel folgt: %.1f mm" % (gap.call(1) * 1000.0), g.held == [false, false] and gap.call(1) < 0.004); for i in 150: car._process(DT)
	_check("  Rad stellt sich gerade, Hinweis: " + car.note, car.steer == 0.0 and car.note.begins_with("Greif")); g.hold(0.0, 2); for i in 5: car._process(DT)
	_check("rechte Hand greift wieder zu", g.held == [false, true]); g.hold(0.0)
	print("LENKEN ", "FEHLER" if _bad else "OK"); get_tree().quit(_bad)
