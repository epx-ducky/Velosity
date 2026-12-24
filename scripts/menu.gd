class_name Menu extends CanvasLayer
## Tastenbelegung vor der ersten Fahrt und Pausenmenü (Esc). Hält das Spiel an, solange etwas offen ist.

signal restart
signal level_changed
signal keys_changed

var car: Car
var binding := -1 ## Zeile, die gerade belegt wird, -1 = keine Belegung offen
var draft := {}
var _done := {} ## in diesem Durchgang schon bestätigte Aktionen
var _wait_axis := "" ## Achse muss erst zurück, bevor sie wieder zählt
var _root := PanelContainer.new()
var _list := VBoxContainer.new()
var _msg := Label.new()
var _demo: CarSound ## Hörprobe im Menü
var _demo_g: Drivetrain
var _demo_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; layer = 10; visible = false
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.55); dim.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(dim)
	var mid := CenterContainer.new(); mid.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(mid); mid.add_child(_root)
	var b := StyleBoxFlat.new(); b.bg_color = Color(0.012, 0.018, 0.035, 0.96); b.border_color = Color(0.85, 0.2, 0.08); b.border_width_top = 5; b.set_corner_radius_all(12); b.set_content_margin_all(36); _root.add_theme_stylebox_override("panel", b)
	_list.add_theme_constant_override("separation", 10); _list.custom_minimum_size.x = 780; _root.add_child(_list)


func _label(t: String, px := 26, c := Color.WHITE) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", px); l.add_theme_color_override("font_color", c); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _list.add_child(l); return l


func _button(t: String, f: Callable) -> Button:
	var b := Button.new(); b.text = t; b.add_theme_font_size_override("font_size", 28); b.custom_minimum_size.y = 58; b.pressed.connect(f); _list.add_child(b); return b


## Umschalter: ändert etwas, zeichnet das Menü neu und bleibt auf derselben Zeile
func _toggle(t: String, f: Callable, page := pause) -> Button:
	var i := _list.get_child_count(); return _button(t, func() -> void: f.call(); page.call(); (_list.get_child(i) as Button).grab_focus())


func _clear() -> void:
	for c in _list.get_children(): _list.remove_child(c); c.queue_free()


func _show(on: bool) -> void: visible = on; get_tree().paused = on; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_HIDDEN


func close() -> void: binding = -1; _show(false)


func pause() -> void:
	binding = -1; _show(true); _clear(); _label("Pause", 44)
	_button("Weiterfahren", close).grab_focus()
	_button("Tasten ändern", bind)
	_toggle("Schaltung: " + ("Automatik" if car.gears.auto else "Manuell"), func() -> void: car.gears.auto = not car.gears.auto; Prefs.put("schaltung", "automatik" if car.gears.auto else "manuell"))
	_toggle("Schalthinweise: " + ("An" if Prefs.get_("schalthinweise") else "Aus"), func() -> void: Prefs.put("schalthinweise", not Prefs.get_("schalthinweise")))
	var levels: Array = Prefs.data("drivers").staerke.keys(); _toggle("Gegner: " + (Prefs.get_("gegner_staerke") as String).capitalize(), func() -> void: Prefs.put("gegner_staerke", levels[(levels.find(Prefs.get_("gegner_staerke")) + 1) % levels.size()]); level_changed.emit())
	_toggle("Minikarte: " + ("An" if Prefs.get_("minikarte") else "Aus"), func() -> void: Prefs.put("minikarte", not Prefs.get_("minikarte")))
	_toggle("Vollbild: " + ("An" if Prefs.get_("vollbild") else "Aus"), func() -> void: Prefs.put("vollbild", not Prefs.get_("vollbild")); Prefs.screen(get_window()))
	_button("Motorsound: " + CarSound.NAMES[CarSound.choice], sounds)
	_button("Neustart", func() -> void: close(); restart.emit())
	_button("Spiel beenden", func() -> void: get_tree().quit())


## Alle vorhandenen Motorsounds zur Wahl, jeder Klick spielt ihn kurz an
func sounds() -> void:
	_clear(); _label("Motorsound", 44)
	for k in CarSound.choices(): _toggle(("●  " if k == CarSound.choice else "     ") + CarSound.NAMES[k], func() -> void: CarSound.choice = k; Prefs.put("motorsound", k); _preview(), sounds).name = k
	_label("Anklicken zum Anhören. Der gewählte Sound gilt sofort.", 22, Color(0.62, 0.67, 0.75))
	_button("Zurück", pause)


