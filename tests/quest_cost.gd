extends Node
## Relative Rechenkosten des Quest-Bilds je Gruppe (Software-Renderer, nur Verhältnisse zählen): -- --quest --novr --test=quest_cost [--at=300] [--teile[=0..3]] ein Viertel der Gruppen, für vier Läufe nebeneinander [--rauch] mit rauchendem Auto dicht voraus
var main: Node3D


func _ready() -> void:
	main.set_process(false); main.car.set_process(false); main._layer.visible = false; var tr: Track = main.track; var at := 300.0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--at="): at = float(a.get_slice("=", 1))
	var s := tr.start + at; var car: Car = main.car; car.place(s, tr.at(tr.d.line, s)); car.vel = Vector2.from_angle(car.yaw) * 60.0; var gap := [15.0, 29.0, 62.0, 90.0, 120.0, -20.0, -50.0]
	for i in main.rivals.size(): var r: Rival = main.rivals[i]; r.place(s + gap[i], r.lane(s + gap[i]), 60.0); r.show_pose(0.5)
	car.show_helmet(false); car._pose(0.5); car._feedback(0.016); main.view = 0; main._camera(1.0); main.cam.fov = 90.0
	var extra: Array[Node3D] = []
	if "--rauch" in OS.get_cmdline_user_args():
		var r: Rival = main.rivals[0]; r.place(s + 7.0, r.lane(s + 7.0), 0.0); r.show_pose(0.5); main.wreck._trail(r); main.wreck._fireball(r.global_position, Vector3.ZERO, r, r.skin.tint)
		for e: CPUParticles3D in main.find_children("*", "CPUParticles3D", true, false): extra.append(e); e.one_shot = false; e.preprocess = 1.2; e.restart()
		await get_tree().create_timer(0.3).timeout
		for e in extra: e.speed_scale = 0.0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--wetter="):
		main.set_weather(a.get_slice("=", 1), false); var all: Array[Vehicle] = [car]; all.append_array(main.rivals); var w: Weather = main.weather
		for i in range(150, -1, -1): # zweieinhalb Sekunden Fahrt, damit die Gischt in der Luft liegt
			for n in all.size(): var c: Vehicle = all[n]; var q: float = s + (0.0 if n == 0 else gap[n - 1]) - i; c.place(q, tr.at(tr.d.line, q) if n == 0 else (c as Rival).lane(q), 60.0)
			car._pose(1.0 / 60.0); main._camera(1.0)
			for r: Rival in main.rivals: r.show_pose(1.0 / 60.0)
			w.advance(1.0 / 60.0, main.cam.global_transform, true, true)
		print("BILD Gischt vor Augen %.2f" % w.veil); extra = [w._spray, w._rain, w.visor]
	for i in 3: await RenderingServer.frame_post_draw
	var full := await _time(); print("ZEIT gesamt %.0f ms" % full)
	for e in extra: if e.visible: e.visible = false; print("ZEIT %s: %.0f ms" % [e.name, full - await _time()]); e.visible = true
	for a in OS.get_cmdline_user_args(): if a.begins_with("--runde="): # von,bis,Schritt in Metern hinter der Startlinie: wo das Bild am teuersten ist
		var b := a.get_slice("=", 1).split_floats(","); var q := b[0]
		while q <= b[1]:
			s = tr.start + q; q += b[2]; car.place(s, tr.at(tr.d.line, s)); car._pose(0.5); main._camera(1.0); for k in 2: await RenderingServer.frame_post_draw
			print("ZEIT bei %4d m: %.0f ms, %d Dreiecke, %d Aufrufe" % [q - b[2], await _time(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	for a in OS.get_cmdline_user_args(): if a.begins_with("--teile"):
		var groups := {}
		for n in main.get_tree().root.find_children("*", "GeometryInstance3D", true, false):
			if not (n as Node3D).is_visible_in_tree(): continue
			var k := "Welt " + str(n.name).get_slice("_", 0) if n.get_parent() == main.world else "eigenes Auto" if main.car.is_ancestor_of(n) else "Gegner" if main.rivals.any(func(r: Rival) -> bool: return r.is_ancestor_of(n)) else "Rest"
			if k.contains("@"): k = "Welt Mehrfach"
			groups.get_or_add(k, []).append(n)
		var names := groups.keys(); names.sort()
		for i in names.size():
			var k: String = names[i]; if a.contains("=") and i % 4 != int(a.get_slice("=", 1)): continue
			for n in groups[k]: n.visible = false
			print("ZEIT ohne %s: %.0f ms gespart" % [k, full - await _time()])
			for n in groups[k]: n.visible = true
		main.world.env.background_mode = Environment.BG_COLOR; print("ZEIT ohne Himmel: %.0f ms gespart" % (full - await _time()))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/quest")); get_viewport().get_texture().get_image().save_jpg("res://build/quest/kosten.jpg"); get_tree().quit()


## kürzeste von fünf Bildzeiten, das ist am wenigsten gestört
func _time() -> float:
	var best := 1e9; await RenderingServer.frame_post_draw
	for i in 3: var t := Time.get_ticks_usec(); await RenderingServer.frame_post_draw; best = minf(best, (Time.get_ticks_usec() - t) / 1000.0)
	return best
