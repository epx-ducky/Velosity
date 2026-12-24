extends Node
## Bilder und Messwerte: godot --path . -- --novr --test=shots [--quest]
var main: Node3D
const OUT := "res://build/shots/"
# [Name, Versatz zur Startlinie, Querlage, Höhe, Blick voraus, Kamera: c Cockpit, f frei]
const VIEWS := [["01_start_cockpit", -10.5, -3.1, 0.0, 0.0, "c"], ["02_start_auto", -30.0, 4.5, 1.6, 22.0, "f"], ["03_gerade", 330.0, 0.0, 0.0, 0.0, "c"], ["04_volta", 520.0, -6.0, 7.0, 60.0, "f"], ["05_senke", 700.0, 0.0, 0.0, 0.0, "c"], ["06_gipfel", 960.0, 0.0, 0.0, 0.0, "c"],
	["07_haken", 1390.0, 3.0, 9.0, 80.0, "f"], ["08_adler", 1850.0, 0.0, 0.0, 0.0, "c"], ["09_weingarten", 2280.0, -9.0, 5.0, 60.0, "f"], ["10_schikane", 2920.0, 0.0, 0.0, 0.0, "c"], ["11_esse", 3700.0, 0.0, 0.0, 0.0, "c"], ["12_ziel", 4170.0, 0.0, 0.0, 0.0, "c"], ["13_luft", 200.0, -10.0, 70.0, 260.0, "f"], ["14_auto_nah", 0.0, 0.0, 0.0, 0.0, "n"]]

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT)); main.set_process(false); main.car.set_process(false)
	var pre := "quest_" if main.quest else "pc_"; var tr: Track = main.track; var rows := []
	for v: Array in VIEWS:
		main.car.place(tr.start + v[1], v[2] if v[5] == "c" else -3.1); main.car._feedback(0.016); var c: Camera3D = main.cam; c.fov = 74.0
		if v[5] == "c": c.global_transform = main.car.global_transform * Transform3D(Basis.IDENTITY, main.EYE)
		elif v[5] == "n": c.global_position = main.car.global_transform * Vector3(3.1, 1.5, -4.6); c.look_at(main.car.global_transform * Vector3(0, 0.45, -0.3)); c.fov = 50.0
		else: c.global_position = tr.point(tr.start + v[1] - 9.0, v[2]) + Vector3(0, v[3], 0); c.look_at(tr.point(tr.start + v[1] + v[4], 0.0))
		main.world.shade_car(main.car.position, 9.0)
		for i in 8: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(OUT + pre + v[0] + ".jpg", 0.92)
		rows.append("%-20s Dreiecke %7d  Draw Calls %4d" % [v[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	print("RENDERER ", RenderingServer.get_current_rendering_method()); print("\n".join(rows)); get_tree().quit()
