class_name Zustand extends Node3D
## Was am eigenen GT3 spürbar und sichtbar kaputt ist: Rauch, Aussetzer, Wassertemperatur, heiße Bremsen, flackernde Lampen. Dazu Regen auf der Scheibe und der Wischer.
## Stärke aus Wagen.zustand, also aus den noch fehlenden Teilen.

var car: Car
var z := Wagen.zustand
var wasser := 88.0 ## Kühlwasser in Grad
var heiss := 0.0 ## Bremsen, 0 kalt bis 1 glühend
var regen := 0.0 ## 0 trocken bis 1 starker Regen, setzt Car.regen
var rauch: float = z.rauch ## Rauch über der Haube 0 bis 1, die Regie darf ihn ändern
var flimmern := false ## Anzeige setzt gerade aus
var _next := 3.0
var _t := 0.0
var _dark := 0.0
var _smoke := CPUParticles3D.new()
var _mat := ShaderMaterial.new()
var _wiper: Node3D
var _rest := Basis()
var _beat := -1.0
var _drift := 0.0
var _bulb: Node3D
const TAKT := 1.35 ## Sekunden für einmal hin und her


func _ready() -> void:
	car.sound.krank = z.krank; _wiper = car._body.find_child("wischer"); _bulb = car._body.find_child("warnleuchte"); var pane := car.skin.pane; pane.set_shader_parameter("dirt", 1.0 if not Wagen.teile.lack else 0.25)
	if _wiper: _rest = _wiper.basis; var w: Dictionary = Wagen.D.wischer; pane.set_shader_parameter("pivot", _wiper.position); pane.set_shader_parameter("axis_u", _rest * Wagen.v3(w.ruhe)); pane.set_shader_parameter("axis_v", _rest.y.cross(_rest * Wagen.v3(w.ruhe)) * -1.0); pane.set_shader_parameter("blade", Vector4(w.innen, w.aussen, w.winkel, TAKT))
	if z.rauch > 0.0: _make_smoke()


func rest() -> void: heiss = 0.0; wasser = 88.0


## Anteil der Bremskraft, der bei heißen Bremsen noch da ist
func bite() -> float: return 1.0 - 0.45 * smoothstep(0.15, 1.0, heiss) * z.hitzig


func _make_smoke() -> void:
	var e := _smoke; var m := QuadMesh.new(); m.size = Vector2.ONE; m.material = _mat; e.mesh = m; _mat.shader = load("res://shaders/rauch.gdshader"); _mat.set_shader_parameter("eye", Wagen.auge()); _mat.set_shader_parameter("puffs", load("res://assets/generated/puffs.png")); var l: float = 0.75 if World.car_light.get("sunlit", 0.0) > 0.5 else 0.30; _mat.set_shader_parameter("light", Vector3(l, l, l))
	e.amount = 34 if CarSkin.quest else 80; e.lifetime = 0.9 if CarSkin.quest else 1.5; e.local_coords = false; e.spread = 9.0; e.angle_max = 360.0; e.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; e.emission_box_extents = Vector3(0.38, 0.02, 0.30); e.gravity = Vector3(0, 0.9, 0); e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := Curve.new(); s.max_value = 2.6; s.add_point(Vector2(0, 0.55)); s.add_point(Vector2(1, 2.6)); e.scale_amount_curve = s; add_child(e); e.position = Wagen.v3(Wagen.D.rauch_ort); e.custom_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 60, 120))


