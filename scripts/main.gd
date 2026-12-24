extends Node3D
## Einstieg: Grafikprofil, Headset, Eingabe, Kameras, Anzeige.
## Argumente nach "--": --quest (Quest-Profil am Desktop), --day (Abendlicht), --autopilot, --solo (ohne Gegner), --novr, --test=<Name aus tests/>

const EYE := Vector3(0, 0.80, 0.14)
const HELMET := Vector3(0, 1.36, 0.92)

var track := Track.new()
var world := World.new()
var car := Car.new()
var quest := OS.has_feature("android")
var vr := false
var night := true
var rivals: Array[Rival] = []
var field := Field.new()
var map := MiniMap.new()
var view := 0 ## 0 Cockpit, 1 Helmkamera, 2 Verfolger, 3 Fernsehkamera
var cam := Camera3D.new()
var _rear := Camera3D.new()
var origin := XROrigin3D.new()
var _hands: Array[XRController3D] = []
var _hud := Label.new()
var _help := Label.new()
var _note := Label.new()
var menu := Menu.new()
var _dash := Dash.new()
var _args := OS.get_cmdline_user_args()
var _tv := Vector3.INF
var _fade: Tween


func _ready() -> void:
	quest = quest or "--quest" in _args
	night = not quest and "--day" not in _args # shortcut: Quest hat noch kein gebackenes Nachtlicht
	var asked := Keys.read(); Keys.apply()
	add_child(world); world.setup(track, quest, night)
	car.process_priority = -1 # erst das Auto bewegen, dann die Kamera setzen: sonst hängt sie bei Tempo einen Meter zurück
	car.track = track; car.night = night; car.model = "car_quest" if quest else "car"; add_child(car); car.place(track.start - 10.5, -3.1); _blob(car)
	if night: _mirrors()
	if "--solo" not in _args: _rivals()
	car.autopilot = "--autopilot" in _args
	car.lap_done.connect(func(t: float, best: bool) -> void: print("RUNDE %s%s" % [Car.clock(t), " (Bestzeit)" if best else ""]))
	car.bump.connect(_rumble)
	_start_vr()
	if vr: view = 0
	cam.near = 0.03; cam.far = 9000.0; cam.fov = 72.0; add_child(cam); cam.current = not vr
	var layer := CanvasLayer.new(); add_child(layer); layer.add_child(_hud); layer.visible = not vr
	_hud.position = Vector2(28, 20); _hud.add_theme_font_size_override("font_size", 24); _hud.add_theme_constant_override("outline_size", 6); _hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	var box := StyleBoxFlat.new(); box.bg_color = Color(0.01, 0.015, 0.03, 0.82); box.set_corner_radius_all(10); box.set_content_margin_all(18)
	_help.tab_stops = PackedFloat32Array([200.0]); _help.add_theme_font_size_override("font_size", 20); _help.add_theme_stylebox_override("normal", box); layer.add_child(_help)
	_help.position = Vector2(28, 80); _show_help()
	_dash.car = car; _dash.dots = true; _dash.size = Dash.SIZE; _dash.scale = Vector2.ONE * 0.42; layer.add_child(_dash); _dash.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); _dash.position = get_viewport().get_visible_rect().size - Dash.SIZE * 0.42 - Vector2(24, 24)
	map.track = track; map.car = car; map.rivals = rivals; map.field = field if rivals else null
	if vr or quest: _map_panel()
	else: layer.add_child(map); map.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 20)
	layer.add_child(_note); _note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); _note.offset_left = -300; _note.offset_right = 300; _note.offset_top = 120; _note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_font_size_override("font_size", 40); _note.add_theme_constant_override("outline_size", 10); _note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	if not vr and not quest and not "--test" in " ".join(_args) and Engine.get_write_movie_path() == "": Prefs.screen(get_window())
	menu.car = car; add_child(menu); menu.restart.connect(restart); menu.level_changed.connect(_strength); menu.keys_changed.connect(_show_help); Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if not asked and not vr and not "--autopilot" in _args and not "--test" in " ".join(_args): menu.bind()
	for a in _args:
		if a.begins_with("--test="): var t: Node = load("res://tests/%s.gd" % a.get_slice("=", 1)).new(); t.set("main", self); add_child(t)


