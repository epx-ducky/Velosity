class_name Vr extends Node3D
## Alles, was nur in der Brille gebraucht wird: Standort des Kopfes, Menü und Rennanzeige als Tafeln im Raum, Zeigestrahl, Controller.
## Läuft auch weiter, wenn das Spiel im Menü anhält. Mit "-- --brille" am Bildschirm ohne Headset ansehen (Test: --test=vr).

const EYE := Vector3(0, 0.80, 0.14) ## Augen im Cockpit
const PANEL := Vector2i(1600, 900) ## das Menü ist für diese Fläche gezeichnet
const BOARD := Vector2i(1200, 330) ## Rennanzeige über dem Halo
const SEAT_PANEL := [Vector3(0, 0.03, -1.70), 1.95] ## Mitte vom Auge aus und Breite in Metern, im Cockpit
const ROOM_PANEL := [Vector3(-0.52, 0.12, -2.05), 2.0] ## links vor dem Betrachter, rechts daneben steht das Auto
const LAYER := 100 ## Zeichenreihenfolge über Cockpit und Strecke
var sound := QuestSound.new() ## belebt den Ton nach dem Absetzen der Brille
const HELP := [["Rechter Trigger", "Gas"], ["Linker Trigger", "Bremse"], ["Stick links oder rechts", "Lenken, andere Arten unter Pause"], ["Rechter Griff (Mittelfinger)", "Hochschalten, am Ende von Gelb"], ["Linker Griff (Mittelfinger)", "Runterschalten, im Stand rückwärts"], ["B", "Halten: zurück auf die Strecke"], ["X", "Reifen für den Stopp wählen"], ["Y", "Pause"]]
const DRS := {"a": ["ax_button", 1, "A kurz"], "b": ["by_button", 1, "B kurz"], "x": ["ax_button", 0, "X"], "rechts": ["primary_click", 1, "Rechter Stick"], "links": ["primary_click", 0, "Linker Stick"]} ## wählbarer Knopf für den Heckflügel
const NEAR := 0.17 ## so nah am Griff fasst eine Hand das Lenkrad, mit gedrücktem Griff ab NEAR_GRIP
const NEAR_GRIP := 0.28
const LOOSE := 0.30 ## erst so weit weg lässt sie los
const CLOSER := Vector3(0, -0.02, 0.10) ## das Lenkrad sitzt in der Brille näher am Fahrer, sonst muss man die Arme strecken
const STRUT := {"aus": "Aus", "schmal": "Schmal", "ganz": "Ganz"} ## Mittelstrebe des Halos beim Fahren
const SHARP := 1.2 ## Bildgröße je Auge gegenüber der Vorgabe der Brille (1440 x 1584). Wird es zu viel, verkleinert die Brille das Bild selbst
const EASE := [[SHARP, 2, 0], [1.1, 2, 0], [1.0, 2, 0], [1.0, 3, 0], [1.0, 3, 1], [1.0, 3, 2]] ## Stufen, wenn die Bildrate fällt: Bildgröße, gröberer Rand, einfachere Ferne
const DESK := [0, 0, 0, 0, 0, 1, 2] ## Stufen, wenn der Mac rechnet und nur streamt: einfachere Ferne. Den Rest macht World.grade
const BUZZ := {"aus": 0.0, "normal": 1.0, "stark": 1.6} ## Einstellung Vibration

