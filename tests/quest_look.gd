extends Node
## Bilder und Bildlast des Quest-Profils: -- --quest --novr --test=quest_look [--strecke=x] [--at=0,900] [--cam=cockpit,helm,start,nah,box]
var main: Node3D


func _arg(k: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k): return a.get_slice("=", 1)
	return def


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/quest")); main.set_process(false); main.car.set_process(false); main._layer.visible = false; var tr: Track = main.track; var car: Car = main.car; var cam: Camera3D = main.cam
	for c: String in _arg("cam", "start,cockpit").split(","):
		for at: String in (["0"] if c in ["start", "box"] else _arg("at", "300,1500").split(",")):
			if c == "start": main._grid()
			else:
				var s := tr.start + float(at); car.place(s, tr.at(tr.d.line, s)); car.vel = Vector2.from_angle(car.yaw) * 60.0
				for i in main.rivals.size(): main.rivals[i].place(s + [15.0, 29.0, 62.0, 90.0, 120.0, -20.0, -50.0][i], main.rivals[i].lane(s + [15.0, 29.0, 62.0, 90.0, 120.0, -20.0, -50.0][i]), 60.0)
			if c == "box": car.place(tr.start + main.pit.box(7), main.pit.stand); main.pit._crews[7].take(car, car._wheels, "weich"); main.pit._crews[7].show_at(0.9, 2.5)
			for r: Rival in main.rivals: r.show_pose(0.5)
			car.show_helmet(c in ["nah", "box"]); car.skin.strut("ganz" if c in ["nah", "box"] else _arg("strebe", "aus")); car._pose(0.5); car._feedback(0.016); main.view = 1 if c == "helm" else 0; main._camera(1.0); cam.fov = 90.0; var g := car.global_transform
			if c == "nah": cam.global_position = g * Vector3(3.0, 1.35, -4.3); cam.look_at(g * Vector3(0, 0.45, -0.3)); cam.fov = 50.0
			if c == "gegner": var h: Transform3D = main.rivals[0].global_transform; cam.global_position = h * Vector3(-3.0, 1.5, 4.6); cam.look_at(h * Vector3(0, 0.4, 0)); cam.fov = 50.0
			if c == "box": cam.global_position = g * Vector3(-4.5, 1.9, -4.6); cam.look_at(g * Vector3(0, 0.6, 0)); cam.fov = 62.0
			if c == "luft": cam.global_position = g * Vector3(-34, 30, 62); cam.look_at(g * Vector3(6, 0, -70))
			for i in 2: await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://build/quest/%s_%s_%s.jpg" % [tr.info.id, at, c], 0.92)
			print("BILD ", tr.info.id, " ", at, " ", c, "  Dreiecke ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), "  Aufrufe ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			if "--zerlegen" in OS.get_cmdline_user_args(): await _split()
	get_tree().quit()


## Was kostet welche Gruppe? Blendet Gruppen nacheinander aus.
func _split() -> void:
	var groups := {}
	for n in main.get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not (n as Node3D).is_visible_in_tree(): continue
		var k := "Welt " + str(n.name).get_slice("_", 0) if n.get_parent() == main.world else "eigenes Auto" if main.car.is_ancestor_of(n) else "Box" if main.pit.is_ancestor_of(n) else "Gegner" if main.rivals.any(func(r: Rival) -> bool: return r.is_ancestor_of(n)) else "Rest"
		if k.contains("@"): k = "Welt Mehrfach"
		if not groups.has(k): groups[k] = []
		groups[k].append(n)
	var full := await _load(); print("  gesamt ", full)
	for k: String in groups:
		for n in groups[k]: n.visible = false
		var v := await _load(); print("  ", k, "  Dreiecke ", full.x - v.x, "  Aufrufe ", full.y - v.y, "  Knoten ", groups[k].size())
		for n in groups[k]: n.visible = true


func _load() -> Vector2i:
	for i in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw; return Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
