extends SceneTree
## Hände und Arme am Lenkrad ohne Strecke als Bilder nach build/arme: godot --path . --xr-mode off -s tests/arms_look.gd -- --test=bilder [--winkel=-60,0,60] [--sicht=cockpit,seite,nah] [--breit=960] [--modell=car_quest] [--zug]

func _arg(k: String, def: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--%s=" % k): return a.get_slice("=", 1)
	return def


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	var w := int(_arg("breit", "960")); DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/arme")); root.borderless = true; root.size = Vector2i(w, w * 9 / 16)
	var car := Car.new(); car.model = _arg("modell", "car"); car.track = Track.new(TrackInfo.find("monte_velora")); car.night = true; root.add_child(car); car.set_process(false); car.show_helmet(false)
	for m in car.skin.mats: m.set_shader_parameter("frame", Basis.IDENTITY); m.set_shader_parameter("along", Vector4(3.0, 0.0, 11.0, 15.0))
	var cam := Camera3D.new(); root.add_child(cam); cam.near = 0.03; cam.make_current(); var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.25, 0.27, 0.32); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color.WHITE; env.ambient_light_energy = 0.6; env.tonemap_mode = Environment.TONE_MAPPER_ACES; cam.environment = env
	for p: Vector3 in [Vector3(-2, 4, 1), Vector3(2.5, 3, -2)]: var l := OmniLight3D.new(); l.position = p; l.omni_range = 12.0; l.light_energy = 6.0; l.shadow_enabled = true; root.add_child(l)
	for a in _arg("winkel", "-60,-30,0,30,60").split(","):
		car._steer.basis = car._steer_rest * Basis(Vector3.BACK, -deg_to_rad(float(a))); var pull := [1.0, 1.0] if "--zug" in OS.get_cmdline_user_args() else [0.0, 0.0]; CarSkin.arms(car._body, car._steer, pull)
		for q in 2: car._paddles[q].rotation.y = (1 if q else -1) * -0.22 * pull[q]
		for v in _arg("sicht", "cockpit").split(","):
			var s: Array = {"cockpit": [Vector3(0, 0.80, 0.14), Vector3(0, 0.80, -1), 74.0], "unten": [Vector3(0, 0.80, 0.14), Vector3(0, 0.45, -0.32), 80.0], "nah": [Vector3(0.05, 0.82, -0.05), Vector3(0.19, 0.60, -0.42), 45.0], "seite": [Vector3(1.0, 1.25, -0.25), Vector3(0, 0.55, -0.2), 50.0], "oben": [Vector3(0, 1.9, -0.12), Vector3(0, 0.5, -0.13), 40.0], "vorn": [Vector3(0.35, 0.95, -1.2), Vector3(0.1, 0.58, -0.35), 40.0]}[v]
			cam.look_at_from_position(s[0], s[1], Vector3.FORWARD if v == "oben" else Vector3.UP); cam.fov = s[2]; car._body.get_node("body").visible = v not in ["seite", "oben", "vorn"]
			for i in 2: await process_frame
			await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://build/arme/%s_%s.png" % [v, a])
	quit()
