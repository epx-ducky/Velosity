class_name StoryBook extends RefCounted
## Führt durch die Teile der Story aus data/story/ablauf.json und wechselt dazwischen die Szene. Rennwelt fragt now ab, sonst ist es leer.
## Direkt starten: -- --teil=k2_nacht

const SCENES := {"kart": "res://scenes/story.tscn", "szene": "res://scenes/story_scene.tscn", "fahrt": "res://scenes/main.tscn"}
static var now := {} ## laufender Teil, {} = keine Story
static var _parts: Array = []


static func parts() -> Array:
	if _parts.is_empty(): _parts = Prefs.data("story/ablauf").teile
	return _parts


static func part(id: String) -> Dictionary:
	for p: Dictionary in parts(): if p.id == id: return p
	return {}


## Teil aus der Kommandozeile übernehmen, für Tests und zum Anschauen
static func from_args() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--teil=") and now.is_empty(): now = part(a.get_slice("=", 1))


static func after(id: String) -> Dictionary:
	var i := parts().find(part(id)) + 1
	while i < parts().size():
		var p: Dictionary = parts()[i]; i += 1; var w: Dictionary = p.get("wenn", {})
		if w.keys().all(func(k: String) -> bool: return StorySave.get_(k) == w[k]): return p
	return {}


static func begin(tree: SceneTree, id := "") -> void:
	if id == "": StorySave.clear(); id = parts()[0].id
	now = part(id); StorySave.put("punkt", id); tree.paused = false; tree.change_scene_to_file(SCENES[now.art])


## Teil geschafft: Ergebnis merken und weiter. Gibt false zurück, wenn die Geschichte zu Ende ist.
static func finish(tree: SceneTree, result := {}) -> bool:
	for k: String in result: StorySave.put(k, result[k])
	var p := after(now.id)
	if p.is_empty(): StorySave.put("durchgespielt", true); StorySave.put("punkt", ""); leave(tree); return false
	begin(tree, p.id); return true


static func again(tree: SceneTree) -> void: tree.paused = false; tree.change_scene_to_file(SCENES[now.art])


static func leave(tree: SceneTree) -> void: now = {}; tree.paused = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; tree.change_scene_to_file(SCENES.fahrt)
