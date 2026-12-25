extends Node
## Spielt die ganze Geschichte am Stück durch, ohne Bild und ohne Mensch, von --teil bis zurück ins Menü:
## --headless --fixed-fps 60 res://scenes/story.tscn -- --novr --teil=k1_limo --test=kette --weiter --auto [--schnell] [--lupfen]
## Kapitel 1 über story.gd, Fahrten über story_drive.gd, Szenen über szene.gd. Mit --lupfen nimmt der Fahrer im Finale den Fuß vom Gas (Ende 2).
static var parts: PackedStringArray = []
var main: Node


func _ready() -> void:
	var now: Dictionary = StoryBook.now
	if now.is_empty(): print("KETTE FERTIG: ", " ".join(parts), "\nStand ", StorySave._v); get_tree().quit(0 if StorySave.get_("durchgespielt", false) else 1); return
	parts.append(now.id); print("KETTE ", now.id)
	var t: Node = load("res://tests/%s.gd" % {"kart": "story", "szene": "szene", "fahrt": "story_drive"}[now.art]).new(); t.set("main", main); add_child(t)
