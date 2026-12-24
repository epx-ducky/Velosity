class_name Rival extends Vehicle
## Gegner mit demselben Fahrmodell wie das eigene Auto. Fährt die Ideallinie, fängt sich nach Treffern und ordnet sich wieder ein.

var pace := 0.9
var offset := 0.0 ## Versatz zur Ideallinie
var go := false ## vor dem Start stehen die Gegner
var skin: CarSkin
var field: Field
var rescues := 0 ## Notlösungen, sollten 0 bleiben
var _dir := 1.0 ## beim Wenden vorwärts oder rückwärts
var _turn := -9.0 ## Restzeit des Zuges, unter -0.5: es wird nicht gewendet
var _stuck := 0.0
var _wheels: Array[Node3D] = []


func setup(t: Track, night: bool, detail: String, base: Color, accent: Color) -> void:
	track = t; var body: Node3D = load("res://assets/generated/%s.glb" % detail).instantiate(); add_child(body); skin = CarSkin.new(body, night, base, accent); CarSkin.arms(body, body.find_child("steer"))
	for w: String in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]: _wheels.append(body.find_child(w))


## Querlage der eigenen Linie
func lane(at_s: float) -> float: return clampf(track.at(track.d.line, at_s) + offset, -5.6, 5.6)


func place(at_s: float, at_x := 0.0, v := 0.0) -> void: super(at_s, at_x, v); _dir = 1.0; _turn = -9.0; _stuck = 0.0; show_pose(1.0)


func step(dt: float) -> void: _think(dt); super(dt)


func _think(dt: float) -> void:
	if not go: throttle = 0.0; brake = 1.0; steer = 0.0; return
	var v := vel.length(); var off := angle_difference(track.heading(s), yaw); _stuck = 0.0 if v > 4.0 else _stuck + dt
	if loose: # kleinen Wackler gegenlenken und abfangen, sonst Bremse und stehen bleiben
		var slip := angle_difference(yaw, vel.angle()); var small := absf(slip) < 0.7
		throttle = 0.0; brake = 0.0 if small else 1.0; steer = clampf((slip * 4.0 if small else 0.0) - yaw_rate * 1.5, -1.0, 1.0); return
	if _stuck > 15.0: rescues += 1; place(s, lane(s)); return
	if absf(off) > 0.9 or _turn > 0.0 and absf(off) > 0.35: _recover(dt, off, v); return
	if v < 12.0 and absf(x - lane(s)) > 1.5 and _busy(): throttle = 0.0; brake = 1.0; return
	_dir = 1.0; _turn = -9.0; follow(offset, minf(track.speed[int(s / track.length * track.n + 1) % track.n] * pace, _room()))


## Quer oder verkehrt herum: auf eine Lücke warten, dann in Zügen wenden
func _recover(dt: float, off: float, v: float) -> void:
	if v < 1.0 and _busy(): throttle = 0.0; brake = 1.0; return
	_turn -= dt
	if _turn <= 0.0 or _turn < 2.6 and v < 0.3: # Zug zu Ende oder an der Planke: Richtung wechseln
		_dir = -_dir if _turn > -0.5 else (1.0 if x * sin(off) < 0.0 else -1.0); _turn = 3.5
	if vel.dot(Vector2.from_angle(yaw)) * _dir < -0.5: throttle = 0.0; brake = 1.0
	else: throttle = clampf((7.0 - v) * 0.6, 0.0, 1.0); brake = 0.0
	steer = -signf(off) * _dir


## Tempo, mit dem hinter dem nächsten Auto auf derselben Spur noch Platz bleibt
func _room() -> float:
	var most := INF
	if not field: return most
	for c in field.cars:
		var gap := fposmod(c.s - s, track.length) - 7.0
		if c != self and gap < 130.0 and absf(c.x - x) < 2.3: var v := maxf(c.vel.dot(Vector2.from_angle(track.heading(c.s))), 0.0); most = minf(most, sqrt(v * v + 26.0 * maxf(gap, 0.0)))
	return most


## Kommt von hinten gleich jemand vorbei?
func _busy() -> bool:
	if not field or _stuck > 8.0: return false
	for c in field.cars:
		if c == self: continue
		var gap := fposmod(s - c.s, track.length); var fast := c.vel.dot(Vector2.from_angle(track.heading(c.s)))
		if fast > 8.0 and gap < fast * 2.5 + 8.0 or gap > track.length - 8.0: return true
	return false


func drive(dt: float, vl: float, mu: float) -> float:
	var v := absf(vl); var a := throttle * minf(Drivetrain.TRACTION * mu, Drivetrain.POWER * 0.97 / maxf(v, 1.0)) * _dir
	return a - signf(vl) * minf(brake * (18.0 + 0.004 * v * v) * mu, v / dt)


func show_pose(delta: float) -> void:
	var a := track.point(s + 1.8, x) - track.point(s - 1.8, x); var b := track.point(s, x + 1.0) - track.point(s, x - 1.0); level(delta, b.cross(a).normalized())
	for i in 4: _wheels[i].basis = Basis(Vector3.UP, -steer * 0.2 if i < 2 else 0.0) * Basis(Vector3.RIGHT, -_spin)
	skin.tail.emission_energy_multiplier = 26.0 if brake > 0.05 else 7.0; skin.update(track, s, x, vel.length())