## Tastenhilfe: acht Sekunden zeigen, dann ausblenden.
func _show_help() -> void:
	var k := func(a: String) -> String: return Keys.label(Keys.map[a])
	_help.text = "%s\tGas\n%s\tBremse\n%s / %s\tLenken\n%s / %s\tHoch / runter schalten, am Ende von Gelb hoch\n%s im Stand, 1. Gang\tRückwärtsgang\n%s\tKamera\n%s\tZurück auf die Strecke\nRücktaste\tNeustart\nF1\tTasten ändern\nH\tDiese Hilfe\nEsc\tMenü und Beenden" % [k.call("gas"), k.call("brake"), k.call("left"), k.call("right"), k.call("shift_up"), k.call("shift_down"), k.call("shift_down"), k.call("view"), k.call("reset")]
	if _fade: _fade.kill()
	_help.modulate.a = 1.0; _fade = create_tween(); _fade.tween_interval(8.0); _fade.tween_property(_help, "modulate:a", 0.0, 0.8)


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


## Echtes Rückspiegelbild: eine Kamera hinter dem Auto, beide Spiegel zeigen je eine Hälfte.
func _mirrors() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(768, 160); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp); _rear.fov = 13.0; _rear.near = 0.1; _rear.far = 1500.0
	var env: Environment = world.env.duplicate(); env.ssr_enabled = false; env.ssao_enabled = false; env.volumetric_fog_enabled = false; env.glow_enabled = false; _rear.environment = env; vp.add_child(_rear)
	for m in car.skin.mats: m.set_shader_parameter("rear", vp.get_texture()); m.set_shader_parameter("has_rear", 1.0)


## In der Brille ist die Karte eine kleine Tafel im Cockpit, keine Einblendung vor den Augen
func _map_panel() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(MiniMap.SIZE); vp.disable_3d = true; vp.transparent_bg = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp); vp.add_child(map)
	var q := MeshInstance3D.new(); var m := QuadMesh.new(); m.size = Vector2(0.13, 0.13); q.mesh = m; var k := StandardMaterial3D.new(); k.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; k.albedo_texture = vp.get_texture(); k.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	q.material_override = k; q.position = Vector3(0.27, 0.60, -0.52); q.rotation = Vector3(-0.35, -0.35, 0); q.name = "Karte"; car.add_child(q)


func aim_mirrors() -> void: _rear.global_transform = car.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.95, 2.9))


func _rivals() -> void:
	var data := Prefs.data("drivers"); field.cars.append(car); car.field = field
	for w: Dictionary in data.fahrer:
		var r := Rival.new(); r.who = w; r.setup(track, night, "car_quest", Color(w.farbe[0], w.farbe[1], w.farbe[2]), Color(w.akzent[0], w.akzent[1], w.akzent[2])); add_child(r); rivals.append(r); field.cars.append(r); r.field = field; _blob(r)
	_strength(); _grid()


## Können der Gegner nach Einstellung, Zufall je Rennen neu
func _strength() -> void:
	var level: String = Prefs.get_("gegner_staerke"); var seed_ := int(Time.get_unix_time_from_system())
	for a in _args:
		if a.begins_with("--seed="): seed_ = int(a.get_slice("=", 1))
		if a.begins_with("--staerke="): level = a.get_slice("=", 1)
	for r in rivals: r.drive_as(r.who, Prefs.data("drivers").staerke[level], seed_)


## Startplätze hinter der Linie, versetzt links und rechts. Platz 0 steht vorn.
func _slot(c: Vehicle, i: int) -> void:
	c.place(track.start - 10.5 - 8.0 * i, -3.1 if i % 2 == 0 else 3.1); c.gone = -10.5 - 8.0 * i


## Das eigene Auto startet hinten, davor die Gegner
func _grid() -> void:
	for i in rivals.size(): _slot(rivals[i], i); rivals[i].go = false; rivals[i].offset = rivals[i].x - track.at(track.d.line, rivals[i].s)
	_slot(car, rivals.size())


func restart() -> void: _grid(); car.lap_on = false


func recenter() -> void: XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, false)


func _button(b: String, hand: String) -> void:
	if b == "grip_click": _shift(hand == "right_hand")                    # Griffe schalten: rechts hoch, links runter
	elif hand == "right_hand" and b == "ax_button": car.reset()             # A
	elif hand == "right_hand" and b == "by_button": restart() # B
	elif hand == "left_hand" and b == "ax_button": recenter()            # X
	elif hand == "left_hand" and b == "by_button": car.autopilot = not car.autopilot # Y


