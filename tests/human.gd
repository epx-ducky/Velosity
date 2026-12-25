extends Node
## Volle Rennen mit einem unberechenbaren Fahrer an der Tastatur gegen 7 Gegner: -- --novr --day --test=human [--seed=1] [--rennen=5] [--runden=5] [--strecke=..] [--zeilen]
## Jede Berührung mit dem eigenen Auto bekommt Lage und Schuld nach festen Regeln, siehe _blame(). Gerade Startwerte starten hinten wie im Spiel, ungerade mitten im Feld.
const DT := 1.0 / 60.0
var main: Node3D
var car: Car
var t: Track
var rng := RandomNumberGenerator.new()
var _past := {} ## Auto -> die letzten 90 Bilder [s, x, Tempo, Bremse, schleudert]
var _reset_t := 99.0
var _spun := 99.0 ## Sekunden seit dem Beginn des letzten Drehers
# Fahrer
var _skill := 0.85
var _st := 0.0
var _think := 0.0
var _lane := 0.0 ## Zielspur neben der Ideallinie
var _lane_t := 0.0
var _early := 0.0 ## bremst so viele Sekunden zu früh, negativ zu spät
var _zone := false
var _revs: float = Drivetrain.LIMIT / 9600.0 ## Drehzahlen dieser Klasse gegenüber der Formel 1
var _shift_at := 9200.0 * _revs
var _event := 30.0
var _off_t := 0.0
var _slow_t := 0.0
var _wait := 0.0
var _gas := false
var _brk := false


func _ready() -> void:
	main.set_process(false); car = main.car; t = main.track; car.set_process(false); car.broke.connect(func(w: String, _a: Vector3, dv: float) -> void: if w == "aus" and "--zeilen" in OS.get_cmdline_user_args(): print("  AUS bei %d m, x %.1f, %.1f m/s, Tempo %d, Verlauf %s" % [car.s, car.x, dv, car.vel.length(), range(80, 0, -10).map(func(m: int) -> String: return "%.0f/%.0f/%.1f" % [_past[car][m][1], _past[car][m][2], _past[car][m][5]] if _past[car].size() > 80 else "")]))
	var first := 1; var races := 1; var laps := 5; var lines := "--zeilen" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="): first = int(a.get_slice("=", 1))
		if a.begins_with("--rennen="): races = int(a.get_slice("=", 1))
		if a.begins_with("--runden="): laps = int(a.get_slice("=", 1))
	for q in races: _race(first + q, laps, lines)
	await get_tree().process_frame; get_tree().quit(0)


## wie im Spiel: bricht ein Schritt mit Fehler ab, fehlt alles danach
func _start(row: Array[Vehicle], laps: int, seed_: int) -> void: main.pit.begin(row, car, laps, seed_); car.next_tyre = "mittel"; main.form.begin(row, car, false)


func _pit(dt: float) -> void: main.pit.advance(dt)


