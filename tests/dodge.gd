extends Node
## Ausweichen vor dem eigenen Auto: -- --novr --day --test=dodge. Sieben Gegner kommen auf ein stehendes, quer stehendes, langsames, plötzlich bremsendes und spurwechselndes Auto zu.
var main: Node3D
var ok := true


func _ready() -> void:
	main.set_process(false); main.car.set_process(false); var t: Track = main.track; var slow := _corner(t)
	var straight := _straight(t)
	_run("steht auf der Ideallinie", straight, 0.0, 0.0, 0); _run("steht quer nach einer Kurve", slow, 0.0, PI * 0.5, 0)
	_run("steht mitten in der Kurve", fposmod(slow - 45.0, t.length), 0.0, 0.0, 0)
	_run("fährt halbes Tempo", straight, 0.5, 0.0, 1); _run("bremst plötzlich", straight, 1.0, 0.0, 2); _run("wechselt langsam die Spur", straight, 0.75, 0.0, 3)
	print("AUSWEICHEN ", "OK" if ok else "FEHLER"); await get_tree().process_frame; get_tree().quit(0 if ok else 1)


## Mitte der längsten schnellen Stelle
func _straight(t: Track) -> float:
	var best := 0; var len_ := 0; var run := 0
	for i in t.n * 2:
		run = run + 1 if t.speed[i % t.n] > 72.0 else 0
		if run > len_ and run < t.n: len_ = run; best = i - run / 2
	return best % t.n * t.length / t.n


## 45 m hinter dem Scheitel der schnellsten uneinsehbaren Kurve
func _corner(t: Track) -> float:
	var best := 0; var v := 0.0
	for i in t.n: if t.speed[i] < t.speed[posmod(i - 8, t.n)] and t.speed[i] < t.speed[(i + 8) % t.n] and t.speed[i] < 60.0 and t.speed[i] > v: v = t.speed[i]; best = i
	return fposmod(best * t.length / t.n + 45.0, t.length)


func _run(what: String, at: float, pace: float, turn: float, mode: int) -> void:
	var t: Track = main.track; var car: Car = main.car; var f: Field = main.field; var own := 0; var hard := 0.0; var among := 0; var passed := 0; var least := INF; var notes := ""
	var seeds := 5
	for k in seeds:
		f.log_.clear(); f._touching.clear(); car.hand = true; var from := at if mode == 0 else at - 250.0
		for c in f.cars: c.mend() # jede Anfahrt mit heilen Autos und warmen Reifen
		car.place(from, t.lane(from, 0.0), t.speed[int(fposmod(from, t.length) / t.length * t.n)] * pace); car.yaw += turn; car.gone = 0.0
		for i in main.rivals.size():
			var r: Rival = main.rivals[(i + k) % main.rivals.size()]; var s: float = from - 220.0 - 26.0 * i; r.drive_as(r.who, 0.95, k); r.place(s, t.lane(s, 0.0), t.speed[int(fposmod(s, t.length) / t.length * t.n)] * 0.93); r.gone = -220.0 - 26.0 * i; r.go = true
		var seen := 0
		for n in 60 * 30:
			var v := car.vel.length(); var time := n / 60.0; var want := t.speed[int(car.s / t.length * t.n)] * pace
			if mode == 0: car.throttle = 0.0; car.brake = 1.0; car.steer = 0.0
			else: car.follow(sin(time * 0.9) * 3.5 if mode == 3 else 0.0, 0.0 if mode == 2 and time > 3.0 and time < 5.5 else want)
			f.advance(1.0 / 60.0)
			if f.log_.size() > seen: # wer war beim Stoß vorn?
				for q: Array in f.log_.slice(seen): if car in [q[0], q[1]]: var r: Rival = q[1] if q[0] == car else q[0]; print("  Stoß bei %.1f s: %s %.1f m %s, %.1f m/s gegen deine %.1f, Bremse %.1f gegen %.1f" % [time, r.who.name, absf(r.gone - car.gone), "vor dir" if r.gone > car.gone else "hinter dir", r.vel.length(), car.vel.length(), r.brake, car.brake])
				seen = f.log_.size()
			for r: Rival in main.rivals: least = minf(least, r.position.distance_to(car.position))
			if car.hits > 100000: break
		for q: Array in f.log_:
			if car in [q[0], q[1]]: own += 1; hard = maxf(hard, q[2]); notes += " %s %.1f m/s," % [(q[1] if q[0] == car else q[0]).who.name, q[2]]
			else: among += 1
		for r: Rival in main.rivals: passed += int(r.gone > car.gone)
		if k == 0 and passed < 6: print("  dein Auto %d m, x %.1f, frei %.1f bis %.1f, " % [car.s, car.x, -t.at(t.d.wall_l, car.s), t.at(t.d.wall_r, car.s)], main.rivals.map(func(r: Rival) -> String: return "%.0f m x %.1f Ziel %.1f v %.0f%s" % [r.gone - car.gone, r.x, r.lane(r.s), r.vel.length(), " raus" if r.out else ""]))
	var good := own == 0 if mode in [0, 1] else own <= 2 and hard < 2.5; good = good and passed >= seeds * (4 if mode == 3 else 6); # wer 7 m breit pendelt, wird absichtlich nicht um jeden Preis überholt
	ok = ok and good
	print("AUSWEICHEN %-28s %d Anfahrten: Kontakte mit dir %d%s, untereinander %d, vorbei %d von %d, engster Abstand %.1f m  %s" % [what, seeds * 7, own, " (" + notes.strip_edges().trim_suffix(",") + ")" if own else "", among, passed, seeds * 7, least, "gut" if good else "FEHLER"])
