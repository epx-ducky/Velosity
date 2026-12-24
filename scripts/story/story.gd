class_name Story extends Node3D
## Story "Windschatten": baut die Kartbahn auf, führt Gespräche und das Rennen. Man sieht immer aus den eigenen Augen.
## Der Ablauf steht in chapter1.gd. Aufruf ohne Menü: -- --story, ab einem Kontrollpunkt: -- --story --punkt=rennen

var ui := StoryUi.new()
var track: Track
var world := World.new()
var me: Kart
var karts: Array[Kart] = []
var field := KartField.new()
var cam := Camera3D.new()
var headset: StoryHeadset
var lines := {}
var crowd: Array[Node3D] = [] ## Zuschauer, nur am Renntag
var watch: Node3D ## dorthin wandert der Blick am Bildschirm
var driving := false
var laps := 0
var on_step := Callable() ## prüft die laufende Aufgabe in jedem Bild
var autopilot := false ## nur für Tests
var fast := false ## Tests: Gespräche ohne Wartezeit
var said: Array[String] = []
var _radio := AudioStreamPlayer.new()
var _music := AudioStreamPlayer.new()
var _air := AudioStreamPlayer.new()
var _people := AudioStreamPlayer.new()
var _knock := AudioStreamPlayer.new()
var _args := OS.get_cmdline_user_args()
var _aim := Quaternion.IDENTITY
var _mouse := Vector2.ZERO
var _busy := false


func _ready() -> void:
	Keys.read(); Keys.apply(); _buses(); lines = Prefs.data("story/kapitel1").saetze
	var info: Dictionary = Prefs.data("story/kartbahn").duplicate(); info.id = "kartbahn"; track = Track.new(info); add_child(world); world.setup(track, CarSkin.quest, true)
	for n: Node in world.find_children("crowd*", "", true, false): if n is Node3D: crowd.append(n)
	add_child(cam); cam.near = 0.03; cam.far = 6000.0; cam.fov = 74.0; _ears(); _sign()
	if XRServer.primary_interface or Vr.fake: headset = StoryHeadset.new(); add_child(headset); headset.start(self, ui)
	else: var l := CanvasLayer.new(); l.layer = 5; add_child(l); l.add_child(ui); cam.current = true; world.quality(Prefs.get_("grafik"), get_viewport())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if headset == null else Input.MOUSE_MODE_HIDDEN
	var c := Chapter1.new(); c.g = self; add_child(c)
	for a in _args: if a.begins_with("--test="): var t: Node = load("res://tests/%s.gd" % a.get_slice("=", 1)).new(); t.set("main", self); add_child(t)
	c.run(_point())


func _point() -> String:
	for a in _args: if a.begins_with("--punkt="): return a.get_slice("=", 1)
	return StorySave.get_("punkt", "")


func _buses() -> void:
	if AudioServer.get_bus_index("Motor") < 0: CarSound.new().free()
	if AudioServer.get_bus_index("Stimmen") < 0: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, "Stimmen")
	for b: String in ["Motor", "Effekte"]: AudioServer.set_bus_mute(AudioServer.get_bus_index(b), false)
	CarSound.levels()


func _ears() -> void:
	for a: Array in [[_radio, "", "Stimmen", 0.0], [_music, "lied", "Stimmen", -7.0], [_air, "abend", "Effekte", -15.0], [_people, "menge", "Effekte", -18.0], [_knock, "klopfen", "Effekte", -3.0]]:
		var p: AudioStreamPlayer = a[0]; p.bus = a[2]; p.volume_db = a[3]; add_child(p); if a[1]: p.stream = sound(a[1])
	for p: AudioStreamPlayer in [_air, _people]: (p.stream as AudioStreamOggVorbis).loop = true


## Schild am Holzbogen und an der Halle
func _sign() -> void:
	var i := track.start; var w: float = track.at(track.d.wall_r, i); var r3 := track.right[int(i / track.length * track.n)]; var side := Vector3(r3.x, 0, r3.y); var ahead := Vector3(side.z, 0, -side.x)
	for a: Array in [[track.point(i, 0.0) + Vector3(0, 3.72, 0) - ahead * 0.07, Basis(side, Vector3.UP, -ahead), "KARTBAHN  BRANDNER", 0.0062], [track.point(i, 0.0) + side * (w + 11.86) + ahead * -16.5 + Vector3(0, 3.8, 0), Basis(ahead, Vector3.UP, -side), "BRANDNER  Motoren", 0.0050]]:
		var l := Label3D.new(); l.text = a[2]; l.font = Look.bold; l.font_size = 128; l.outline_size = 0; l.pixel_size = a[3]; l.modulate = Color(0.93, 0.88, 0.76); l.shaded = true; l.double_sided = false; add_child(l); l.global_transform = Transform3D(a[1], a[0])


