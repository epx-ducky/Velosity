extends Node
## Bilder aus einer Szene neben der Strecke. story_scene.tscn -- --teil=<id> --test=umbau --blick=x,y,z,nach_x,nach_y,nach_z;... --out=<Name>
var main: Node


func _ready() -> void:
	var out := "ort"; var sicht := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.get_slice("=", 1)
		if a.begins_with("--blick="): for s in a.get_slice("=", 1).split(";"): sicht.append(Array(s.split_floats(",")))
	for i in 12: await get_tree().process_frame
	main.ui.darkness = 0.0; main.ui.queue_redraw(); var k := Camera3D.new(); k.fov = 68.0; k.near = 0.03; add_child(k); k.current = true; DirAccess.make_dir_recursive_absolute("/tmp/b")
	for i in sicht.size():
		var s: Array = sicht[i]; k.look_at_from_position(Vector3(s[0], s[1], s[2]), Vector3(s[3], s[4], s[5])); for j in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/tmp/b/%s%d.png" % [out, i])
	print("PASS Bilder ", sicht.size()); get_tree().quit()
