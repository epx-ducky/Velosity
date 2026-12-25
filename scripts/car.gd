class_name Car extends Vehicle
## Das eigene Auto: Getriebe, Rundenzeit, Lenkrad, Ton. Fahrmodell in vehicle.gd.

signal lap_done(time: float, best: bool)

var autopilot := false
var gears := Drivetrain.new()
var traction: float = Drivetrain.TRACTION
var stop_flat := Wagen.bremse ## Bremskraft in m/s² ohne Abtrieb
var care: Zustand ## Zustand des Autos, nur bei Klassen mit Umbau
var lap_time := 0.0
var last_lap := 0.0
var best_lap := 0.0
var lap_on := false
var lap_bad := false ## Runde durch Zurücksetzen ungültig
var lap_delta := INF ## Abstand zur Bestzeit an derselben Stelle
var slip := false ## Räder drehen durch oder blockieren
var field: Field ## Rechenschritt gemeinsam mit den anderen Autos
var _lap_s := 0.0
var hand := false ## Autopilot lenkt nur, geschaltet wird von außen (Messfahrten)
var regen := 0.0: ## Regen auf Scheibe und Dach, 0 bis 1. Der Wischer läuft dann von selbst
	set(v): regen = v; sound.regen = v; if care: care.regen = v
var limiter := false ## Tempo 80 in der Boxengasse
var next_tyre := "mittel" ## Reifen für den nächsten Stopp
var note := "" ## Rückmeldung zum letzten Schalten
var note_good := false
var note_t := 0.0
const SHAKE := {"aus": 0.0, "normal": 1.0, "stark": 1.7} ## Einstellung Tempogefühl
var jolt := 0.0 ## senkrechte Erschütterung in Metern
var rush := 0.0 ## Tempogefühl: 0 im Stand, 1 bei 340 km/h, wächst nach oben hin immer schneller
var buzz := Vector3.ZERO ## Zittern durch Tempo und Untergrund, je Achse etwa -1 bis 1
var _buzz_t := 0.0

var _half_way := false
var _marks: PackedFloat32Array = []
var _best_marks: PackedFloat32Array = []
var skin: CarSkin
var night := false
var _body: Node3D
var _steer: Node3D
var _steer_rest: Basis
var _wheel := DriverArms.Wheel.new() ## sichtbarer Lenkwinkel, das Fahrmodell nimmt weiter steer
var _wheels: Array[Node3D] = []
var sound := CarSound.new()
var _paddles: Array[Node3D] = []
var _g := Vector2.ZERO ## Beschleunigung längs und quer, m/s²
var _soft: float = Wagen.D.fahren.get("wanken", 0.0)
var _sway := Vector2.ZERO
var _sway_v := Vector2.ZERO
var _pull := [0.0, 0.0] ## gezogene Schaltwippe links, rechts


func _ready() -> void:
	_body = load("res://assets/generated/%s.glb" % Wagen.D.modell["quest" if CarSkin.quest else "auto"]).instantiate(); Wagen.ruesten(_body); add_child(_body)
	skin = CarSkin.new(_body, night, Color(0.006, 0.030, 0.16), Color(0.80, 0.045, 0.012))
	_steer = _body.find_child("steer"); _steer_rest = _steer.basis
	for w: String in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]: _wheels.append(_body.find_child(w))
	if Wagen.ist("f1"): Tuning.apply(self); Tuning.dress(skin, _body)
	else: _class()
	_dash(); add_child(sound); bump.connect(sound.hit)
	gears.shifted.connect(sound.shift); gears.denied.connect(sound.deny); gears.shifted.connect(func(up: bool) -> void: _pull[int(up)] = 1.0)
	gears.auto = false; gears.graded.connect(func(t: String, good: bool) -> void: if Prefs.get_("schalthinweise"): note = t; note_good = good; note_t = 0.9)
	_paddles = [_body.find_child("paddle_l"), _body.find_child("paddle_r")]


