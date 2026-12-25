extends Node
## Blick aus der Brille als Bild, ohne Headset: -- --quest --brille --test=vr_look --schirm=home,rennen,lenken,garage,lack,steuerung,einstellungen,runde,ampel,pause,ergebnis. Bilder in build/vr
var main: Node3D

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/vr")); await get_tree().process_frame; var v: Vr = main.goggles; var m: Menu = main.menu; var list := "home"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--schirm="): list = a.get_slice("=", 1)
	for k in list.split(","):
		if k in ["home", "rennen", "strecken", "frei", "starter", "garage", "teile", "lack", "steuerung", "einstellungen"]:
			main._to_menu(); m.at_home = true
			match k:
				"home": m.home()
				"rennen": m.race()
				"strecken": m.tracks()
				"frei": m.tracks(true)
				"starter": m.starters(); m._list.get_child(2).grab_focus()
				"steuerung": m.controls(m.home)
				"einstellungen": m.settings()
				"garage": m.garage.enter()
				"teile": m.garage.enter(); m.garage.parts()
				"lack": m.garage.enter(); m.garage.paint()
		else:
			m.garage.open = false; main._to_menu(); m.close(); Prefs.put("aufwaermrunde", k != "ampel"); main.begin("rennen")
			if k == "ampel": main.form._t = 3.2
			else: main.form.phase = "runde"
			await get_tree().process_frame; await get_tree().process_frame
			if k in ["lenken", "rechts", "offen"]: # Hände am Lenkrad in der Kurve, eine Hand daneben
				Prefs.put("vr_lenkart", "lenkrad"); main.form.stop(); main.car.place(main.track.start + 300.0, 0.0, 20.0); v.hold(deg_to_rad({"lenken": -45.0, "rechts": 80.0, "offen": 0.0}[k]))
				if k == "offen": v.hold(0.0, 1, Vector3(-0.08, 0.16, 0.30)); v.hold(0.0, 2, Vector3(0.02, 0.0, 0.01))
				for i in 30: main.car._process(1.0 / 72.0)
				main.car.set_process(false)
			if k == "pause": m.pause()
			if k == "feuer": await _fire(); continue
			if k == "ergebnis": m.result([[1, "Du", "4:11.300", true, Look.ACCENT], [2, "Milo Kestrand", "+1,2 s", false, Color.BLUE]], "3 Runden in 4:11.300, schnellste Runde 1:21.234")
		v.hands[1].global_transform = v.origin.global_transform * Transform3D(Basis(Vector3.UP, 0.25), Vector3(0.22, -0.38, -0.25)); m._page.modulate.a = 1.0; if m._slide: m._slide.kill(); m._page.position.x = 0.0
		if v.board and not m.visible: main._process(0.01)
		for i in 9: v.board.render_target_update_mode = SubViewport.UPDATE_ONCE; for s in v._slow: s.render_target_update_mode = SubViewport.UPDATE_ONCE
		for i in 3: v._fade = 0.0; v.head.fov = 88.0; await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://build/vr/%s_%s.jpg" % [main.track.info.id, k], 0.93); print("BILD %s %d Dreiecke %d Aufrufe" % [k, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()


## Feuerball aus dem Cockpit, weit weg vom Start. Mit --fixed-fps 30 starten, dann stimmen die Zeiten
func _fire() -> void:
	main.form.stop(); var c: Car = main.car; c.place(main.track.start + 900.0, 0.0, 60.0); for i in 3: await get_tree().process_frame
	c._blast(60.0, 60.0, 0.5, Vector2.from_angle(c.yaw)); c.vel *= 0.25; main.goggles._fade = 0.0; var at := 0
	for stop: int in [2, 5, 15, 45, 90]:
		while at < stop: await get_tree().process_frame; at += 1; main.goggles.head.fov = 88.0
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://build/vr/feuer_%02d.jpg" % stop, 0.92); print("BILD feuer ", stop)