static var fake := "--brille" in OS.get_cmdline_user_args()
var main: Node3D
var xr: OpenXRInterface
var origin := XROrigin3D.new()
var head: Camera3D
var hands: Array[XRController3D] = []
var fists: Array[XRController3D] = [] ## dieselben Controller, gemessen in der Faust statt beim Zeigen
var held := [false, false] ## Hand am Lenkrad
static var seat := VrSeat.new() ## setzt den Kopf genau auf den Sitz, bleibt beim Wechsel der Strecke bestehen
var _gone := INF if seat.count else -INF ## seit wann die Brille abgesetzt oder das Meta-Menü offen ist, in Sekunden
var _lost := [0.0, 0.0]
var _plane: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _wheel_at := Vector3.ZERO ## Lenkrad ohne Verschiebung
var _log := 0.0
var _worst := 0.0 ## längstes Bild seit der letzten Zeile
var _empty := 0.0 ## Sekunden ohne Hand am Lenkrad
var screen := SubViewport.new() ## Menü
var board := SubViewport.new() ## Rennanzeige
var said := {} ## im Test vorgetäuschte Eingaben: "l_trigger", "r_primary" und so weiter
var _panel := MeshInstance3D.new()
var _sign := MeshInstance3D.new()
var _beam := MeshInstance3D.new()
var _dot := MeshInstance3D.new()
var _black := MeshInstance3D.new()
var _fade := 0.0
var _hand := 1 ## zeigende Hand
var _down := false
var _mouse := Vector2(-1, -1)
var _held := Vector2i.ZERO ## Richtung des Sticks im Menü
var _again := 0.0
var _at := Vector3.ZERO ## Sollpunkt der Augen im letzten Bild
var _spot := "" ## Standort, bei Wechsel kurz abblenden
var _frame := 0
var _slow: Array[SubViewport] = []
var _times: PackedFloat32Array = [] ## Bildzeiten der letzten 30 Sekunden Fahrt
var _last := 0
var _minute := Vector3.ZERO ## Bilder, Sekunden und längstes Bild seit der letzten Logzeile
const START := 2 ## hier fängt es an: flüssig geht vor scharf. Läuft es ruhig, wird das Bild von selbst größer
const DESK_START := 3
static var level := -1 ## Stufe in EASE oder DESK, gilt bis zum Beenden. -1 = noch nicht gewählt
static var _top := 0 ## beste Stufe, die noch versucht wird. Hat ein größeres Bild einmal geruckelt, bleibt es dabei
var _calm := 0 ## Prüfungen in Folge mit voller Bildrate
var _wait := 5 ## so viele braucht es bis zur nächstbesseren Stufe
var _slack := Vector2(0, -2.0) ## Bilder und Sekunden seit der letzten Prüfung
var buzz := 0.0 ## Stärke der Vibration, 0 bis 1
var _knock := 0.0
var _pulse := 0.0
var drive := VrDrive.new()
var _drift := 0.0
var _held_grip := [true, true]
var _wish := [0.0, 0.0] ## gewünschter Gangwechsel, so lange noch gültig
var _press := {} ## wie lange A und B schon gehalten werden, unter 0 = erledigt


static func drs_names() -> Dictionary:
	var out := {}
	for k: String in DRS: out[k] = DRS[k][2]
	return out


static func turning() -> bool: return Prefs.get_("vr_lenkart") in ["lenkrad", "haende"]


## Belegung zum Anzeigen, mit dem gewählten Knopf für den Heckflügel
static func help() -> Array:
	var way: String = Prefs.get_("vr_drs"); var out := HELP.duplicate(true); out.push_front([DRS[way][2] + (" drücken" if way in ["rechts", "links"] else ""), "Heckflügel (DRS) auf und zu, nur auf Geraden"])
	if turning():
		out[3] = ["Beide Hände ans Lenkrad", "Greifen und drehen, 75 Grad sind voller Einschlag"] if Prefs.get_("vr_lenkart") == "lenkrad" else ["Beide Controller drehen", "Lenken: frei vor dir halten wie ein Lenkrad"]
	for r: Array in out: if r[0] == "X" and way == "x" and out.find(r) > 0: r[0] = "Linker Stick drücken"
	return out


func start(m: Node3D, x: OpenXRInterface) -> void:
	main = m; xr = x; level = _first() if level < 0 else level; seat.fresh(); add_child(sound); process_mode = PROCESS_MODE_ALWAYS; process_priority = 1; add_child(origin); origin.process_mode = PROCESS_MODE_ALWAYS
	head = Camera3D.new() if fake else XRCamera3D.new(); head.near = 0.05; head.far = 9000.0; origin.add_child(head); head.current = true
	for h: String in ["left_hand", "right_hand"]:
		var c := XRController3D.new(); c.tracker = h; origin.add_child(c); hands.append(c); c.button_pressed.connect(press.bind(hands.size() - 1))
		var f := XRController3D.new(); f.tracker = h; f.pose = "grip"; origin.add_child(f); fists.append(f)
	_view(screen, PANEL, _panel); _view(board, BOARD, _sign); (_sign.mesh as QuadMesh).size = Vector2(BOARD) * 0.00118
	var line := BoxMesh.new(); line.size = Vector3(0.004, 0.004, 1.0); _beam.mesh = line; _beam.material_override = _flat(Color(1, 1, 1, 0.35), 2)
	var ball := SphereMesh.new(); ball.radius = 0.011; ball.height = 0.022; ball.radial_segments = 12; ball.rings = 6; _dot.mesh = ball; _dot.material_override = _flat(Look.ACCENT, 3); add_child(_beam); add_child(_dot)
	var q := QuadMesh.new(); q.size = Vector2(4, 4); _black.mesh = q; _black.material_override = _flat(Color.BLACK, 6); _black.position.z = -0.4; _black.visible = false; head.add_child(_black)
	for n: Node3D in [_beam, _dot]: n.visible = false
	if xr:
		xr.session_begun.connect(_begun); xr.pose_recentered.connect(func() -> void: seat.ask(true, 0.3)) # das Signal kommt, bevor die neuen Messwerte da sind
		xr.session_focussed.connect(func() -> void: if _gone != INF: seat.ask(_now() - _gone > 3.0, 0.3); _gone = INF)
		xr.session_focussed.connect(sound.back)
		xr.session_visible.connect(_left) # Brille abgesetzt oder Meta-Menü offen


