class_name Vehicle extends Node3D
## Fahrmodell für jedes Auto auf der Strecke, eigenes wie Gegner: Tempo, Querlage, Gieren, Schleudern, Wände. Zahlen: data/physics.json

signal bump(strength: float)
signal broke(what: String, at: Vector3, dv: float) ## "funken", "vorn", "hinten", "aufhaengung", "rad", "aus", "feuer" oder "tod", Ort im Auto

static var P := Prefs.data("physics")
static var H := Prefs.data("damage")
static var harm := 1.0 ## Faktor auf jeden Schaden, im Spiel immer 1. Nur Tests ändern ihn
static var mild := -INF ## bis hier zählen Schäden im Rennen nur zum Teil, Meter ab der Startlinie
var track: Track
var throttle := 0.0
var brake := 0.0
var steer := 0.0
var vel := Vector2.ZERO
var yaw := 0.0 ## Blickrichtung in der xz-Ebene
var yaw_rate := 0.0
var s := 0.0
var x := 0.0
var ground := Track.ROAD
var loose := false ## Hinterreifen haben den Halt verloren, das Auto dreht sich
var hits := 0
var grip_k := 1.0 ## Seitenhalt
var hold_flat := 17.0 ## Seitenhalt in m/s², dazu hold_wing mal Tempo². Tuning ändert beides
var hold_wing := 0.0046
var stop_flat := 18.0 ## Bremskraft in m/s² ohne Abtrieb
var traction: float = Drivetrain.TRACTION ## Zug der Reifen beim Beschleunigen
var air: float = Drivetrain.DRAG ## Luftwiderstand des Autos
var drag_k := 1.0 ## Luftwiderstand, im Windschatten kleiner
var gone := 0.0 ## gefahrene Meter seit der Startlinie, für die Reihenfolge
var wing := [0.0, 0.0, 0.0] ## Schaden Frontflügel links, rechts, Heckflügel, 1 = ab
var bent := 0.0 ## verbogene Aufhängung 0 bis 1
var pull := 0.0 ## dadurch Zug zur Seite, plus ist rechts
var out := false ## Rennen vorbei
var burnt := false ## Feuerball an der Bande
var dead := false ## frontal mit Höchsttempo in die Bande
var lost := -1 ## abgerissenes Rad, Reihenfolge fl fr rl rr
var worn := 0.0 ## Summe früherer Treffer
var out_t := 0.0 ## Sekunden seit dem Ausfall
var tyres := Tyres.new()
var held := false ## steht fest auf dem Startplatz
var penalty := 0.0 ## Strafsekunden
var cap := INF ## Tempogrenze in m/s
var pilot := Callable() ## steuert statt Fahrer: Aufwärmrunde, Einparken
var drs: Drs ## Regeln für den Heckflügel, gemeinsam für alle Autos
var flap := 0.0 ## Klappe im Heckflügel, 0 zu, 1 offen
var flap_open := false ## gewünschte Stellung
var flap_ok := false ## war an der letzten Messlinie nah genug dran
var _kick := 0.0 ## Sekunden seit einem Treffer, solange kann er zum Dreher werden
var _shake := 0.0
var _spin := 0.0
var _up := Vector3.UP


func place(at_s: float, at_x := 0.0, v := 0.0) -> void:
	s = fposmod(at_s, track.length); x = at_x; yaw_rate = 0.0; yaw = track.heading(s); vel = Vector2.from_angle(yaw) * v; _up = Vector3.UP; loose = false; _kick = 0.0; throttle = 0.0; brake = 0.0; steer = 0.0; flap = 0.0; flap_open = false; flap_ok = false
	position = track.point(s, x)


## Querbeschleunigung, die das Auto in seinem Zustand hält. open: wie weit die Klappe offen steht
func hold(v: float, open := flap) -> float: return minf(hold_flat + hold_wing * v * v * (1.0 - Drs.D.weniger_abtrieb * open) * lerpf(1.0, H.abtrieb_vorn, (wing[0] + wing[1]) * 0.5) * lerpf(1.0, H.abtrieb_hinten, wing[2]), 47.0) * grip_k * tyres.grip() * lerpf(1.0, H.aufhaengung_halt, bent)