## Werte und Startnummer der Klassen ohne Garage, dazu der Zustand des GT3
func _class() -> void:
	var z := Wagen.zustand; hold_flat = Wagen.halt * z.halt; hold_wing = Wagen.abtrieb * z.abtrieb; air = Drivetrain.DRAG * z.luft; stop_flat = Wagen.bremse * z.bremse; traction = Drivetrain.TRACTION * z.antritt; zug = z.zug
	gears.tune(z.kraft, 1.0, z.schalten, air, 0.0, traction); CarSkin.number(_body, int(Wagen.team.get("nummer", 7)), skin.tint[1], true)
	if Wagen.teile: care = Zustand.new(); care.car = self; add_child(care)


## Anzeige im Lenkrad oder am Armaturenbrett
func _dash() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(Dash.SIZE); vp.disable_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp); var d := Dash.new(); d.car = self; d.size = Dash.SIZE; vp.add_child(d)
	var at: Dictionary = Wagen.D.anzeige; var q := QuadMesh.new(); q.size = Vector2(at.groesse[0], at.groesse[1]); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_texture = vp.get_texture(); m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var s_ := MeshInstance3D.new(); s_.mesh = q; s_.material_override = m; s_.position = Wagen.v3(at.ort); s_.rotation.x = at.drehung; s_.name = "Anzeige"; (_steer if at.am == "steer" else _body).add_child(s_)


func place(at_s: float, at_x := 0.0, v := 0.0) -> void: super(at_s, at_x, v); _lap_s = s; _pose(1.0); gears.pick(v); gears.cut = 0.0; lap_bad = false; if care: care.rest()


## Helm des Fahrers, in der Cockpitsicht ausgeblendet
func show_helmet(on: bool) -> void: _body.find_child("helmet").visible = on


func reset() -> void:
	place(s, clampf(x, -4.0, 4.0)); lap_on = false; lap_bad = true # Zurücksetzen macht die Runde ungültig


func _process(delta: float) -> void:
	if autopilot: _drive()
	if field: field.advance(delta)
	else:
		var left := minf(delta, 0.1)
		while left > 0.0: var dt := minf(left, 1.0 / 120.0); left -= dt; step(dt)
	_pose(delta); _feedback(delta)


func mend() -> void: super(); skin.wounds(self, _wheels)


func _drive() -> void:
	var want := track.speed[(int(s / track.length * track.n) + 1) % track.n]; follow(0.0, want * pace(want))


func drive(dt: float, vl: float, mu: float) -> float:
	var v := absf(vl); var was := gears.auto; gears.auto = was or autopilot and not hand or pilot.is_valid(); var tr_ := traction * mu
	var a := gears.step(dt, vl, throttle, tr_); gears.auto = was
	slip = loose or (throttle > 0.9 and v > 1.0 and gears.gear > 0 and gears.cut <= 0.0 and gears.force(v, gears.gear) > tr_ * 1.9) or (brake > 0.95 and v > 6.0 and (absf(steer) > 0.6 or ground > Track.KERB))
	if brake > 0.0:
		if was and vl < 0.4 and throttle < 0.05: a -= brake * 5.0 if vl > -8.0 else 0.0 # Automatik: Bremse im Stand fährt rückwärts
		elif v > 0.02: a -= signf(vl) * minf(brake * (stop_flat + Wagen.bremse_v * v * v) * brake_k * (care.bite() if care else 1.0) * mu, v / dt)
	return a


