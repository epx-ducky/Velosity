class_name StoryStage extends Node3D
## Bühne für eine Szene neben der Strecke: lädt scripts/story/scenes/<id>.gd, gibt ihr Stimme und Anzeige und geht danach weiter.
## Die Szene: extends Node3D, func setup(ctx: Dictionary), func start(), signal finished(result: Dictionary). Kamera, Kopf und Hände gehören der Szene.
## ctx: say(id, person = null) awaitbar, talk (StoryTalk), ui (StoryUi), part, memory(name, sonst), vr, quest

var ui := StoryUi.new()
var talk := StoryTalk.new(ui)
var scene: Node3D
var vr := false


func _ready() -> void:
	StoryBook.from_args(); Keys.read(); Keys.apply(); var id: String = StoryBook.now.get("id", ""); vr = XRServer.primary_interface != null or Vr.fake; add_child(talk)
	var file := "res://scripts/story/scenes/%s.gd" % id
	if not vr: var l := CanvasLayer.new(); l.layer = 5; add_child(l); l.add_child(ui)
	if not ResourceLoader.exists(file): push_warning("Szene fehlt noch: " + id); StoryBook.finish.call_deferred(get_tree()); return
	scene = load(file).new(); add_child(scene); scene.finished.connect(func(r: Dictionary) -> void: StoryBook.finish(get_tree(), r))
	scene.setup({"say": talk.say, "talk": talk, "ui": ui, "part": StoryBook.now, "memory": StorySave.get_, "vr": vr, "quest": CarSkin.quest or OS.has_feature("android")})
	for a in OS.get_cmdline_user_args(): if a.begins_with("--test="): var t: Node = load("res://tests/%s.gd" % a.get_slice("=", 1)).new(); t.set("main", self); add_child(t)
	scene.start()


func _unhandled_input(e: InputEvent) -> void: if e.is_action_pressed("menu"): get_viewport().set_input_as_handled(); pause()


func pause() -> void:
	if get_tree().paused or ui.open: return
	get_tree().paused = true; var i := await ui.ask(["Weiter", "Diese Szene neu beginnen", "Story verlassen"]); get_tree().paused = false
	if i == 1: StoryBook.again(get_tree())
	elif i == 2: StoryBook.leave(get_tree())
