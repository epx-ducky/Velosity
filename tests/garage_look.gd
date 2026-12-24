extends SceneTree
## Garage ohne Strecke als Bilder nach build/garage, auch ohne Grafikkarte in Minuten: godot --path . --xr-mode off -s tests/garage_look.gd -- --test=bilder [--nur=teile,lack] [--breit=1600] [--siege=5]

func _arg(k: String, def: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--%s=" % k): return a.get_slice("=", 1)
	return def


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	var w := int(_arg("breit", "1600")); DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/garage")); root.borderless = true; root.size = Vector2i(w, w * 9 / 16); var only := _arg("nur", "garage,teile,abstimmung,lack,blitz,verlauf,karo,chrom,matt").split(",")
	var car := Car.new(); car.track = Track.new(TrackInfo.find("monte_velora")); car.night = true; root.add_child(car); car.set_process(false); car.position.y = -500.0; car.visible = false; var cam := Camera3D.new(); root.add_child(cam); cam.make_current()
	Tuning.wins = int(_arg("siege", "5")); for k: String in ["motor", "aero", "aero", "aero", "fahrwerk", "getriebe", "bremsen"]: Tuning.buy(k)
	var m := Menu.new(); m.car = car; root.add_child(m); m.at_home = true; m.garage.enter(); m.set_process(false)
	for n in only:
		match n:
			"garage": m.garage.home()
			"teile": m.garage.parts(); (m._list.get_child(1) as Control).grab_focus()
			"abstimmung": m.garage.setup()
			"lack": m.garage.paint()
			"blitz": _look({"muster": 1, "grund": 3, "akzent": 6, "linien": 2, "felgen": 6, "nummer": 23}, m)
			"verlauf": _look({"muster": 2, "grund": 12, "akzent": 13, "linien": 2, "nummer": 88, "halo": 13}, m)
			"karo": _look({"muster": 3, "grund": 2, "akzent": 3, "linien": 1, "nummer": 4, "helm": 5}, m)
			"chrom": _look({"muster": 0, "art": 3, "grund": 14, "akzent": 11, "linien": 3, "nummer": 1}, m)
			"matt": _look({"muster": 4, "art": 2, "grund": 8, "akzent": 15, "linien": 15, "nummer": 99, "felgen": 15}, m)
			_: m.garage.paint(); m.garage.room.shot = n
		m._page.modulate.a = 1.0; m._page.position.x = 0.0
		if m._slide: m._slide.kill()
		m.garage.room._now = []; m.garage.room._t = 0.0; m.garage.room.advance(0.0)
		for i in 5: await process_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("res://build/garage/%s.png" % n); print("BILD ", n)
	quit()


func _look(p: Dictionary, m: Menu) -> void: Tuning.paint.merge(p, true); m.garage.room.dress(); m.garage.paint(); m.garage.room.shot = "ganz"