func step(dt: float) -> void:
	var was := vel; super(dt); var f := Vector2.from_angle(yaw); _g = _g.lerp(Vector2((vel - was).dot(f), (vel - was).dot(Vector2(-f.y, f.x))) / dt, 1.0 - exp(-dt * 9.0)); _lap(_lap_s, dt); _lap_s = s # auch wenn ein Stoß über die Linie schiebt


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
	level(delta, up)
	var v := vel.length(); var rough: float = [0.0, 0.9, 0.6, 1.0, 0.1][ground] * minf(v / 25.0, 1.0)
	_shake = move_toward(_shake, 0.0, delta * 3.0)
	jolt = (sin(s * 4.2) * 0.006 + sin(s * 9.7) * 0.004) * (rough + 0.12) * 2.0 + randf_range(-0.012, 0.012) * _shake
	rush = lerpf(rush, minf(v / 95.0, 1.1) ** 1.7 * float(SHAKE[Prefs.get_("ruetteln")]), 1.0 - exp(-delta * 8.0)) if v > 0.5 else move_toward(rush, 0.0, delta * 4.0); _buzz_t = fposmod(_buzz_t + delta, 1000.0)
	for i in 3: buzz[i] = (sin(_buzz_t * (61.0 + 13.0 * i)) * 0.5 + sin(_buzz_t * (97.0 - 17.0 * i) + i) * 0.3 + sin(_buzz_t * (23.0 + 8.0 * i) + 2.0 * i) * 0.4) * rush * (1.0 + rough)
	if _soft > 0.0: # weiches Fahrwerk: Karosserie nickt und wankt, federt nach
		var soft: float = _soft * (1.0 + Wagen.zustand.weich); var to := Vector2(_g.x * 0.0013, _g.y * 0.0019) * soft; _sway_v += ((to - _sway) * 90.0 - _sway_v * (11.0 - 5.0 * Wagen.zustand.weich)) * minf(delta, 0.03); _sway += _sway_v * minf(delta, 0.03); _sway = _sway.limit_length(0.12)
	jolt += buzz.y * 0.0035; _body.position = Vector3(buzz.x * 0.0015, jolt, 0); _body.rotation = Vector3(buzz.z * 0.0022 + _sway.x, 0, buzz.x * 0.0030 + _sway.y) # das Cockpit zittert, Kopf und Horizont in der Brille bleiben ruhig
	_wheel.follow(DriverArms.angle(steer, v), delta); _steer.basis = _steer_rest * Basis(Vector3.BACK, -_wheel.at)
	CarSkin.arms(_body, _steer, _pull); skin.update(track, s, x, vel.length())
	for i in 4: _wheels[i].basis = Basis(Vector3.UP, -_wheel.at / DriverArms.LOCK * 0.22 if i < 2 else 0.0) * Basis(Vector3.RIGHT, -_spin)


func _feedback(delta: float) -> void:
	note_t -= delta; var v := vel.length(); var lit := gears.dots(); var blink := gears.limiting(); var off := Color.TRANSPARENT
	var skid := 1.0 if loose else maxf(absf(yaw_rate) / max_yaw(v) - 0.85, 0.0) * 5.0 if v > 12.0 else 0.0
	sound.update(delta, gears, throttle, v, ground, clampf(maxf(skid, (brake - 0.9) * 6.0 if v > 12.0 else 0.0), 0.0, 1.0) * float(ground == Track.ROAD))
	skin.brake(brake > 0.1)
	var lamps := PackedVector4Array()
	for q in 21:
		var c := Dash.dot_color(q, lit, blink) if q < 15 else (Color(0.05, 0.25, 1.0) if slip else off) if q < 18 else (Dash.YELLOW if lap_bad or _shake > 0.05 else off)
		lamps.append(Vector4(c.r, c.g, c.b, c.a))
	skin.leds.set_shader_parameter("lights", lamps)
	for q in 2: _pull[q] = move_toward(_pull[q], 0.0, delta * 6.0); _paddles[q].rotation.y = (1 if q else -1) * -0.22 * smoothstep(0.0, 0.6, _pull[q]) # Wippe zum Fahrer ziehen


static func clock(t: float) -> String: return "%d:%06.3f" % [int(t / 60.0), fmod(t, 60.0)]
