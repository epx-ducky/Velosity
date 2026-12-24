class_name StorySave extends RefCounted
## Spielstand der Story in user://story.cfg: Kontrollpunkt und Erinnerungen an deine Antworten. Tests schreiben ihn nicht.

const FILE := "user://story.cfg"
static var _own := not "--test" in " ".join(OS.get_cmdline_user_args())
static var _v := {}
static var _read := false


static func _load() -> void:
	if _read: return
	_read = true; var c := ConfigFile.new()
	if _own and c.load(FILE) == OK: for k in c.get_section_keys("story") if c.has_section("story") else PackedStringArray(): _v[k] = c.get_value("story", k)


static func get_(k: String, other: Variant = null) -> Variant: _load(); return _v.get(k, other)


static func put(k: String, w: Variant) -> void:
	_load(); _v[k] = w; if not _own: return
	var c := ConfigFile.new()
	for q: String in _v: c.set_value("story", q, _v[q])
	if c.save(FILE) != OK: push_warning("Spielstand der Story konnte nicht gespeichert werden")


static func clear() -> void: _load(); _v.clear(); put("punkt", "")