## Sofort schwarz, nach sec Sekunden wieder hell
func blackout(sec: float) -> void: _fade = 1.0 + sec * 2.6; _black.visible = true


func _begun() -> void:
	_sharpness()
	xr.display_refresh_rate = 72.0; xr.set_cpu_level(OpenXRInterface.PERF_SETTINGS_LEVEL_SUSTAINED_HIGH); xr.set_gpu_level(OpenXRInterface.PERF_SETTINGS_LEVEL_SUSTAINED_HIGH) # sonst drosselt die Brille den Prozessor, um Strom zu sparen


## Rechnet der Mac oder PC selbst (Bild kommt per Stream in die Brille), zählt die starke Grafik mit eigenen Stufen
func _desk() -> bool: return not main.quest
func _far(at: int) -> int: return DESK[at] if _desk() else EASE[at][2]
func _first() -> int: return DESK_START if _desk() else START


## Bildgröße und Rand nach der erreichten Stufe
func _sharpness() -> void:
	if _desk(): main.world.grade(level, get_viewport()); return
	if xr: xr.render_target_size_multiplier = EASE[level][0]; xr.foveation_level = EASE[level][1]


func _flat(c: Color, order: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = c; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.no_depth_test = true; m.disable_fog = true; m.render_priority = LAYER + order; return m


## Tafel im Raum, auf der eine zweidimensionale Oberfläche liegt
func _view(vp: SubViewport, px: Vector2i, on: MeshInstance3D) -> void:
	vp.size = px; vp.disable_3d = true; vp.transparent_bg = true; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(vp)
	var m := _flat(Color.WHITE, 1 if vp == screen else 0); m.albedo_texture = vp.get_texture(); m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR; on.mesh = QuadMesh.new(); on.material_override = m; on.visible = false; add_child(on)
	# Farben im SubViewport sind schon mit der Deckkraft verrechnet
	m.blend_mode = BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA


## Menü, Rennanzeige und Tafeln der Fahrt übernehmen
func adopt(status: Label, note: Label, lamps: Control) -> void:
	_wheel_at = main.car._steer.position; main.car.free = [Transform3D(), Transform3D()] as Array[Transform3D]
	if fake: hold(0.0)
	main.car.flap_ready.connect(click.bind(true)); main.car.flapped.connect(func(_open: bool) -> void: click(true)); main.car.ahead = ride; main.car.gears.shifted.connect(click); var menu: Menu = main.menu; menu.vr = self; menu.stage = _stage; screen.add_child(menu)
	for c: Control in [status, note, lamps]: c.reparent(board, false)
	status.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE); status.offset_top = 6; status.offset_bottom = 90; status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; status.add_theme_font_size_override("font_size", 34)
	note.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); note.offset_top = 196; note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; note.add_theme_font_size_override("font_size", 42)
	lamps.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE); lamps.offset_top += 102; lamps.offset_bottom += 102
	var chart: MeshInstance3D = main.car.get_node("Karte"); var look := chart.material_override as StandardMaterial3D; var sheet := _flat(Color.WHITE, 0); sheet.albedo_texture = look.albedo_texture; sheet.blend_mode = BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA # rechts über dem Halo, am Lenkrad war sie verdeckt
	(chart.mesh as QuadMesh).size = Vector2(0.38, 0.38); chart.material_override = sheet; chart.position = EYE + Vector3(0.92, 0.46, -1.45); chart.rotation = Vector3(0.24, -0.5, 0)
	for v: SubViewport in main.find_children("*", "SubViewport", true, false):
		if v != screen and v != board: v.render_target_update_mode = SubViewport.UPDATE_DISABLED; _slow.append(v)


