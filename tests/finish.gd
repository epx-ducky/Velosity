extends Node
## Ganzes Rennen aus dem Menü bis zum Ergebnis, der Autopilot fährt (weicht niemandem aus, daher ohne Schaden): --fixed-fps 60 -- --novr --autopilot --test=finish
var main: Node3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; Prefs.put("runden", 3.0); Prefs.put("schaden", "aus"); Prefs.put("aufwaermrunde", false); main.menu.race(); main.begin("rennen"); main.menu.close(); var t := 0.0
	while not main.menu.visible and t < 420.0: await get_tree().process_frame; t += 1.0 / 60.0
	var f: Dictionary = main._finish; var gone: float = main.car.gone / main.track.length; var ok: bool = main.menu.visible and f.has(main.car) and gone >= 3.0 and gone < 3.02 and main.car.best_lap > 60.0
	print("%s, %.1f s, %d im Ziel, beste Runde %s" % [main.menu._page.get_meta("titel"), f.get(main.car, 0.0), f.size(), Car.clock(main.car.best_lap)]); print("ZIEL ", "OK" if ok else "FEHLER"); get_tree().quit(int(not ok))
