extends Node
## Relative Rechenkosten des Quest-Bilds je Gruppe (Software-Renderer, nur Verhältnisse zählen): -- --quest --novr --test=quest_cost [--at=300] [--teile]
var main: Node3D


func _ready() -> void:
	main.set_process(false); main.car.set_process(false); main._layer.visible = false; var tr: Track = main.track; var at := 300.0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--at="): at = float(a.get_slice("=", 1))
	var s := tr.start + at; var car: Car = main.car; car.place(s, tr.at(tr.d.line, s)); car.vel = Vector2.from_angle(car.yaw) * 60.0; var gap := [15.0, 29.0, 62.0, 90.0, 120.0, -20.0, -50.0]
	for i in main.rivals.size(): var r: Rival = main.rivals[i]; r.place(s + gap[i], r.lane(s + gap[i]), 60.0); r.show_pose(0.5)
	car.show_helmet(false); car._pose(0.5); car._feedback(0.016); main.view = 0; main._camera(1.0); main.cam.fov = 90.0
	for i in 3: await RenderingServer.frame_post_draw
	var full := await _time(); print("ZEIT gesamt %.0f ms" % full)
	if "--teile" in OS.get_cmdline_user_args():
		var groups := {}
		for n in main.get_tree().root.find_children("*", "GeometryInstance3D", true, false):
			if not (n as Node3D).is_visible_in_tree(): continue
			var k := "Welt " + str(n.name).get_slice("_", 0) if n.get_parent() == main.world else "eigenes Auto" if main.car.is_ancestor_of(n) else "Gegner" if main.rivals.any(func(r: Rival) -> bool: return r.is_ancestor_of(n)) else "Rest"
			if k.contains("@"): k = "Welt Mehrfach"
			groups.get_or_add(k, []).append(n)
		for k: String in groups:
			for n in groups[k]: n.visible = false
			print("ZEIT ohne %s: %.0f ms gespart" % [k, full - await _time()])
			for n in groups[k]: n.visible = true
		main.world.env.background_mode = Environment.BG_COLOR; print("ZEIT ohne Himmel: %.0f ms gespart" % (full - await _time()))
	get_tree().quit()


## kürzeste von fünf Bildzeiten, das ist am wenigsten gestört
func _time() -> float:
	var best := 1e9; await RenderingServer.frame_post_draw
	for i in 9: var t := Time.get_ticks_usec(); await RenderingServer.frame_post_draw; best = minf(best, (Time.get_ticks_usec() - t) / 1000.0)
	return best
