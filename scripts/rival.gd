class_name Rival extends Vehicle
## Gegner mit demselben Fahrmodell wie das eigene Auto. Wählt laufend eine freie Spur neben der Ideallinie: so weicht er aus, überholt und verteidigt. Fahrer: data/drivers.json

const LANES: Array[float] = [-9.0, -6.0, -3.0, 0.0, 3.0, 6.0, 9.0]
const TICK := 1.0 / 15.0
static var A: Dictionary = Prefs.data("drivers").abstand ## Abstände zu dir
var who := {"name": "", "gerade": 1.0, "kurve": 1.0, "bremsen": 1.0, "linie": 0.0, "aggressiv": 0.5, "verteidigung": 0.5, "fehler": 0.0, "reaktion": 0.2}
var rng := RandomNumberGenerator.new()
var offset := 0.0 ## Versatz zur Ideallinie, dem das Auto gerade folgt
var aim := 0.0 ## gewählte Spur
var mistakes := 0
var colour := Color.GRAY ## Wagenfarbe für Karte und Tabellen
var _plans: Array[PackedFloat32Array] = [] ## Tempoplan je Spur
var _seen := {} ## wahrgenommenes Tempo der anderen, hinkt um die Reaktionszeit nach
var _wild := 0.0 ## wie unruhig du gerade fährst, m/s zur Seite, klingt in Sekunden ab
var _tight := false ## neben dir wird es eng
var _span := Vector2.ZERO ## Bereich neben der Ideallinie, in dem du zuletzt gefahren bist, schrumpft langsam
var _side := {} ## zuletzt gesehene Querlage der anderen, daraus ihr Zug zur Seite
var _limit := INF
var _clock := 0.0
var _held := 0.0 ## Restzeit einer Verteidigung
var _shut := false ## auf dieser Geraden schon die Spur gewechselt
var _slip_t := 0.0 ## Restzeit eines Fahrfehlers
var _armed := false
var _guard := 0.0
var _shoulder := 0.0 ## bei einem Hindernis darf es so weit über die weiße Linie gehen
var _wide := 0.0
var go := false ## vor dem Start stehen die Gegner
var _launch := 0.0 ## so lange gilt nach dem Losfahren noch der Antritt in der eigenen Startspur
var power := 1.0 ## Motorleistung gegenüber der Vorgabe, passend zu deinem Auto
var skin: CarSkin
var field: Field
var rescues := 0 ## Notlösungen, sollten 0 bleiben
var _dir := 1.0 ## beim Wenden vorwärts oder rückwärts
var _turn := -9.0 ## Restzeit des Zuges, unter -0.5: es wird nicht gewendet
var _stuck := 0.0
var beat := 0.0 ## Uhr für das Rücklicht
var _wheels: Array[Node3D] = []


func setup(t: Track, night: bool, detail: String, base: Color, accent: Color) -> void:
	track = t; if CarSkin.quest and night: _quest(base, accent); return
	var body: Node3D = load("res://assets/generated/%s.glb" % detail).instantiate(); add_child(body); skin = CarSkin.new(body, night, base, accent); CarSkin.arms(body, body.find_child("steer"))
	for w: String in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]: _wheels.append(body.find_child(w))
	for m in skin.mats: m.set_shader_parameter("plain", 1.0)
	_number(who.get("nummer", 0), accent)


## Quest: fertig zusammengefasste Netze in drei Stufen aus tools/build_quest.gd, Nummer im Material
func _quest(base: Color, accent: Color) -> void:
	var body: Node3D = load("res://assets/generated/rival_quest.scn").instantiate(); body.set_meta("gegner", true); add_child(body); skin = CarSkin.new(body, true, base, accent)
	for w: String in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]: _wheels.append(body.find_child(w))
	skin.named.paint.set_shader_parameter("plain", 1.0); skin.named.paint.set_shader_parameter("number", float(who.get("nummer", 0)))


