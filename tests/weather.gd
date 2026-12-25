extends Node
## Wetterlagen: -- --novr --test=weather. Umschalten im laufenden Spiel, Reifenwahl im Menü, Halt, Rücklicht, Tunnel und Gischt
var main: Node3D
var _bad := 0

func _check(n: String, ok: bool) -> void: print("%s %s" % ["OK    " if ok else "FEHLER", n]); _bad += int(not ok)


## Wechsel des Rücklichts von aus nach an in einer Sekunde
func _blinks(c: Vehicle) -> int:
	var n := 0; var was := 1.0
	for i in 240: var now := Weather.lamp(c, i / 240.0); n += int(now > 0.5 and was <= 0.5); was = now
	return n


func _ready() -> void:
	main.set_process(false); var c: Car = main.car; c.set_process(false); var w: Weather = main.weather; var before: String = Prefs.get_("startreifen"); var had: String = Prefs.get_("wetter")
	for k: String in Weather.D:
		main.set_weather(k); var d: Dictionary = Weather.D[k]; _check("%s eingestellt, passender Reifen: %s" % [d.name, d.reifen if d.reifen else "Slick"], Weather.kind == k and is_equal_approx(Tyres.water, d.wasser) and Tyres.suited() == d.reifen)
		var best := ""; for t: String in Pit.D.sorten: if best == "" or Pit.D.sorten[t].halt * Tyres.wet(t) > Pit.D.sorten[best].halt * Tyres.wet(best): best = t
		_check("  meister Halt mit %s" % best, best == (d.reifen if d.reifen else "weich"))
		c.tyres.fit(d.reifen if d.reifen else "mittel", INF); c.place(main.track.start, 0.0, 60.0); w._tail(); var n := _blinks(c); _check("  Rücklicht blinkt %d mal je Sekunde" % n, n >= 3 and n <= 5 if d.reifen or k == "nebel" else n == 0)
		for i in 40: c.place(main.track.start + i, 0.0, 60.0); c._pose(1.0 / 60.0); w.advance(1.0 / 60.0, c.global_transform, true)
		_check("  Gischt %s" % ("da" if d.wasser > 0.0 else "keine"), (w._next > 0) == (d.wasser > 0.0))
	main.set_weather("trocken"); _check("Gischt ist nach dem Regen weg", w._next == 0 and w.veil < 0.05); _check("Regenreifen halten trocken nicht lange", Tyres.last("inter") < Tyres.last("weich") and Tyres.last("regen") <= Tyres.last("weich"))
	Prefs.put("startreifen", before); Prefs.put("wetter", had); print("WETTER ", "FEHLER" if _bad else "OK"); get_tree().quit(int(_bad > 0))
