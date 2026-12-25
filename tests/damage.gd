extends Node
## Schaden: -- --novr --solo --test=damage. Stufen, Aufsummieren, Streifen, Lenkzug, Ausfall, Reparatur; mit --bilder Fotos nach build/spot.
var main: Node3D
var _bad := 0

func _check(n: String, ok: bool) -> void: print("%s %s" % ["OK    " if ok else "FEHLER", n]); _bad += int(not ok)
func _run(c: Vehicle, sec: float) -> void:
	for i in int(sec * 120.0): c.step(1.0 / 120.0)

func _ready() -> void:
	main.set_process(false); var c: Car = main.car; c.set_process(false); var t: Track = main.track; var at := t.start - 60.0; Vehicle.harm = 1.0; var seen: Array[String] = []; c.broke.connect(func(w: String, _a: Vector3, _d: float) -> void: seen.append(w))
	var hit := func(dv: float, local: Vector2, fresh := true) -> void:
		if fresh: c.place(at, 0.0, 50.0); c.mend(); seen.clear()
		var f := Vector2.from_angle(c.yaw); c.struck(dv, false, f * local.x + Vector2(-f.y, f.x) * local.y)
	hit.call(3.5, Vector2(1, 0)); _check("unter 4 m/s: nichts", c.wing == [0.0, 0.0, 0.0] and c.bent == 0.0 and c.pace(60.0) == 1.0)
	for i in 60: hit.call(2.5, Vector2(0.2, 1), false)
	_check("60-mal streifen: nichts", not c.out and c.worn == 0.0)
	hit.call(6.0, Vector2(1, 0)); _check("6 m/s vorn: Flügel, sonst nichts, Kurventempo %.0f %%" % (c.pace(60.0) * 100.0), c.wing[0] > 0.3 and c.wing[1] > 0.3 and c.bent == 0.0 and not c.out and c.pace(60.0) < 0.97)
	hit.call(8.0, Vector2(1, 1)); _check("8 m/s vorn rechts: nur rechter Flügel ab", c.wing[1] > 0.6 and c.wing[0] == 0.0 and "vorn" in seen)
	hit.call(8.0, Vector2(-1, 0)); _check("8 m/s von hinten: Heckflügel, Aufhängung heil", c.wing[2] > 0.3 and c.bent == 0.0)
	hit.call(12.0, Vector2(1, -1)); c.throttle = 0.6; var h := c.yaw; _run(c, 1.0); _check("12 m/s vorn links: Auto zieht nach links (%.0f Grad je Sekunde)" % rad_to_deg(c.yaw - h), c.bent > 0.3 and c.pull < 0.0 and c.yaw < h - 0.02 and not c.out)
	hit.call(18.0, Vector2(1, 1)); _check("18 m/s: Rad ab, Rennen vorbei", c.out and c.lost == 1 and "rad" in seen and "aus" in seen); c.throttle = 1.0; _run(c, 9.0); _check("Auto rollt aus: %.1f m/s" % c.vel.length(), c.vel.length() < 0.5)
	hit.call(7.0, Vector2(1, 0)); var n := 1
	while not c.out and n < 20: hit.call(7.0, Vector2(1, 0), false); n += 1
	_check("Treffer mit 7 m/s summieren sich, Ausfall nach %d" % n, n >= 4 and n <= 9)
	Vehicle.harm = 0.5; hit.call(18.0, Vector2(1, 0)); _check("halber Schaden: 18 m/s kostet Flügel und nicht das Rennen", not c.out and c.wing[0] > 0.3); Vehicle.harm = 0.0; hit.call(30.0, Vector2(1, 0)); _check("Schaden 0: nichts", not c.out and c.wing[0] == 0.0); Vehicle.harm = 1.0
	c.place(at, 0.0, 70.0); c.mend(); c.yaw += 0.5; c.vel = Vector2.from_angle(c.yaw) * 70.0; _run(c, 3.0); _check("mit 250 km/h und 30 Grad in die Planke: Ausfall", c.out)
	var wall := func(kmh: float, deg: float, harm_ := 1.0) -> void: # kurz vor der Planke, sonst bremst der Kies
		Vehicle.harm = harm_; c.mend(); seen.clear(); c.place(at, t.at(t.d.wall_r, at) - 4.0, kmh / 3.6); c.yaw += deg_to_rad(deg); c.vel = Vector2.from_angle(c.yaw) * kmh / 3.6; _run(c, 1.0); Vehicle.harm = 1.0
	wall.call(200.0, 60.0); _check("mit 200 km/h in die Bande: Feuerball, nicht tot", c.burnt and c.out and not c.dead and "feuer" in seen and "tod" not in seen)
	wall.call(165.0, 60.0); _check("mit 165 km/h: Totalschaden ohne Feuerball", c.out and not c.burnt)
	wall.call(200.0, 4.0); _check("mit 200 km/h entlangschrammen: kein Feuer", not c.burnt and not c.out)
	wall.call(300.0, 70.0); _check("mit 300 km/h frontal: tot, Bild schwarz", c.dead and "tod" in seen and (main.goggles._black.visible and main.goggles._fade > 8.0 if main.vr else main._night.visible)); var full := get_viewport().get_visible_rect(); _check("das Schwarz deckt alles: %s von %s, kein Feuer dahinter" % [main._night.get_global_rect().size, full.size], main._night.get_global_rect().encloses(full) and main.wreck._fire.is_empty()); main._wake(); _check("nach dem Neustart wieder hell", not main._night.visible)
	wall.call(300.0, 20.0); _check("mit 300 km/h schräg: Feuerball, nicht tot", c.burnt and not c.dead)
	wall.call(300.0, 70.0, 0.5); _check("halber Schaden: kein Feuer", not c.burnt and not c.dead)
	var early := Vehicle.mild; Vehicle.mild = INF; wall.call(220.0, 60.0); Vehicle.mild = early; _check("auch in Runde 1", c.burnt and c.out and c.lost >= 0); c.mend(); main.wreck.clear(); main._wake()
	c.place(at, 0.0, 70.0); c.mend(); c.yaw += 0.06; c.vel = Vector2.from_angle(c.yaw) * 70.0; _run(c, 3.0); _check("flach angelehnt: weiterfahren", not c.out); c.mend(); _check("repariert", c.pace(70.0) == 1.0 and c.lost == -1)
	if "--bilder" in OS.get_cmdline_user_args(): await _photos(c, hit, at)
	print("SCHADEN ", "FEHLER" if _bad else "OK"); get_tree().quit(_bad)