## Startnummer auf Nase und Finne, überdeckt die 07 der gemeinsamen Lackierung
func _number(n: int, accent: Color) -> void:
	var m := StandardMaterial3D.new(); m.albedo_color = accent.linear_to_srgb(); m.roughness = 0.35; var dark := accent.get_luminance() > 0.3
	for b: Basis in [Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -PI * 0.5 - 0.17), Basis(Vector3.UP, PI * 0.5), Basis(Vector3.UP, -PI * 0.5)]:
		var nose := absf(b.z.y) > 0.5; var p := Node3D.new(); p.basis = b; p.position = (Vector3(0, 0.525, -1.95) if nose else Vector3(0, 0.86, 1.73)) + b.z * 0.009; add_child(p)
		var q := MeshInstance3D.new(); var h := QuadMesh.new(); h.size = Vector2(0.21 if nose else 0.29, 0.19); q.mesh = h; q.material_override = m; q.layers = World.CARS | 1; p.add_child(q)
		var l := Label3D.new(); l.text = str(n); l.font_size = 128; l.outline_size = 0; l.pixel_size = 0.0013; l.modulate = Color(0.02, 0.02, 0.03) if dark else Color.WHITE; l.shaded = true; l.position.z = 0.002; p.add_child(l)


## Fahrer zuweisen, Auto auf den Stand deines Autos bringen und Tempopläne rechnen. strength: Schwierigkeit, zählt für Kurven und Bremsen, nie für den Antritt
func drive_as(driver: Dictionary, strength: float, seed_: int) -> void:
	who = driver; colour = Color(who.farbe[0], who.farbe[1], who.farbe[2]).linear_to_srgb() if who.has("farbe") else colour; rng.seed = hash([who.name, seed_]); offset = who.linie; aim = offset; _plans.clear(); var stop := Tuning.equip(self)
	for o in LANES: _plans.append(track.plan(o, strength * who.kurve, who.bremsen * strength * stop))


## Querlage der eigenen Linie
func lane(at_s: float) -> float: return track.lane(at_s, offset, _shoulder)


## geplantes Tempo auf einer Spur
func planned(at_s: float, off: float) -> float:
	var i := int(fposmod(at_s, track.length) / track.length * track.n + 1) % track.n
	if _plans.is_empty(): return track.speed[i]
	var q := clampf((off - LANES[0]) / 3.0, 0.0, LANES.size() - 1.001); var k := int(q); return lerpf(_plans[k][i], _plans[k + 1][i], q - k)


func place(at_s: float, at_x := 0.0, v := 0.0) -> void: super(at_s, at_x, v); _dir = 1.0; _turn = -9.0; _stuck = 0.0; aim = who.linie; offset = aim; _seen.clear(); _side.clear(); _limit = INF; _wild = 0.0; _tight = false; _slip_t = 0.0; _held = 0.0; _shoulder = 0.0; show_pose(1.0)


func mend() -> void: super(); skin.wounds(self, _wheels)


func step(dt: float) -> void:
	if not pilot.is_valid() and not held: _think(dt)
	super(dt)


