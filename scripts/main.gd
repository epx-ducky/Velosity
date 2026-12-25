extends Node3D
## Einstieg: Grafikprofil, Headset, Eingabe, Kameras, Anzeige.
## Argumente nach "--": --quest (Quest-Profil am Desktop), --day (Abendlicht), --autopilot, --solo (ohne Gegner), --novr, --test=<Name aus tests/>

const EYE := Vector3(0, 0.80, 0.14)
const HELMET := Vector3(0, 1.36, 0.92)

static var back := false ## nach einem Streckenwechsel gleich zurück auf die Rennseite
var track := Track.new(TrackInfo.chosen())
var world := World.new()
var car := Car.new()
var quest := OS.has_feature("android")
var vr := false
var night := true
var rivals: Array[Rival] = []
var field := Field.new()
var map := MiniMap.new()
var view := 0 ## Im Spiel immer 0 = Cockpit. 1 Helmkamera, 2 Verfolger und 3 Fernsehkamera nur für Bilder aus Tests
var cam := Camera3D.new()
var _rear := Camera3D.new()
var goggles: Vr ## nur in der Brille
var _hud := Label.new()
var _help := Label.new()
var _note := Label.new()
var menu := Menu.new()
var _dash := Dash.new()
var _args := OS.get_cmdline_user_args()
var _test := "--test" in " ".join(_args)
var _tv := Vector3.INF
var _fade: Tween
var _layer := CanvasLayer.new()
var mode := "rennen" ## "rennen" oder "frei"
var laps := 0 ## Rennrunden, 0 = ohne Ziel
var _helped := false ## Autopilot war in diesem Rennen an, der Sieg zählt dann nicht
var _timed := false ## Rennen aus dem Menü mit Ziel
var _clock := 0.0 ## Rennzeit seit dem Losfahren
var _finish := {} ## Auto -> Zeit im Ziel
var _orbit := 0.0
var wreck := Wreck.new()
var weather := Weather.new()
var drs := Drs.new(track)
var form := Formation.new()
var pit := Pit.new()
var _night := ColorRect.new() ## alles schwarz nach dem tödlichen Aufprall
var _shot := [] ## geglättete Kameraeinstellung im Hauptmenü
const SHOTS := { ## Winkel (0 = von vorn), Höhe, Abstand, Schwenk, Blick neben das Auto, Öffnung
	"start": [0.66, 1.0, 6.9, 0.18, -1.15, 46.0], "heck": [2.72, 1.75, 7.9, 0.14, -1.15, 50.0], "seite": [1.35, 0.9, 6.6, 0.16, -1.9, 46.0], "weit": [2.95, 6.5, 17.0, 0.10, 0.0, 52.0], "gegner": [0.80, 1.15, 6.6, 0.12, -1.5, 46.0]}


