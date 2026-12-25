extends Node
## Bilder aus der Story: Szene -- --novr --teil=k1_rolf --test=story_look --nach=6,12 [--name=rolf]. Das Kart fährt dabei allein.
var main: Node3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/story")); var t := "6"; var n: String = StoryBook.now.id
	if main is Story: main.autopilot = true
	elif main.get("drama"): main.car.autopilot = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nach="): t = a.get_slice("=", 1)
		elif a.begins_with("--name="): n = a.get_slice("=", 1)
	var time := 0.0
	for q in t.split(","):
		RenderingServer.render_loop_enabled = false # bis zum Bild nur rechnen, das Zeichnen ist ohne Grafikkarte langsam
		while time < float(q):
			await get_tree().process_frame
			if main.get("drama") and main.drama.elias.pilot.is_valid(): main.car.cap = maxf(main.drama.elias.vel.length() + (main.drama.ahead(main.drama.elias) - 16.0) * 0.5, 5.0)
			time += get_process_delta_time()
		RenderingServer.render_loop_enabled = true; for i in 3: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("res://build/story/%s_%s.jpg" % [n, q], 0.9); print("BILD ", n, " ", q)
	get_tree().quit()
