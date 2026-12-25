extends Node
## Einzelbilder an wählbaren Stellen in voller Größe: -- --novr --test=spot [--at=520,900] [--cam=helm,cockpit,heck,nah,luft,weit] [--px=1280x720] [--bilder=3 (schneller, für den ersten Blick)] [--wetter=stark]
var main: Node3D

func _arg(k: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k): return a.get_slice("=", 1)
	return def

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/spot")); main.set_process(false); main.car.set_process(false); var tr: Track = main.track; var car: Car = main.car
	var pre := "quest" if main.quest else "ultra"; get_window().borderless = true; var px := _arg("px", "1920x1080").split("x"); get_window().size = Vector2i(int(px[0]), int(px[1])); (main._hud as Label).visible = false; main._help.visible = false
	var shown := int(_arg("bilder", "14")); var warm := 84 - shown if main.weather.W.wasser > 0.0 else 0
	for at: String in _arg("at", "900").split(","):
		for c: String in _arg("cam", "helm").split(","):
			var s := tr.start + float(at); car.place(s, tr.at(tr.d.line, s)); car._feedback(0.016)
			for i in 3: main.rivals[i].place(s + [15.0, 27.0, 62.0][i], main.rivals[i].lane(s + [15.0, 27.0, 62.0][i]), 60.0)
			for i in shown + warm: # ein paar Bilder Fahrt, damit Unschärfe und zeitliche Glättung stimmen
				var ds := 70.0 / 60.0; s += ds; car.place(s, tr.at(tr.d.line, s)); car.vel = Vector2.from_angle(car.yaw) * 70.0; car._spin = s / 0.36; car.beat = main.weather.clock; car._pose(0.016); car._feedback(0.016)
				for r: Rival in main.rivals.slice(0, 3): r.go = true; r.vel = Vector2.from_angle(r.yaw) * 70.0; r.step(1.0 / 60.0); r.beat = main.weather.clock; r.show_pose(0.016)
				car.show_helmet(c != "cockpit"); var cam: Camera3D = main.cam; main.view = {"cockpit": 0, "helm": 1, "hinten": 2}.get(c, 1); main._camera(1.0)
				var g := car.global_transform
				if c == "gegner": var h: Transform3D = main.rivals[1].global_transform; cam.global_position = h * Vector3(-1.9, 1.5, -4.6); cam.look_at(h * Vector3(0, 0.4, -1.0)); cam.fov = 50.0
				if c == "finne": var h: Transform3D = main.rivals[2].global_transform; cam.global_position = h * Vector3(3.4, 1.3, 2.4); cam.look_at(h * Vector3(0, 0.6, 0.8)); cam.fov = 45.0
				if c == "nah": cam.global_position = g * Vector3(3.0, 1.35, -4.3); cam.look_at(g * Vector3(0, 0.45, -0.3)); cam.fov = 50.0
				if c == "seite": cam.global_position = g * Vector3(4.2, 0.9, 0.3); cam.look_at(g * Vector3(0, 0.5, 0.0)); cam.fov = 60.0
				if c == "luft": cam.global_position = g * Vector3(-34, 30, 62); cam.look_at(g * Vector3(6, 0, -70)); cam.fov = 62.0
				if c == "weit": cam.global_position = g * Vector3(-150, 170, 260); cam.look_at(g * Vector3(20, 0, -160)); cam.fov = 62.0
				if c == "heck": cam.global_position = g * Vector3(-2.4, 1.3, 4.9); cam.look_at(g * Vector3(0, 0.5, 0.0)); cam.fov = 52.0
				main.world.follow(car.position); main.world.post(cam, car, main.rivals, 1.0 / 60.0); main.world.shade_car(car.position, 9.0); main.weather.advance(1.0 / 60.0, cam.global_transform, true, c in ["cockpit", "helm"])
				if i >= warm: await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://build/spot/%s_%s_%s_%s_%s.png" % [pre, tr.info.id, Weather.kind, at, c])
			print(at, " ", c, "  Dreiecke ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " Draw Calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
