extends Node
## Reifentemperatur über drei Runden ab kalt: -- --novr --solo --test=tyres
var main: Node3D

func _ready() -> void:
	main.set_process(false); var c: Car = main.car; c.set_process(false); c.autopilot = true; var ok := true
	for q: Array in [[25.0, 0.82], [60.0, 0.82], [75.0, 0.91], [90.0, 1.0], [110.0, 1.0], [121.0, 0.96], [160.0, 0.92]]: ok = ok and absf(Tyres.hold(q[0]) - q[1]) < 0.001
	print("Halt nach Temperatur ", "OK" if ok else "FEHLER"); c.tyres.fill(Tyres.D.kalt); var laps: Array = []; c.lap_done.connect(func(t: float, _b: bool) -> void: laps.append(t)); var lo := 999.0; var hi := 0.0; var t := 0.0; var warm := 0.0
	while laps.size() < 3 and t < 400.0:
		c._drive(); c.step(1.0 / 120.0); t += 1.0 / 120.0
		if warm == 0.0 and c.tyres.grip() > 0.995: warm = t
		if laps.size() > 0: lo = minf(lo, c.tyres.heat.min()); hi = maxf(hi, c.tyres.heat.max())
		if fmod(t, 20.0) < 1.0 / 120.0: print("%3d s  %s  Halt %.2f" % [t, c.tyres.heat.map(func(h: float) -> int: return roundi(h)), c.tyres.grip()])
	ok = ok and laps.size() == 3 and laps[0] > laps[1] + 1.0 and (warm > 25.0 or Tyres.water > 0.0) and warm < 100.0 and lo > 85.0 and hi < 118.0 and c.hits == 0
	print("Runden %s, warm nach %.0f s, ab Runde 2 %.0f bis %.0f Grad, Kontakte %d" % [laps.map(Car.clock), warm, lo, hi, c.hits]); print("REIFEN ", "OK" if ok else "FEHLER"); get_tree().quit(int(not ok))
