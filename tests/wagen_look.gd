extends SceneTree
## Ein Automodell ohne Strecke als Bilder nach build/wagen, auch ohne Grafikkarte in Minuten:
## godot --path . --xr-mode off -s tests/wagen_look.gd -- --test=bilder --modell=f2 --lack=f2_lack [--sicht=vorn,seite,heck,cockpit,...] [--licht=tag|nacht] [--farbe=r,g,b] [--akzent=r,g,b] [--breit=1280] [--auge=0,0.8,0.14] [--anzeige=x,y,z,breite] [--gegner] [--kamera=x,y,z,zielx,ziely,zielz,winkel] (Sicht "frei")
## Quest: zusätzlich --rendering-method gl_compatibility vor und --quest nach "--", Modell dann <name>_quest.

func _arg(k: String, def: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--%s=" % k): return a.get_slice("=", 1)
	return def


func _nums(k: String, def: String) -> PackedFloat64Array: return _arg(k, def).split_floats(",")


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	var w := int(_arg("breit", "1280")); DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/wagen")); root.borderless = true; root.size = Vector2i(w, w * 9 / 16); root.msaa_3d = Viewport.MSAA_4X
	var day := _arg("licht", "tag") == "tag"; var id := "tag" if day else ""; var box := Node3D.new(); root.add_child(box); var world := World.new(); var top := Vector3(0.10, 0.12, 0.17); var hor := Vector3(0.35, 0.34, 0.33)
	if day:
		world.track = Track.new(TrackInfo.find("nordwald")); world.night = true; world.L = Prefs.data("licht")[id]; world.sunny = true; box.add_child(world); world.set_process(false); world._night_environment(); world.env.volumetric_fog_enabled = false; world.env.fog_enabled = false
		World.car_light = {"sunlit": 1.0, "dusk": 0.0, "sky_top": World._v(world.L.oben), "sky_hor": World._v(world.L.horizont)}
	else:
		World.car_light = {"sunlit": 0.0, "dusk": 0.0, "hall": 1.0}; var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.05, 0.055, 0.07); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color.WHITE; e.environment.ambient_light_energy = 0.35; e.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; box.add_child(e)
		for p: Vector3 in [Vector3(-3, 4.5, -3), Vector3(3, 4.5, 0), Vector3(-2, 4.5, 4)]: var l := OmniLight3D.new(); l.position = p; l.omni_range = 16.0; l.light_energy = 7.0; l.shadow_enabled = true; box.add_child(l)
	if CarSkin.quest: World.car_light = {"sunlit": 0.0, "hall": 1.0, "sky_top": top, "sky_hor": hor}
	var road := MeshInstance3D.new(); var plane := PlaneMesh.new(); plane.size = Vector2(300, 300); road.mesh = plane; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.2, 0.2, 0.2); m.roughness = 0.85; road.material_override = m; box.add_child(road)
	var c := _nums("farbe", "0.006,0.030,0.16"); var a := _nums("akzent", "0.80,0.045,0.012"); var name_ := _arg("modell", "f2"); var file := name_ + ("_quest" if CarSkin.quest or "--gegner" in OS.get_cmdline_user_args() else "")
	if not ResourceLoader.exists("res://assets/generated/%s.glb" % file): push_error("Modell fehlt: " + file); quit(1); return
	var body: Node3D = load("res://assets/generated/%s.glb" % file).instantiate(); box.add_child(body); var skin := CarSkin.new(body, true, Color(c[0], c[1], c[2]), Color(a[0], a[1], a[2]))
	var lack := _arg("lack", "")
	for k in skin.mats:
		k.set_shader_parameter("frame", Basis.IDENTITY); k.set_shader_parameter("along", Vector4(3.0, 0.0, 11.0, 15.0))
		if lack: for t: Array in [["livery", ""], ["livery_n", "_n"], ["logos", "_logos"]]: k.set_shader_parameter(t[0], load("res://assets/generated/%s%s.png" % [lack, t[1]]))
	_stage(body, name_, int(_arg("stufe", "99")))
	var steer: Node3D = body.find_child("steer"); CarSkin.arms(body, steer); var q := _nums("anzeige", "0,0.0363,0.0149,0.092") # Anzeige als leuchtende Fläche, damit Lage und Größe stimmen
	var s := MeshInstance3D.new(); var quad := QuadMesh.new(); quad.size = Vector2(q[3], q[3] * 416.0 / 768.0); s.mesh = quad; var sm := StandardMaterial3D.new(); sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sm.albedo_color = Color(0.05, 0.25, 0.4); s.material_override = sm; s.position = Vector3(q[0], q[1], q[2])
	if "--brett" in OS.get_cmdline_user_args(): body.add_child(s); s.rotation.x = q[4] # Anzeige am Armaturenbrett: --anzeige=x,y,z,breite,drehung
	else: steer.add_child(s)
	var lamps := PackedVector4Array(); for i in 21: lamps.append(Vector4(0, 1, 0.05, 1) if i < 5 else Vector4(1, 0.6, 0, 1) if i < 10 else Vector4.ZERO)
	skin.leds.set_shader_parameter("lights", lamps)
	var e := _nums("auge", "0,0.80,0.14"); var eye := Vector3(e[0], e[1], e[2]); var cam := Camera3D.new(); box.add_child(cam); cam.near = 0.03; cam.make_current()
	var views := {"vorn": [Vector3(-3.4, 1.5, -5.2), Vector3(0, 0.45, -0.4), 42.0], "bug": [Vector3(0.3, 1.0, -6.0), Vector3(0, 0.5, 0), 32.0], "seite": [Vector3(-8.0, 0.9, 0.0), Vector3(0, 0.55, 0.0), 36.0], "heck": [Vector3(3.2, 1.6, 5.0), Vector3(0, 0.5, 0.3), 42.0], "oben": [Vector3(0, 7.5, 0.01), Vector3.ZERO, 45.0], "rad": [Vector3(-2.2, 0.7, -2.6), Vector3(-0.8, 0.40, -1.5), 32.0], "hinten": [Vector3(0, 0.9, 5.2), Vector3(0, 0.5, 0), 32.0],
		"cockpit": [eye, eye + Vector3(0, 0, -1), 74.0], "unten": [eye, eye + Vector3(0, -0.35, -0.46), 70.0], "lenkrad": [steer.global_position + Vector3(0, 0.16, 0.34), steer.global_position, 48.0], "links": [eye, eye + Vector3(-1, -0.1, -0.7), 74.0], "rechts": [eye, eye + Vector3(1, -0.1, -0.7), 74.0]}
	if _arg("kamera", ""): var k := _nums("kamera", ""); views["frei"] = [Vector3(k[0], k[1], k[2]), Vector3(k[3], k[4], k[5]), k[6]]
	for v in _arg("sicht", "vorn,seite,heck,oben,cockpit,lenkrad").split(","):
		var p: Array = views[v]; cam.look_at_from_position(p[0], p[1], Vector3.FORWARD if v == "oben" else Vector3.UP); cam.fov = p[2]; (body.find_child("helmet") as Node3D).visible = v not in ["cockpit", "unten", "lenkrad", "links", "rechts"]
		for i in 5: await process_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("res://build/wagen/%s_%s.jpg" % [file, v], 0.92); print("BILD ", v, "  Dreiecke ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()


## Umbaustufe zeigen und Scheiben, Lampen und dunkles Glas mit einfachen Materialien versehen, falls CarSkin sie noch nicht kennt
func _stage(body: Node3D, name_: String, n: int) -> void:
	var path := "res://data/wagen/%s.json" % name_
	if FileAccess.file_exists(path):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)); var list: Array = d.get("umbau", [])
		for i in list.size(): for k: String in ["zeigt", "versteckt"]: for q: String in list[i].get(k, []): var o := body.find_child(q); if o: o.visible = (i < n) == (k == "zeigt")
	var out := "--gegner" in OS.get_cmdline_user_args(); for q: Array in [["glas_dunkel", out], ["scheibe", not out], ["scheiben_rest", not out]]: var o := body.find_child(q[0]); if o: o.visible = q[1]
	var glass := StandardMaterial3D.new(); glass.albedo_color = Color(0.05, 0.06, 0.065, 0.16); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glass.roughness = 0.05; glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lamp := StandardMaterial3D.new(); lamp.albedo_color = Color.WHITE; lamp.emission_enabled = true; lamp.emission = Color(1, 0.97, 0.9); lamp.emission_energy_multiplier = 4.0
	for o: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for i in o.mesh.get_surface_count():
			var k := o.mesh.surface_get_material(i).resource_name if o.mesh.surface_get_material(i) else ""
			if k in ["scheibe", "lamp"] and not o.get_surface_override_material(i): o.set_surface_override_material(i, glass if k == "scheibe" else lamp)