func _think(dt: float) -> void:
	if out: return
	if not go: _launch = 12.0; throttle = 0.0; brake = 1.0; steer = 0.0; return
	var v := vel.length(); var off := angle_difference(track.heading(s), yaw); _stuck = 0.0 if v > 4.0 else _stuck + dt
	if loose: # kleinen Wackler gegenlenken und abfangen, sonst Bremse und stehen bleiben
		var slip := angle_difference(yaw, vel.angle()); var small := absf(slip) < 0.7
		throttle = 0.0; brake = 0.0 if small else 1.0; steer = clampf((slip * 4.0 if small else 0.0) - yaw_rate * 1.5, -1.0, 1.0); return
	if _stuck > 15.0: rescues += 1; place(s, lane(s)); return
	if absf(off) > 0.9 or _turn > 0.0 and absf(off) > 0.35: _recover(dt, off, v); return
	if v < 12.0 and absf(x - lane(s)) > 1.5 and _busy(): throttle = 0.0; brake = 1.0; return
	_dir = 1.0; _turn = -9.0; _clock -= dt; _slip_t -= dt; _held -= dt; _launch -= dt
	if _clock <= 0.0: _clock += TICK; _look()
	if absf(x - lane(s)) > 1.8: offset = clampf(x - track.at(track.d.line, s), -11.0, 11.0) # aus der Bahn geraten: sanft zurück statt quer
	offset = move_toward(offset, aim, dt * clampf(v * 0.12, 0.8, 5.0) * (1.5 if _tight else 1.0)) # seitlich höchstens 5 m/s, neben dir schneller ausweichen
	var want := planned(s, offset)
	if _slip_t > 1.4: want *= 1.10 # zu spät gebremst
	elif _slip_t > 0.0: want *= 0.92
	want += Drs.more(want, flap)
	want *= pace(want) # Schaden und kalte Reifen
	follow(offset, minf(want, _limit))
	if drs and not _tight: drs.use(self)


## Umschauen, Spur wählen, Tempo begrenzen
func _look() -> void:
	var v := vel.length(); var me := x - track.at(track.d.line, s); var free := planned(s + v * 0.5, who.linie); var pushed := false; var others: Array = []; _limit = INF; var block := false; _tight = false
	if planned(s + v * 2.0, who.linie) < v + 3.0 or v < 1.0 and _launch < 8.0: _launch = 0.0 # erste Bremszone in Sicht: ab hier zählt die Ideallinie
	for c in field.cars if field else []:
		if c == self: continue
		var gap := wrapf(c.s - s, -track.length * 0.5, track.length * 0.5)
		if gap < -45.0 or gap > 230.0: _seen.erase(c); _side.erase(c); continue
		var you: bool = c is Car; var real: float = c.vel.dot(Vector2.from_angle(track.heading(c.s))); var cv: float = real if you or _launch > 0.0 else lerpf(_seen.get(c, real), real, 1.0 - exp(-TICK / who.reaktion)); _seen[c] = cv
		var turned: bool = c.loose or absf(angle_difference(c.yaw, track.heading(c.s))) > 0.5
		block = block or gap > -15.0 and (turned or cv < 12.0)
		var d: float = c.x - track.at(track.d.line, c.s); var pull_ := (d - float(_side.get(c, d))) / TICK; var drift := clampf(pull_ * 0.8, -4.0, 4.0); _side[c] = d
		if you: _wild = clampf(maxf(absf(pull_) - 0.5, _wild - TICK * 0.6), 0.0, 4.0); _span = Vector2(minf(_span.x + TICK * A.vergessen, d), maxf(_span.y - TICK * A.vergessen, d)) if _side.has(c) and _seen.has(c) else Vector2(d, d)
		var extra := clampf(track.half - 1.35 + _shoulder + absf(c.x) - c.reach() - 1.85 + 0.4 * who.aggressiv, -0.3, 0.9) # Vorsicht vor Stehenden, aber nie mehr als die Straße hergibt
		others.append([gap, cv, d, c.reach() + (extra if turned or cv < 12.0 else 0.0), turned, d + drift, A.seite + A.seite_unruhig * _wild if you and cv >= 4.0 else 0.0]) # stehst du, gilt die Vorsicht vor Stehenden, sonst kommt keiner vorbei
		if gap < -5.0 and gap > -4.0 - v * 0.6 and absf(c.x - x) < 5.0: pushed = true
	_shoulder = 1.4 if block and track.half < 7.0 else move_toward(_shoulder, 0.0, TICK * 1.5); _err(v, pushed); _defend(v, others)
	var best := aim; var least := INF; var room: float = 0.75 - 0.4 * who.aggressiv
	for k in 13:
		var o: float = clampf(-9.0 + 1.5 * k, -9.0, 9.0) if k < 12 else who.linie
		var cost: float = absf(o - who.linie) * 0.05 + absf(o - aim) * 0.10 + maxf(0.0, free - planned(s + v * 0.5, o)) * 0.10 + maxf(0.0, free - planned(s + v * 1.4, o)) * 0.05
		if _held > 0.0: cost += absf(o - _guard) * 0.4
		if _slip_t > 0.6: cost += absf(o - _wide) * 0.5
		for q: Array in others: cost += _clash(o, me, v, free, q, room)
		if cost < least: least = cost; best = o
	if _launch > 0.0 and not others.any(func(q: Array) -> bool: return q[0] > 0.0 and q[0] < 70.0 and (q[4] or q[1] < v - 3.0)): best = clampf(me, -9.0, 9.0) # beim Start in der eigenen Spur durchziehen, solange vorn keiner hängt
	aim = best; var dense := others.any(func(q: Array) -> bool: return q[6] > 0.0 and q[0] > 0.0 and q[0] < A.pulk)
	for q: Array in others:
		_brake_for(q, me, v, room)
		if dense and q[6] == 0.0 and q[0] > 0.0 and q[0] < A.pulk and minf(absf(me - q[2]), _apart(s + q[0], offset, q)) < 1.2 + q[3]: _hold(q[0], maxf(q[1], 0.0), v) # im Pulk hinter dir keinen in dich hineinschieben


