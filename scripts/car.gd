class_name Car extends Node3D
## Formel-Auto mit eigenem, gutmütigem Fahrmodell.

signal lap_done(time: float, best: bool)
signal bump(strength: float)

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
var gears := Drivetrain.new()
var lap_time := 0.0
var last_lap := 0.0
var best_lap := 0.0
var lap_on := false
var lap_bad := false ## Runde durch Zurücksetzen ungültig
var lap_delta := INF ## Abstand zur Bestzeit an derselben Stelle
var slip := false ## Räder drehen durch oder blockieren
var hits := 0
var hand := false ## Autopilot lenkt nur, geschaltet wird von außen (Messfahrten)
var note := "" ## Rückmeldung zum letzten Schalten
var note_good := false
var note_t := 0.0
var jolt := 0.0 ## senkrechte Erschütterung in Metern

var _half_way := false
var _marks: PackedFloat32Array = []
var _best_marks: PackedFloat32Array = []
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
var sound := CarSound.new()
var _paddles: Array[Node3D] = []
var _pull := [0.0, 0.0] ## gezogene Schaltwippe links, rechts


func _ready() -> void:
	_body = load("res://assets/generated/%s.glb" % model).instantiate(); add_child(_body)
	skin = CarSkin.new(_body, night, Color(0.006, 0.030, 0.16), Color(0.80, 0.045, 0.012))
	_steer = _body.find_child("steer"); _steer_rest = _steer.basis
	for w: String in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]: _wheels.append(_body.find_child(w))
	_dash(); add_child(sound); bump.connect(sound.hit)
	gears.shifted.connect(sound.shift); gears.denied.connect(sound.deny); gears.shifted.connect(func(up: bool) -> void: _pull[int(up)] = 1.0)
	gears.auto = Prefs.get_("schaltung") == "automatik"; gears.graded.connect(func(t: String, good: bool) -> void: if Prefs.get_("schalthinweise"): note = t; note_good = good; note_t = 0.9)
	_paddles = [_body.find_child("paddle_l"), _body.find_child("paddle_r")]


## Anzeige und Schaltleuchten im Lenkrad
func _dash() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(Dash.SIZE); vp.disable_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp); var d := Dash.new(); d.car = self; d.size = Dash.SIZE; vp.add_child(d)
	var q := QuadMesh.new(); q.size = Vector2(0.1168, 0.0634); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_texture = vp.get_texture(); m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var s_ := MeshInstance3D.new(); s_.mesh = q; s_.material_override = m; s_.position = Vector3(0, 0.05445, 0.0149); _steer.add_child(s_)


func place(at_s: float, at_x: float) -> void:
	s = fposmod(at_s, track.length); x = at_x; vel = Vector2.ZERO; yaw_rate = 0.0; yaw = track.heading(s); _up = Vector3.UP
	var p := track.point(s, x); position = p; _pose(1.0); gears.gear = 1; gears.rpm = Drivetrain.IDLE; gears.cut = 0.0; throttle = 0.0; lap_bad = false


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
	place(s, clampf(x, -4.0, 4.0)); lap_on = false; lap_bad = true # Zurücksetzen macht die Runde ungültig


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
	var was := gears.auto; gears.auto = was or autopilot and not hand; var tr_ := Drivetrain.TRACTION * mu
	var a := gears.step(dt, vl, throttle, tr_) - Drivetrain.DRAG * vl * v - signf(vl) * minf(roll, v / dt); gears.auto = was
	slip = (throttle > 0.9 and v > 1.0 and gears.gear > 0 and gears.cut <= 0.0 and Drivetrain.pull(v, gears.gear) > tr_ * 1.9) or (brake > 0.95 and v > 6.0 and (absf(steer) > 0.6 or ground > Track.KERB))
	if brake > 0.0:
		if was and vl < 0.4 and throttle < 0.05: a -= brake * 5.0 if vl > -8.0 else 0.0 # Automatik: Bremse im Stand fährt rückwärts
		elif v > 0.02: a -= signf(vl) * minf(brake * (18.0 + 0.004 * v * v) * mu, v / dt)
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
	var mark := int(fposmod(s - track.start, track.length) / track.length * 200.0) % 200
	if lap_on and mark == _marks.size(): _marks.append(lap_time); lap_delta = lap_time - _best_marks[mark] if _best_marks.size() == 200 else INF
	var a := fposmod(old_s - track.start, track.length); var b := fposmod(s - track.start, track.length); var l := track.length
	if a < l * 0.5 and b >= l * 0.5 and b < l * 0.6: _half_way = true
	if a > l * 0.9 and b < l * 0.1:
		if lap_on and _half_way:
			last_lap = lap_time; var is_best := best_lap == 0.0 or lap_time < best_lap
			if is_best: best_lap = lap_time; _best_marks = _marks.duplicate()
			lap_done.emit(lap_time, is_best)
		lap_on = true; lap_bad = false; lap_time = 0.0; _half_way = false; _marks = [0.0]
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
	note_t -= delta; var v := vel.length(); var lit := gears.dots(); var blink := gears.limiting(); var off := Color.TRANSPARENT
	var skid := maxf(absf(yaw_rate) / max_yaw(v) - 0.85, 0.0) * 5.0 if v > 12.0 else 0.0
	sound.update(delta, gears, throttle, v, ground, clampf(maxf(skid, (brake - 0.9) * 6.0 if v > 12.0 else 0.0), 0.0, 1.0) * float(ground == Track.ROAD))
	skin.tail.emission_energy_multiplier = 26.0 if brake > 0.1 else 7.0
	var lamps := PackedVector4Array()
	for q in 21:
		var c := Dash.dot_color(q, lit, blink) if q < 15 else (Color(0.05, 0.25, 1.0) if slip else off) if q < 18 else (Dash.YELLOW if lap_bad or _shake > 0.05 else off)
		lamps.append(Vector4(c.r, c.g, c.b, c.a))
	skin.leds.set_shader_parameter("lights", lamps)
	for q in 2: _pull[q] = move_toward(_pull[q], 0.0, delta * 6.0); _paddles[q].rotation.y = (1 if q else -1) * -0.22 * smoothstep(0.0, 0.6, _pull[q]) # Wippe zum Fahrer ziehen


static func clock(t: float) -> String: return "%d:%06.3f" % [int(t / 60.0), fmod(t, 60.0)]
