extends Node
## Spielt eine Szene neben der Strecke ohne Mensch durch: story_scene.tscn --fixed-fps 24 -- --teil=<id> --test=szene --auto [--bilder=<Sekunden>] [--schnell]
## PASS, wenn sie endet und keine Tat stecken blieb. Bilder nach /tmp/b/<id>_<nn>.png
var main: Node
var t := 0.0
var alle := 0.0
var naechstes := 0.6
var n := 0
var grenze := 600.0
var fertig := false


func _ready() -> void:
	process_priority = 50
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bilder="): alle = float(a.get_slice("=", 1))
		if a == "--schnell": main.talk.fast = true
		if a.begins_with("--grenze="): grenze = float(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute("/tmp/b")
	for c in main.scene.finished.get_connections(): main.scene.finished.disconnect(c.callable)
	main.scene.finished.connect(func(r: Dictionary) -> void: fertig = true; print("PASS %s nach %.0f s, %d Sätze, Ergebnis %s" % [StoryBook.now.id, t, main.talk.said.size(), r]); print("Sätze: ", " ".join(main.talk.said)); get_tree().quit())


func _process(delta: float) -> void:
	t += delta
	if t > grenze and not fertig: fertig = true; print("FAIL Szene endet nicht, zuletzt: ", main.talk.said.slice(-3), " aktiv: ", get_tree().get_nodes_in_group("tat").filter(func(x: Tat) -> bool: return x.aktiv).map(func(x: Tat) -> String: return "%s %.2f %s" % [x.name, x.wert, x.getan]), " Hand: ", main.scene.sp.haende[1].haelt, " sucht: ", main.scene.sp._atz); get_tree().quit(1)
	if alle > 0.0 and t >= naechstes: naechstes += alle; _knips()


## Dazwischen wird nicht gezeichnet, das spart auf Softwaregrafik fast die ganze Zeit
func _knips() -> void:
	var i := n; n += 1; RenderingServer.render_loop_enabled = true; for k in (12 if i == 0 else 3): await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("/tmp/b/%s_%02d.jpg" % [StoryBook.now.id, i], 0.9); print("%5.1f s Bild %d  %s" % [t, i, main.talk.said.slice(-1)]); RenderingServer.render_loop_enabled = false
