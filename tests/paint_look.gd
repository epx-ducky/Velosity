extends SceneTree
## Autolack bei jeder Lichtstimmung ohne Strecke, auch ohne Grafikkarte in Minuten: godot --path . --xr-mode off -s tests/paint_look.gd -- --test=lack [--licht=tag,sonnenuntergang] [--breit=960]. Ergebnis in build/lack.

func _arg(k: String, def: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--%s=" % k): return a.get_slice("=", 1)
	return def


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	var w := int(_arg("breit", "960")); DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/lack")); root.borderless = true; root.size = Vector2i(w, w * 9 / 16)
	for id: String in _arg("licht", "tag,sonnenuntergang").split(","):
		var t := Track.new(TrackInfo.find({"tag": "nordwald", "sonnenuntergang": "passo_tormenta"}[id])); var box := Node3D.new(); root.add_child(box)
		var world := World.new(); world.track = t; world.night = true; world.L = Prefs.data("licht")[id]; world.sunny = true; box.add_child(world); world.set_process(false); world._night_environment(); world.env.volumetric_fog_enabled = false; world.env.fog_enabled = false
		World.car_light = {"sunlit": 1.0, "dusk": 0.0, "sky_top": World._v(world.L.oben), "sky_hor": World._v(world.L.horizont)}
		var road := MeshInstance3D.new(); var plane := PlaneMesh.new(); plane.size = Vector2(300, 300); road.mesh = plane; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.2, 0.2, 0.2); m.roughness = 0.85; road.material_override = m; box.add_child(road)
		for i in 3: # eigenes Blau, dunkles Rot, Grün
			var body: Node3D = load("res://assets/generated/car.glb").instantiate(); body.position = Vector3(i * 2.6 - 2.6, 0, -i * 2.4); box.add_child(body); CarSkin.new(body, true, [Color(0.006, 0.030, 0.16), Color(0.16, 0.006, 0.006), Color(0.004, 0.10, 0.03)][i], [Color(0.80, 0.045, 0.012), Color(0.8, 0.6, 0.1), Color(0.7, 0.7, 0.7)][i])
		var cam := Camera3D.new(); box.add_child(cam); cam.make_current(); cam.fov = 45.0
		for v: String in ["hinten", "vorn"]:
			cam.position = Vector3(-1.5, 2.0, 8.5) if v == "hinten" else Vector3(-4.0, 2.2, -10.5); cam.look_at(Vector3(0.0, 0.4, -1.5)); for i in 6: await process_frame
			await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://build/lack/%s_%s.png" % [id, v]); print("BILD ", id, " ", v)
		box.queue_free(); await process_frame
	quit()
