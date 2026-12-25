extends Node
## Bilder vom Heckflügel zu und offen, dazu Anzeige, Schilder und Menü: -- [--quest] --novr --test=drs_look [--cam=heck,cockpit,schild,messung,gegner,menue]
var main: Node3D


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/drs")); main.set_process(false); main.car.set_process(false); var t: Track = main.track; var car: Car = main.car; var d: Drs = main.drs; var cam: Camera3D = main.cam; var pre := "quest" if main.quest else "ultra"; var cams := "heck,cockpit"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam="): cams = a.get_slice("=", 1)
	get_window().borderless = true; get_window().size = Vector2i(1280, 720); main._help.visible = false; main._dash.visible = false; main._hud.visible = false; d.begin("abstand")
	for c: String in cams.split(","):
		if c in ["menue", "spiegel"]: continue
		for open: bool in ([false, true] if c in ["heck", "cockpit", "gegner"] else [false]):
			var s: float = d.zones[0][0] - 28.0 if c == "messung" else d.zones[0][1] + (-28.0 if c == "schild" else 200.0)
			for i in 3:
				car.place(s, t.at(t.d.line, s), 78.0); car.throttle = 1.0; car.gone = t.length * 1.5; car.flap_ok = true; car.flap_open = open; car.flap = float(open); car.gears.gear = 7; car.gears.rpm = 8800.0; car._flap_can = true; car._pose(0.016); car._feedback(0.016); car.show_helmet(c in ["heck", "gegner"])
				for k in main.rivals.size(): var r: Rival = main.rivals[k]; r.place(s + 30.0 + 26.0 * k, r.lane(s + 30.0 + 26.0 * k), 78.0); r.flap = float(open); r.show_pose(0.5)
				main.view = 0; main._camera(1.0); var g: Transform3D = (main.rivals[0] as Node3D).global_transform if c == "gegner" else car.global_transform
				if c in ["heck", "gegner"]: cam.global_position = g * Vector3(-1.5, 1.45, 4.3); cam.look_at(g * Vector3(0, 0.75, 1.9)); cam.fov = 42.0
				main.world.follow(car.position); main.world.post(cam, car, main.rivals, 1.0 / 60.0, 0.0, 0.0); main.world.shade_car(car.position, 9.0); main.weather.advance(1.0 / 60.0, cam.global_transform, true); await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://build/drs/%s_%s%s.jpg" % [pre, c, "_offen" if open else ""], 0.93); print("BILD ", c, open)
	if "menue" in cams:
		main.menu.race(); for i in 30: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://build/drs/menue.jpg", 0.93)
		main.menu.keys(); for i in 30: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://build/drs/tasten.jpg", 0.93)
	if "spiegel" in cams: # nur das Spiegelbild, geht schnell
		get_window().size = Vector2i(320, 180); var s: float = d.zones[0][1] + 200.0; car.place(s, t.at(t.d.line, s), 78.0); car._pose(0.016)
		for k in main.rivals.size(): var r: Rival = main.rivals[k]; r.place(s - 14.0 - 16.0 * k, t.at(t.d.line, s) + [0.0, 3.5][k % 2], 78.0); r.show_pose(0.5)
		for open: float in [0.0, 1.0]:
			car.skin.flap(open); main.view = 0; main._camera(1.0); main.world.follow(car.position); main.world.shade_car(car.position, 9.0)
			for i in 2: await get_tree().process_frame
			await RenderingServer.frame_post_draw; var im: Image = main._rear.get_viewport().get_texture().get_image(); im.flip_x(); im.save_jpg("res://build/drs/spiegel%s.jpg" % ("_offen" if open else ""), 0.95); print("BILD spiegel ", open)
	get_tree().quit()
