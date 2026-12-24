extends Node3D
## Einstieg: Grafikprofil, Headset, Eingabe, Kameras, Anzeige.
## Argumente nach "--": --quest (Quest-Profil am Desktop), --autopilot, --novr, --test=<Name aus tests/>

const EYE := Vector3(0, 0.80, 0.14)

var track := Track.new()
var world := World.new()
var car := Car.new()
var quest := OS.has_feature("android")
var vr := false
var view := 0 ## 0 Cockpit, 1 Verfolger, 2 Fernsehkamera
var cam := Camera3D.new()
var origin := XROrigin3D.new()
var _hands: Array[XRController3D] = []
var _hud := Label.new()
var _args := OS.get_cmdline_user_args()
var _tv := Vector3.INF


func _ready() -> void:
	quest = quest or "--quest" in _args
	_inputs()
	add_child(world); world.setup(track, quest)
	car.track = track; add_child(car); _car_materials(); car.place(track.start - 10.5, -3.1)
	car.autopilot = "--autopilot" in _args
	car.lap_done.connect(func(t: float, best: bool) -> void: print("RUNDE %s%s" % [Car.clock(t), " (Bestzeit)" if best else ""]))
	car.bump.connect(_rumble)
	_start_vr()
	cam.near = 0.03; cam.far = 9000.0; cam.fov = 72.0; add_child(cam); cam.current = not vr
	var layer := CanvasLayer.new(); add_child(layer); layer.add_child(_hud); layer.visible = not vr
	_hud.position = Vector2(28, 20); _hud.add_theme_font_size_override("font_size", 24); _hud.add_theme_constant_override("outline_size", 6); _hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	for a in _args:
		if a.begins_with("--test="): var t: Node = load("res://tests/%s.gd" % a.get_slice("=", 1)).new(); t.set("main", self); add_child(t)


func _start_vr() -> void:
	var xr := XRServer.find_interface("OpenXR") as OpenXRInterface
	if "--novr" in _args or xr == null or not (xr.is_initialized() or xr.initialize()): return
	vr = true; get_viewport().use_xr = true; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	origin.position = EYE; car.add_child(origin); var head := XRCamera3D.new(); head.near = 0.03; head.far = 9000.0; origin.add_child(head)
	for h: String in ["left_hand", "right_hand"]:
		var c := XRController3D.new(); c.tracker = h; origin.add_child(c); _hands.append(c); c.button_pressed.connect(_button.bind(h))
	xr.session_begun.connect(func() -> void:
		if quest: xr.display_refresh_rate = 72.0; Engine.physics_ticks_per_second = 72)
	xr.session_focussed.connect(recenter); xr.pose_recentered.connect(recenter)


func recenter() -> void: XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, false)


func _button(b: String, hand: String) -> void:
	if hand == "right_hand" and b == "ax_button": car.reset()             # A
	elif hand == "right_hand" and b == "by_button": car.place(track.start - 10.5, -3.1); car.lap_on = false # B
	elif hand == "left_hand" and b == "ax_button": recenter()            # X
	elif hand == "left_hand" and b == "by_button": car.autopilot = not car.autopilot # Y


func _rumble(strength: float) -> void:
	for h in _hands: h.trigger_haptic_pulse("haptic", 0.0, strength, 0.12, 0.0)


