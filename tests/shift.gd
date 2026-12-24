extends Node
## Rundenzeit nach Schaltweise, gleiche Linie: --headless -- --novr --solo --test=shift
var main: Node3D


func _laps(how: String) -> Array:
	var car: Car = main.car; var g := car.gears; car.autopilot = true; car.hand = how != "automatik"; g.auto = false; car.place(main.track.start - 10.5, -3.1); car.lap_on = false; var laps := []; var ups := 0; var wait := 0.0
	var rng := RandomNumberGenerator.new(); rng.seed = 3; var aim := 10;
	var f := func(t: float, _b: bool) -> void: laps.append(t)
	car.lap_done.connect(f)
	while laps.size() < 2:
		car._process(1.0 / 120.0); wait -= 1.0 / 120.0; var v := car.vel.length(); var lit := g.dots()
		if not car.hand or g.cut > 0.0 or wait > 0.0: continue
		if g.gear < 8 and car.throttle > 0.2 and (lit >= aim or how == "zu spät" and g.bounces >= 3):
			g.shift(true, v); ups += 1; g.bounces = 0; aim = {"sauber": rng.randi_range(9, 10), "geübt": rng.randi_range(8, 11), "zu früh": 3, "zu spät": 99}[how]; wait = 0.12
		elif g.gear > 1 and g.can_drop(v) and (car.throttle < 0.2 or Drivetrain.revs(v, g.gear) < (5200.0 if how == "zu früh" else 6200.0)): g.shift(false, v); wait = 0.08
	car.lap_done.disconnect(f); print("SCHALTEN %-10s Runden %s, hochgeschaltet %d-mal je Runde, Kontakte %d" % [how, laps.map(Car.clock), ups / 2, car.hits]); return laps


func _ready() -> void:
	main.set_process(false); main.car.set_process(false); var t := {}
	for how: String in ["sauber", "geübt", "automatik", "zu früh", "zu spät"]: var l := _laps(how); t[how] = l[1]
	var d: float = t.automatik - t.sauber; var ok: bool = d >= 0.8 and d <= 1.5 and t["zu früh"] >= t.automatik and t["zu spät"] >= t.automatik and t["geübt"] < t.automatik
	print("SCHALTEN Automatik +%.2f s, geübt +%.2f s, zu früh +%.2f s, zu spät +%.2f s gegen sauber  %s" % [d, t["geübt"] - t.sauber, t["zu früh"] - t.sauber, t["zu spät"] - t.sauber, "OK" if ok else "FEHLER"]); await get_tree().process_frame; get_tree().quit(0 if ok else 1)