static func sound(n: String) -> AudioStream: var p := "res://assets/audio/story/%s.ogg" % n; return load(p).duplicate() if ResourceLoader.exists(p) else null


# ------------------------------------------------------------ Bausteine für die Kapitel
func add_kart(k: Kart, s: float, x: float) -> Kart: add_child(k); k.setup(track, s, x); karts.append(k); field.cars.append(k); k.others = karts; k.held = true; return k


## Eigenes Kart: Kopf der Figur ist aus, dort sitzt die Kamera
func take_seat(k: Kart) -> void: me = k; k.me = true; k.bot = false; k.person.hush = true; k.bump.connect(func(v: float) -> void: if headset: headset.knock(0.4 + v); _bang(v)); if headset == null: cam.global_transform = _eye()


func _bang(v: float) -> void: var p := AudioStreamPlayer.new(); p.stream = load("res://assets/audio/impact_%s.wav" % ("heavy" if v > 0.6 else "light")); p.bus = "Effekte"; p.volume_db = linear_to_db(clampf(v, 0.05, 1.0) * 0.6); add_child(p); p.play(); p.finished.connect(p.queue_free)


## Platz neben der Startgeraden: along = Meter ab der Linie, out = Meter hinter dem Geländer
func yard(along: float, out: float) -> Vector3: return track.point(track.start + along, track.at(track.d.wall_r, track.start + along) + out) + Vector3(0, 0.02, 0)


func put(p: Person, at: Vector3, to: Vector3) -> Person:
	if p.get_parent() == null: add_child(p)
	p.global_position = at; to.y = at.y; p.look_at(to, Vector3.UP); return p


func walk(p: Person, to: Vector3, look: Vector3) -> void:
	var from := p.global_position; var far := from.distance_to(to); var sec := far / 1.25; var t := 0.0; var was := p.base; if far > 0.2: p.look_at(Vector3(to.x, from.y, to.z), Vector3.UP)
	while t < sec and not fast:
		t += get_process_delta_time(); var k := minf(t / sec, 1.0); p.global_position = from.lerp(to, k); var ph := far * k / 0.72 * PI; var q := Person.stand()
		for i in 2: var s := -1.0 if i == 0 else 1.0; var a := ph + PI * i; q[Mechanic.FOOT_L + i] = Vector3(0.09 * s, 0.10 + 0.13 * maxf(0.0, cos(a)), sin(a) * -0.34); q[Mechanic.HAND_L + i] = Vector3(0.24 * s, 0.93, sin(a) * 0.26 - 0.04)
		q[Mechanic.HIP].y = 0.92 + 0.025 * absf(cos(ph)); p.base = q; await get_tree().process_frame
	p.global_position = to; p.base = was; look.y = to.y; p.look_at(look, Vector3.UP)


## Ein Satz mit Stimme. by: Figur im Raum, sonst Funk im Helm. Trigger, A oder Enter überspringt im Stand.
func say(id: String, by: Person = null) -> void:
	while _busy: await get_tree().process_frame
	_busy = true; var l: Array = lines[id]; said.append(id); ui.line(l[0], l[1]); var st := sound(id); var sec := st.get_length() if st else 1.2 + l[1].length() * 0.055
	if by: by.say(st); if not driving: watch = by
	else: _radio.stream = st; _radio.play()
	var stop := [false]; var cut := func() -> void: stop[0] = true
	ui.next.connect(cut); var t := 0.0
	while t < sec + 0.25 and not (stop[0] and not driving and t > 0.3): await get_tree().process_frame; t += get_process_delta_time() * (40.0 if fast else 1.0)
	ui.next.disconnect(cut); _radio.stop(); if by: by.voice.stop()
	ui.line("", ""); _busy = false


func ask(names: Array) -> int:
	if fast: return 0
	return await ui.ask(names)