func _photos(c: Car, hit: Callable, at: float) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/spot")); get_window().borderless = true; get_window().size = Vector2i(1920, 1080); main._layer.visible = false; c.show_helmet(true); var cam: Camera3D = main.cam
	for q: Array in [["fluegel", 8.0, Vector2(1, 1), 26], ["heck", 9.5, Vector2(-1, 0), 26], ["aus", 19.0, Vector2(1, 1), 40], ["rauch", 19.0, Vector2(1, 1), 260]]:
		main.wreck.clear(); hit.call(0.1, Vector2(1, 0)); c.vel *= 0.4
		for i in 20: await _frame(c, cam, q[0])
		hit.call(q[1], q[2], false); var early := 0
		for i in q[3]:
			await _frame(c, cam, q[0]); early += 1
			if early == 4 and q[0] == "fluegel": await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://build/spot/schaden_funken.png")
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://build/spot/schaden_%s.png" % q[0])

func _frame(c: Car, cam: Camera3D, how: String) -> void:
	_run(c, 1.0 / 60.0); c._pose(0.016); c._feedback(0.016); var g := c.global_transform; cam.global_position = g * (Vector3(-2.6, 1.6, 5.4) if how == "heck" else Vector3(3.0, 1.5, -5.6)); cam.look_at(g * Vector3(0, 0.4, 0.3)); cam.fov = 55.0
	main.world.follow(c.position); main.world.post(cam, c, main.rivals, 1.0 / 60.0); await get_tree().process_frame