func _race(seed_: int, laps: int, lines: bool) -> void:
	seed(seed_); rng.seed = seed_ * 7919; var f: Field = main.field; main.mode = "rennen"; main._field(true); main._grid(); f.log_.clear(); f._touching.clear(); _past.clear(); _reset_t = 99.0; _spun = 99.0
	for r: Rival in main.rivals: r.drive_as(r.who, 0.95, seed_); r.mistakes = 0; r.rescues = 0
	var row: Array[Vehicle] = []; row.assign(main.rivals); row.insert(7 if seed_ % 2 == 0 else rng.randi_range(1, 4), car)
	for i in row.size(): main._slot(row[i], i)
	_start(row, laps, seed_); car.autopilot = false; car.hand = true; car.gears.auto = false; _skill = rng.randf_range(0.70, 1.0); _st = 0.0; _lane_t = 0.0; _event = rng.randf_range(20.0, 60.0); _off_t = 0.0; _slow_t = 0.0; _wait = rng.randf_range(0.25, 0.9)
	var time := 0.0; var racing := 0.0; var list: Array = []; var log_n := 0; var last := f.order(); var passes := 0; var on_me := 0; var out_t := 0.0; var outs := 0
	while time < laps * 170.0 and car.gone < t.length * laps :
		var phase: String = main.form.phase; main.form.advance(DT)
		if main.form.phase in ["", "los"]: _pit(DT); racing += DT
		for r: Rival in main.rivals: if car.vel.length() > 1.0 and main.form.phase == "": r.go = true
		if phase == "ampel": racing = 0.0
		for c in f.cars:
			if not _past.has(c): _past[c] = []
			var h: Array = _past[c]; h.push_front([c.s, c.x, c.vel.length(), c.brake, c.loose, c.steer]); if h.size() > 90: h.pop_back()
		_drive(racing); f.advance(DT); time += DT; _reset_t += DT; _spun += DT; if car.loose and (_past[car][0][4] == false): _spun = 0.0
		if car.out: out_t += DT
		if out_t > 4.0: out_t = 0.0; outs += 1; car.mend(); car.reset(); _reset_t = 0.0 # im Spiel wäre das Rennen vorbei, hier geht es mit heilem Auto weiter
		for r: Rival in main.rivals:
			if r.out and r.out_t > Vehicle.H.bergen_nach and r in f.cars: f.cars.erase(r); last.erase(r); r.position.y -= 500.0
		while log_n < f.log_.size():
			var q: Array = f.log_[log_n]; log_n += 1; if car not in [q[0], q[1]]: continue
			var o: Rival = q[1] if q[0] == car else q[0]; var b := _blame(o, racing); var same: Array = list.filter(func(e: Array) -> bool: return e[0] == o and time - e[5] < 2.0) # Nachstöße gehören zum selben Vorfall
			if same: same[-1][3] = maxf(same[-1][3], q[2]); same[-1][5] = time
			else: list.append([o, b[0], b[1], q[2], racing, time, car.vel.length(), o.vel.length(), b[2], false])
		for e: Array in list: if car.loose and _spun < 0.5 and time - e[5] < 0.8: e[9] = true
		var now := f.order()
		for i in now.size() - 1:
			for k in range(i + 1, now.size()):
				if last.find(now[i]) > last.find(now[k]) and now[i].gone - now[k].gone > 4.0 and now[k].vel.length() > 20.0: passes += 1; on_me += int(now[k] == car); last.erase(now[i]); last.insert(last.find(now[k]), now[i])
	for c in main.rivals: if c not in f.cars: f.cars.append(c)
	var theirs := list.filter(func(e: Array) -> bool: return e[2] == "Gegner"); var worst := 0.0; for e: Array in theirs: worst = maxf(worst, e[3])
	if lines: for e: Array in list: print("  KONTAKT %d %5.1f s %-11s Schuld %-6s %.1f m/s, ich %d m/s, %s %d m/s, %s%s" % [seed_, e[4], e[1], e[2], e[3], e[6], e[0].who.name, e[7], e[8], ", Dreher" if e[9] else ""])
	for e: Array in list: print("K;%d;%s;%s;%.2f;%s;%d" % [seed_, e[1], e[2], e[3], e[8], int(e[9])])
	print("MENSCH %d Runden %.2f Tempo %.2f, Kontakte %d, Gegner schuld %d (stärkster %.1f), Überholungen %d (an mir vorbei %d), Fehler der Gegner %d, Notlösungen %d%s" % [seed_, car.gone / t.length, _skill, list.size(), theirs.size(), worst, passes, on_me, main.rivals.reduce(func(a: int, r: Rival) -> int: return a + r.mistakes, 0), main.rivals.reduce(func(a: int, r: Rival) -> int: return a + r.rescues, 0), ", ausgefallen %d mal" % outs if outs else ""])


