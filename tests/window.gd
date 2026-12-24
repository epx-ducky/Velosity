extends Node
## Vollbild und Fenster passen auf den Bildschirm: -- --novr --solo --day --test=window (öffnet kurz ein Vollbild)
var main: Node3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; var w := get_window(); var ok := true
	for full: bool in [true, false]:
		Prefs.put("vollbild", full); Prefs.screen(w); await get_tree().create_timer(2.5).timeout
		var scr := Rect2i(DisplayServer.screen_get_position(w.current_screen), DisplayServer.screen_get_size(w.current_screen)); var win := Rect2i(w.position, w.size)
		var good := scr.encloses(win) and (win.size == scr.size) == full; ok = ok and good; print("FENSTER Vollbild %s: Bildschirm %s, Fenster %s %s" % [full, scr, win, "gut" if good else "FEHLER"])
	print("FENSTER ", "OK" if ok else "FEHLER"); get_tree().quit(0 if ok else 1)
