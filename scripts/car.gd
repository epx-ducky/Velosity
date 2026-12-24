class_name Car extends Node3D
## Formel-Auto mit eigenem, gutmütigem Fahrmodell.

signal lap_done(time: float, best: bool)
signal bump(strength: float)

const POWER := 912.0 ## W/kg
const GEARS: Array[float] = [21.0, 32.0, 43.0, 54.0, 64.0, 74.0, 84.0, 95.0]
const HALF_WIDTH := 1.0

var track: Track
var autopilot := false
var throttle := 0.0
var brake := 0.0
var steer := 0.0
var vel := Vector2.ZERO
var yaw := 0.0 ## Blickrichtung in der xz-Ebene
var yaw_rate := 0.0
var s := 0.0
var x := 0.0
var ground := Track.ROAD
var gear := 1
var lap_time := 0.0
var last_lap := 0.0
var best_lap := 0.0
var lap_on := false
var hits := 0
var jolt := 0.0 ## senkrechte Erschütterung in Metern

var _half_way := false
var _up := Vector3.UP
var _spin := 0.0
var _shake := 0.0
var skin: CarSkin
var model := "car" ## Quest nimmt car_quest
var night := false
var _body: Node3D
var _steer: Node3D
var _steer_rest: Basis
var _wheels: Array[Node3D] = []
var _engine := AudioStreamPlayer.new()
var _wind := AudioStreamPlayer.new()
var _screen := Label3D.new()


func _ready() -> void:
	_body = load("res://assets/generated/%s.glb" % model).instantiate(); add_child(_body)
	skin = CarSkin.new(_body, night, Color(0.006, 0.030, 0.16), Color(0.80, 0.045, 0.012))
	_steer = _body.find_child("steer"); _steer_rest = _steer.basis
	for w: String in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]: _wheels.append(_body.find_child(w))
	_screen.pixel_size = 0.00016; _screen.font_size = 96; _screen.outline_size = 0; _screen.position = Vector3(0, 0.016, 0.0178)
	_screen.modulate = Color(0.75, 1.0, 0.85); _screen.line_spacing = -18; _steer.add_child(_screen)
	for p: Array in [[_engine, "engine"], [_wind, "wind"]]:
		var st: AudioStreamWAV = load("res://assets/generated/%s.wav" % p[1]).duplicate()
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD; st.loop_end = int(st.get_length() * st.mix_rate)
		p[0].stream = st; add_child(p[0]); p[0].play()


func place(at_s: float, at_x: float) -> void:
	s = fposmod(at_s, track.length); x = at_x; vel = Vector2.ZERO; yaw_rate = 0.0; yaw = track.heading(s); _up = Vector3.UP
	var p := track.point(s, x); position = p; _pose(1.0)


## Helm des Fahrers, in der Cockpitsicht ausgeblendet
func show_helmet(on: bool) -> void: _body.find_child("helmet").visible = on


## Berührung mit einem anderen Auto: seitlich wegdrücken, von hinten abbremsen.
func touch(o: Rival) -> void:
	var ds := fposmod(o.s - s + track.length * 0.5, track.length) - track.length * 0.5; var dx := o.x - x
	if absf(ds) > 5.3 or absf(dx) > 1.95: return
	var f := Vector2.from_angle(yaw); var r := Vector2(-f.y, f.x)
	if absf(dx) > 1.3: # nebeneinander
		var push := (1.95 - absf(dx)) * -signf(dx); position += Vector3(r.x, 0, r.y) * push; vel += r * push * 4.0
	elif ds > 0.0 and vel.dot(f) > o.speed: # aufgefahren
		var hit := vel.dot(f) - o.speed; vel = f * maxf(o.speed - 0.5, 0.0); o.speed += hit * 0.4; _shake = minf(1.0, hit * 0.1); bump.emit(_shake)
	else: return
	hits += 1


func reset() -> void:
	place(s, clampf(x, -4.0, 4.0)); lap_on = false # Zurücksetzen macht die Runde ungültig


func _process(delta: float) -> void:
	if autopilot: _drive()
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 1.0 / 120.0); left -= dt; _step(dt)
	_pose(delta); _feedback(delta)


func _drive() -> void:
	var v := vel.length(); var ds := track.length / track.n; var i := int(s / ds)
	var to := track.line_point(i + int((5.0 + v * 0.16) / ds)) - Vector2(position.x, position.z)
	var err := angle_difference(yaw, to.angle())
	steer = clampf(2.0 * sin(err) * v / maxf(to.length(), 1.0) / max_yaw(v), -1.0, 1.0)
	var want := track.speed[(i + 1) % track.n]
	throttle = clampf((want - v) * 0.6, 0.0, 1.0); brake = clampf((v - want) * 0.5, 0.0, 1.0)


func max_yaw(v: float) -> float:
	return minf(maxf(v, 0.5) / 8.5, Track.grip(v) / maxf(v, 5.0))