func _process(delta: float) -> void:
	_t += delta; var v := car.vel.length(); var gas := car.throttle * float(not car.out); var load_ := gas * car.gears.rpm / Drivetrain.LIMIT
	# Bremsen: Reibung heizt, Fahrtwind kühlt
	if v > 3.0: heiss += car.brake * v * (car.stop_flat + Wagen.bremse_v * v * v) * bite() * car.brake_k * delta / lerpf(4600.0, 3400.0, z.hitzig)
	heiss = clampf(heiss - heiss * (0.016 + v * 0.0006) * delta, 0.0, 1.2)
	# Wasser: gesunder Kühler hält 88 bis 94 Grad, der kaputte kocht unter Last
	wasser = move_toward(wasser, 86.0 + 9.0 * load_ + z.hitze * (12.0 + 24.0 * load_), delta * (0.9 if wasser < 112.0 else 0.5))
	if z.krank > 0.0 and gas > 0.35 and not car.held: # Aussetzer
		_next -= delta * (0.6 + load_)
		if _next < 0.0:
			_next = randf_range(0.10, 0.22) if randf() < 0.45 else randf_range(1.6, 6.5) / z.krank; var hard := randf_range(0.5, 1.0); car.sound.fehlzuendung(hard); if car.gears.cut <= 0.0: car.gears.cut = 0.05 + 0.09 * hard * z.krank
			car._shake = maxf(car._shake, 0.16 * hard)
	if z.rauch > 0.0:
		var much := clampf(rauch * (0.45 + 0.35 * load_ + 0.5 * clampf((wasser - 100.0) / 15.0, 0.0, 1.0)), 0.0, 1.0); var c := Color(0.95, 0.95, 0.97).lerp(Color(0.36, 0.36, 0.39), 0.75 * z.krank)
		_smoke.color = Color(c, 0.22 + 0.70 * much * lerpf(1.0, 0.55, clampf(v / 60.0, 0.0, 1.0))); _smoke.direction = Vector3.UP if v < 2.0 else (car.global_basis.inverse() * (Vector3(car.vel.x, 0, car.vel.y) * 0.62 + Vector3.UP * (1.1 + v * 0.12))).normalized() # die Luft trägt ihn über die Scheibe
		var fast := 1.0 if v < 2.0 else (Vector3(car.vel.x, 0, car.vel.y) * 0.62 + Vector3.UP * (1.1 + v * 0.12)).length(); _smoke.initial_velocity_min = fast * 0.95; _smoke.initial_velocity_max = fast * 1.05; _smoke.emitting = much > 0.02 and not car.dead; _mat.set_shader_parameter("to_car", Projection(car.global_transform.affine_inverse()))
	if not Wagen.teile.get("lack", true): # alte Elektrik: Anzeige setzt ab und zu aus, die Warnlampe flackert
		_dark -= delta; if _dark < -randf_range(4.0, 40.0): _dark = randf_range(0.05, 0.35)
		flimmern = _dark > 0.0 and fmod(_t * 23.0, 1.0) < 0.6
	if _bulb: _bulb.visible = wasser > 106.0 and fmod(_t, 0.5) < 0.3 or z.krank > 0.0 and sin(_t * 31.0) * sin(_t * 7.3) > 0.35
	_wipe(delta, v)


func _wipe(delta: float, v: float) -> void:
	var pane := car.skin.pane; if not _wiper: return
	if regen <= 0.0 and _beat < 0.0:
		if _drift == 0.0: return
	_drift = fposmod(_drift + delta * (v * 0.010 - 0.05), 400.0); var was := _beat
	if regen > 0.0 and _beat < 0.0: _beat = 0.0; car.sound.wischer()
	elif _beat >= 0.0:
		_beat += delta
		if _beat >= TAKT: _beat = _beat - TAKT if regen > 0.0 else -1.0
		if regen > 0.0 and (_beat < was or was < TAKT * 0.5 and _beat >= TAKT * 0.5): car.sound.wischer()
	_wiper.basis = _rest * Basis(Vector3.UP, -float(Wagen.D.wischer.winkel) * (0.5 - 0.5 * cos(TAU * maxf(_beat, 0.0) / TAKT)))
	for q: Array in [["rain", regen], ["speed", v], ["drift", _drift], ["clock", fposmod(_t, 600.0)], ["beat", _beat]]: pane.set_shader_parameter(q[0], q[1])