func _inputs() -> void:
	var keys := {"gas": [KEY_W, KEY_UP], "brake": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "reset": [KEY_R], "restart": [KEY_BACKSPACE], "view": [KEY_C], "auto": [KEY_P]}
	var axes := {"gas": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "brake": [JOY_AXIS_TRIGGER_LEFT, 1.0], "left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0]}
	for a: String in keys:
		InputMap.add_action(a, 0.05)
		for k: Key in keys[a]: var e := InputEventKey.new(); e.physical_keycode = k; InputMap.action_add_event(a, e)
		if axes.has(a): var j := InputEventJoypadMotion.new(); j.axis = axes[a][0]; j.axis_value = axes[a][1]; InputMap.action_add_event(a, j)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("reset"): car.reset()
	elif e.is_action_pressed("restart"): car.place(track.start - 10.5, -3.1); car.lap_on = false
	elif e.is_action_pressed("view"): view = (view + 1) % 3
	elif e.is_action_pressed("auto"): car.autopilot = not car.autopilot


func _process(delta: float) -> void:
	if not car.autopilot:
		var gas := Input.get_action_strength("gas"); var brk := Input.get_action_strength("brake"); var st := Input.get_axis("left", "right")
		if vr:
			gas = maxf(gas, _hands[1].get_float("trigger")); brk = maxf(brk, _hands[0].get_float("trigger"))
			var x := _hands[0].get_vector2("primary").x
			if absf(_hands[1].get_vector2("primary").x) > absf(x): x = _hands[1].get_vector2("primary").x
			if absf(x) > 0.08: st = signf(x) * ((absf(x) - 0.08) / 0.92) ** 1.5
		car.throttle = gas; car.brake = brk; car.steer = move_toward(car.steer, st, delta * (4.0 if absf(st) > absf(car.steer) else 6.0))
	if vr and car.ground != Track.ROAD and car.vel.length() > 8.0: _rumble(0.25 if car.ground == Track.KERB else 0.12)
	world.shade_car(car.position, delta)
	if not vr: _camera(delta)
	_hud.text = "%d km/h   Gang %d\nRunde %s   Letzte %s   Beste %s\n%s" % [int(car.vel.length() * 3.6), car.gear, Car.clock(car.lap_time) if car.lap_on else "ab Startlinie", _t(car.last_lap), _t(car.best_lap),
		"W/S Gas/Bremse · A/D lenken · R zurück auf die Strecke · Rücktaste Neustart · C Kamera · P Autopilot"]


func _t(v: float) -> String: return Car.clock(v) if v > 0.0 else "–"


func _camera(delta: float) -> void:
	match view:
		0: cam.global_transform = car.global_transform * Transform3D(Basis(Vector3.UP, -car.yaw_rate * 0.10), EYE); cam.fov = 74.0
		1:
			var to := car.global_position + car.basis * Vector3(0, 2.0, 6.6); cam.global_position = to if cam.global_position.distance_to(to) > 25.0 else cam.global_position.lerp(to, 1.0 - exp(-delta * 16.0))
			cam.look_at(car.global_position + car.basis * Vector3(0, 0.8, -4)); cam.fov = 66.0
		2:
			if _tv == Vector3.INF or _tv.distance_to(car.position) > 170.0: _tv = track.point(car.s + 110.0, track.at(track.d.wall_l, car.s + 110.0) * -1.0 + 1.5) + Vector3(0, 3.4, 0)
			cam.global_position = _tv; cam.look_at(car.global_position + Vector3(0, 0.4, 0)); cam.fov = clampf(900.0 / _tv.distance_to(car.position), 12.0, 60.0)


func _car_materials() -> void:
	var paint := World.std(Color.WHITE, 0.35, 0.22); paint.vertex_color_use_as_albedo = true; paint.vertex_color_is_srgb = true
	if not quest: paint.clearcoat_enabled = true; paint.clearcoat = 0.8; paint.clearcoat_roughness = 0.05
	var carbon := World.std(Color.WHITE, 0.0, 0.55); carbon.metallic_specular = 0.25; carbon.vertex_color_use_as_albedo = true; carbon.vertex_color_is_srgb = true
	var tyre := World.std(Color.WHITE, 0.0, 0.88); tyre.vertex_color_use_as_albedo = true; tyre.vertex_color_is_srgb = true
	var decal := World.std(Color.WHITE, 0.3, 0.25); decal.albedo_texture = load("res://assets/generated/atlas.png")
	var tail := StandardMaterial3D.new(); tail.albedo_color = Color(1, 0.03, 0.02); tail.emission_enabled = true; tail.emission = Color(1, 0.03, 0.02); tail.emission_energy_multiplier = 3.0
	var mats := {"paint": paint, "carbon": carbon, "tyre": tyre, "decal": decal, "light": tail, "metal": World.std(Color(0.5, 0.5, 0.52), 0.9, 0.3), "mirror": World.std(Color(0.85, 0.87, 0.9), 1.0, 0.03), "screen": World.std(Color(0.005, 0.007, 0.01), 0.0, 0.2)}
	car.leds = ShaderMaterial.new(); car.leds.shader = load("res://shaders/led.gdshader"); mats["led"] = car.leds
	for n: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		for i in n.mesh.get_surface_count():
			var k := n.mesh.surface_get_material(i); if k: n.set_surface_override_material(i, mats.get(k.resource_name))
	var blob := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(3.2, 7.4); blob.mesh = q; var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/blob.gdshader"); blob.material_override = bm; blob.position = Vector3(0, 0.03, -0.2); car.add_child(blob)