## [Lage, Schuld, Art]. Fest: 1. frisch zurückgesetzt oder seit unter 1 s im Dreher: ich, nach einem Stoß zählt der Stoß. 2. Autos hintereinander und der hintere ist schneller: der hintere, außer der vordere zog in der letzten Sekunde vor ihn und ließ weniger als 0.5 s Luft. 3. sonst seitlich: war einer vor bis zu 1.5 s noch ganz dahinter, muss er beim Vorbeifahren Platz lassen, außer er war vor einer halben Sekunde schon daneben und der andere zog seitdem mehr als 0.6 m und stärker als er herüber. Sonst: wer stärker zur Seite zog.
func _blame(o: Rival, racing: float) -> Array:
	var a: Array = _past[car]; var b: Array = _past[o]; var gap := wrapf(o.s - car.s, -t.length * 0.5, t.length * 0.5); var i := int(car.s / t.length * t.n); var bend := absf(angle_difference(t.heading(car.s), t.heading(car.s + 25.0))) > 0.12
	var where := "Start" if racing < 12.0 else "nach Dreher" if _spun < 12.0 or _reset_t < 8.0 or a[0][2] < 12.0 and t.speed[i % t.n] > 25.0 else "Bremszone" if a[0][3] > 0.3 or b[0][3] > 0.3 else "Kurve" if bend else "Gerade"
	if _reset_t < 1.0 or _spun < 1.0: return [where, "ich", "Dreher"]
	if o.loose and b[mini(30, b.size() - 1)][4]: return [where, "Gegner", "Gegner schleudert"]
	var k := mini(60, mini(a.size(), b.size()) - 1); var n := 0
	var front: Array = b if gap > 0.0 else a; var rear: Array = a if gap > 0.0 else b
	if absf(gap) > 3.4 and rear[0][2] > front[0][2]:
		var cut := false
		for m in range(1, k):
			var air := absf(wrapf(front[m][0] - rear[m][0], -t.length * 0.5, t.length * 0.5)) - 5.6 # Zeitpunkt, an dem der vordere in die Spur kam
			if absf(front[m][1] - rear[m][1]) > 2.0: cut = air < 0.5 * maxf(rear[m][2], 1.0) and absf(front[0][1] - front[m][1]) > absf(rear[0][1] - rear[m][1]); break
		return [where, "ich" if (gap > 0.0) != cut else "Gegner", "vor die Nase gezogen" if cut else "aufgefahren"]
	n = mini(30, mini(a.size(), b.size()) - 1); var to := signf(o.x - car.x); var mine: float = (a[0][1] - a[n][1]) * to; var his: float = -(b[0][1] - b[n][1]) * to; var old := mini(a.size(), b.size()) - 1; var behind := wrapf(b[old][0] - a[old][0], -t.length * 0.5, t.length * 0.5)
	if behind < -5.6: return [where, "ich" if mine > 0.6 and mine > his and wrapf(b[n][0] - a[n][0], -t.length * 0.5, t.length * 0.5) > -5.6 else "Gegner", "beim Überholen"]
	if behind > 5.6: return [where, "Gegner" if his > 0.6 and his > mine and wrapf(b[n][0] - a[n][0], -t.length * 0.5, t.length * 0.5) < 5.6 else "ich", "beim Überholen"]
	return [where, "ich" if mine > his else "Gegner", "seitlich"]