# ------------------------------------------------------------ Controller
func _name(b: String, hand: int) -> String: return ("r_" if hand else "l_") + b
func value(b: String, hand: int) -> float: return said.get(_name(b, hand), 0.0) if fake else hands[hand].get_float(b)
func stick(hand: int) -> Vector2: return said.get(_name("primary", hand), Vector2.ZERO) if fake else hands[hand].get_vector2("primary")


func strongest() -> Vector2: var l := stick(0); var r := stick(1); return r if r.length() > l.length() else l


func down(b: String, hand: int) -> bool: return value(b, hand) > 0.5 if fake else hands[hand].is_button_pressed(b)


## Vor jedem Rechenschritt des Autos: lenken, Gas, Bremse, schalten. Gibt die Dauer des Bildes zurück.
func ride(delta: float) -> float:
	delta = even(delta); var car: Car = main.car
	if car.autopilot or main.menu.visible: drive.clear(); car.held_at = INF; car.away = [0.0, 0.0]; held = [false, false]; return delta
	var v := car.vel.length(); var way: String = Prefs.get_("vr_lenkart")
	car._steer.position = _wheel_at + (CLOSER if way == "lenkrad" else Vector3.ZERO)
	if way == "lenkrad": _grab(v, delta)
	else:
		car.held_at = INF; car.away = [0.0, 0.0]; held = [false, false]
		if way == "haende": drive.hands(seat.frame * hands[0].position, seat.frame * hands[1].position, fake or hands[0].get_has_tracking_data() and hands[1].get_has_tracking_data(), v, delta)
		else: drive.stick(stick(1).x if absf(stick(1).x) > absf(stick(0).x) else stick(0).x, v, way, delta)
	drive.pedals(maxf(value("trigger", 1), Input.get_action_strength("gas")), maxf(value("trigger", 0), Input.get_action_strength("brake")), delta)
	var key := Input.get_axis("left", "right"); car.steer = move_toward(car.steer, key, delta * 3.2) if key else drive.steer; car.throttle = drive.gas; car.brake = drive.brake
	for h in 2: _grip(h, v, delta)
	return delta


## Ohne Headset vorgetäuscht: Hände (1 links, 2 rechts, 3 beide) am um a gedrehten Lenkrad, off daneben
func hold(a: float, which := 3, off := Vector3.ZERO) -> void:
	var car: Car = main.car; var hub := Transform3D(car._steer_rest, car._steer.position); var arms: DriverArms = car._body.get_meta("arms")
	for i in 2: if which >> i & 1: fists[i].transform = (Transform3D(Basis(), EYE) * seat.eyes()).affine_inverse() * Transform3D(Basis(), off) * hub * Transform3D(Basis(Vector3.BACK, -a), Vector3.ZERO) * hub.affine_inverse() * Transform3D(car._steer_rest * DriverArms.GRIP, arms.palm(i) + CLOSER)


## Lenkrad greifen und drehen.
func _grab(v: float, delta: float) -> void:
	var car: Car = main.car; var arms: DriverArms = car._body.get_meta("arms"); var hub := Transform3D(car._steer_rest, car._steer.position); var now := hub * Transform3D(Basis(Vector3.BACK, -drive.angle), Vector3.ZERO); var flat: Array[Vector2] = []; var mode := 0
	for i in 2:
		var at := Transform3D(Basis(), EYE) * seat.eyes() * fists[i].transform; var rim := now * (hub.affine_inverse() * (arms.palm(i) + CLOSER)); var far := at.origin.distance_to(rim); var was: bool = held[i]
		_lost[i] = 0.0 if fake or fists[i].get_has_tracking_data() else _lost[i] + delta
		if _lost[i] > 0.0: held[i] = was and _lost[i] < 0.8 # kurz verdeckt: festhalten
		else: held[i] = far < (LOOSE if was else NEAR_GRIP if value("grip", i) > 0.5 else NEAR); car.free[i] = arms.freed(i, at)
		if held[i] and not was: _touch(i, 0.6)
		car.away[i] = move_toward(car.away[i], float(not held[i]), delta * 9.0); mode |= int(held[i]) << i
		var p := hub.affine_inverse() * at.origin; flat.append(Vector2(p.x, p.y) if _lost[i] == 0.0 else _plane[i])
	_plane = flat; drive.wheel(flat[0], flat[1], mode, v, delta); car.held_at = drive.angle
	_empty = 0.0 if mode else _empty + delta
	if _empty > 2.0 and car.note_t <= 0.0: main._tell("Greif mit beiden Händen ans Lenkrad", false, 1.5)