## Seitlicher Abstand zweier Spuren an einer Stelle, auch wenn der andere weiter zur Seite zieht
func _apart(at_s: float, o: float, q: Array) -> float:
	var lo := minf(q[2], q[5]); var hi := maxf(q[2], q[5])
	if q[6] > 0.0 and q[0] > A.neben: lo = minf(lo, _span.x); hi = maxf(hi, _span.y) # hinter dir: überall dort kannst du gleich wieder sein
	var a := track.lane(at_s, o, _shoulder); return maxf(maxf(track.lane(at_s, lo, _shoulder) - a, a - track.lane(at_s, hi, _shoulder)), 0.0)


## Kosten einer Spur gegenüber einem anderen Auto
func _clash(o: float, me: float, v: float, free: float, q: Array, room: float) -> float:
	var gap: float = q[0]; var cv: float = q[1]; var need: float = 1.0 + q[3] + room + q[6]; var near := INF
	if gap > -7.5 and gap < 7.5: # nebeneinander: Platz lassen, auch vorn in der Kurve, und nicht durch den anderen hindurch
		if q[6] > 0.0: # bei dir zählt der Platz jetzt mehr als der am Ende der Kurve
			var sum := 0.0; for w: Vector2 in [Vector2(0.0, 1.8), Vector2(0.4, 1.2), Vector2(1.0, 0.5), Vector2(1.7, 0.25)]: var a := _apart(s + v * w.x, o, q); sum += w.y * (3.5 + (need - a) * 3.0) if a < need else 0.0
			return sum + (20.0 if (o - q[2]) * (me - q[2]) < 0.0 else 0.0)
		for t: float in [0.0, 0.5, 1.1, 1.8]: near = minf(near, _apart(s + v * t, o, q))
		return (12.0 + (need - near) * 4.0 if near < need else 0.0) + (20.0 if (o - q[2]) * (me - q[2]) < 0.0 else 0.0)
	if gap < 0.0: # schneller Verfolger: nicht vor die Nase ziehen
		if q[6] > 0.0: return 9.0 if -gap < 8.0 + cv * A.einscheren and absf(o - q[2]) < need and absf(me - q[2]) > absf(o - q[2]) + 0.2 else 0.0
		var soon := (-gap - 7.5) / maxf(cv - v, 0.1)
		return 5.0 if soon < 1.2 and absf(o - q[2]) < need and absf(me - q[2]) > need - 0.4 else 0.0
	var pull := maxf(maxf(v, minf(free, v + 6.0)) - cv, 0.0); var tc := (gap - 7.0) / maxf(pull, 0.1)
	if tc > 5.0 and not (cv < 15.0 and gap < 200.0): return 0.0
	o = move_toward(offset, o, clampf(v * 0.12, 0.8, 5.0) * 0.9 * maxf((gap - 6.5) / maxf(v - cv, 0.1) - 0.1, 0.0)) # so weit kommt man bis dahin wirklich
	var at := s + v * minf(tc, 3.0); near = minf(_apart(at, o, q), _apart(s + gap, o, q))
	if near >= need: return 0.0
	return (clampf(pull * 0.22, 0.0, 6.0) * (0.6 + 0.6 * who.aggressiv) + (8.0 if q[4] or cv < 15.0 else 0.0)) * (1.2 - minf(tc, 5.0) / 5.0) * (0.5 + 0.5 * minf((need - near) / 1.2, 1.0))


