extends Node
## Bilder aus dem Cockpit in voller Fahrt nach build/fahrt: -- --novr --wagen=gt3 --stufe=0 --strecke=nordwald --test=wagen_fahrt [--bei=300,900] [--regen] [--sicht=cockpit|aussen|heck] [--kopf=links|rechts|unten] [--tempo=0.8] [--name=x]
var main: Node3D


func _arg(k: String, def: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--%s=" % k): return a.get_slice("=", 1)
	return def


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/fahrt")); main.set_process(false); var car: Car = main.car; var t: Track = main.track; car.set_process(false); var dt := 1.0 / 60.0; var rain := 1.0 if "--regen" in OS.get_cmdline_user_args() else 0.0
	if main.menu.visible: main.menu.visible = false
	for l in main.find_children("*", "CanvasLayer", true, false): l.visible = false
	main._layer.visible = false; Vehicle.nass = rain; car.regen = rain; if rain: (main.world._mats.asphalt as ShaderMaterial).set_shader_parameter("wet", 1.0)
	main.field.cars.assign([car]); for r: Rival in main.rivals: r.visible = false
	RenderingServer.render_loop_enabled = false
	for at in _arg("bei", "300,900").split(","):
		var s := float(at); car.place(t.start + s - 190.0, t.at(t.d.line, t.start + s - 190.0), 34.0)
		if car.care: car.care.wasser = 116.0 if Wagen.zustand.hitze > 0.0 else 88.0
		var others: Array = main.rivals.slice(0, 3) if "--gegner" in OS.get_cmdline_user_args() else []; var k := 0
		for r: Rival in others: r.visible = true; r.place(t.start + s - 190.0 + [14.0, 32.0, -12.0][k], [0.5, 2.0, -3.0][k] + t.at(t.d.line, t.start + s), 34.0); k += 1
		var guard := 0
		while fposmod(car.s - t.start - s, t.length) > t.length * 0.5 and guard < 900:
			guard += 1; var v := car.vel.length(); car.follow(0.0, t.speed[(int(car.s / t.length * t.n) + 1) % t.n] * float(_arg("tempo", "0.8"))); car.step(dt); car._pose(dt); car._feedback(dt)
			for r: Rival in others:
				r.pilot = func(c: Vehicle, _d: float) -> void: c.follow([1.2, 3.0, -3.0][others.find(c)], v)
				r.go = true; r.step(dt); r.show_pose(dt)
			if car.care: car.care._process(dt)
			if guard % 60 == 0: print("Schritt ", guard, " s ", car.s)
			if guard % 3 == 0: _view(dt); await get_tree().process_frame
		_view(dt); RenderingServer.render_loop_enabled = true
		for i in 2: await get_tree().process_frame
		await RenderingServer.frame_post_draw; var f := "res://build/fahrt/%s_%s_%s.jpg" % [_arg("name", Wagen.id), t.info.id, at]; get_viewport().get_texture().get_image().save_jpg(f, 0.9); print("BILD ", f, " %.0f km/h, Dreiecke %d, Aufrufe %d" % [car.vel.length() * 3.6, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]); RenderingServer.render_loop_enabled = false
	get_tree().quit()


func _view(dt: float) -> void:
	var car: Car = main.car; var how := _arg("sicht", "cockpit"); main.view = 0; main.world.shade_car(car.position, dt); main.world.follow(car.position); main._camera(dt); main.world.post(main.cam, car, main.rivals, dt, car.rush); car.show_helmet(how != "cockpit")
	if how == "aussen": main.cam.global_position = car.global_transform * Vector3(-3.6, 1.3, -5.2); main.cam.look_at(car.global_transform * Vector3(0, 0.5, -0.3)); main.cam.fov = 44.0
	elif how == "heck": main.cam.global_position = car.global_transform * Vector3(2.4, 1.6, 6.2); main.cam.look_at(car.global_transform * Vector3(0, 0.6, 0)); main.cam.fov = 50.0
	else: main.cam.rotate_object_local(Vector3.UP, {"links": 0.9, "rechts": -0.9}.get(_arg("kopf", ""), 0.0)); main.cam.rotate_object_local(Vector3.RIGHT, -0.55 if _arg("kopf", "") == "unten" else 0.0)