## Anteil des normalen Kurventempos, der mit Schaden noch geht
func pace(v: float) -> float: return sqrt(hold(v, 0.0) / (Track.grip(v) * Tyres.base())) # der Tempoplan rechnet die Nässe schon ein


func mend() -> void: wing = [0.0, 0.0, 0.0]; bent = 0.0; pull = 0.0; out = false; burnt = false; dead = false; lost = -1; worn = 0.0; out_t = 0.0; tyres.fill(Tyres.D.warm)


func max_yaw(v: float) -> float: return minf(maxf(v, 0.5) / 8.5, hold(v) / maxf(v, 5.0))


## Steuert `look` Meter voraus die Querlage `side` an
func steer_to(look: float, side: float, want: float) -> void:
	var v := vel.length(); var p := track.point(s + look, side); var to := Vector2(p.x - position.x, p.z - position.z)
	steer = clampf(2.0 * sin(angle_difference(yaw, to.angle())) * v / maxf(to.length(), 1.0) / max_yaw(v), -1.0, 1.0)
	throttle = clampf((want - v) * 0.6, 0.0, 1.0); brake = clampf((v - want) * 0.5, 0.0, 1.0)


## Lenkt, gibt Gas und bremst entlang der Ideallinie, um `off` Meter versetzt
func follow(off: float, want: float) -> void:
	var v := vel.length(); var ds := track.length / track.n; var i := int(s / ds) + int((5.0 + v * 0.16) / ds); var side: float = clampf(track.d.line[i % track.n] + off, -track.half + 1.35, track.half - 1.35) if off else track.d.line[i % track.n]
	var c := track.pos[i % track.n]; var to: Vector2 = Vector2(c.x, c.z) + track.right[i % track.n] * side - Vector2(position.x, position.z)
	steer = clampf(2.0 * sin(angle_difference(yaw, to.angle())) * v / maxf(to.length(), 1.0) / max_yaw(v), -1.0, 1.0)
	throttle = clampf((want - v) * 0.6, 0.0, 1.0); brake = clampf((v - want) * 0.5, 0.0, 1.0)


## Antrieb ohne Luftwiderstand, m/s². Vorwärts bei Gas, von Car und Rival überschrieben.
func drive(_dt: float, _vl: float, _mu: float) -> float: return 0.0


func step(dt: float) -> void:
	var f := Vector2.from_angle(yaw); var r := Vector2(-f.y, f.x); var vl := vel.dot(f); var vs := vel.dot(r); var v := absf(vl)
	if held: drive(dt, 0.0, 1.0); vel = Vector2.ZERO; yaw_rate = 0.0; return
	if pilot.is_valid():
		pilot.call(self, dt)
		if held: return
	if vel.length() > cap: throttle = 0.0; brake = maxf(brake, clampf((vel.length() - cap) * 0.25, 0.0, 0.8))
	if out: out_t += dt; throttle = 0.0; brake = 0.45; steer = pull
	ground = track.surface(s, x); _kick = maxf(0.0, _kick - dt)
	var mu: float = lerpf([1.0, 0.95, 0.5, 0.42, 0.92][ground], [1.0, 0.76, 0.34, 0.42, 0.84][ground], Tyres.water); var roll: float = minf([0.15, 0.4, 3.0, 9.0, 0.3][ground], 2.0 + vel.length() * 0.7) + (H.schleifen_rollen if out else H.aufhaengung_rollen * bent) # langsam kommt man aus dem Kies wieder heraus
	var a := drive(dt, vl, mu * tyres.grip()); tyres.step(dt, v, vl * yaw_rate, a * signf(vl), loose); var want := clampf(steer + pull * float(not out), -1.0, 1.0) * max_yaw(v) * mu * signf(vl) * (1.0 - 0.2 * brake)
	if not loose and _kick > 0.0 and absf(vs) > P.schraeglauf_grenze * v and vel.length() > 6.0: loose = true
	if loose: # Räder rutschen: Bremswirkung gegen die Bewegung, Drehung läuft aus, Gegenlenken hilft
		var total := vel.length(); var side := absf(vs) / maxf(total, 0.1)
		vel = vel.move_toward(Vector2.ZERO, (lerpf(2.0, P.rutsch_verzoegerung, side) * mu + roll + air * total * total) * dt)
		yaw_rate = move_toward(yaw_rate, 0.0, P.dreher_bremse * (1.0 + 12.0 / maxf(total, 3.0)) * dt) + steer * (P.gegenlenken if absf(vs) < 0.5 * absf(vl) else P.gegenlenken_quer) * dt; yaw += yaw_rate * dt
		if total < 2.5 or side < 0.2 and absf(yaw_rate) < 0.6: loose = false
	else:
		a -= air * drag_k * (1.0 - Drs.D.weniger_luft * flap) * vl * v + signf(vl) * minf(roll, v / dt); vl += a * dt
		var lat := hold(v) * mu * (1.0 - 0.25 * brake * float(vl > 5.0)) # Vollbremsung kostet etwas Seitenführung
		yaw_rate = move_toward(yaw_rate, want, P.reifen_giermoment * dt) if _kick > 0.0 else lerpf(yaw_rate, want, 1.0 - exp(-dt * 11.0)); # nach einem Stoß halten die Reifen nur begrenzt dagegen
		yaw += yaw_rate * dt
		vel = f * vl + r * move_toward(vs, 0.0, lat * 1.25 * dt)
	var p := Vector2(position.x, position.z) + vel * dt; var old_x := x; var old_s := s; var q := track.locate(p, int(s / track.length * track.n)); s = q.x; x = q.y; gone += wrapf(s - old_s, -track.length * 0.5, track.length * 0.5); position = Vector3(p.x, position.y, p.y)
	walls(old_x); position.y = track.height(s, x); _spin += vel.dot(Vector2.from_angle(yaw)) * dt / 0.36
	if drs: drs.step(self, old_s, dt)


