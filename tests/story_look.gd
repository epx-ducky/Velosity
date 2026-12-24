extends Node
## Bild aus der Story nach so vielen Sekunden: -- --story --punkt=rolf --test=story_look --nach=6
var main: Node3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/story")); var t := "6"; var n := "bild"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nach="): t = a.get_slice("=", 1)
		elif a.begins_with("--name="): n = a.get_slice("=", 1)
	var was := 0.0
	for q in t.split(","): await get_tree().create_timer(float(q) - was).timeout; was = float(q); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://build/story/%s_%s.png" % [n, q]); print("BILD ", q, " fps ", Engine.get_frames_per_second())
	get_tree().quit()