## Bremsen, wenn ein Auto voraus nicht rechtzeitig umfahren ist
func _brake_for(q: Array, me: float, v: float, room: float) -> void:
	var gap: float = q[0] - 6.6; var need: float = 0.75 + q[3] + room * 0.5; var cv: float = maxf(q[1], 0.0)
	if q[6] > 0.0: _keep(q, me, v); return
	if q[0] < 0.0: return
	if q[0] < 7.0: # Nase schon neben dem Heck: nur bei zu wenig Platz nachgeben
		if absf(me - q[2]) < need and absf(aim - q[2]) < need + 0.3: _limit = minf(_limit, cv - 2.0)
		return
	var apart := minf(_apart(s + q[0], offset, q), absf(me - q[2])); var goal := _apart(s + q[0], aim, q)
	if apart >= need and goal >= need: return
	var rate := clampf(v * 0.12, 0.8, 5.0); var tc := gap / maxf(v - cv, 0.1); var clear := (need - apart) / (rate * 0.8) + 0.25 if goal >= need else INF
	if clear < tc: return
	var left: float = gap - 2.0 - v * 0.08 + who.aggressiv # unter dem Mindestabstand langsamer werden als der Vordermann
	_limit = minf(_limit, sqrt(cv * cv + 2.0 * (10.0 + 3.0 * who.bremsen) * stop_flat / 18.0 * Tyres.base() * left) if left > 0.0 else maxf(cv + left * 1.2, 0.0))


## Abstand zu dir: so schnell, dass es auch reicht, wenn du sofort voll bremst. Vorbei geht es nur mit freier Spur und begrenztem Tempoüberschuss.
func _keep(q: Array, me: float, v: float) -> void:
	var gap: float = q[0]; var cv: float = maxf(q[1], 0.0); var need: float = 1.0 + q[3] + 0.25 + q[6] * 0.7; var now := absf(me - q[2]); var ahead := s + maxf(gap, 0.0)
	var soon := minf(_apart(ahead, offset, q), _apart(s + v * 0.6, offset, q)); var goal := _apart(ahead, aim, q); var free := minf(now, soon)
	if gap < -A.neben or gap < -2.0 and now >= 2.0: return
	if gap < A.neben: # daneben: Platz lassen, auch am Ende der Kurve, sonst zurückfallen
		if gap > -1.5: soon = minf(soon, minf(_apart(s + v * 1.2, offset, q), _apart(s + v * 1.8, offset, q)) + 0.3)
		_tight = now < need
		if minf(now, soon) < need: _limit = minf(_limit, cv - A.nachgeben * (1.6 if now < need - 0.3 else 1.0))
		elif free < need + A.luft: _limit = minf(_limit, maxf(cv + A.ueberschuss - A.ueberschuss_unruhig * _wild, 5.0))
		return
	if free >= need and goal >= need: # freie Spur
		if free < need + A.luft: _limit = minf(_limit, sqrt(pow(maxf(cv + A.ueberschuss - A.ueberschuss_unruhig * _wild, 5.0), 2.0) + 16.0 * maxf(gap - 14.0, 0.0)))
		return
	_hold(gap, cv, v)