func _ready() -> void:
	quest = quest or "--quest" in _args
	night = "--day" not in _args
	Keys.read(); Keys.apply()
	add_child(world); world.setup(track, quest, night)
	car.process_priority = -1 # erst das Auto bewegen, dann die Kamera setzen: sonst hängt sie bei Tempo einen Meter zurück
	car.track = track; car.night = night; car.model = "car_quest" if quest else "car"; add_child(car); car.place(track.start - 10.5, -3.1); _blob(car)
	if night and not quest: _mirrors()
	if "--solo" not in _args: _rivals()
	field.drs = drs; car.drs = drs; for r in rivals: r.drs = drs
	world.add_child(drs.signs())
	wreck.track = track; wreck.cam = cam; add_child(wreck); wreck.watch(car, car.skin, car._wheels); car.broke.connect(_hurt)
	for r in rivals: wreck.watch(r, r.skin, r._wheels)
	var teams: Array[Color] = []; for w: Dictionary in Prefs.data("drivers").fahrer: teams.append(Color(w.farbe[0], w.farbe[1], w.farbe[2]))
	teams.append(car.skin.tint[1]); add_child(pit); pit.setup(track, teams); pit.field = field; pit.told.connect(func(t: String, good: bool) -> void: _tell(t, good, 3.5))
	add_child(form); form.setup(track, night); form.panel.visible = false; form.started.connect(func() -> void: car.lap_on = false; car._half_way = false; _tell("Los!", true, 1.2))
	world.add_child(weather); weather.setup(world); weather.cars.append(car); weather.cars.append_array(rivals); set_weather(Weather.chosen(), false)
	car.autopilot = "--autopilot" in _args
	car.lap_done.connect(func(t: float, best: bool) -> void: print("RUNDE %s%s" % [Car.clock(t), " (Bestzeit)" if best else ""]); _keep_best(t))
	car.bump.connect(func(v: float) -> void: if vr: goggles.knock(v))
	_start_vr()
	if vr: view = 0
	cam.near = 0.03; cam.far = 9000.0; cam.fov = 72.0; add_child(cam); cam.current = not vr
	var layer := _layer; add_child(layer); layer.add_child(_hud); layer.visible = not vr
	for l: Label in [_hud, _help, _note]: l.add_theme_font_override("font", Look.strong)
	_hud.position = Vector2(28, 16); _hud.add_theme_font_size_override("font_size", 30); _hud.add_theme_constant_override("outline_size", 6); _hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	var box := StyleBoxFlat.new(); box.bg_color = Color(0.01, 0.015, 0.03, 0.82); box.set_corner_radius_all(10); box.set_content_margin_all(18)
	_help.tab_stops = PackedFloat32Array([200.0]); _help.add_theme_font_size_override("font_size", 23); _help.add_theme_stylebox_override("normal", box); layer.add_child(_help)
	_help.position = Vector2(28, 80); _show_help()
	_dash.car = car; _dash.dots = true; _dash.size = Dash.SIZE; _dash.scale = Vector2.ONE * 0.42; layer.add_child(_dash); _dash.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); _dash.position = get_viewport().get_visible_rect().size - Dash.SIZE * 0.42 - Vector2(24, 24)
	map.track = track; map.car = car; map.rivals = rivals; map.field = field if rivals else null
	if vr or quest: _map_panel()
	else: layer.add_child(map); map.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 20)
	layer.add_child(form.panel); form.panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE, 70)
	layer.add_child(_note); _note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); _note.offset_left = -800; _note.offset_right = 800; _note.offset_top = 168; _note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_font_size_override("font_size", 40); _note.add_theme_constant_override("outline_size", 10); _note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	if not vr and not quest and not "--test" in " ".join(_args) and Engine.get_write_movie_path() == "": Prefs.screen(get_window())
	world.quality(Prefs.get_("grafik"), get_viewport()); CarSound.levels()
	menu.car = car; menu.world = world; menu.stage = _showcase; menu.hud = null if vr else _layer; menu.holder = self
	var dark := CanvasLayer.new(); dark.layer = 9; add_child(dark); dark.add_child(_night); _night.color = Color.BLACK; _night.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _night.mouse_filter = Control.MOUSE_FILTER_IGNORE; _night.visible = false
	if vr: goggles.adopt(_hud, _note, form.panel)
	else: add_child(menu)
	menu.begin.connect(begin); menu.leave.connect(_to_menu); menu.other_track.connect(func() -> void: back = true; get_tree().reload_current_scene()); menu.look_changed.connect(func() -> void: world.quality(Prefs.get_("grafik"), get_viewport()); CarSound.levels())
	menu.restart.connect(restart); menu.level_changed.connect(_strength); menu.weather_changed.connect(set_weather); menu.keys_changed.connect(_show_help); Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if (vr or not quest) and not "--autopilot" in _args and not "--test" in " ".join(_args): _to_menu(); (menu.race if back else menu.home).call(); back = false
	for a in _args:
		if a.begins_with("--test="): var t: Node = load("res://tests/%s.gd" % a.get_slice("=", 1)).new(); t.set("main", self); add_child(t)


