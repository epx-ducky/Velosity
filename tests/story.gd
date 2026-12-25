extends Node
## Spielt Kapitel 1 von einem Teil bis zum Ende durch, ohne Bild: --headless --fixed-fps 60 res://scenes/story.tscn -- --novr --teil=k1_limo --test=story [--bis=k1_rolf] [--schnell]
var main: Node3D
var _t := 0.0
var _was := ""
var _since := 0.0
var _args := OS.get_cmdline_user_args()
var _end := ""


func _ready() -> void:
	if not main is Story: print("FERTIG"); get_tree().quit(); set_process(false); return
	process_priority = -5; main.autopilot = true; main.talk.fast = "--schnell" in _args; for a in _args: if a.begins_with("--bis="): _end = a.get_slice("=", 1)
	main.talk.said.clear()


func _process(delta: float) -> void:
	_t += delta; _since += delta; var id: String = StoryBook.now.get("id", "")
	if id != _was:
		print("TEIL %s nach %.0f s, vorher %.0f s, gesagt: %s" % [id, _t, _since, " ".join(main.talk.said)]); main.talk.said.clear();
		if _was != "" and _was == _end or StoryBook.now.get("art") != "kart":
			print("FERTIG"); set_process(false)
			if not "--test=kette" in _args: get_tree().quit()
			return
		_was = id; _since = 0.0
	if id == "k1_bremsen" and main.me.cap == INF: main.me.limit = sqrt(2.0 * 8.0 * maxf(84.0 - main.here(), 0.0)) if main.here() > 54.0 else INF
	if fmod(_since, 20.0) < delta: print("   %5.0f s  bei %6.1f m  %4.1f m/s  Platz %d  '%s' '%s' schwarz %.1f" % [_since, main.here(), main.me.vel.length(), main.rank(), main.ui._goal, main.ui._hud, main.ui.darkness])
	if _since > 1800.0: print("FEHLER hängt in ", id); get_tree().quit(1)
