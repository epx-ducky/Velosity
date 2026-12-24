extends Node
## Cockpitbilder bei Grün, Gelb, Rot, eingeschlagen und von außen, dazu die Tastenbelegung: -- --novr --test=cockpit
var main: Node3D

func _shot(n: String) -> void: await RenderingServer.frame_post_draw; await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://build/spot/%s.png" % n)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/spot")); main.set_process(false); main.car.set_process(false); var car: Car = main.car; var tr: Track = main.track
	get_window().borderless = true; get_window().size = Vector2i(1920, 1080); await get_tree().process_frame; (main._help as Label).visible = false; main._dash.position = get_viewport().get_visible_rect().size - Dash.SIZE * 0.42 - Vector2(24, 24)
	for a: Array in [["gruen", 520.0, 4, 7300.0, 0.0, 0], ["gelb", 520.0, 4, 9250.0, 0.0, 0], ["rot", 520.0, 4, 9420.0, 0.0, 0], ["lenken", 900.0, 3, 8300.0, -0.8, 0], ["helm", 520.0, 4, 9250.0, 0.0, 1]]:
		car.place(tr.start + a[1], tr.at(tr.d.line, tr.start + a[1])); car.gears.gear = a[2]; car.vel = Vector2.from_angle(car.yaw) * Drivetrain.GEARS[a[2] - 1] * a[3] / Drivetrain.LIMIT; car.gears.rpm = a[3]; car.steer = a[4]; car.lap_on = true; car.lap_time = 23.417; main.view = a[5]
		for i in main.rivals.size(): main.rivals[i].place(car.s + [22.0, 40.0, 70.0][i], main.rivals[i].lane(car.s + [22.0, 40.0, 70.0][i]), 60.0)
		car.show_helmet(a[5] != 0); main._dash.visible = a[5] != 0
		for i in 14: car._pose(0.016); car._feedback(0.016); main._camera(1.0); main.world.follow(car.position); main.world.post(main.cam, car, main.rivals, 0.016); main.world.shade_car(car.position, 9.0); await get_tree().process_frame
		await _shot("cockpit_" + a[0])
	main.menu.bind(); await _shot("tasten"); main.menu.pause(); await _shot("pause"); get_tree().quit()