## Bilddauer auf ganze Bilder der Brille runden: Messfehler von einer Tausendstelsekunde wären bei 300 km/h ein Ruckeln von 8 cm
func even(delta: float) -> float:
	var hz := xr.display_refresh_rate if xr else 72.0
	if hz <= 0.0: hz = 72.0 # beim Streamen meldet die Brille keinen Takt, eingestellt sind 72
	if hz < 60.0 or delta * hz < 0.6 or delta > 0.1: return delta
	var n := maxf(1.0, roundf((delta + _drift) * hz)); _drift = clampf(_drift + delta - n / hz, -0.6 / hz, 0.6 / hz); return n / hz


## Griff als Schaltwippe: erst deutliches Drücken zählt, danach muss er losgelassen werden. Wird gerade noch geschaltet oder ist
## der Motor zum Runterschalten kurz zu schnell, wartet der Wunsch einen Moment, statt verloren zu gehen.
func _grip(h: int, v: float, delta: float) -> void:
	var g := value("grip", h); var car: Car = main.car; var gears := car.gears
	if g > 0.6 and not _held_grip[h]: _held_grip[h] = true; _wish[h] = 0.35
	elif g < 0.35: _held_grip[h] = false
	if _wish[h] <= 0.0: return
	_wish[h] -= delta; var wait := gears.cut > 0.0 or h == 0 and gears.gear > 1 and gears.at_revs(v, gears.gear - 1) > Drivetrain.OVERREV
	if wait and _wish[h] > 0.0: return
	_wish[h] = 0.0; main._shift(h == 1)


## Spürbarer Klick in der Hand, die geschaltet hat
func click(up: bool) -> void: _touch(int(up), 0.85)
func _touch(h: int, hard: float) -> void: hands[h].trigger_haptic_pulse("haptic", 0.0, minf(hard * float(BUZZ[Prefs.get_("vibration")]), 1.0), 0.05, 0.0); _pulse = 0.06


## B liegt neben dem Stick. Bei Tempo muss er gehalten werden, sonst kostet ein Versehen das Rennen
func _long(delta: float) -> void:
	for a: Array in [["by_button", 0.6, "reset", "B halten: zurück auf die Strecke"]]:
		var b: String = a[0]
		if down(b, 1):
			if _press.get(b, -1.0) < 0.0: continue
			_press[b] += delta
			if _press[b] >= a[1] or main.car.vel.length() < 8.0: _press[b] = -1.0; _act(a[2])
		else:
			if _press.get(b, 0.0) > 0.0: main._tell(a[3], true, 1.6)
			_press[b] = 0.0


## Stoß gegen Auto oder Wand: übertönt das Fahrzittern und klingt aus
func knock(strength: float) -> void: _knock = maxf(_knock, clampf(0.45 + 0.55 * strength, 0.0, 1.0)); _pulse = 0.0


## Dauerndes Zittern beider Controller: je schneller, desto stärker, Randstein und Wiese kommen dazu. Nach dem tödlichen Aufprall klingt nur noch der Stoß aus
func _rumble(delta: float, open: bool) -> void:
	_knock = move_toward(_knock, 0.0, delta * 2.2); _pulse -= delta
	var car: Car = main.car; var v := car.vel.length(); var base := 0.0
	if not open and v > 4.0 and not car.dead: base = 0.05 + 0.40 * minf(v / 95.0, 1.0) ** 1.3 + (0.0 if car.ground == Track.ROAD or v < 8.0 else 0.28 if car.ground == Track.KERB else 0.18)
	buzz = 0.0 if open else minf(maxf(base, _knock) * float(BUZZ[Prefs.get_("vibration")]), 1.0)
	if _pulse > 0.0 or buzz < 0.01: return
	_pulse = 0.05 # kurze Pulse, die sich überlappen: läuft durch und hört im Menü sofort auf
	for h in hands: h.trigger_haptic_pulse("haptic", 0.0, buzz, 0.08, 0.0)


func _left() -> void:
	if _gone != INF: return
	_gone = _now()
	if not main.menu.visible: main.menu.pause()


func _now() -> float: return Time.get_ticks_msec() / 1000.0


## Kopf auf den Sitz, geradeaus ist, wohin man gerade schaut
func recenter() -> void: seat.ask(true)