func _rumble(strength: float) -> void:
	for h in _hands: h.trigger_haptic_pulse("haptic", 0.0, strength, 0.12, 0.0)


func _shift(up: bool) -> void: car.gears.shift(up, car.vel.dot(Vector2.from_angle(car.yaw)))


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("reset"): car.reset()
	elif e.is_action_pressed("restart"): restart()
	elif e.is_action_pressed("view"): view = (view + 1) % 4
	elif e.is_action_pressed("help"): _show_help()
	elif e.is_action_pressed("shift_up"): _shift(true)
	elif e.is_action_pressed("shift_down"): _shift(false)
	elif e.is_action_pressed("menu"): menu.pause()
	elif e.is_action_pressed("keys"): menu.bind()
	elif e.is_action_pressed("auto"): car.autopilot = not car.autopilot


func _process(delta: float) -> void:
	if not car.autopilot:
		var gas := Input.get_action_strength("gas"); var brk := Input.get_action_strength("brake"); var st := Input.get_axis("left", "right")
		if vr:
			gas = maxf(gas, _hands[1].get_float("trigger")); brk = maxf(brk, _hands[0].get_float("trigger"))
			var x := _hands[0].get_vector2("primary").x
			if absf(_hands[1].get_vector2("primary").x) > absf(x): x = _hands[1].get_vector2("primary").x
			if absf(x) > 0.08: st = signf(x) * ((absf(x) - 0.08) / 0.92) ** 1.5
		car.throttle = move_toward(car.throttle, gas, delta * 6.0); car.brake = move_toward(car.brake, brk, delta * 7.0) # Tasten weich, Trigger kaum verzögert
		car.steer = move_toward(car.steer, st, delta * (3.2 if absf(st) > absf(car.steer) else 5.0))
	if vr and car.ground != Track.ROAD and car.vel.length() > 8.0: _rumble(0.25 if car.ground == Track.KERB else 0.12)
	for r in rivals:
		if car.vel.length() > 1.0: r.go = true
		r.show_pose(delta)
	world.shade_car(car.position, delta); world.follow(car.position); car.show_helmet(view != 0)
	if vr: aim_mirrors()
	else: _camera(delta); world.post(cam, car, rivals, delta)
	map.visible = Prefs.get_("minikarte")
	_dash.visible = view != 0; _note.text = car.note; _note.modulate = Color(Dash.GREEN if car.note_good else Dash.YELLOW, clampf(car.note_t * 3.0, 0.0, 1.0))
	_hud.text = ("Platz %d / %d   " % [field.rank(car), field.cars.size()] if rivals else "") + "Runde %s   Letzte %s   Beste %s" % [Car.clock(car.lap_time) if car.lap_on else "ab Startlinie", _t(car.last_lap), _t(car.best_lap)]


func _t(v: float) -> String: return Car.clock(v) if v > 0.0 else "–"


func _camera(delta: float) -> void:
	aim_mirrors()
	match view:
		0: cam.global_transform = car.global_transform * Transform3D(Basis(Vector3.UP, -car.yaw_rate * 0.10), EYE); cam.fov = 74.0
		1: cam.global_transform = car.global_transform * Transform3D(Basis(Vector3.UP, -car.yaw_rate * 0.08) * Basis(Vector3.RIGHT, -0.20), HELMET + Vector3(0, car.jolt * 0.4, 0)); cam.fov = 58.0
		2:
			var to := car.global_position + car.basis * Vector3(0, 2.0, 6.6); cam.global_position = to if cam.global_position.distance_to(to) > 25.0 else cam.global_position.lerp(to, 1.0 - exp(-delta * 16.0))
			cam.look_at(car.global_position + car.basis * Vector3(0, 0.8, -4)); cam.fov = 66.0
		3:
			if _tv == Vector3.INF or _tv.distance_to(car.position) > 170.0: _tv = track.point(car.s + 110.0, track.at(track.d.wall_l, car.s + 110.0) * -1.0 + 1.5) + Vector3(0, 3.4, 0)
			cam.global_position = _tv; cam.look_at(car.global_position + Vector3(0, 0.4, 0)); cam.fov = clampf(900.0 / _tv.distance_to(car.position), 12.0, 60.0)


func _blob(to: Node3D) -> void:
	var blob := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(3.2, 7.4); blob.mesh = q; var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/blob.gdshader"); blob.material_override = bm; blob.position = Vector3(0, 0.03, -0.2); to.add_child(blob)
