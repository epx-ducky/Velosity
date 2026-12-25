extends Node
## Freies Fahren auf einer anderen Strecke: wählen, laden, losfahren. Bleibt beim Laden erhalten: [--quest --brille] --test=free
var main: Node3D
static var step := 0
static var to := ""

func _wait(t: float) -> void: await get_tree().create_timer(t).timeout

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; await _wait(0.5); var m: Menu = main.menu
	if step == 0:
		step = 1; Prefs.put("vr_hilfe", true); main._to_menu(); m.home(); m.tracks(true)
		for c: TrackCard in m._list.get_child(0).get_children():
			if not c.disabled and c.info.id != main.track.info.id: to = c.info.id; print("OK     gewählt: ", to); c.pressed.emit(); return
		print("FEHLER keine zweite Strecke"); get_tree().quit(1); return
	m.arrive(); await _wait(1.5); var good: bool = main.track.info.id == to and main.mode == "frei" and not m.visible and not get_tree().paused and main.field.cars.size() == 1
	print("%s nach dem Laden fährt man allein auf %s" % ["OK    " if good else "FEHLER", main.track.info.id]); print("FREI ", "OK" if good else "FEHLER"); get_tree().quit(int(not good))
