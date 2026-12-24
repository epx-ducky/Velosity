class_name Vehicle extends Node3D
## Fahrmodell für jedes Auto auf der Strecke, eigenes wie Gegner: Tempo, Querlage, Gieren, Schleudern, Wände. Zahlen: data/physics.json

signal bump(strength: float)

static var P := Prefs.data("physics")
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
var drag_k := 1.0 ## Luftwiderstand, im Windschatten kleiner
var gone := 0.0 ## gefahrene Meter seit der Startlinie, für die Reihenfolge
var _kick := 0.0 ## Sekunden seit einem Treffer, solange kann er zum Dreher werden
var _shake := 0.0
var _spin := 0.0
var _up := Vector3.UP


func place(at_s: float, at_x := 0.0, v := 0.0) -> void:
	s = fposmod(at_s, track.length); x = at_x; yaw_rate = 0.0; yaw = track.heading(s); vel = Vector2.from_angle(yaw) * v; _up = Vector3.UP; loose = false; _kick = 0.0; throttle = 0.0; brake = 0.0; steer = 0.0
	position = track.point(s, x)


func max_yaw(v: float) -> float: return minf(maxf(v, 0.5) / 8.5, Track.grip(v) * grip_k / maxf(v, 5.0))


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
	ground = track.surface(s, x); _kick = maxf(0.0, _kick - dt)
	var mu: float = [1.0, 0.95, 0.5, 0.42, 0.92][ground]; var roll: float = minf([0.15, 0.4, 3.0, 9.0, 0.3][ground], 2.0 + vel.length() * 0.7) # langsam kommt man aus dem Kies wieder heraus
	var a := drive(dt, vl, mu); var want := steer * max_yaw(v) * mu * signf(vl) * (1.0 - 0.2 * brake)
	if not loose and _kick > 0.0 and absf(vs) > P.schraeglauf_grenze * v and vel.length() > 6.0: loose = true
	if loose: # Räder rutschen: Bremswirkung gegen die Bewegung, Drehung läuft aus, Gegenlenken hilft
		var total := vel.length(); var side := absf(vs) / maxf(total, 0.1)
		vel = vel.move_toward(Vector2.ZERO, (lerpf(2.0, P.rutsch_verzoegerung, side) * mu + roll + Drivetrain.DRAG * total * total) * dt)
		yaw_rate = move_toward(yaw_rate, 0.0, P.dreher_bremse * (1.0 + 12.0 / maxf(total, 3.0)) * dt) + steer * (P.gegenlenken if absf(vs) < 0.5 * absf(vl) else P.gegenlenken_quer) * dt; yaw += yaw_rate * dt
		if total < 2.5 or side < 0.2 and absf(yaw_rate) < 0.6: loose = false
	else:
		a -= Drivetrain.DRAG * drag_k * vl * v + signf(vl) * minf(roll, v / dt); vl += a * dt
		var lat := Track.grip(v) * grip_k * mu * (1.0 - 0.25 * brake * float(vl > 5.0)) # Vollbremsung kostet etwas Seitenführung
		yaw_rate = move_toward(yaw_rate, want, P.reifen_giermoment * dt) if _kick > 0.0 else lerpf(yaw_rate, want, 1.0 - exp(-dt * 11.0)); # nach einem Stoß halten die Reifen nur begrenzt dagegen
		yaw += yaw_rate * dt
		vel = f * vl + r * move_toward(vs, 0.0, lat * 1.25 * dt)
	var p := Vector2(position.x, position.z) + vel * dt; var old_x := x; var old_s := s; var q := track.locate(p, int(s / track.length * track.n)); s = q.x; x = q.y; gone += wrapf(s - old_s, -track.length * 0.5, track.length * 0.5); position = Vector3(p.x, position.y, p.y)
	walls(old_x); position.y = track.height(s, x); _spin += vel.dot(Vector2.from_angle(yaw)) * dt / 0.36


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
		vel -= r * side * into * (1.0 + P.wand_rueckprall); vel *= 1.0 - minf(0.5, into * 0.035); var along := Vector2(r.y, -r.x).angle(); var off := angle_difference(yaw, along)
		if absf(off) > PI * 0.5: off = angle_difference(yaw, along + PI)
		yaw += off * minf(0.12, into * 0.03); yaw_rate *= 0.7 # Leitplanke richtet das Auto aus
		if into > 0.6: struck(into * 1.25, true)
	return true


## Treffer: dv = Tempoänderung in m/s
func struck(dv: float, _wall: bool) -> void: hits += 1; _shake = clampf(dv * 0.1, _shake, 1.0); bump.emit(minf(1.0, dv * 0.1))


## Auto ohne eigene Physik verschieben (Auflösen von Überschneidungen)
func shove(d: Vector2) -> void:
	position += Vector3(d.x, 0, d.y); var r := track.right[int(s / track.length * track.n) % track.n]; x += d.dot(r); var ds := d.dot(Vector2(r.y, -r.x)); gone += ds; s = fposmod(s + ds, track.length)


## Aufrichten nach der Fahrbahn, Blick nach yaw
func level(delta: float, up: Vector3) -> void:
	var f := Vector2.from_angle(yaw); var fw := Vector3(f.x, 0, f.y); _up = _up.lerp(up, 1.0 - exp(-delta * 14.0)).normalized(); basis = Basis(fw.cross(_up).normalized(), _up, -fw).orthonormalized()
