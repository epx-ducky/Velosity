extends Node
## Zwei Augen mit der starken Grafik, ohne Headset: --xr-mode on -- --brille --test=vr_stereo [--stufen=0,3,5]. Nutzt die einfache VR-Ausgabe von Godot.
## Zeigt Shader, die mit zwei Augen nicht gehen, und die Kosten je Stufe. Das Bild steht im Fenster (Viewport-Textur bleibt schwarz), --warten=<Sekunden> hält es am Ende. Zeiten im Software-Renderer nur als Verhältnis lesen.
var main: Node3D

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; await get_tree().process_frame
	var v: Vr = main.goggles; var list := "3,5"; for a in OS.get_cmdline_user_args(): if a.begins_with("--stufen="): list = a.get_slice("=", 1)
	main.menu.close(); main.begin("rennen"); main.form.stop(); main.car.place(main.track.start + 300.0, 0.0, 40.0)
	for i in main.rivals.size(): var r: Rival = main.rivals[i]; r.place(main.track.start + 312.0 + 14.0 * i, 3.0 * (i % 3 - 1), 40.0); r.show_pose(0.5)
	var eyes := XRServer.find_interface("Native mobile") as MobileVRInterface; var ok := eyes != null and eyes.initialize(); print("AUGEN ", ok, " ", eyes.get_view_count() if ok else 0)
	if not ok: get_tree().quit(1); return
	eyes.k1 = 0.0; eyes.k2 = 0.0; eyes.oversample = 1.0; var cam := XRCamera3D.new(); cam.near = 0.05; cam.far = 9000.0; v.origin.add_child(cam); XRServer.primary_interface = eyes
	for i in 2: await get_tree().process_frame
	cam.current = true; get_viewport().use_xr = true; main.process_mode = PROCESS_MODE_DISABLED; v.set_process(false); v._black.visible = false
	for k in list.split(","):
		Vr.level = int(k); v._sharpness(); main.world.ease_(v._far(int(k)))
		for i in 3: await RenderingServer.frame_post_draw
		var best := 1e9
		for i in 3: var t := Time.get_ticks_usec(); await RenderingServer.frame_post_draw; best = minf(best, (Time.get_ticks_usec() - t) / 1000.0)
		print("STEREO Stufe %s: %.0f ms, %d Dreiecke, %d Aufrufe" % [k, best, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	for a in OS.get_cmdline_user_args(): if a.begins_with("--warten="): await get_tree().create_timer(float(a.get_slice("=", 1))).timeout
	get_tree().quit()