## Höchstens so schnell, dass es hinter einem Auto reicht, das sofort voll bremst
func _hold(gap: float, cv: float, v: float) -> void:
	var mine: float = (stop_flat - 0.5 + 0.0038 * v * v) * minf(tyres.grip(), 1.0); var yours := (stop_flat + 0.004 * cv * cv) * Tyres.base(); var room: float = gap - 5.9 - A.reserve + cv * cv / (2.0 * yours); var t: float = A.reaktion
	_limit = minf(_limit, mine * (sqrt(t * t + 2.0 * room / mine) - t) if room > 0.0 else 0.0)


## Fahrfehler: vor einer Bremszone verschätzt, unter Druck öfter
func _err(v: float, pushed: bool) -> void:
	var zone := v > 45.0 and planned(s + v * 1.2, who.linie) < v - 12.0
	if zone and not _armed and _slip_t <= 0.0 and rng.randf() < who.fehler / track.d.corners.size() * (2.5 if pushed else 1.0):
		mistakes += 1; _slip_t = 2.6; var a := track.heading(s + v * 1.6); var b := track.heading(s + v * 1.6 + 60.0); _wide = -signf(angle_difference(a, b)) * 5.0
	_armed = zone


## Auf der Geraden einmal die Innenseite zumachen, aber nur mit genug Abstand
func _defend(v: float, others: Array) -> void:
	if planned(s, who.linie) < 50.0: _shut = false
	if _shut or v < 55.0: return
	for q: Array in others:
		if q[0] < -11.0 and q[0] > -32.0 and q[1] > v + 0.7:
			for m: float in [80.0, 140.0, 200.0, 260.0]:
				if planned(s + m, who.linie) < v - 15.0:
					_shut = true
					if rng.randf() < who.verteidigung: var turn := signf(angle_difference(track.heading(s + m), track.heading(s + m + 80.0))); _held = 3.0; _guard = turn * 3.0 - track.at(track.d.line, s + m * 0.6)
					return


## Quer oder verkehrt herum: auf eine Lücke warten, dann in Zügen wenden
func _recover(dt: float, off: float, v: float) -> void:
	if v < 1.0 and _busy(): throttle = 0.0; brake = 1.0; return
	_turn -= dt
	if _turn <= 0.0 or _turn < 2.6 and v < 0.3: # Zug zu Ende oder an der Planke: Richtung wechseln
		_dir = -_dir if _turn > -0.5 else (1.0 if x * sin(off) < 0.0 else -1.0); _turn = 3.5
	if vel.dot(Vector2.from_angle(yaw)) * _dir < -0.5: throttle = 0.0; brake = 1.0
	else: throttle = clampf((7.0 - v) * 0.6, 0.0, 1.0); brake = 0.0
	steer = -signf(off) * _dir


## Kommt von hinten gleich jemand vorbei?
func _busy() -> bool:
	if not field or _stuck > 8.0: return false
	for c in field.cars:
		if c == self: continue
		var gap := fposmod(s - c.s, track.length); var fast := c.vel.dot(Vector2.from_angle(track.heading(c.s)))
		if fast > 8.0 and gap < fast * 2.5 + 8.0 or gap > track.length - 8.0: return true
	return false


func drive(dt: float, vl: float, mu: float) -> float:
	var v := absf(vl); var a := throttle * minf(traction * mu, Drivetrain.POWER * power * who.gerade / maxf(v, 1.0)) * _dir
	return a - signf(vl) * minf(brake * (stop_flat + 0.004 * v * v) * mu, v / dt)


func show_pose(delta: float) -> void:
	var a := track.point(s + 1.8, x) - track.point(s - 1.8, x); var b := track.point(s, x + 1.0) - track.point(s, x - 1.0); level(delta, b.cross(a).normalized())
	for i in 4: _wheels[i].basis = Basis(Vector3.UP, -steer * 0.2 if i < 2 else 0.0) * Basis(Vector3.RIGHT, -_spin)
	skin.flap(flap); skin.lamp(Weather.lamp(self, beat)); skin.update(track, s, x, vel.length())