## Tastenhilfe: acht Sekunden zeigen, dann ausblenden.
func _show_help() -> void:
	var k := func(a: String) -> String: return Keys.label(Keys.map[a])
	_help.text = "%s\tGas\n%s\tBremse\n%s / %s\tLenken\n%s / %s\tHoch / runter schalten, am Ende von Gelb hoch\n%s im Stand, 1. Gang\tRückwärtsgang\n%s\tHeckflügel auf und zu (DRS), wenn am Lenkrad DRS grün ist\n%s\tZurück auf die Strecke\n%s\tTempo 80 in der Boxengasse\n%s\tReifen für den Stopp wählen\nRücktaste\tNeustart\nF1\tTasten ändern\nH\tDiese Hilfe\nEsc\tMenü und Beenden" % [k.call("gas"), k.call("brake"), k.call("left"), k.call("right"), k.call("shift_up"), k.call("shift_down"), k.call("shift_down"), k.call("drs"), k.call("reset"), k.call("limiter"), k.call("tyre")]
	if _fade: _fade.kill()
	_help.modulate.a = 1.0; _fade = create_tween(); _fade.tween_interval(8.0); _fade.tween_property(_help, "modulate:a", 0.0, 0.8)


func _start_vr() -> void:
	var xr := XRServer.find_interface("OpenXR") as OpenXRInterface if not Vr.fake else null
	if not Vr.fake and ("--novr" in _args or xr == null or not (xr.is_initialized() or xr.initialize())): return
	vr = true; goggles = Vr.new(); add_child(goggles); goggles.start(self, xr); wreck.cam = goggles.head # sonst fehlen Funken und Feuer weit weg vom Start
	if xr: get_viewport().use_xr = true; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)


## Echtes Rückspiegelbild: eine Kamera hinter dem Auto, beide Spiegel zeigen je eine Hälfte.
func _mirrors() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(768, 160); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp); _rear.fov = 13.0; _rear.near = 0.1; _rear.far = 1500.0
	_mirror_air(); vp.add_child(_rear)
	for m in car.skin.mats: m.set_shader_parameter("rear", vp.get_texture()); m.set_shader_parameter("has_rear", 1.0)


func _mirror_air() -> void:
	var env: Environment = world.env.duplicate(); env.ssr_enabled = false; env.ssao_enabled = false; env.volumetric_fog_enabled = false; env.glow_enabled = false; _rear.environment = env


## In der Brille ist die Karte eine kleine Tafel im Cockpit, keine Einblendung vor den Augen
func _map_panel() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(MiniMap.SIZE); vp.disable_3d = true; vp.transparent_bg = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp); vp.add_child(map)
	var q := MeshInstance3D.new(); var m := QuadMesh.new(); m.size = Vector2(0.13, 0.13); q.mesh = m; var k := StandardMaterial3D.new(); k.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; k.albedo_texture = vp.get_texture(); k.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	q.material_override = k; q.position = Vector3(0.27, 0.60, -0.52); q.rotation = Vector3(-0.35, -0.35, 0); q.name = "Karte"; car.add_child(q)


func aim_mirrors() -> void: _rear.global_transform = car.global_transform * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.035), Vector3(0, 1.045, 0.98)) # über der Motorhaube: wie im echten Spiegel ist der Heckflügel mit im Bild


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
	for i in rivals.size(): rivals[i].grip_k = 1.0 + Tuning.D.gegner.halt * Tuning.season(); rivals[i].drive_as(Tuning.rival(Prefs.data("drivers").fahrer[i]), Prefs.data("drivers").staerke[level], seed_) # mit jedem Sieg etwas stärker