## halbe Ausdehnung quer zur Strecke, ein quer stehendes Auto braucht mehr Platz
func reach() -> float: var a := yaw - track.heading(s); return absf(cos(a)) + absf(sin(a)) * 2.9


## Hält das Auto zwischen den Leitplanken. Gibt true zurück, wenn es verschoben wurde.
func walls(old_x: float) -> bool:
	var h := reach(); var lim := x
	if track.in_island(s):
		var a0: float = track.d.island[2] - h; var a1: float = track.d.island[3] + h
		if x > a0 and x < a1: lim = a0 if old_x <= (a0 + a1) * 0.5 else a1
	var lo := h - track.at(track.d.wall_l, s); var hi := track.at(track.d.wall_r, s) - h; lim = clampf(lim, lo, hi) if lo < hi else (lo + hi) * 0.5
	if absf(lim - x) < 0.0001: return false
	var r := track.right[int(s / track.length * track.n) % track.n]; var side := signf(x - lim); var into := vel.dot(r) * side; position += Vector3(r.x, 0, r.y) * (lim - x); x = lim
	if into > 0.0:
		var fast := vel.length(); var was := out
		vel -= r * side * into * (1.0 + P.wand_rueckprall); vel *= 1.0 - minf(0.5, into * 0.035); var along := Vector2(r.y, -r.x).angle(); var off := angle_difference(yaw, along)
		if absf(off) > PI * 0.5: off = angle_difference(yaw, along + PI)
		yaw += off * minf(0.12, into * 0.03); yaw_rate *= 0.7 # Leitplanke richtet das Auto aus
		if into > 0.6: struck(into * 1.25, true, Vector2(r.x, r.y) * side)
		if not was and harm >= 1.0 and fast * 3.6 >= H.bande.feuer_ab and into * 1.25 >= H.aus_ab: _blast(into * 1.25, fast, into / fast, Vector2(r.x, r.y) * side)
	return true


## Mit hohem Tempo in die Bande: Feuerball und Totalschaden, fast frontal mit Höchsttempo ist es das Ende. square: 1 = genau frontal
func _blast(dv: float, fast: float, square: float, toward: Vector2) -> void:
	burnt = true; dead = fast * 3.6 >= H.bande.tod_ab and square >= sin(deg_to_rad(H.bande.tod_winkel)); vel *= 0.45; bent = 1.0; worn += dv
	for k in 3: if wing[k] < 1.0: _snap(k, 1.0, Vector3([-0.6, 0.6, 0.0][k], 0.85 if k == 2 else 0.2, 2.4 if k == 2 else -2.7), dv)
	if not out: # in Runde 1 zählt der Aufprall sonst nur zum Teil
		var f := Vector2.from_angle(yaw); lost = int(toward.dot(Vector2(-f.y, f.x)) > 0.0); out = true; out_t = 0.0; broke.emit("rad", Vector3(0.8 if lost else -0.8, 0.36, -1.75), dv); broke.emit("aus", Vector3(0, 0.3, -2.6), dv)
	broke.emit("tod" if dead else "feuer", Vector3(0, 0.5, -0.6), dv)


