class_name Vr extends Node3D
## Alles, was nur in der Brille gebraucht wird: Standort des Kopfes, Menü und Rennanzeige als Tafeln im Raum, Zeigestrahl, Controller.
## Läuft auch weiter, wenn das Spiel im Menü anhält. Mit "-- --brille" am Bildschirm ohne Headset ansehen (Test: --test=vr).

static var EYE := Wagen.auge(): ## Augen im Cockpit
	get: return Wagen.auge()
const PANEL := Vector2i(1600, 900) ## das Menü ist für diese Fläche gezeichnet
const BOARD := Vector2i(1200, 330) ## Rennanzeige über dem Halo
const SEAT_PANEL := [Vector3(0, 0.03, -1.70), 1.95] ## Mitte vom Auge aus und Breite in Metern, im Cockpit
const ROOM_PANEL := [Vector3(-0.52, 0.12, -2.05), 2.0] ## links vor dem Betrachter, rechts daneben steht das Auto
const LAYER := 100 ## Zeichenreihenfolge über Cockpit und Strecke
const HELP := [["Rechter Trigger", "Gas"], ["Linker Trigger", "Bremse"], ["Stick links oder rechts", "Lenken"], ["Rechter Griff (Mittelfinger)", "Hochschalten, am Ende von Gelb"], ["Linker Griff (Mittelfinger)", "Runterschalten, im Stand rückwärts"], ["A", "Tempo 80 für die Boxengasse"], ["B", "Zurück auf die Strecke"], ["X", "Reifen für den Stopp wählen"], ["Y", "Pause"]]
const BUZZ := {"aus": 0.0, "normal": 1.0, "stark": 1.6} ## Einstellung Vibration

static var fake := "--brille" in OS.get_cmdline_user_args()
static var centred := false ## Sitzposition nach dem Start schon gesetzt
var main: Node3D
var xr: OpenXRInterface
var origin := XROrigin3D.new()
var head: Camera3D
var hands: Array[XRController3D] = []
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
var _spot := "" ## Standort, bei Wechsel kurz abblenden
var _frame := 0
var _slow: Array[SubViewport] = []
var _times: PackedFloat32Array = [] ## Bildzeiten der letzten 30 Sekunden Fahrt
var _last := 0
var buzz := 0.0 ## Stärke der Vibration, 0 bis 1
var _knock := 0.0
var _pulse := 0.0


func start(m: Node3D, x: OpenXRInterface) -> void:
	main = m; xr = x; process_mode = PROCESS_MODE_ALWAYS; process_priority = 1; add_child(origin); origin.process_mode = PROCESS_MODE_ALWAYS
	head = Camera3D.new() if fake else XRCamera3D.new(); head.near = 0.05; head.far = 9000.0; origin.add_child(head); head.current = true
	for h: String in ["left_hand", "right_hand"]:
		var c := XRController3D.new(); c.tracker = h; origin.add_child(c); hands.append(c); c.button_pressed.connect(press.bind(hands.size() - 1))
	_view(screen, PANEL, _panel); _view(board, BOARD, _sign); (_sign.mesh as QuadMesh).size = Vector2(BOARD) * 0.00118
	var line := BoxMesh.new(); line.size = Vector3(0.004, 0.004, 1.0); _beam.mesh = line; _beam.material_override = _flat(Color(1, 1, 1, 0.35), 2)
	var ball := SphereMesh.new(); ball.radius = 0.011; ball.height = 0.022; ball.radial_segments = 12; ball.rings = 6; _dot.mesh = ball; _dot.material_override = _flat(Look.ACCENT, 3); add_child(_beam); add_child(_dot)
	var q := QuadMesh.new(); q.size = Vector2(4, 4); _black.mesh = q; _black.material_override = _flat(Color.BLACK, 6); _black.position.z = -0.4; _black.visible = false; head.add_child(_black)
	for n: Node3D in [_beam, _dot]: n.visible = false
	if xr:
		xr.session_begun.connect(_begun); xr.pose_recentered.connect(recenter)
		xr.session_focussed.connect(func() -> void: if not centred: centred = true; recenter())
		xr.session_visible.connect(func() -> void: if centred and not main.menu.visible: main.menu.pause()) # Brille abgesetzt oder Meta-Menü offen


## Sofort schwarz, nach sec Sekunden wieder hell
func blackout(sec: float) -> void: _fade = 1.0 + sec * 2.6; _black.visible = true


func _begun() -> void: xr.display_refresh_rate = 72.0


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
	var menu: Menu = main.menu; menu.vr = self; menu.stage = _stage; screen.add_child(menu)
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


## Lenken mit dem Stick: kleine Totzone, in der Mitte feiner
func steering() -> float:
	var x := stick(1).x if absf(stick(1).x) > absf(stick(0).x) else stick(0).x
	return signf(x) * ((absf(x) - 0.08) / 0.92) ** 1.5 if absf(x) > 0.08 else 0.0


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