## Startplätze hinter der Linie, versetzt links und rechts. Platz 0 steht vorn.
func _slot(c: Vehicle, i: int) -> void:
	c.place(track.start - 10.5 - 8.0 * i, -3.1 if i % 2 == 0 else 3.1); c.gone = -10.5 - 8.0 * i


## Das eigene Auto startet hinten, davor die Gegner
func _grid() -> void:
	for i in rivals.size(): _slot(rivals[i], i); rivals[i].go = false; rivals[i].offset = rivals[i].x - track.at(track.d.line, rivals[i].s)
	drs.begin("immer" if mode == "frei" else str(Prefs.get_("drs"))); _slot(car, rivals.size()); form.stop(); pit.stop()
	_wake(); wreck.clear(); car.mend(); Vehicle.harm = 1.0; Vehicle.mild = track.corner_after_start(int(Vehicle.H.start_bis_kurve)) + 60.0 if mode == "rennen" else -INF
	for r in rivals: r.mend()


func restart() -> void: laps = int(Prefs.get_("runden")) if _timed else 0; _field(mode == "rennen"); _grid();  car.lap_on = false; _clock = 0.0; _helped = false; Tuning.fresh = 0; _finish.clear(); _strength(); car.autopilot = car.autopilot and mode != "rennen" or "--autopilot" in _args; _formation()


## Rennen aus dem Menü: Aufwärmrunde oder gleich die Ampel. Freies Fahren beginnt mit kalten Reifen.
func _formation() -> void:
	if mode == "frei": pit.begin([car] as Array[Vehicle], car, 0); car.tyres.fill(Tyres.D.kalt); return
	if not _timed: return
	var row: Array[Vehicle] = []; if field.cars.size() > 1: row.assign(rivals)
	row.append(car); var lap: bool = Prefs.get_("aufwaermrunde"); pit.begin(row, car, laps); car.next_tyre = Tyres.suited() if Tyres.suited() else "mittel"; form.begin(row, car, lap); form.panel.visible = not lap
	if lap: _tell("Aufwärmrunde: Schlangenlinien fahren und bremsen, bis die Reifen grün sind", true, 7.0)


func _tell(t: String, good: bool, sec: float) -> void: car.note = t; car.note_good = good; car.note_t = sec


## Aus dem Menü losfahren
func begin(kind: String) -> void:
	mode = kind; _timed = kind == "rennen"; view = 0; car.last_lap = 0.0; car.best_lap = 0.0; car._best_marks = PackedFloat32Array()
	_field(kind == "rennen"); restart(); _show_help(); cam.current = not vr


## Gegner auf die Strecke stellen oder ganz wegnehmen
func _field(on: bool) -> void:
	if rivals.is_empty(): return
	field.cars.assign([car]); if on: field.cars.append_array(rivals)
	for r in rivals: r.visible = on


## Zurück in die Startaufstellung, die Kamera führt dann das Menü
func _to_menu() -> void: mode = "rennen"; _timed = false; _field(true); car.autopilot = false; restart(); car._pose(1.0); car._feedback(0.0); car.show_helmet(true); _shot = []


## Langsame Fahrt um das eigene Auto oder den gewählten Gegner
func _showcase(delta: float) -> void:
	_orbit += delta; var to: Array = SHOTS[menu.shot].duplicate(); var who: Node3D = rivals[menu.driver] if menu.driver >= 0 and menu.driver < rivals.size() else car
	var at := who.global_position; to.append_array([at.x, at.y, at.z]); if _shot.is_empty(): _shot = to
	for i in to.size(): _shot[i] = lerpf(_shot[i], to[i], 1.0 - exp(-delta * 3.2))
	var a: float = _shot[0] + sin(_orbit * 0.13) * _shot[3]; var p := Vector3(_shot[6], _shot[7], _shot[8]); var b := car.global_basis; var side: Vector3 = b * Vector3(sin(a), 0, -cos(a)) * _shot[2]
	cam.global_position = p + side + Vector3(0, _shot[1] + sin(_orbit * 0.17) * 0.12, 0); var right: Vector3 = -side.cross(Vector3.UP).normalized(); cam.look_at(p + Vector3(0, 0.5, 0) + right * _shot[4]); cam.fov = _shot[5]
	world.follow(p); world.post(cam, car, rivals, maxf(delta, 0.05)); aim_mirrors(); weather.advance(delta, cam.global_transform, false)