## Treffer: dv = Tempoänderung in m/s
func struck(dv: float, _wall: bool, toward: Vector2) -> void:
	_hurt(dv, toward); hits += 1; _shake = clampf(dv * 0.1, _shake, 1.0); bump.emit(minf(1.0, dv * 0.1))


## Schaden aus einem Treffer, toward zeigt vom Auto zum Hindernis
func _hurt(dv: float, toward: Vector2) -> void:
	var f := Vector2.from_angle(yaw); var ahead := toward.normalized().dot(f); var right_ := toward.normalized().dot(Vector2(-f.y, f.x)); var side := int(right_ > 0.0)
	if absf(ahead) < 0.35 and vel.length() > 5.0 and vel.dot(f) > 0.0: ahead = 0.36 # seitlich an die Wand: vorn trifft es zuerst
	var at := Vector3(0.9 * clampf(right_ * 2.0, -1.0, 1.0), 0.3, -2.6 if ahead > 0.35 else 2.4 if ahead < -0.35 else 0.0)
	if dv > 1.2: broke.emit("funken", at, dv)
	if out or harm <= 0.0: return
	var hit: float = dv * harm * (H.start_faktor if gone < mild else 1.0) * (H.heck if ahead < -0.35 else 1.0); var sum: float = hit + worn * H.merken
	if hit < H.fluegel_ab: return # Streifen schadet nicht
	worn += hit - H.fluegel_ab * 0.5; var bad: float = clampf(remap(sum, H.fluegel_ab, H.aufhaengung_ab, 0.4, 1.0), 0.4, 1.0)
	if ahead > 0.35:
		for k in 2:
			if k == side or absf(right_) < 0.45: _snap(k, bad, Vector3(0.6 if k else -0.6, 0.2, -2.7), dv)
	elif ahead < -0.35: _snap(2, bad, Vector3(0.0, 0.85, 2.4), dv)
	if sum >= H.aufhaengung_ab:
		var was := bent; bent = clampf(maxf(bent, remap(sum, H.aufhaengung_ab, H.aus_ab, 0.45, 1.0)), 0.0, 1.0); pull = H.aufhaengung_zug * bent * (1.0 if side else -1.0)
		if was == 0.0: broke.emit("aufhaengung", at, dv)
	if sum >= H.aus_ab: lost = side + (2 if ahead < -0.35 else 0); out = true; out_t = 0.0; broke.emit("rad", Vector3(0.8 if side else -0.8, 0.36, 1.75 if ahead < -0.35 else -1.75), dv); broke.emit("aus", at, dv)


func _snap(k: int, bad: float, at: Vector3, dv: float) -> void:
	var was: float = wing[k]; wing[k] = minf(1.0, was + bad)
	if was < 0.6 and wing[k] >= 0.6 or was == 0.0: broke.emit("hinten" if k == 2 else "vorn", at, dv)


## Auto ohne eigene Physik verschieben (Auflösen von Überschneidungen)
func shove(d: Vector2) -> void:
	position += Vector3(d.x, 0, d.y); var r := track.right[int(s / track.length * track.n) % track.n]; x += d.dot(r); var ds := d.dot(Vector2(r.y, -r.x)); gone += ds; s = fposmod(s + ds, track.length)


## Aufrichten nach der Fahrbahn, Blick nach yaw
func level(delta: float, up: Vector3) -> void:
	var f := Vector2.from_angle(yaw); var fw := Vector3(f.x, 0, f.y); _up = _up.lerp(up, 1.0 - exp(-delta * 14.0)).normalized(); basis = Basis(fw.cross(_up).normalized(), _up, -fw).orthonormalized()
