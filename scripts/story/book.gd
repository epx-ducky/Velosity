class_name StoryBook extends RefCounted
## Führt durch die Teile der Story aus data/story/ablauf.json und wechselt dazwischen die Szene. Rennwelt fragt now ab, sonst ist es leer.
## Direkt starten: -- --teil=k2_nacht

const SCENES := {"kart": "res://scenes/story.tscn", "szene": "res://scenes/story_scene.tscn", "fahrt": "res://scenes/main.tscn"}
const TITLES := {1: "Spatz", 2: "Die Gurke", 3: "Zwei Klopfer", 4: "Ein Platz", 5: "Ganz oben", 6: "Windschatten"}
static var now := {} ## laufender Teil, {} = keine Story
static var _parts: Array = []
static var _read := false ## --teil gilt nur beim Start, nicht nach dem Ende der Story


static func parts() -> Array:
	if _parts.is_empty(): _parts = Prefs.data("story/ablauf").teile
	return _parts


static func part(id: String) -> Dictionary:
	for p: Dictionary in parts(): if p.id == id: return p
	return {}


## Teil aus der Kommandozeile übernehmen, für Tests und zum Anschauen
static func from_args() -> void:
	if _read: return
	_read = true
	for a in OS.get_cmdline_user_args(): if a.begins_with("--teil=") and now.is_empty(): now = part(a.get_slice("=", 1)); _fit()


static func after(id: String) -> Dictionary:
	var i := parts().find(part(id)) + 1
	while i < parts().size():
		var p: Dictionary = parts()[i]; i += 1; var w: Dictionary = p.get("wenn", {})
		if w.keys().all(func(k: String) -> bool: return StorySave.get_(k) == w[k]): return p
	return {}


static func begin(tree: SceneTree, id := "") -> void:
	if id == "": var far: int = StorySave.get_("kapitel", 1); StorySave.clear(); StorySave.put("kapitel", far); id = parts()[0].id
	now = part(id); StorySave.put("punkt", id); if now.kapitel < 7: StorySave.put("kapitel", maxi(now.kapitel, int(StorySave.get_("kapitel", 1))))
	_fit(); tree.paused = false; tree.change_scene_to_file(SCENES[now.art])


## Fahrzeugklasse des Teils wählen, immer vor dem Laden der Szene. Regen gehört zum Teil und endet mit ihm.
static func _fit() -> void:
	Vehicle.nass = 0.0; if driving(): Wagen.waehle(now.get("wagen", "f1"), {"stufe": int(now.stufe)} if now.has("stufe") else {})
	else: Wagen.waehle("f1")


## Teil geschafft: Ergebnis merken und weiter. Gibt false zurück, wenn die Geschichte zu Ende ist.
static func finish(tree: SceneTree, result := {}) -> bool:
	for k: String in result: StorySave.put(k, result[k])
	var p := after(now.id)
	if p.is_empty(): StorySave.put("durchgespielt", true); StorySave.put("punkt", ""); leave(tree); return false
	begin(tree, p.id); return true


static func again(tree: SceneTree) -> void: _fit(); tree.paused = false; tree.change_scene_to_file(SCENES[now.art])


static func leave(tree: SceneTree) -> void: now = {}; _fit(); tree.paused = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; tree.change_scene_to_file(SCENES.fahrt)


## Starterfeld: in der Story eigene Namen und Farben, Elias am Ende
static func drivers() -> Dictionary: return Prefs.data("story/fahrer" if now.get("art") == "fahrt" else Wagen.D.fahrer)


## Aktuell als Fahrt unterwegs?
static func driving() -> bool: return now.get("art") == "fahrt"


## Erster Teil jedes schon erreichten Kapitels
static func reached() -> Array:
	var out := []
	for k in range(2, int(StorySave.get_("kapitel", 1)) + 1): out.append(parts().filter(func(p: Dictionary) -> bool: return p.kapitel == k)[0])
	return out


static func teaser() -> String: var p := part(str(StorySave.get_("punkt", ""))); return "Windschatten: vom Kart bis in die Formel 1" if p.is_empty() else "Weiter mit: " + str(p.name)