## Kennt die Brille gerade die Lage des Kopfes?
func _seen() -> bool:
	if fake: return true
	var t := XRServer.get_tracker("head") as XRPositionalTracker; var p := t.get_pose("default") if t else null
	return p != null and p.has_tracking_data and p.tracking_confidence != XRPose.XR_TRACKING_CONFIDENCE_NONE


func press(b: String, hand: int) -> void:
	var menu: Menu = main.menu
	if menu.visible:
		if b == "ax_button": _pad(JOY_BUTTON_A)
		elif b == "by_button": _pad(JOY_BUTTON_B)
		elif b == "menu_button": _pad(JOY_BUTTON_START)
		return
	var car: Car = main.car; var way: String = Prefs.get_("vr_drs")
	if b == DRS[way][0] and hand == DRS[way][1]:
		if way == "b": # liegt auch auf Halten: ein gültiger Druck gilt nur dem Heckflügel
			if car.flap_open or main.drs.why(car) == "": _act("drs"); _press[b] = -1.0
		else: _act("drs")
		return
	match _name(b, hand):
		"l_ax_button": _act("tyre")
		"l_primary_click": if way == "x": _act("tyre")
		"l_by_button", "l_menu_button": menu.pause()


## Dieselben Aktionen wie Tastatur und Gamepad
func _act(a: String) -> void: var e := InputEventAction.new(); e.action = a; e.pressed = true; main._unhandled_input(e)


func _pad(b: JoyButton) -> void:
	for d: bool in [true, false]: var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = d; e.pressure = float(d); screen.push_input(e, true)


## Tastatur und Gamepad bedienen das Menü auch auf der Tafel
func _input(e: InputEvent) -> void:
	if main.menu.visible and (e is InputEventKey or e is InputEventJoypadButton or e is InputEventJoypadMotion): get_viewport().set_input_as_handled(); screen.push_input(e, true)


# ------------------------------------------------------------ jedes Bild
func _process(delta: float) -> void:
	var menu: Menu = main.menu; var open := menu.visible; _place(menu, delta); _rumble(delta, open)
	_fade = move_toward(_fade, 0.0, delta * 2.6); var spin: float = 0.0 if open else clampf((absf(main.car.yaw_rate) - 2.0) / 3.0, 0.0, 0.7) # beim Dreher dunkler, sonst wird einem übel
	var dim := maxf(minf(_fade, 1.0), spin); _black.visible = dim > 0.0; (_black.material_override as StandardMaterial3D).albedo_color.a = dim
	if _frame == 30: main.wreck.warm(head.global_transform * Vector3(0, 0, -3))
	main.car.skin.strut("ganz" if menu.at_home or menu.garage.open else Prefs.get_("vr_strebe"))
	_panel.visible = open; screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS if open else SubViewport.UPDATE_DISABLED
	if open: _navigate(delta); _point(); _held_grip = [true, true]; _wish = [0.0, 0.0]; _press = {"ax_button": -1.0, "by_button": -1.0}
	else: _long(delta); _beam.visible = false; _dot.visible = false; _down = value("trigger", 0) > 0.3 or value("trigger", 1) > 0.3
	_sign.visible = not open; _frame += 1
	_note(delta, open)
	if not open: # kleine Anzeigen abwechselnd erneuern, das spart der Brille viele Zeichenaufrufe
		if _frame % 8 == 0: board.render_target_update_mode = SubViewport.UPDATE_ONCE
		for i in _slow.size():
			if _slow[i].size.x > 500 and _frame % 2 == 1 or _frame % 8 == 2 + i % 4: _slow[i].render_target_update_mode = SubViewport.UPDATE_ONCE
	var now := Time.get_ticks_usec()
	if not open and _last:
		_times.append((now - _last) / 1000.0)
		if _times.size() > 2160: _times = _times.slice(720)
		_ease((now - _last) / 1e6)
	if open: _slack = Vector2(0, -2.0)
	_last = 0 if open else now


