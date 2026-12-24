class_name Story extends Node3D
## Kapitel 1 der Story "Windschatten": baut die Kartbahn auf und führt Karts, Figuren und Augen. Der Ablauf steht in chapter1.gd.
## Man sieht immer aus den eigenen Augen. Direkt ab einem Teil: scenes/story.tscn -- --teil=k1_rennen

var ui := StoryUi.new()
var talk := StoryTalk.new(ui)
var track: Track
var world := World.new()
var me: Kart
var karts: Array[Kart] = []
var field := KartField.new()
var cam := Camera3D.new()
var headset: StoryHeadset
var crowd: Array[Node3D] = [] ## Zuschauer, nur am Renntag
var on_step := Callable() ## prüft die laufende Aufgabe in jedem Bild
var autopilot := false ## nur für Tests: das eigene Kart fährt allein
var chapter: Chapter1
var _air := AudioStreamPlayer.new()
var _people := AudioStreamPlayer.new()
var _args := OS.get_cmdline_user_args()
var _aim := Quaternion.IDENTITY


func _ready() -> void:
	StoryBook.from_args(); if StoryBook.now.is_empty(): StoryBook.now = StoryBook.part("k1_limo")
	Keys.read(); Keys.apply(); add_child(talk)
	var info: Dictionary = Prefs.data("story/kartbahn").duplicate(); info.id = "kartbahn"; track = Track.new(info); add_child(world); world.setup(track, CarSkin.quest, true)
	for n: Node in world.find_children("crowd*", "", true, false): if n is Node3D: crowd.append(n)
	add_child(cam); cam.near = 0.03; cam.far = 6000.0; cam.fov = 74.0; _ears(); _sign()
	if XRServer.primary_interface or Vr.fake: headset = StoryHeadset.new(); add_child(headset); headset.start(self, ui); talk.head = headset.head
	else: var l := CanvasLayer.new(); l.layer = 5; add_child(l); l.add_child(ui); cam.current = true; world.quality(Prefs.get_("grafik"), get_viewport())
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN; chapter = Chapter1.new(); chapter.g = self; add_child(chapter)
	for a in _args: if a.begins_with("--test="): var t: Node = load("res://tests/%s.gd" % a.get_slice("=", 1)).new(); t.set("main", self); add_child(t)
	chapter.run()


func _ears() -> void:
	for a: Array in [[_air, "abend", -15.0], [_people, "menge", -18.0]]: var p: AudioStreamPlayer = a[0]; p.bus = "Effekte"; p.volume_db = a[2]; p.stream = StoryTalk.sound(a[1]); (p.stream as AudioStreamOggVorbis).loop = true; add_child(p)


## Schild am Holzbogen und an der Halle
func _sign() -> void:
	var i := track.start; var w: float = track.at(track.d.wall_r, i); var r3 := track.right[int(i / track.length * track.n)]; var side := Vector3(r3.x, 0, r3.y); var ahead := Vector3(side.z, 0, -side.x)
	for a: Array in [[track.point(i, 0.0) + Vector3(0, 3.72, 0) - ahead * 0.07, Basis(side, Vector3.UP, -ahead), "KARTBAHN  BRANDNER", 0.0062], [track.point(i, 0.0) + side * (w + 11.86) + ahead * -16.5 + Vector3(0, 3.8, 0), Basis(ahead, Vector3.UP, -side), "BRANDNER  Motoren", 0.0050]]:
		var l := Label3D.new(); l.text = a[2]; l.font = Look.bold; l.font_size = 128; l.outline_size = 0; l.pixel_size = a[3]; l.modulate = Color(0.93, 0.88, 0.76); l.shaded = true; l.double_sided = false; add_child(l); l.global_transform = Transform3D(a[1], a[0])


func eye() -> Node3D: return headset.head if headset else cam


# ------------------------------------------------------------ Bausteine
func add_kart(k: Kart, s: float, x: float) -> Kart: add_child(k); k.setup(track, s, x); karts.append(k); field.cars.append(k); k.others = karts; k.held = true; return k


## Eigenes Kart: Kopf der Figur ist aus, dort sitzt die Kamera
func take_seat(k: Kart) -> void:
	me = k; k.me = true; k.bot = false; k.power = 1.04; k.person.hush = true; k.bump.connect(func(v: float) -> void: if headset: headset.knock(0.4 + v); _bang(v))
	if headset == null: cam.global_transform = _eye()


func _bang(v: float) -> void: var p := AudioStreamPlayer.new(); p.stream = load("res://assets/audio/impact_%s.wav" % ("heavy" if v > 0.6 else "light")); p.bus = "Effekte"; p.volume_db = linear_to_db(clampf(v, 0.05, 1.0) * 0.6); add_child(p); p.play(); p.finished.connect(p.queue_free)


## Platz neben der Startgeraden: along = Meter ab der Linie, out = Meter hinter dem Geländer
func yard(along: float, out: float) -> Vector3: return track.point(track.start + along, track.at(track.d.wall_r, track.start + along) + out) + Vector3(0, 0.02, 0)
func road(along: float, x: float) -> Vector3: return track.point(track.start + along, x)


func put(p: Person, at: Vector3, to: Vector3) -> Person:
	if p.get_parent() == null: add_child(p)
	p.global_position = at; to.y = at.y; p.look_at(to, Vector3.UP); p.visible = true; return p