## Kurzes Hochdrehen und Gaswegnehmen mit dem gewählten Sound, auch bei angehaltenem Spiel
func _preview() -> void:
	if is_instance_valid(_demo): _demo.queue_free()
	_demo = CarSound.new(); add_child(_demo); _demo_t = -0.3; _demo_g = Drivetrain.new()


func _process(delta: float) -> void:
	if not is_instance_valid(_demo): return
	_demo_t += delta; var on := _demo_t < 1.9; _demo_g.rpm = clampf(5200.0 + 2300.0 * _demo_t, 5200.0, 9500.0) if on else 9500.0 - 2600.0 * (_demo_t - 1.9)
	_demo.update(delta, _demo_g, 1.0 if on else 0.0, 0.0, Track.ROAD, 0.0)
	if _demo_t > 3.0 or not visible: _demo.queue_free()


# ------------------------------------------------------------ Belegung
func bind() -> void: binding = 0; draft = Keys.map.duplicate(); _done = {}; _show(true); _draw_bind("")


func _draw_bind(msg: String) -> void:
	_clear(); _label("Tasten belegen", 44)
	_label("Drücke die Taste für: %s" % Keys.ACTIONS[binding][1], 32, Dash.YELLOW)
	var grid := GridContainer.new(); grid.columns = 2; grid.add_theme_constant_override("h_separation", 60); grid.add_theme_constant_override("v_separation", 6); _list.add_child(grid)
	for i in Keys.ACTIONS.size():
		var a: Array = Keys.ACTIONS[i]; var c := Dash.YELLOW if i == binding else Color.WHITE if _done.has(a[0]) else Color(0.62, 0.67, 0.75)
		for t: String in [("▶ " if i == binding else "    ") + a[1], Keys.label(draft[a[0]])]:
			var l := Label.new(); l.text = t; l.custom_minimum_size.x = 340; l.add_theme_font_size_override("font_size", 28); l.add_theme_color_override("font_color", c); grid.add_child(l)
	_msg = _label(msg if msg else " ", 24, Color(1.0, 0.45, 0.3))
	var b := _button("Alles übernehmen (Enter)", accept); b.focus_mode = Control.FOCUS_NONE; b.disabled = "" in draft.values()
	_label("Gamepad geht auch. Später ändern: F1 oder Esc.", 22, Color(0.62, 0.67, 0.75))


## Belegt die aktuelle Zeile. Gibt den Grund zurück, wenn es nicht geht.
func assign(c: String) -> String:
	var act: String = Keys.ACTIONS[binding][0]
	if c[0] == "k" and Keys.FIXED_NAMES.has(int(c.substr(1))): return "%s ist fest für %s vergeben. Bitte eine andere Taste." % [Keys.label(c), Keys.FIXED_NAMES[int(c.substr(1))]]
	for a: Array in Keys.ACTIONS:
		if a[0] != act and draft[a[0]] == c:
			if _done.has(a[0]): return "%s ist schon mit „%s“ belegt. Bitte eine andere Taste." % [Keys.label(c), a[1]]
			draft[a[0]] = "" # Vorschlag einer späteren Zeile weicht, sie wird noch gefragt
	draft[act] = c; _done[act] = true; binding += 1
	if binding >= Keys.ACTIONS.size(): accept()
	return ""


func accept() -> void:
	if "" in draft.values(): _draw_bind("Es fehlt noch eine Taste."); return
	Keys.map = draft.duplicate(); Keys.write(); Keys.apply(); keys_changed.emit(); close()


func _input(e: InputEvent) -> void:
	if not visible: return
	if binding < 0:
		if e.is_action_pressed("menu"): get_viewport().set_input_as_handled(); close()
		return
	if e is InputEventJoypadMotion:
		var ax := "a%d" % e.axis
		if absf(e.axis_value) < 0.3 and _wait_axis == ax: _wait_axis = ""
		if _wait_axis == ax: return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]: get_viewport().set_input_as_handled(); accept(); return
	var c := Keys.code(e)
	if c == "": return
	get_viewport().set_input_as_handled()
	if c[0] == "a": _wait_axis = c.substr(0, c.length() - 1)
	var why := assign(c)
	if binding >= 0: _draw_bind(why)