## Alle zwei Sekunden eine Zeile ins Protokoll der Brille: was die Controller melden und was das Auto daraus macht
func _note(delta: float, open: bool) -> void:
	_log -= delta
	if _log > 0.0 or main.menu.at_home: return
	_log = 2.0; var car: Car = main.car
	print("LAGE %s bei %d m, Wetter %s, Gegner nah %d, Rauch und Feuer %d, Gischt %.2f, DRS %s, Stufe %d, längstes Bild %.0f ms" % [main.track.info.id, car.s, main.weather.kind, main.rivals.filter(func(r: Rival) -> bool: return r.visible and r.global_position.distance_to(car.global_position) < 150.0).size(), main.wreck.clouds(car.global_position), main.weather.veil, car.flap_open, level, _worst * 1000.0]); _worst = 0.0
	print("FAHRT Trigger %.2f %.2f Griffe %.2f %.2f Pedale %.2f %.2f Gang %d Drehzahl %d km/h %d Lenken %s %.2f Hände %s %s Menü %s Autopilot %s" % [value("trigger", 0), value("trigger", 1), value("grip", 0), value("grip", 1), car.brake, car.throttle, car.gears.gear, car.gears.rpm, car.vel.length() * 3.6, Prefs.get_("vr_lenkart"), car.steer, fake or hands[0].get_has_tracking_data(), fake or hands[1].get_has_tracking_data(), open, car.autopilot])


## Läuft es vier Sekunden lang unter 66 Bildern, wird das Bild eine Stufe einfacher. Die ersten Sekunden nach dem Menü zählen nicht.
## Läuft es danach lange flüssig, geht es eine Stufe zurück. Jede Rückkehr verdoppelt die Wartezeit, damit das Bild nicht hin und her springt.
func _ease(sec: float) -> void:
	_worst = maxf(_worst, sec); _slack.y += sec
	if _slack.y < 0.0 or sec > 0.2: return
	_slack.x += 1.0; _minute.x += 1.0; _minute.y += sec; _minute.z = maxf(_minute.z, sec)
	if _minute.y >= 60.0: print("BILDRATE %.1f im Schnitt der letzten Minute, längstes Bild %.0f ms, Stufe %d" % [_minute.x / _minute.y, _minute.z * 1000.0, level]); _minute = Vector3.ZERO
	if _slack.y < 4.0: return
	if _slack.x / _slack.y < 66.0 and level < (DESK if _desk() else EASE).size() - 1 and not fake:
		if level < _first(): _top = level + 1
		_step(1); return
	_calm = _calm + 1 if _slack.x / _slack.y > 71.0 else 0; _slack = Vector2.ZERO
	if level > _top and _calm >= _wait: _step(-1); _wait = mini(_wait * 2, 60)


func _step(by: int) -> void:
	level += by; _calm = 0; _slack = Vector2(0, -2.0); _sharpness(); main.world.ease_(_far(level)); print("BILDRATE %s, weiter mit Stufe %d" % ["zu niedrig" if by > 0 else "wieder gut", level])


## Bildrate der letzten Fahrt für die Pausenseite, sie lässt sich nur in der Brille messen
func speed() -> String:
	if _times.size() < 200: return ""
	var t := _times.slice(60); var sum := 0.0
	for v in t: sum += v
	t.sort(); return "Bildrate: %d im Schnitt, %d in den schlechtesten Momenten (Ziel 72)%s" % [roundi(1000.0 * t.size() / sum), roundi(1000.0 / t[int(t.size() * 0.98)]), ", Bild um %d Stufen vereinfacht" % (level - START) if level > START else ""]


## Wo der Kopf ist: im Cockpit, neben dem Auto oder in der Garage
func _place(menu: Menu, delta: float) -> void:
	var spot := "sitz"; var at: Transform3D = main.car.global_transform * Transform3D(Basis.IDENTITY, EYE); var p: Array = SEAT_PANEL
	if menu.garage.open:
		var room: Garage = menu.garage.room; var rear := room.shot in ["motor", "getriebe", "nummer"]; spot = "garage" + str(rear); p = ROOM_PANEL; at = _beside(room.global_position, Basis.IDENTITY, 2.42 if rear else 0.72, 5.0)
	elif menu.at_home:
		var i := menu.driver; var who: Node3D = main.rivals[i] if i >= 0 and i < main.rivals.size() else main.car; spot = "strecke%d" % i; p = ROOM_PANEL; at = _beside(who.global_position, who.global_basis, 0.66, 5.8)
	if spot != _spot:
		if _spot != "": _fade = 1.25
		seat.ask(false, 0.4 if spot == "sitz" else 0.0) # während es dunkel ist, lehnt man sich vom Menü zurück
		_spot = spot; head.environment = menu.garage.room.cam.environment if menu.garage.open else null
	elif _at.distance_to(at.origin) > 14.0: _fade = maxf(_fade, 1.15) # Neustart oder zurück auf die Strecke: kurz schwarz statt Sprung
	seat.step(head.transform, _seen(), spot == "sitz", delta); _at = at.origin
	if seat.waiting and _spot == "sitz": _fade = maxf(_fade, 1.1) # erst zeigen, wenn der Kopf sitzt
	origin.global_transform = at * seat.eyes()
	if spot == "sitz" and not menu.visible: origin.global_position += main.car.global_basis * (main.car.buzz * Vector3(0.0010, 0.0022, 0.0)) # nur wenige Millimeter verschieben, nie drehen: sonst wird einem übel
	_panel.global_transform = at * Transform3D(Basis(Vector3.UP, atan2(-p[0].x, -p[0].z) if p == ROOM_PANEL else 0.0), p[0]); (_panel.mesh as QuadMesh).size = Vector2(p[1], p[1] * PANEL.y / PANEL.x)
	_sign.global_transform = at * Transform3D(Basis(Vector3.RIGHT, 0.29), Vector3(0, 0.50, -1.60))


