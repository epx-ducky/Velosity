extends Node
## Heckflügel (DRS): Tempo mit und ohne, Regeln, Schließen, Kurven mit offener Klappe: --headless -- --novr --day --test=drs [--strecke=x]
var main: Node3D
var _bad := 0


func _check(n: String, ok: bool) -> void: print("%s %s" % ["OK    " if ok else "FEHLER", n]); _bad += int(not ok)


## Mit Vollgas vom Anfang bis zum Ende eines Bereichs, Autopilot fährt an. Gibt Endtempo und Zeit zurück
func _run(z: Array, use: bool) -> Vector2:
	var car: Car = main.car; var d: Drs = main.drs; var t: Track = main.track; car.mend(); car.drs = d if use else null; var from := fposmod(z[1] - 500.0, t.length); car.autopilot = true
	var i := int(from / t.length * t.n); car.place(from, t.at(t.d.line, from), t.speed[i] * 0.8); var time := 0.0; var top := 0.0
	while fposmod(car.s - z[1], t.length) >= z[2] and time < 60.0: car._drive(); car.step(1.0 / 120.0); time += 1.0 / 120.0
	time = 0.0
	while fposmod(car.s - z[1], t.length) < z[2] - 5.0 and time < 60.0: car._drive(); car.throttle = 1.0; car.brake = 0.0; car.flap_open = use and d.why(car) == ""; car.step(1.0 / 120.0); time += 1.0 / 120.0; top = maxf(top, car.vel.length())
	car.drs = d; return Vector2(top * 3.6, time)


## Fährt an einer Stelle mit Vollgas geradeaus
func _at(s: float, gone := 0.0) -> void: var car: Car = main.car; var t: Track = main.track; car.place(s, t.at(t.d.line, s), 65.0); car.throttle = 1.0; car.gone = gone


func _ready() -> void:
	main.set_process(false); main.car.set_process(false); var car: Car = main.car; var d: Drs = main.drs; var t: Track = main.track; var field: Field = car.field; car.field = null; var L := t.length
	_check("%d Bereiche auf %s" % [d.zones.size(), t.info.name], d.zones.size() > 0 and Prefs.get_("drs_regel") == "immer"); d.begin("immer"); var best := 0.0
	for z: Array in d.zones:
		var a := _run(z, false); var b := _run(z, true); _check("Bereich ab %d m, %d m lang: %.0f statt %.0f km/h, %.2f s schneller, %d Wandkontakte" % [fposmod(z[1] - t.start, L), z[2], b.x, a.x, a.y - b.y, car.hits], b.x > a.x - 0.5 and b.x - a.x < 18.0 and b.y <= a.y and car.hits == 0); best = maxf(best, b.x - a.x)
	_check("auf der längsten Geraden %.0f km/h schneller" % best, best > 8.0); car.autopilot = false; var long: Array = d.zones.reduce(func(a: Array, b: Array) -> Array: return b if b[2] > a[2] else a); var mid: float = long[1] + 150.0
	# Vorgabe: auf jeder Geraden ab Runde 1 und ohne Vordermann, in keiner Kurve
	var open := 0
	for z: Array in d.zones: _at(z[1] + z[2] * 0.5); car.flap_ok = false; open += int(d.why(car) == "")
	_check("frei auf %d von %d Geraden, Runde 1, ohne Vordermann" % [open, d.zones.size()], open == d.zones.size())
	var wrong := 0; var slow := 0
	for i in t.n: if t.speed[i] < 40.0: _at(i * L / t.n); slow += 1; wrong += int(d.why(car) == "" and t.speed[(i + 20) % t.n] > t.speed[i] and t.speed[posmod(i - 20, t.n)] > t.speed[i]) # langsamste Stelle einer Kurve
	_check("in Kurven gesperrt: %d von %d Stellen offen" % [wrong, slow], wrong == 0 and slow > 0); _at(mid); car.vel = car.vel.normalized() * 15.0; _check("langsam: " + d.why(car), "km/h" in d.why(car))
	# Regeln im Rennen
	d.begin("abstand"); _at(mid, L * 0.5); _check("Runde 1: " + d.why(car), "Runde 2" in d.why(car)); car.gone = L * 1.5; _check("ohne Abstand: " + d.why(car), "1 Sekunde" in d.why(car)); car.flap_ok = true; _check("mit Abstand frei", d.why(car) == "")
	Tyres.water = 0.45; _check("Regen: " + d.why(car), "Nässe" in d.why(car)); Tyres.water = 0.0; Weather.murk = true; _check("Nebel: " + d.why(car), "Nebel" in d.why(car)); Weather.murk = false
	car.wing[2] = 0.5; _check("Schaden: " + d.why(car), "beschädigt" in d.why(car)); car.wing[2] = 0.0; car.cap = 22.0; _check("Begrenzer: " + d.why(car), d.why(car) != ""); car.cap = INF
	_at(long[0] + 30.0, L * 1.5); _check("vor dem Bereich: " + d.why(car), d.why(car) == Drs.SOON)
	# Messlinie: Gegner fährt 0,8 oder 1,3 s vorher durch
	for gap: float in [0.8, 1.3]:
		var r: Rival = main.rivals[0]; d.begin("abstand"); r.gone = L * 1.5; r.s = long[0] + 1.0; d.step(r, long[0] - 1.0, 0.01); d.clock += gap; _at(long[0] + 1.0, L * 1.5); d.step(car, long[0] - 1.0, 0.01); _check("%.1f s Rückstand: %s" % [gap, "erlaubt" if car.flap_ok else "gesperrt"], car.flap_ok == (gap < 1.0) and not r.flap_ok)
	# Auf und zu
	for how: String in ["Bremse", "Gas weg", "Knopf"]:
		_at(mid, L * 1.5); car.flap_ok = true; main._flap(); var up := 0.0; while car.flap < 1.0 and up < 1.0: car.step(1.0 / 120.0); up += 1.0 / 120.0
		if how == "Bremse": car.brake = 1.0
		elif how == "Gas weg": car.throttle = 0.0
		else: main._flap()
		var down := 0.0; while car.flap > 0.0 and down < 1.0: car.step(1.0 / 120.0); down += 1.0 / 120.0
		_check("%s: auf in %.2f s, zu in %.2f s" % [how, up, down], up < 0.25 and down < 0.15 and not car.flap_open)
	_at(mid, L * 1.5); car.flap_ok = true; main._flap(); for i in 30: car.step(1.0 / 120.0)
	_check("offen weniger Halt: %.0f statt %.0f m/s²" % [car.hold(70.0), car.hold(70.0, 0.0)], car.hold(70.0) < car.hold(70.0, 0.0) * 0.9); car.place(long[1] + long[2] - 3.0, 0.0, 70.0); car.throttle = 1.0; car.flap_ok = true; car.gone = L * 1.5; car.flap_open = true; for i in 30: car.step(1.0 / 120.0)
	_check("am Ende des Bereichs geht er zu", not car.flap_open and car.flap == 0.0)
	car.field = field; print("HECKFLÜGEL ", "FEHLER" if _bad else "OK"); await get_tree().process_frame; get_tree().quit(_bad)
