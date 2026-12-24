extends Node
## Prüft die ganze Runde: godot --headless --path . -- --novr --autopilot --test=lap
## Netz gegen Rechenmodell (Löcher, Stufen, Hindernisse) und zwei Autopilot-Runden mit festem Zeitschritt.
var main: Node3D
var _bad := 0

func _fail(t: String) -> void:
	_bad += 1
	if _bad <= 25: print("FEHLER ", t)

func _ready() -> void:
	main.set_process(false); main.car.set_process(false); var tr: Track = main.track; var car: Car = main.car
	var meshes := []
	for m: MeshInstance3D in main.world.find_children("*", "MeshInstance3D", true, false):
		if m.name.get_slice("_", 0) in ["asphalt", "grass", "gravel", "kerb", "prop", "ads", "fence", "glass", "glow"]: meshes.append([m.name.get_slice("_", 0), m.get_aabb(), m.mesh.generate_triangle_mesh()])
	var worst := 0.0; var rays := 0; var s := 0.0
	while s < tr.length:
		var wl := -tr.at(tr.d.wall_l, s) + 0.3; var wr := tr.at(tr.d.wall_r, s) - 0.3; var xs := [-6.6, -3.3, 0.0, 3.3, 6.6]
		for f: float in [0.0, 0.33, 0.66, 1.0]: xs.append(lerpf(wl, -7.3, f)); xs.append(lerpf(7.3, wr, f))
		for x: float in xs:
			var on_road := absf(x) < tr.half; var p := tr.point(s, x); var top := 4.0 if on_road else 0.6; var from := p + Vector3.UP * top; var best := -INF; var kind := ""; rays += 1
			for m: Array in meshes:
				var b: AABB = m[1]
				if from.x < b.position.x or from.x > b.end.x or from.z < b.position.z or from.z > b.end.z: continue
				var h: Dictionary = m[2].intersect_ray(from, Vector3.DOWN)
				if h and h.position.y > best: best = h.position.y; kind = m[0]
			if tr.in_island(s) and x > 10.2 and x < 11.8 or kind in ["prop", "ads"] and not on_road: continue # Mauer, Tafeln, Tecpro
			var e := absf(best - p.y); if on_road: worst = maxf(worst, e)
			if e > (0.03 if on_road else 0.09): _fail("s=%.0f x=%.1f Netz %.2f statt %.2f (%s)" % [s, x, best, p.y, kind])
			elif on_road and kind != "asphalt": _fail("s=%.0f x=%.1f Untergrund %s" % [s, x, kind])
		s += 3.0
	print("NETZ %d Strahlen, größte Abweichung Fahrbahn %.1f mm" % [rays, worst * 1000.0])
	car.autopilot = true; car.place(tr.start - 10.5, -3.1); var laps := []; car.lap_done.connect(func(t: float, _b: bool) -> void: laps.append(t))
	var time := 0.0; var y := car.position.y; var vmax := 0.0; var vmin := INF; var off := 0; var jump := 0.0; var tilt := 0.0; var up := car.basis.y; var at := 0.0
	while laps.size() < 2 and time < 400.0:
		car._process(1.0 / 72.0); time += 1.0 / 72.0; var v := car.vel.length(); vmax = maxf(vmax, v); if time > 5.0: vmin = minf(vmin, v)
		var climb := absf(car.position.y - y) / maxf(v / 72.0, 0.02); if climb > jump: jump = climb; at = car.s
		tilt = maxf(tilt, rad_to_deg(up.angle_to(car.basis.y))); up = car.basis.y; y = car.position.y
		if car.ground != Track.ROAD and car.ground != Track.KERB: off += 1; if off % 20 == 1: _fail("neben der Strecke s=%.0f x=%.1f v=%.0f" % [car.s, car.x, v * 3.6])
	if laps.size() < 2: _fail("Runde nicht beendet, s=%.0f" % car.s)
	if car.hits > 0: _fail("%d Wandkontakte" % car.hits)
	if jump > 0.12: _fail("Höhensprung %.2f bei s=%.0f" % [jump, at])
	print("RUNDEN %s, %.0f..%.0f km/h, Kontakte %d, steilster Weg %.1f %%, größter Lagewechsel je Bild %.2f Grad" % [", ".join(laps.map(Car.clock)), vmin * 3.6, vmax * 3.6, car.hits, jump * 100.0, tilt])
	# Wände: mit Vollgas geradeaus gegen jede Wand, das Auto darf nicht durch
	car.autopilot = false; var esc := 0
	for k in 60:
		car.place(tr.length * k / 60.0, 0.0); car.yaw += 0.6 * (1 if k % 2 else -1); car.vel = Vector2.from_angle(car.yaw) * 80.0; car.throttle = 1.0; car.brake = 0.0; car.steer = 0.0
		for q in 200: car._process(1.0 / 72.0)
		var l := tr.locate(Vector2(car.position.x, car.position.z)); if l.y < -tr.at(tr.d.wall_l, l.x) or l.y > tr.at(tr.d.wall_r, l.x): esc += 1
	if esc: _fail("%d-mal durch die Wand" % esc)
	print("WANDTEST 60 Aufpralle, durchbrochen: %d" % esc); print("ERGEBNIS ", "OK" if _bad == 0 else "%d Fehler" % _bad); get_tree().quit(1 if _bad else 0)
