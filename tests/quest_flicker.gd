extends Node
## Wie stark flimmert das Quest-Bild? Gleiches Bild sechsmal mit winzigen Kopfbewegungen (unter einem Bildpunkt), dann die Schwankung je Bildpunkt.
## -- --quest --novr --test=quest_flicker [--at=300,1500] [--name=vorher]. --auf=960x1056 rechnet auf diese Größe um, für den Vergleich verschieden großer Bilder. Bild und Karte in build/flicker
var main: Node3D


func _arg(k: String, def: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--%s=" % k): return a.get_slice("=", 1)
	return def


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/flicker")); main.set_process(false); main.car.set_process(false); main._layer.visible = false; var tr: Track = main.track; var car: Car = main.car; var gap := [15.0, 29.0, 62.0, 90.0, 120.0, -20.0, -50.0]
	for at in _arg("at", "300").split(","):
		var s := tr.start + float(at); car.place(s, tr.at(tr.d.line, s)); car.vel = Vector2.from_angle(car.yaw) * 60.0
		for i in main.rivals.size(): var r: Rival = main.rivals[i]; r.place(s + gap[i], r.lane(s + gap[i]), 60.0); r.show_pose(0.5)
		car.show_helmet(false)
		if car.skin.has_method("strut"): car.skin.strut(_arg("strebe", "aus"))
		car._pose(0.5); car._feedback(0.016); main.view = 0; main._camera(1.0); main.cam.fov = 90.0; var home: Transform3D = main.cam.global_transform; Engine.time_scale = 0.0
		for i in 2: await RenderingServer.frame_post_draw
		var size := get_viewport().get_texture().get_image().get_size(); var show := _arg("auf", ""); if show: size = Vector2i(int(show.get_slice("x", 0)), int(show.get_slice("x", 1))) # auf die Punkte der Anzeige umgerechnet
		var px := deg_to_rad(90.0) / size.y; var sum := PackedFloat32Array(); var sq := PackedFloat32Array(); sum.resize(size.x * size.y); sq.resize(size.x * size.y)
		for o: Vector2 in [Vector2.ZERO, Vector2(0.5, 0.2), Vector2(-0.4, 0.4), Vector2(0.2, -0.5), Vector2(-0.2, -0.25), Vector2(0.35, 0.6)]:
			main.cam.global_transform = home * Transform3D(Basis.from_euler(Vector3(o.y * px, o.x * px, 0)), Vector3.ZERO); await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image(); img.convert(Image.FORMAT_RGB8)
			if o == Vector2.ZERO: img.save_png("res://build/flicker/%s_%s_%s.png" % [tr.info.id, at, _arg("name", "jetzt")])
			if img.get_size() != size: img.resize(size.x, size.y, Image.INTERPOLATE_CUBIC)
			img.convert(Image.FORMAT_L8); var b := img.get_data()
			for i in b.size(): sum[i] += b[i]; sq[i] += b[i] * b[i]
		var out := PackedByteArray(); out.resize(sum.size()); var total := 0.0; var light := 0.0; var bad := 0
		for i in sum.size(): var d := sqrt(maxf(sq[i] / 6.0 - (sum[i] / 6.0) ** 2, 0.0)); total += d; light += sum[i] / 6.0; bad += int(d > 10.0); out[i] = mini(int(d * 8.0), 255)
		Image.create_from_data(size.x, size.y, false, Image.FORMAT_L8, out).save_png("res://build/flicker/%s_%s_%s_karte.png" % [tr.info.id, at, _arg("name", "jetzt")]); Engine.time_scale = 1.0
		print("FLIMMERN %s %s  Mittel %.3f  je Helligkeit %.4f  stark %.2f %%" % [tr.info.id, at, total / sum.size(), total / light, 100.0 * bad / sum.size()])
	get_tree().quit()