## Rennzeit, Zieldurchfahrt und Ergebnis
func _race(delta: float) -> void:
	if form.phase in ["runde", "ampel"]: return
	_helped = _helped or car.autopilot
	if _clock > 0.0 or form.phase == "los" or car.vel.length() > 1.0: _clock += delta
	for c in field.cars:
		if not _finish.has(c) and c.gone >= laps * track.length: _finish[c] = _clock + c.penalty
	if not _finish.has(car) or _clock < _finish[car]: return # Strafsekunden absitzen
	var list := field.order(); list.sort_custom(func(a: Vehicle, b: Vehicle) -> bool: return _finish.get(a, INF) < _finish.get(b, INF) if _finish.has(a) or _finish.has(b) else a.gone > b.gone); var rows := []
	for i in list.size():
		var c := list[i]; var t: String = "Ausgefallen" if c.out else "+%d m" % maxi(1, int(car.gone - c.gone)) if not _finish.has(c) else Car.clock(_finish[c]) if i == 0 else "+%.1f s" % (_finish[c] - _finish[list[0]]); rows.append([i + 1, (c as Rival).who.name if c is Rival else "Du", t.replace(".", ",") if i else t, c == car, (c as Rival).colour if c is Rival else Look.ACCENT])
	for r in rivals:
		if r not in field.cars: rows.append([rows.size() + 1, r.who.name, "Ausgefallen", false, r.colour])
	if list[0] == car and not car.out and not _helped: Tuning.win()
	laps = 0; menu.result(rows, "%d Runden in %s, schnellste Runde %s" % [int(Prefs.get_("runden")), Car.clock(_finish[car]), _t(car.best_lap)])


## Meldung zum eigenen Schaden
func _hurt(what: String, _at: Vector3, _dv: float) -> void:
	if car.dead and what != "tod": return
	var t: String = {"vorn": "Frontflügel beschädigt: weniger Halt in Kurven", "hinten": "Heckflügel beschädigt: weniger Halt in Kurven", "aufhaengung": "Aufhängung verbogen: Auto zieht nach " + ("rechts" if car.pull > 0.0 else "links"), "aus": "Totalschaden"}.get(what, "")
	if t: _tell(t, false, 3.0)
	if what == "tod": # im selben Bild schwarz und still, ohne Feuer und Meldung
		car.note_t = 0.0; _night.visible = not vr; if vr: goggles.blackout(4.0)
		for b in ["Motor", "Effekte"]: AudioServer.set_bus_mute(AudioServer.get_bus_index(b), true)


## Nach einem Feuerball oder dem Schwarz zurück ins Spiel
func _wake() -> void:
	_night.visible = false; for b in ["Motor", "Effekte"]: AudioServer.set_bus_mute(AudioServer.get_bus_index(b), false)


## Ausgefallene Gegner nach einer Weile bergen, beim eigenen Auto nach dem Ausrollen die Ausfallseite zeigen
func _losses() -> void:
	for r in rivals:
		if r.out and r.visible and r.out_t > Vehicle.H.bergen_nach and mode == "rennen": field.cars.erase(r); r.visible = false; wreck.drop(r)
	if not car.out or car.out_t < (4.0 if car.dead else 3.6 if car.burnt else 2.5) or car.vel.length() > 1.0 and car.out_t < (4.0 if car.burnt else 6.0): return
	if quest and not vr:
		if car.out_t > 5.0: restart()
	elif not _test: menu.retired(mode, "tod" if car.dead else "feuer" if car.burnt else "")


