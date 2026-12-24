extends Node
## Blick aus der Brille als Bild, ohne Headset: -- --quest --brille --test=vr_look --schirm=home,rennen,lenken,garage,lack,steuerung,einstellungen,runde,ampel,pause,ergebnis. Bilder in build/vr
var main: Node3D

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/vr")); await get_tree().process_frame; var v: Vr = main.goggles; var m: Menu = main.menu; var list := "home"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--schirm="): list = a.get_slice("=", 1)
	for k in list.split(","):
		if k in ["home", "rennen", "strecken", "starter", "garage", "teile", "lack", "steuerung", "einstellungen"]:
			main._to_menu(); m.at_home = true
			match k:
				"home": m.home()
				"rennen": m.race()
				"strecken": m.tracks()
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
			if k == "lenken": main.form.stop(); main.car.set_process(false); main.car.steer = -1.0; main.car._pose(1.0)
			if k == "pause": m.pause()
			if k == "ergebnis": m.result([[1, "Du", "4:11.300", true, Look.ACCENT], [2, "Milo Kestrand", "+1,2 s", false, Color.BLUE]], "3 Runden in 4:11.300, schnellste Runde 1:21.234")
		v.hands[1].global_transform = v.origin.global_transform * Transform3D(Basis(Vector3.UP, 0.25), Vector3(0.22, -0.38, -0.25)); m._page.modulate.a = 1.0; if m._slide: m._slide.kill(); m._page.position.x = 0.0
		if v.board and not m.visible: main._process(0.01)
		for i in 9: v.board.render_target_update_mode = SubViewport.UPDATE_ONCE; for s in v._slow: s.render_target_update_mode = SubViewport.UPDATE_ONCE
		for i in 3: v._fade = 0.0; v.head.fov = 88.0; await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("res://build/vr/%s_%s.jpg" % [main.track.info.id, k], 0.93); print("BILD %s %d Dreiecke %d Aufrufe" % [k, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()
