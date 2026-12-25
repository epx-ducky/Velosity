class_name Keys extends RefCounted
## Tastenbelegung: physische Tasten und Gamepad, gespeichert in user://tasten.cfg

const FILE := "user://tasten.cfg"
const ACTIONS: Array = [["gas", "Gas", KEY_W], ["brake", "Bremse", KEY_S], ["left", "Links lenken", KEY_A], ["right", "Rechts lenken", KEY_D], ["shift_up", "Hochschalten", KEY_E], ["shift_down", "Runterschalten", KEY_Q], ["drs", "Heckflügel (DRS)", KEY_SPACE], ["reset", "Zurücksetzen", KEY_R], ["limiter", "Tempo 80 (Box)", KEY_L], ["tyre", "Reifen für den Stopp", KEY_T]]
const FIXED := {"restart": KEY_BACKSPACE, "auto": KEY_P, "help": KEY_H, "keys": KEY_F1, "menu": KEY_ESCAPE}
const FIXED_NAMES := {KEY_BACKSPACE: "Neustart", KEY_P: "Autopilot", KEY_H: "Hilfe", KEY_F1: "Tasten ändern", KEY_ESCAPE: "das Menü", KEY_ENTER: "Alles übernehmen", KEY_KP_ENTER: "Alles übernehmen"}
const ARROWS := {"gas": KEY_UP, "brake": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT} ## zusätzlich, solange frei
const PAD := {"gas": [JOY_AXIS_TRIGGER_RIGHT, 1], "brake": [JOY_AXIS_TRIGGER_LEFT, 1], "left": [JOY_AXIS_LEFT_X, -1], "right": [JOY_AXIS_LEFT_X, 1], "shift_up": JOY_BUTTON_RIGHT_SHOULDER, "shift_down": JOY_BUTTON_LEFT_SHOULDER, "drs": JOY_BUTTON_Y, "reset": JOY_BUTTON_X, "limiter": JOY_BUTTON_A, "tyre": JOY_BUTTON_DPAD_UP}
const PAD_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_DPAD_UP: "Steuerkreuz ↑", JOY_BUTTON_DPAD_DOWN: "Steuerkreuz ↓", JOY_BUTTON_DPAD_LEFT: "Steuerkreuz ←", JOY_BUTTON_DPAD_RIGHT: "Steuerkreuz →"}

static var map := {} ## Aktion -> Code: "k87" Taste, "b10" Gamepad-Knopf, "a5+" Achse


static func defaults() -> Dictionary:
	var m := {}
	for a: Array in ACTIONS: m[a[0]] = "k%d" % a[2]
	return m


static func read(path := FILE) -> bool:
	map = defaults(); var c := ConfigFile.new()
	if c.load(path) != OK: return false
	for a: Array in ACTIONS:
		var v := str(c.get_value("tasten", a[0], ""))
		if v == "" and not c.has_section_key("tasten", a[0]): v = _free(a[2], c) # neue Aktion seit dem Speichern: eigene Belegung bleibt
		if to_event(v) == null: map = defaults(); return false # beschädigt: neu fragen
		map[a[0]] = v
	return true


static func _free(want: int, c: ConfigFile) -> String:
	var used := Array(c.get_section_keys("tasten")).map(func(k: String) -> String: return str(c.get_value("tasten", k)))
	for k: int in [want, KEY_B, KEY_N, KEY_M, KEY_G]: if "k%d" % k not in used: return "k%d" % k
	return "k%d" % KEY_1


static func write(path := FILE) -> void:
	var c := ConfigFile.new()
	for k: String in map: c.set_value("tasten", k, map[k])
	if c.save(path) != OK: push_warning("Tastenbelegung konnte nicht gespeichert werden")


## Eingabe -> Code, "" wenn sie nicht als Belegung taugt
static func code(e: InputEvent) -> String:
	if e is InputEventKey and e.pressed and not e.echo: return "k%d" % (e.physical_keycode if e.physical_keycode else e.keycode)
	if e is InputEventJoypadButton and e.pressed: return "b%d" % e.button_index
	if e is InputEventJoypadMotion and absf(e.axis_value) > 0.6: return "a%d%s" % [e.axis, "+" if e.axis_value > 0.0 else "-"]
	return ""


static func to_event(c: String) -> InputEvent:
	if c.length() < 2: return null
	if c[0] == "k": var k := InputEventKey.new(); k.physical_keycode = int(c.substr(1)) as Key; return k
	if c[0] == "b": var b := InputEventJoypadButton.new(); b.button_index = int(c.substr(1)) as JoyButton; b.device = -1; return b
	if c[0] == "a": var a := InputEventJoypadMotion.new(); a.axis = int(c.substr(1, c.length() - 2)) as JoyAxis; a.axis_value = 1.0 if c.ends_with("+") else -1.0; a.device = -1; return a
	return null


static func label(c: String) -> String:
	if c == "": return "–"
	if c[0] == "b": return "Gamepad " + str(PAD_NAMES.get(int(c.substr(1)), c.substr(1)))
	if c[0] == "a": return "Gamepad Achse %s" % c.substr(1)
	var p := int(c.substr(1)) as Key; var names := {KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→", KEY_SPACE: "Leertaste", KEY_SHIFT: "Umschalt", KEY_CTRL: "Strg", KEY_ALT: "Alt", KEY_META: "Cmd", KEY_TAB: "Tab", KEY_ESCAPE: "Esc", KEY_ENTER: "Enter", KEY_KP_ENTER: "Enter", KEY_BACKSPACE: "Rücktaste", KEY_CAPSLOCK: "Feststelltaste"}
	if names.has(p): return names[p]
	var k := DisplayServer.keyboard_get_keycode_from_physical(p) if DisplayServer.get_name() != "headless" else p # Beschriftung der echten Tastatur
	return OS.get_keycode_string(k if k else p)


static func apply() -> void:
	for a: Array in ACTIONS:
		_fresh(a[0]); InputMap.action_add_event(a[0], to_event(map[a[0]]))
		if ARROWS.has(a[0]) and "k%d" % ARROWS[a[0]] not in map.values(): InputMap.action_add_event(a[0], to_event("k%d" % ARROWS[a[0]]))
		var p: Variant = PAD[a[0]]; var c: String = "b%d" % p if p is int else "a%d%s" % [p[0], "+" if p[1] > 0 else "-"]
		if c not in map.values() and not map[a[0]][0] in ["a", "b"]: InputMap.action_add_event(a[0], to_event(c))
	for f: String in FIXED: _fresh(f); InputMap.action_add_event(f, to_event("k%d" % FIXED[f]))
	InputMap.action_add_event("menu", to_event("b%d" % JOY_BUTTON_START))
	for a: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]: # im Menü, fehlt in den Vorgaben von Godot
		if not InputMap.event_is_action(to_event("b%d" % a[1]), a[0]): InputMap.action_add_event(a[0], to_event("b%d" % a[1]))


static func _fresh(a: String) -> void:
	if InputMap.has_action(a): InputMap.action_erase_events(a)
	else: InputMap.add_action(a, 0.05)