## Tasten: Lenken nur links, rechts oder gar nicht, Gas und Bremse an oder aus, Weg der Tasten wie in main.gd
func _drive(racing: float) -> void:
	var v := car.vel.length(); var ds := t.length / t.n; _think -= DT; _lane_t -= DT; _event -= DT; _off_t -= DT; _slow_t -= DT; var off := angle_difference(t.heading(car.s), car.yaw)
	if _think <= 0.0:
		_think = rng.randf_range(0.07, 0.17)
		var plan0: float = t.speed[int((car.s + v * 0.5) / ds) % t.n]
		if _lane_t <= 0.0: _lane_t = rng.randf_range(0.8, 3.5); _lane = (rng.randf_range(-6.0, 6.0) if plan0 > 55.0 else rng.randf_range(-3.0, 3.0)) if rng.randf() < 0.6 else 0.0
		var plan: float = t.speed[int((car.s + v * 0.05) / ds + 1) % t.n]; var next: float = t.speed[int((car.s + v * (1.0 + _early)) / ds + 1) % t.n]; var zone: bool = v > 35.0 and t.speed[int((car.s + v * 1.4) / ds) % t.n] < v - 8.0
		if zone and not _zone: # neue Bremszone: zu früh oder zu spät, oft mit Spurwechsel
			_early = rng.randf_range(-1.0, 0.55); if rng.randf() < 0.45: _lane = rng.randf_range(-4.5, 4.5); _lane_t = 1.5
		_zone = zone; if not zone and plan > 40.0: _early = 0.0; _shift_at = rng.randf_range(8300.0, 9650.0) * _revs
		var want := minf(plan, next if _early > -1.0 and zone else INF) * _skill; want *= car.pace(maxf(want, 5.0))
		if _off_t > 0.0 or car.ground > Track.KERB and car.ground != Track.TARMAC: want = minf(want, maxf(14.0, plan * 0.45))
		if _slow_t > 0.0: want = minf(want, 0.6 * plan) # verschaltet, kommt schlecht heraus
		for o in main.field.cars: # sieht Autos vor sich, reagiert aber spät und nicht immer
			var gap := wrapf(o.s - car.s, -t.length * 0.5, t.length * 0.5) - 5.6; var near: float = v - o.vel.length()
			if o == car or gap < -5.6 or gap > 60.0 or absf(o.x - car.x) > 2.3: continue
			if gap < near * near / 28.0 + near * 0.35 + 1.5 and rng.randf() < 0.8: want = minf(want, o.vel.length() - 3.0)
			elif gap < 25.0 and near > -1.0 and rng.randf() < 0.3: _lane += 3.2 * (1.0 if o.x < car.x else -1.0); _lane = clampf(_lane, -7.0, 7.0); _lane_t = 1.5
		_gas = v < want; _brk = v > want + 2.5 and not (_early < -0.7 and zone and rng.randf() < 0.3)
		var look := 8.0 + v * 0.40; var side := clampf(t.at(t.d.line, car.s + look) + _lane, -t.half + 1.0, t.half - 1.0)
		if _off_t > 0.0: side = signf(_lane + 0.01) * (t.half + 3.0)
		var p := t.point(car.s + look, side); var to := Vector2(p.x - car.position.x, p.z - car.position.z); var need := 2.0 * sin(angle_difference(car.yaw + car.yaw_rate * 0.22, to.angle())) * v / maxf(to.length(), 1.0) / car.max_yaw(v)
		if car.loose: need = signf(angle_difference(car.yaw, car.vel.angle())) # Gegenlenken, meist zu grob
		_st = signf(need - car.steer) if absf(need - car.steer) > 0.16 else signf(need) if absf(need) > 0.3 else 0.0
	if _event <= 0.0 and racing > 15.0 and v > 20.0:
		_event = rng.randf_range(35.0, 90.0); var k := rng.randf()
		if k < 0.3: car.loose = true; car.yaw_rate = rng.randf_range(1.8, 3.2) * (1.0 if rng.randf() < 0.5 else -1.0) # Heck verloren
		elif k < 0.6: _off_t = rng.randf_range(1.5, 3.0) # ins Kiesbett
		else: _slow_t = rng.randf_range(1.5, 4.0)
	if absf(off) > 1.0 and not car.loose or v < 2.0 and racing > 4.0: _wait += DT # steht quer: erst schauen, dann R
	elif racing > 4.0: _wait = 0.0
	if racing > 4.0 and _wait > 2.5 and not car.out: _wait = 0.0; car.reset(); _reset_t = 0.0
	if racing < 0.01 or racing < 4.0 and racing < _wait: _gas = false; _brk = false
	if absf(off) > 1.0: _gas = false; _brk = true
	car.throttle = move_toward(car.throttle, float(_gas and not _brk), DT * 6.0); car.brake = move_toward(car.brake, float(_brk), DT * 7.0); car.steer = move_toward(car.steer, _st, DT * (3.2 if absf(_st) > absf(car.steer) else 5.0))
	var g := car.gears; var f := v * signf(car.vel.dot(Vector2.from_angle(car.yaw)) + 0.01)
	if g.gear < 1: g.shift(true, f)
	elif g.rpm > _shift_at and g.gear < Drivetrain.GEARS.size(): g.shift(true, f)
	elif g.gear > 1 and Drivetrain.revs(v, g.gear - 1) < 7600.0 * _revs: g.shift(false, f)