## Eine Figur setzt die Füße: far = gegangene Meter
static func stride(far: float) -> PackedVector3Array:
	var ph := far / 0.72 * PI; var q := Person.stand()
	for i in 2: var s := -1.0 if i == 0 else 1.0; var a := ph + PI * i; q[Mechanic.FOOT_L + i] = Vector3(0.09 * s, 0.10 + 0.13 * maxf(0.0, cos(a)), sin(a) * -0.34); q[Mechanic.HAND_L + i] = Vector3(0.24 * s, 0.93, sin(a) * 0.26 - 0.04)
	q[Mechanic.HIP].y = 0.92 + 0.025 * absf(cos(ph)); return q


func say(id: String, by: Person = null) -> void: await talk.say(id, by)
func wait(sec: float) -> void: await get_tree().create_timer(sec if not talk.fast else 0.02, false).timeout
func people(on: bool) -> void:
	for c in crowd: c.visible = on
	if on: _people.play()
	else: _people.stop()


## Alle Karts losfahren lassen oder festhalten
func release(on: bool) -> void:
	for k in karts:
		k.held = not on; k.go = on
		if not on: k.vel = Vector2.ZERO; k.throttle = 0.0; k.brake = 0.0; k.steer = 0.0


func count_down() -> void:
	for n: String in ["3", "2", "1"]: ui.count(n); _beep(620.0); await wait(0.9)
	ui.count("Los!"); _beep(1240.0); get_tree().create_timer(0.9, false).timeout.connect(ui.count.bind(""))


func _beep(f: float) -> void: var p := CarSound.tone(func(q: float) -> float: return sin(TAU * f * q) * exp(-q * 9.0) * 0.35, 0.3); p.bus = "Effekte"; add_child(p); p.play(); p.finished.connect(p.queue_free)


func rank() -> int: return field.rank(me)
## Meter der eigenen Position ab der Startlinie, dahinter negativ
func here(k: Kart = null) -> float: return wrapf((k if k else me).s - track.start, -track.length * 0.5, track.length * 0.5)
## So viele Meter ist das andere Kart voraus
func ahead(k: Kart) -> float: return wrapf(k.s - me.s, -track.length * 0.5, track.length * 0.5)
func until(cond: Callable) -> void: while not cond.call(): await get_tree().process_frame


func pause() -> void:
	if get_tree().paused or ui.open: return
	get_tree().paused = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; var i := await ui.ask(["Weiter", "Ab dem letzten Kontrollpunkt", "Story verlassen"]); get_tree().paused = false; Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if i == 1: StoryBook.again(get_tree())
	elif i == 2: StoryBook.leave(get_tree())


# ------------------------------------------------------------ jedes Bild
func _process(delta: float) -> void:
	if me == null: return
	me.bot = autopilot; if not autopilot: _drive(delta)
	field.advance(delta)
	if on_step: on_step.call(delta)
	world.follow(me.position); if headset == null: _look(delta); world.post(cam, me, [] as Array[Rival], delta, 0.0)


func _drive(delta: float) -> void:
	var gas := Input.get_action_strength("gas"); var brk := Input.get_action_strength("brake"); var st := Input.get_axis("left", "right")
	if headset: gas = maxf(gas, headset.gas()); brk = maxf(brk, headset.brake()); if headset.steer(): st = headset.steer()
	me.throttle = move_toward(me.throttle, gas, delta * 6.0); me.brake = move_toward(me.brake, brk, delta * 7.0); me.steer = move_toward(me.steer, st, delta * (3.6 if absf(st) > absf(me.steer) else 6.0))


func _eye() -> Transform3D: return me.global_transform * Transform3D(Basis.IDENTITY, Kart.EYE)


## Augen am Bildschirm: schnell geradeaus und leicht in die Kurve, beim Rollen zur Figur, die spricht
func _look(delta: float) -> void:
	var e := _eye(); var v := me.vel.length(); var to := Quaternion(Vector3.UP, -me.steer * 0.10 - me.yaw_rate * 0.08); var who := talk.speaker
	if who and is_instance_valid(who) and v < 5.0:
		var p := e.affine_inverse() * (who.global_position + Vector3(0, 1.62 * who.man.scale.y, 0)); if p.length() > 0.5: to = Basis.from_euler(Vector3(clampf(atan2(p.y, Vector2(p.x, p.z).length()), -0.1, 0.42), clampf(atan2(-p.x, -p.z), -1.15, 1.15) * (1.0 if v < 0.4 else 0.75), 0)).get_rotation_quaternion()
	_aim = _aim.slerp(to, 1.0 - exp(-delta * (7.0 if v > 5.0 else 2.6))); var shake := me.buzz * (0.0011 if v > 1.0 else 0.0003)
	cam.global_transform = e * Transform3D(Basis(_aim) * Basis.from_euler(Vector3(shake.y, 0, shake.z)), Vector3(0, shake.y * 0.8, 0)); cam.fov = 74.0 + 8.0 * minf(v / 26.0, 1.0)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("menu"): get_viewport().set_input_as_handled(); pause()
	elif e.is_action_pressed("reset") and not me.held: me.place(me.s, clampf(me.x, -2.0, 2.0))