## Beste selbst gefahrene Runde je Strecke merken
func _keep_best(t: float) -> void:
	if car.autopilot or car.lap_bad: return
	var id: String = track.info.id; var b: Dictionary = (Prefs.get_("bestzeiten") as Dictionary).duplicate()
	if t < b.get(id, INF): b[id] = t; Prefs.put("bestzeiten", b)


func _shift(up: bool) -> void: car.gears.shift(up, car.vel.dot(Vector2.from_angle(car.yaw)))


## Heckflügel auf oder zu, sonst sagen, warum er zu bleibt
func _flap() -> void:
	var no := drs.why(car)
	if car.flap_open: car.flap_open = false
	elif no: _tell(no, false, 1.8)
	else: car.flap_open = true


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("reset"):
		if mode == "frei" and not car.burnt: car.mend(); wreck.clear() # allein auf der Strecke repariert R das Auto
		if not car.out: car.reset()
	elif e.is_action_pressed("restart"): restart()
	elif e.is_action_pressed("help"): _show_help()
	elif e.is_action_pressed("shift_up"): _shift(true)
	elif e.is_action_pressed("drs"): _flap()
	elif e.is_action_pressed("shift_down"): _shift(false)
	elif e.is_action_pressed("limiter"): car.limiter = not car.limiter
	elif e.is_action_pressed("tyre"): var k: Array = Pit.D.sorten.keys(); car.next_tyre = k[(k.find(car.next_tyre) + 1) % k.size()]; _tell("Nächster Stopp: %s" % Pit.D.sorten[car.next_tyre].name, true, 1.6)
	elif e.is_action_pressed("menu"): menu.pause()
	elif e.is_action_pressed("keys") and not vr: menu.bind()
	elif e.is_action_pressed("auto"): car.autopilot = not car.autopilot


func _process(delta: float) -> void:
	if not car.autopilot and not vr:
		var gas := Input.get_action_strength("gas"); var brk := Input.get_action_strength("brake"); var st := Input.get_axis("left", "right")
		car.throttle = move_toward(car.throttle, gas, delta * 6.0); car.brake = move_toward(car.brake, brk, delta * 7.0) # Tasten weich, Trigger kaum verzögert
		car.steer = move_toward(car.steer, st, delta * (3.2 if absf(st) > absf(car.steer) else 5.0))
	var before := form.phase; var parked := car.pilot.is_valid(); form.advance(delta)
	if form.phase in ["", "los"]: pit.advance(delta)
	if form.phase == "ampel" and before == "runde": form.panel.visible = true; _tell("Startaufstellung", true, 2.0)
	elif car.pilot.is_valid() and not parked: _tell("Startaufstellung: dein Auto parkt selbst ein", true, 4.0)
	car.beat = weather.clock
	for r in rivals:
		r.beat = weather.clock
		if car.vel.length() > 1.0 and form.phase == "": r.go = true
		r.show_pose(delta)
	world.shade_car(car.position, delta); world.follow(car.position); car.show_helmet(view != 0)
	if vr: aim_mirrors()
	else: _camera(delta); world.post(cam, car, rivals if mode == "rennen" else ([] as Array[Rival]), delta, car.rush if view < 3 else 0.0, _visor())
	weather.advance(delta, goggles.head.global_transform if vr else cam.global_transform, true); map.visible = Prefs.get_("minikarte")
	if laps: _race(delta)
	_losses()
	_dash.visible = view != 0; _note.text = car.note; _note.modulate = Color(Dash.GREEN if car.note_good else Dash.YELLOW, clampf(car.note_t * 3.0, 0.0, 1.0))
	_hud.text = ("Platz %d / %d   " % [field.rank(car), rivals.size() + 1] if rivals and mode == "rennen" else "") + ("Aufwärmrunde, höchstens %d km/h   " % roundi(Formation.W.hinten * 3.6) if form.phase == "runde" else "Runde %d von %d   " % [clampi(int(car.gone / track.length) + 1, 1, laps), laps] if laps else "") + ("" if form.phase in ["runde", "ampel"] else "Zeit %s   Letzte %s   Beste %s" % [Car.clock(car.lap_time) if car.lap_on else "ab Startlinie", _t(car.last_lap), _t(car.best_lap)])
	if form.phase in ["", "los"] and not pit.plans.is_empty(): _hud.text += "   Reifen %s%s" % [Pit.D.sorten[car.tyres.kind].name, ", noch %d %%" % maxi(0, roundi(100.0 - 100.0 * car.tyres.wear.max())) if laps else ""]