func recenter() -> void: XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, false)


func press(b: String, hand: int) -> void:
	var menu: Menu = main.menu
	if menu.visible:
		if b == "ax_button": _pad(JOY_BUTTON_A)
		elif b == "by_button": _pad(JOY_BUTTON_B)
		elif b == "menu_button": _pad(JOY_BUTTON_START)
		return
	match _name(b, hand):
		"r_grip_click": main._shift(true)
		"l_grip_click": main._shift(false)
		"r_ax_button": _act("limiter")
		"r_by_button": _act("reset")
		"l_ax_button": _act("tyre")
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
	var menu: Menu = main.menu; var open := menu.visible; _place(menu); _rumble(delta, open)
	_fade = move_toward(_fade, 0.0, delta * 2.6); _black.visible = _fade > 0.0; (_black.material_override as StandardMaterial3D).albedo_color.a = minf(_fade, 1.0)
	_panel.visible = open; screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS if open else SubViewport.UPDATE_DISABLED
	if open: _navigate(delta); _point()
	else: _beam.visible = false; _dot.visible = false; _down = value("trigger", 0) > 0.3 or value("trigger", 1) > 0.3
	_sign.visible = not open; _frame += 1
	if not open: # kleine Anzeigen abwechselnd erneuern, das spart der Brille viele Zeichenaufrufe
		if _frame % 8 == 0: board.render_target_update_mode = SubViewport.UPDATE_ONCE
		for i in _slow.size():
			if _slow[i].size.x > 500 and _frame % 2 == 1 or _frame % 8 == 2 + i % 4: _slow[i].render_target_update_mode = SubViewport.UPDATE_ONCE
	var now := Time.get_ticks_usec()
	if not open and _last:
		_times.append((now - _last) / 1000.0)
		if _times.size() > 2160: _times = _times.slice(720)
	_last = 0 if open else now


## Bildrate der letzten Fahrt für die Pausenseite, sie lässt sich nur in der Brille messen
func speed() -> String:
	if _times.size() < 200: return ""
	var t := _times.slice(60); var sum := 0.0
	for v in t: sum += v
	t.sort(); return "Bildrate: %d im Schnitt, %d in den schlechtesten Momenten (Ziel 72)" % [roundi(1000.0 * t.size() / sum), roundi(1000.0 / t[int(t.size() * 0.98)])]


## Wo der Kopf ist: im Cockpit, neben dem Auto oder in der Garage
func _place(menu: Menu) -> void:
	var spot := "sitz"; var at: Transform3D = main.car.global_transform * Transform3D(Basis.IDENTITY, EYE); var p: Array = SEAT_PANEL
	if menu.garage.open:
		var room: Garage = menu.garage.room; var rear := room.shot in ["motor", "getriebe", "nummer"]; spot = "garage" + str(rear); p = ROOM_PANEL; at = _beside(room.global_position, Basis.IDENTITY, 2.42 if rear else 0.72, 5.0)
	elif menu.at_home:
		var i := menu.driver; var who: Node3D = main.rivals[i] if i >= 0 and i < main.rivals.size() else main.car; spot = "strecke%d" % i; p = ROOM_PANEL; at = _beside(who.global_position, who.global_basis, 0.66, 5.8)
	if spot != _spot:
		if _spot != "": _fade = 1.25
		_spot = spot; head.environment = menu.garage.room.cam.environment if menu.garage.open else null
	origin.global_transform = at
	if spot == "sitz" and not menu.visible: origin.global_position += main.car.global_basis * (main.car.buzz * Vector3(0.0010, 0.0022, 0.0)) # nur wenige Millimeter verschieben, nie drehen: sonst wird einem übel
	_panel.global_transform = at * Transform3D(Basis(Vector3.UP, atan2(-p[0].x, -p[0].z) if p == ROOM_PANEL else 0.0), p[0]); (_panel.mesh as QuadMesh).size = Vector2(p[1], p[1] * PANEL.y / PANEL.x)
	_sign.global_transform = at * Transform3D(Basis(Vector3.RIGHT, 0.29), Vector3(0, 0.50, -1.60))


## Standplatz neben einem Auto. angle: 0 = von vorn, plus = linke Seite. Das Auto steht rechts neben der Tafel.
func _beside(p: Vector3, b: Basis, angle: float, far: float) -> Transform3D:
	var from := p + (b * Vector3(-sin(angle), 0, -cos(angle))).slide(Vector3.UP).normalized() * far + Vector3.UP * 1.42; var to := p - from; to.y = 0.0
	return Transform3D(Basis.looking_at(to.rotated(Vector3.UP, 0.40), Vector3.UP), from)


## ersetzt im Hauptmenü die Kamerafahrt des Bildschirms
func _stage(_delta: float) -> void: main.world.follow(main.car.global_position)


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
