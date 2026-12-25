extends Node
## Fahrleistungen und Runden einer Fahrzeugklasse: --headless -- --novr --solo --autopilot --strecke=nordwald --wagen=gt3 --stufe=0 --test=klasse
var main: Node3D


func _ready() -> void:
	main.set_process(false); var car: Car = main.car; car.set_process(false); if car.care: car.care.set_process(false)
	var t: Track = main.track; var best := 0; var len_ := 0.0; var i := 0 # Leistungen auf gedachter Geraden: nur Antrieb, Luft und Bremse
	var v := 0.0; var time := 0.0; var a100 := 0.0; var a200 := 0.0; var dt := 1.0 / 120.0; car.place(t.start); car.gears.gear = 1; car.throttle = 1.0; car.tyres.fill(98.0)
	while time < 60.0:
		if car.gears.dots() >= 10 and car.gears.gear < Drivetrain.TOP: car.gears.shift(true, v)
		v += (car.gears.step(dt, v, 1.0, car.traction) - car.air * v * v - 0.15) * dt; time += dt
		if a100 == 0.0 and v > 27.78: a100 = time
		if a200 == 0.0 and v > 55.56: a200 = time
	var top := v * 3.6; v = 55.56; var way := 0.0
	while v > 0.1: v -= (car.stop_flat + Wagen.bremse_v * v * v + car.air * v * v) * dt; way += v * dt
	print("KLASSE %s Teile %s: 0-100 %.1f s, 0-200 %.1f s, Spitze %.0f km/h, Bremsweg 200-0 %.0f m, Querhalt 100 km/h %.2f g, 200 km/h %.2f g" % [Wagen.id, Wagen.teile.values().count(true), a100, a200, top, way, car.hold(27.78) / 9.81, car.hold(55.56) / 9.81])
	car.throttle = 0.0; car.autopilot = true; var laps := []; car.lap_done.connect(func(q: float, _b: bool) -> void: laps.append(q)); car.place(t.start - 10.5, -3.1); time = 0.0; var off := 0; var peak := 0.0; var hot := 0.0; var heat := [INF, 0.0]
	while laps.size() < 2 and time < 500.0 and not car.out:
		car._process(1.0 / 72.0); time += 1.0 / 72.0; peak = maxf(peak, car.vel.length()); off += int(car.ground > Track.KERB); if car.care: car.care._process(1.0 / 72.0); hot = maxf(hot, car.care.heiss)
		if laps.size() == 1: heat[0] = minf(heat[0], car.tyres.heat.min()); heat[1] = maxf(heat[1], car.tyres.heat.max())
	print("RUNDEN %s: %s, höchstens %.0f km/h, %d Bilder neben der Strecke, %d Berührungen, Reifen %.0f..%.0f°, Bremsen höchstens %.2f, Wasser %.0f" % [t.info.id, ", ".join(laps.map(Car.clock)), peak * 3.6, off, car.hits, heat[0], heat[1], hot, car.care.wasser if car.care else 0.0])
	get_tree().quit(0 if laps.size() == 2 and car.hits == 0 else 1)
