class_name Prefs extends RefCounted
## Einstellungen des Spielers, gespeichert in user://einstellungen.cfg. Vorgaben: data/settings.json. Tests lesen und schreiben sie nicht.

const FILE := "user://einstellungen.cfg"
static var _own := not ("--test" in " ".join(OS.get_cmdline_user_args()) or "--autopilot" in OS.get_cmdline_user_args())
static var _v := _read()


static func data(name_: String) -> Dictionary: return (load("res://data/%s.json" % name_) as JSON).data


static func _read() -> Dictionary:
	var v := data("settings").duplicate(); var c := ConfigFile.new()
	if _own and c.load(FILE) == OK:
		for k: String in v:
			var w: Variant = c.get_value("spiel", k, v[k])
			if typeof(w) == typeof(v[k]): v[k] = w
	return v


static func get_(k: String) -> Variant: return _v[k]


static func put(k: String, w: Variant) -> void:
	_v[k] = w
	if not _own: return
	var c := ConfigFile.new()
	for q: String in _v: c.set_value("spiel", q, _v[q])
	if c.save(FILE) != OK: push_warning("Einstellungen konnten nicht gespeichert werden")


## Vollbild auf dem Monitor, auf dem das Fenster gerade liegt, sonst ein Fenster, das ganz auf den Bildschirm passt.
static func screen(w: Window) -> void:
	if get_("vollbild"): w.mode = Window.MODE_FULLSCREEN; return
	w.mode = Window.MODE_WINDOWED; var r := DisplayServer.screen_get_usable_rect(w.current_screen); var f := minf(1.0, minf(r.size.x * 0.9 / 1600.0, r.size.y * 0.9 / 900.0))
	w.size = Vector2i(Vector2(1600, 900) * f); w.position = r.position + (r.size - w.size) / 2
