class_name StoryUi extends Control
## Alles Geschriebene der Story: Untertitel, Aufgabe, Pausenmenü, Kapitelkarten, Schwarz. Am Bildschirm über dem Bild, in der Brille auf einer Tafel.

signal chosen(i: int)

const WHO := {"Rolf": Color(0.98, 0.76, 0.42), "Mila": Color(0.55, 0.86, 0.72), "Jojo": Color(0.56, 0.76, 1.0), "Elias": Color(1.0, 0.52, 0.40), "Ruth": Color(0.88, 0.70, 0.95), "Nora": Color(1.0, 0.80, 0.30), "Reuss": Color(0.60, 0.80, 0.95)}
var vr := false
var open := false ## Antworten stehen offen
var darkness := 1.0 ## 1 = schwarz
var _names: Array = []
var _at := 0
var _speaker := ""
var _text := ""
var _goal := ""
var _card := ["", ""]
var _card_a := 0.0
var _hud := ""
var _t := 0.0
var _boxes: Array[Rect2] = []
var _count := ""
var _hint := ""


func _ready() -> void: process_mode = PROCESS_MODE_ALWAYS; set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE


func line(speaker: String, text: String) -> void: _speaker = speaker; _text = text; queue_redraw()
func goal(text: String) -> void: _goal = text; queue_redraw()
func hud(text: String) -> void: if text != _hud: _hud = text; queue_redraw()
func hint(text: String) -> void: _hint = text; queue_redraw()
func count(text: String) -> void: _count = text; queue_redraw()


func card(title: String, sub: String, sec: float) -> void:
	_card = [title, sub]; var t := create_tween(); t.tween_method(_card_show, 0.0, 1.0, 1.2); t.tween_interval(sec); t.tween_method(_card_show, 1.0, 0.0, 1.0); await t.finished


func _card_show(a: float) -> void: _card_a = a; queue_redraw()


func dark(to: float, sec: float) -> void:
	var t := create_tween(); t.tween_method(func(a: float) -> void: darkness = a; queue_redraw(), darkness, to, sec); await t.finished


func ask(names: Array) -> int:
	_names = names; _at = 0; open = true; queue_redraw(); var i: int = await chosen; open = false; _names = []; _boxes.clear(); queue_redraw(); return i


func move(d: int) -> void: if open: _at = posmod(_at + d, _names.size()); queue_redraw()


func confirm() -> void: if open: chosen.emit(_at)


func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and open:
		for i in _boxes.size(): if _boxes[i].has_point(e.position) and _at != i: _at = i; queue_redraw()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and open:
		for i in _boxes.size(): if _boxes[i].has_point(e.position): get_viewport().set_input_as_handled(); _at = i; confirm(); return
	elif open and e.is_action_pressed("ui_accept"): get_viewport().set_input_as_handled(); confirm()
	elif open and e.is_action_pressed("ui_up"): get_viewport().set_input_as_handled(); move(-1)
	elif open and e.is_action_pressed("ui_down"): get_viewport().set_input_as_handled(); move(1)


func _draw() -> void:
	var z := size; var f := Look.text
	if darkness > 0.0 and not vr: draw_rect(Rect2(Vector2.ZERO, z), Color(0, 0, 0, darkness))
	if _card_a > 0.0:
		var c := Color(1, 1, 1, _card_a); Look.write(self, Look.bold, _card[0], Rect2(0, z.y * 0.36, z.x, 120), 104, c, HORIZONTAL_ALIGNMENT_CENTER); Look.write(self, f, _card[1], Rect2(0, z.y * 0.36 + 116, z.x, 60), 38, Color(Look.SOFT, _card_a), HORIZONTAL_ALIGNMENT_CENTER)
		Look.slab(self, Rect2(z.x * 0.5 - 60, z.y * 0.36 - 22, 120, 8), Color(Look.ACCENT, _card_a))
	if _count: Look.write(self, Look.bold, _count, Rect2(0, z.y * 0.24, z.x, 180), 170, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	if _goal:
		var w := Look.semi.get_string_size(_goal, HORIZONTAL_ALIGNMENT_LEFT, -1, 31).x; var r := Rect2((z.x - w) * 0.5 - 40, 34, w + 80, 56); Look.slab(self, r, Color(Look.INK, 0.72)); Look.write(self, Look.semi, _goal, r, 31, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	if _hud:
		var w := Look.bold.get_string_size(_hud, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x; var r := Rect2((z.x - w) * 0.5 - 34, 96, w + 68, 48); Look.slab(self, r, Color(Look.INK, 0.60)); Look.write(self, Look.bold, _hud, r, 34, Look.ACCENT.lightened(0.25), HORIZONTAL_ALIGNMENT_CENTER)
	var y := z.y - 60.0
	if _hint and not open: var hw := Look.semi.get_string_size(_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x; var hr := Rect2((z.x - hw) * 0.5 - 30, y - 8.0, hw + 60, 46); Look.slab(self, hr, Look.ACCENT); Look.write(self, Look.semi, _hint, hr, 27, Look.INK, HORIZONTAL_ALIGNMENT_CENTER); y -= 52.0
	if open:
		_boxes.clear(); var hint := "Stick hoch oder runter, A oder Trigger" if vr else "Pfeiltasten und Enter, oder Maus"; Look.write(self, f, hint, Rect2(0, y, z.x, 30), 21, Color(Look.SOFT, 0.8), HORIZONTAL_ALIGNMENT_CENTER); y -= _names.size() * 62.0 + 4.0
		for i in _names.size():
			var on := i == _at; var r := Rect2(z.x * 0.5 - 480, y + i * 62.0, 960, 54); _boxes.append(r); Look.slab(self, r, Look.ACCENT if on else Color(Look.INK, 0.80)); Look.write(self, Look.semi, _names[i], r, 31, Look.INK if on else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		y -= 26.0
	if _text:
		var wide := minf(minf(1120.0, z.x - 160.0), maxf(f.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 37).x + 4.0, 220.0)); var h := f.get_multiline_string_size(_text, HORIZONTAL_ALIGNMENT_CENTER, wide, 37).y; var top := y - h - 8.0; var x := (z.x - wide) * 0.5; draw_style_box(_box(), Rect2(x - 34, top - 54, wide + 68, h + 72))
		Look.write(self, Look.semi, _speaker.to_upper(), Rect2(0, top - 46, z.x, 38), 27, WHO.get(_speaker, Look.SOFT), HORIZONTAL_ALIGNMENT_CENTER); draw_multiline_string(f, Vector2(x, top + f.get_ascent(37)), _text, HORIZONTAL_ALIGNMENT_CENTER, wide, 37, -1, Color.WHITE)


static func _box() -> StyleBoxFlat: var b := StyleBoxFlat.new(); b.bg_color = Color(Look.INK, 0.66); b.set_corner_radius_all(12); return b