func _step(dt: float) -> void:
	var f := Vector2.from_angle(yaw); var r := Vector2(-f.y, f.x); var vl := vel.dot(f); var vs := vel.dot(r); var v := absf(vl)
	ground = track.surface(s, x)
	var mu: float = [1.0, 0.95, 0.5, 0.42, 0.92][ground]; var roll: float = [0.15, 0.4, 3.0, 9.0, 0.3][ground]
	# Längs
	var a := throttle * minf(12.5 * mu, POWER / maxf(v, 1.0)) - 0.00117 * vl * v - signf(vl) * minf(roll, v / dt)
	if brake > 0.0:
		if vl > 0.4: a -= minf(brake * (18.0 + 0.004 * v * v) * mu, vl / dt)
		elif throttle < 0.05 and vl > -8.0: a -= brake * 5.0 # Rückwärtsgang
	vl += a * dt
	# Quer: Vollbremsung kostet etwas Seitenführung
	var lat := Track.grip(v) * mu * (1.0 - 0.25 * brake * float(vl > 5.0))
	var want := steer * max_yaw(v) * mu * signf(vl) * (1.0 - 0.2 * brake)
	yaw_rate = lerpf(yaw_rate, want, 1.0 - exp(-dt * 11.0)); yaw += yaw_rate * dt
	vs = move_toward(vs, 0.0, lat * 1.25 * dt)
	vel = f * vl + r * vs
	# Bewegen und Position auf der Strecke bestimmen
	var p := Vector2(position.x, position.z) + vel * dt; var old_s := s; var old_x := x
	var q := track.locate(p, int(s / track.length * track.n)); s = q.x; x = q.y
	var lim := x
	if track.in_island(s):
		var a0: float = track.d.island[2] - HALF_WIDTH; var a1: float = track.d.island[3] + HALF_WIDTH
		if x > a0 and x < a1: lim = a0 if old_x <= (a0 + a1) * 0.5 else a1
	lim = clampf(lim, HALF_WIDTH - track.at(track.d.wall_l, s), track.at(track.d.wall_r, s) - HALF_WIDTH)
	if lim != x: _hit(lim)
	var g := track.point(s, x); position = Vector3(p.x, g.y, p.y) if lim == q.y else g
	_lap(old_s, dt); _spin += vl * dt / 0.36


func _hit(lim: float) -> void:
	var i := int(s / track.length * track.n) % track.n; var r := track.right[i]; var into := vel.dot(r) * signf(x - lim)
	x = lim
	if into <= 0.0: return
	hits += 1; vel -= r * vel.dot(r) * 1.25; vel *= 1.0 - minf(0.5, into * 0.035)
	yaw = lerp_angle(yaw, Vector2(r.y, -r.x).angle(), 0.12); _shake = minf(1.0, into * 0.12); bump.emit(_shake)


func _lap(old_s: float, dt: float) -> void:
	if lap_on: lap_time += dt
	var a := fposmod(old_s - track.start, track.length); var b := fposmod(s - track.start, track.length); var l := track.length
	if a < l * 0.5 and b >= l * 0.5 and b < l * 0.6: _half_way = true
	if a > l * 0.9 and b < l * 0.1:
		if lap_on and _half_way:
			last_lap = lap_time; var is_best := best_lap == 0.0 or lap_time < best_lap
			if is_best: best_lap = lap_time
			lap_done.emit(lap_time, is_best)
		lap_on = true; lap_time = 0.0; _half_way = false
	elif a < l * 0.1 and b > l * 0.9: lap_on = false; _half_way = false # rückwärts über die Linie


func _pose(delta: float) -> void:
	var f := Vector2.from_angle(yaw); var fw := Vector3(f.x, 0, f.y); var rt := Vector3(-f.y, 0, f.x)
	var slope := func(dir: Vector3, l: float) -> float:
		var a := track.locate(Vector2(position.x + dir.x * l, position.z + dir.z * l), int(s / track.length * track.n)); return track.height(a.x, a.y)
	var up: Vector3 = (rt * 1.5 + Vector3.UP * (slope.call(rt, 0.75) - slope.call(rt, -0.75))).cross(fw * 3.6 + Vector3.UP * (slope.call(fw, 1.8) - slope.call(fw, -1.8))).normalized()
	_up = _up.lerp(up, 1.0 - exp(-delta * 14.0)).normalized()
	basis = Basis(fw.cross(_up).normalized(), _up, -fw).orthonormalized()
	var v := vel.length(); var rough: float = [0.0, 0.9, 0.6, 1.0, 0.1][ground] * minf(v / 25.0, 1.0)
	_shake = move_toward(_shake, 0.0, delta * 3.0)
	jolt = (sin(s * 4.2) * 0.006 + sin(s * 9.7) * 0.004) * (rough + 0.12) * 2.0 + randf_range(-0.012, 0.012) * _shake; _body.position.y = jolt
	_steer.basis = _steer_rest * Basis(Vector3.BACK, -steer * 1.5)
	CarSkin.arms(_body, _steer); skin.update(track, s, x, vel.length())
	for i in 4: _wheels[i].basis = Basis(Vector3.UP, -steer * 0.22 if i < 2 else 0.0) * Basis(Vector3.RIGHT, -_spin)


func _feedback(delta: float) -> void:
	var v := vel.length(); gear = GEARS.size()
	for i in GEARS.size():
		if v < GEARS[i]: gear = i + 1; break
	var top := GEARS[gear - 1]; var rev := clampf(v / top, 0.28, 1.0)
	_engine.pitch_scale = lerpf(_engine.pitch_scale, 0.42 + 0.82 * rev, 1.0 - exp(-delta * 22.0))
	_engine.volume_db = lerpf(_engine.volume_db, -7.0 if throttle > 0.1 else -13.0, 1.0 - exp(-delta * 12.0))
	_wind.volume_db = linear_to_db(clampf(v / 95.0, 0.001, 1.0) ** 1.6 * 0.6); _wind.pitch_scale = 0.7 + v / 110.0
	skin.tail.emission_energy_multiplier = 26.0 if brake > 0.1 else 7.0
	skin.leds.set_shader_parameter("rev", (rev - 0.55) / 0.45)
	_screen.text = "%d   %s\n%s" % [int(v * 3.6), "R" if vel.dot(Vector2.from_angle(yaw)) < -0.5 else str(gear), clock(lap_time) if lap_on else "--:--.---"]


static func clock(t: float) -> String: return "%d:%06.3f" % [int(t / 60.0), fmod(t, 60.0)]