## Standplatz neben einem Auto. angle: 0 = von vorn, plus = linke Seite. Das Auto steht rechts neben der Tafel.
func _beside(p: Vector3, b: Basis, angle: float, far: float) -> Transform3D:
	var from := p + (b * Vector3(-sin(angle), 0, -cos(angle))).slide(Vector3.UP).normalized() * far + Vector3.UP * 1.42; var to := p - from; to.y = 0.0
	return Transform3D(Basis.looking_at(to.rotated(Vector3.UP, 0.40), Vector3.UP), from)


## ersetzt im Hauptmenü die Kamerafahrt des Bildschirms
func _stage(delta: float) -> void: main.world.follow(main.car.global_position); main.weather.advance(delta, head.global_transform, false)


## Stick als Steuerkreuz mit Wiederholung
func _navigate(delta: float) -> void:
	var v := strongest(); var to := Vector2i.ZERO
	if v.length() > (0.35 if _held else 0.6): to = Vector2i(int(signf(v.x)), 0) if absf(v.x) > absf(v.y) else Vector2i(0, int(-signf(v.y)))
	_again -= delta
	if to and (to != _held or _again <= 0.0):
		_again = 0.42 if to != _held else 0.13; _pad({Vector2i.LEFT: JOY_BUTTON_DPAD_LEFT, Vector2i.RIGHT: JOY_BUTTON_DPAD_RIGHT, Vector2i.UP: JOY_BUTTON_DPAD_UP, Vector2i.DOWN: JOY_BUTTON_DPAD_DOWN}[to])
	_held = to


## Strahl aus der Hand auf die Tafel, der Trigger klickt wie eine Maus
func _point() -> void:
	for i in 2: if value("trigger", i) > 0.5 and i != _hand and not _down: _hand = i
	var aim := hands[_hand].global_transform; var inv := _panel.global_transform.affine_inverse(); var from := inv * aim.origin; var dir := inv.basis * -aim.basis.z; var size := (_panel.mesh as QuadMesh).size; var hit := Vector3.INF
	if (fake or hands[_hand].get_is_active()) and dir.z < -0.01 and from.z > 0.0: hit = from - dir * (from.z / dir.z)
	var on := hit != Vector3.INF and absf(hit.x) < size.x * 0.5 and absf(hit.y) < size.y * 0.5; _beam.visible = on; _dot.visible = on; var pull := value("trigger", _hand)
	if on:
		var w := _panel.global_transform * hit; _dot.global_position = w; var mid := (aim.origin + w) * 0.5; var l := aim.origin.distance_to(w); _beam.global_transform = Transform3D(Basis.looking_at(w - aim.origin, Vector3.UP if absf((w - aim.origin).normalized().y) < 0.98 else Vector3.RIGHT) * Basis.from_scale(Vector3(1, 1, l)), mid)
		var px := Vector2(hit.x / size.x + 0.5, 0.5 - hit.y / size.y) * Vector2(PANEL)
		if px.distance_to(_mouse) > 2.0: var m := InputEventMouseMotion.new(); m.position = px; m.global_position = px; m.relative = px - _mouse; _mouse = px; screen.push_input(m, true)
	if (pull > 0.6 and not _down and on) or (pull < 0.35 and _down):
		_down = pull > 0.6; var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = _mouse; e.global_position = _mouse; e.pressed = _down; e.button_mask = MOUSE_BUTTON_MASK_LEFT if _down else 0; screen.push_input(e, true)