## Tropfen auf dem Visier, nur auf dem Bildschirm und nur aus der Sicht des Fahrers
func _visor() -> float: return clampf(weather.W.regen * 0.8 + weather.veil * 0.6, 0.0, 1.0) * (1.0 - weather._cover) if view < 2 else 0.0


## Wetterlage für die ganze Strecke: Licht, Regen, Halt und der Tempoplan der Gegner
func set_weather(k: String, reifen := true) -> void:
	weather.change(k); var all: Array[CarSkin] = [car.skin]; for r in rivals: all.append(r.skin)
	for s in all: for m in s.mats: for q: String in World.car_light: m.set_shader_parameter(q, World.car_light[q])
	for c: Vehicle in weather.cars: var t := Tyres.suited() if Tyres.suited() else "mittel"; c.tyres.fit(t, INF); c.get("skin").compound(t)
	if _rear.environment: _mirror_air()
	if reifen: _strength(); world.quality(Prefs.get_("grafik"), get_viewport()); pit.stop()


func _t(v: float) -> String: return Car.clock(v) if v > 0.0 else "–"


## Zittern der Kamera, wächst mit dem Tempo
func _tremble(much: float) -> Transform3D:
	var b := car.buzz * much; return Transform3D(Basis.from_euler(Vector3(b.y * 0.0030, b.x * 0.0016, b.z * 0.0034)), Vector3(b.x * 0.002, b.z * 0.003, 0))


func _camera(delta: float) -> void:
	aim_mirrors()
	match view:
		0: cam.global_transform = car.global_transform * Transform3D(Basis(Vector3.UP, -car.yaw_rate * 0.10), EYE) * _tremble(1.0); cam.fov = 74.0 + 11.0 * car.rush
		1: cam.global_transform = car.global_transform * Transform3D(Basis(Vector3.UP, -car.yaw_rate * 0.08) * Basis(Vector3.RIGHT, -0.20), HELMET + Vector3(0, car.jolt * 0.4, 0)) * _tremble(0.8); cam.fov = 58.0 + 9.0 * car.rush
		2:
			var to := car.global_position + car.basis * Vector3(0, 2.0, 6.6); cam.global_position = to if cam.global_position.distance_to(to) > 25.0 else cam.global_position.lerp(to, 1.0 - exp(-delta * 16.0))
			cam.look_at(car.global_position + car.basis * Vector3(0, 0.8, -4)); cam.global_transform *= _tremble(1.2); cam.fov = 66.0 + 14.0 * car.rush
		3:
			if _tv == Vector3.INF or _tv.distance_to(car.position) > 170.0: _tv = track.point(car.s + 110.0, track.at(track.d.wall_l, car.s + 110.0) * -1.0 + 1.5) + Vector3(0, 3.4, 0)
			cam.global_position = _tv; cam.look_at(car.global_position + Vector3(0, 0.4, 0)); cam.fov = clampf(900.0 / _tv.distance_to(car.position), 12.0, 60.0)


func _blob(to: Node3D) -> void:
	var blob := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(3.2, 7.4); blob.mesh = q; var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/blob.gdshader"); blob.material_override = bm; blob.position = Vector3(0, 0.03, -0.2); to.add_child(blob)
