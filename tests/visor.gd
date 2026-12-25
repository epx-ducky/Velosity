extends Node
## Wasser auf dem Visier: -- --novr --test=visor --wetter=stark [--bilder]. Stehen, beschleunigen, hinter einem Auto fahren, bremsen. Bilder in build/visor
var main: Node3D
var _bad := 0

func _check(n: String, ok: bool) -> void: print("%s %s" % ["OK    " if ok else "FEHLER", n]); _bad += int(not ok)


func _ready() -> void:
	main.set_process(false); var c: Car = main.car; c.set_process(false); var w: Weather = main.weather; var t: Track = main.track; var look := "--bilder" in OS.get_cmdline_user_args(); var s := t.start - 400.0; var v := 0.0; var got := {}; main.view = 0
	var ahead: Rival = main.rivals[0]; var side: Rival = main.rivals[1]; for r: Rival in main.rivals: r.visible = false
	if look: get_window().borderless = true; get_window().size = Vector2i(1280, 720); main._help.visible = false; DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/visor"))
	# Name, Sekunden, Tempo am Ende in m/s, Auto voraus
	for q: Array in [["stehen", 8.0, 0.0, false], ["anfahren", 1.6, 24.0, false], ["schnell", 3.4, 75.0, false], ["gischt", 3.0, 75.0, true], ["bremsen", 1.6, 20.0, false]]:
		var n := int(q[1] * 60.0); var from := v; ahead.visible = q[3]; side.visible = q[3]
		for i in n:
			v = lerpf(from, q[2], (i + 1.0) / n); s += v / 60.0; c.place(s, t.at(t.d.line, s), v); c._spin = s / 0.36; c.beat = w.clock
			if q[3]: for k: Array in [[ahead, 14.0, 0.6], [side, 32.0, -2.6]]: var r: Rival = k[0]; r.place(s + k[1], t.at(t.d.line, s + k[1]) + k[2], v); r.beat = w.clock; if look and i > n - 60: r.show_pose(1.0 / 60.0)
			if look and i > n - 60: c._pose(1.0 / 60.0); c._feedback(1.0 / 60.0); main._camera(1.0); c.show_helmet(false)
			w.advance(1.0 / 60.0, main.cam.global_transform, true, true)
			if look and i >= n - 3: main.world.follow(c.position); main.world.post(main.cam, c, main.rivals, 1.0 / 60.0); main.world.shade_car(c.position, 9.0); await get_tree().process_frame
		got[q[0]] = w.visor.film; print("  %-9s Film %.2f, Wind %.2f" % [q[0], w.visor.film, w.visor.wind])
		if look: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://build/visor/%s_%s.png" % ["quest" if main.quest else "ultra", q[0]])
	_check("im Stand läuft das Visier voll", got.stehen > 0.5); _check("Beschleunigen bläst es frei", got.schnell < 0.12 and got.schnell < got.stehen * 0.2); _check("hinter einem Auto wird es wieder nass", got.gischt > got.schnell * 2.0 and got.gischt < 0.7)
	main.set_weather("trocken"); w.advance(1.0 / 60.0, main.cam.global_transform, true, true); _check("trocken ist das Visier klar", not w.visor.visible and w.visor.film == 0.0)
	print("VISIER ", "FEHLER" if _bad else "OK"); get_tree().quit(int(_bad > 0))