func wait(sec: float) -> void: await get_tree().create_timer(sec if not fast else 0.02, false).timeout
func knock_twice() -> void: _knock.play(); if headset: headset.knock(0.6)
func music(on: bool, sec := 3.0) -> void:
	if on: _music.volume_db = -7.0; _music.play()
	else: create_tween().tween_property(_music, "volume_db", -60.0, sec)
func people(on: bool) -> void:
	for c in crowd: c.visible = on
	if on: _people.play()
	else: _people.stop()


func save(point: String) -> void: StorySave.put("punkt", point)


## Alle Karts losfahren lassen oder festhalten
func release(on: bool) -> void:
	driving = on; watch = null
	for k in karts: k.held = not on; k.go = on; if not on: k.vel = Vector2.ZERO; k.throttle = 0.0; k.brake = 0.0; k.steer = 0.0


func count_down() -> void:
	for n: String in ["3", "2", "1"]: ui.count(n); _beep(620.0); await wait(0.9)
	ui.count("Los!"); _beep(1240.0); get_tree().create_timer(0.9, false).timeout.connect(func() -> void: ui.count(""))


func _beep(f: float) -> void: var p := CarSound.tone(func(q: float) -> float: return sin(TAU * f * q) * exp(-q * 9.0) * 0.35, 0.3); p.bus = "Effekte"; add_child(p); p.play(); p.finished.connect(p.queue_free)


func rank() -> int: return field.rank(me)


## Wartet, bis cond gilt
func until(cond: Callable) -> void: while not cond.call(): await get_tree().process_frame


func restart_from(point: String) -> void: save(point); get_tree().paused = false; get_tree().reload_current_scene()


func leave() -> void:
	get_tree().paused = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; get_tree().change_scene_to_file("res://scenes/main.tscn")


func pause() -> void:
	if get_tree().paused or ui.open: return
	get_tree().paused = true; var i := await ui.ask(["Weiter", "Ab dem letzten Kontrollpunkt", "Story verlassen"]); get_tree().paused = false
	if i == 1: get_tree().reload_current_scene()
	elif i == 2: leave()


# ------------------------------------------------------------ jedes Bild
func _process(delta: float) -> void:
	if me == null: return
	if driving and not autopilot: _drive(delta)
	field.advance(delta)
	if on_step: on_step.call(delta)
	world.follow(me.position); if headset == null: _look(delta); world.post(cam, me, [] as Array[Rival], delta, 0.0)


func _drive(delta: float) -> void:
	var gas := Input.get_action_strength("gas"); var brk := Input.get_action_strength("brake"); var st := Input.get_axis("left", "right")
	if headset: gas = maxf(gas, headset.gas()); brk = maxf(brk, headset.brake()); if headset.steer(): st = headset.steer()
	me.throttle = move_toward(me.throttle, gas, delta * 6.0); me.brake = move_toward(me.brake, brk, delta * 7.0); me.steer = move_toward(me.steer, st, delta * (3.6 if absf(st) > absf(me.steer) else 6.0))


func _eye() -> Transform3D: return me.global_transform * Transform3D(Basis.IDENTITY, Kart.EYE)


## Augen am Bildschirm: beim Fahren geradeaus und leicht in die Kurve, im Gespräch zur Figur
func _look(delta: float) -> void:
	var e := _eye(); var to := Quaternion(Vector3.UP, -me.steer * 0.10 - me.yaw_rate * 0.08) if driving else Quaternion(Vector3.RIGHT, -0.05)
	if watch and is_instance_valid(watch) and not driving:
		var p := e.affine_inverse() * (watch.global_position + Vector3(0, 1.45 * ((watch as Person).man.scale.y if watch is Person else 1.0), 0)); if p.length() > 0.5: to = Basis.looking_at(p.normalized() * Vector3(1, 0.85, 1), Vector3.UP).get_rotation_quaternion()
	_aim = _aim.slerp(to, 1.0 - exp(-delta * (7.0 if driving else 2.6))); var shake := me.buzz * (0.0011 if driving else 0.0003)
	cam.global_transform = e * Transform3D(Basis(_aim) * Basis.from_euler(Vector3(shake.y, 0, shake.z)), Vector3(0, shake.y * 0.8, 0)); cam.fov = 74.0 + 8.0 * minf(me.vel.length() / 26.0, 1.0)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("menu"): get_viewport().set_input_as_handled(); pause()
	elif e.is_action_pressed("reset") and driving: me.place(me.s, clampf(me.x, -2.0, 2.0))
