class_name MenuRow extends BaseButton
## Eine Menüzeile mit schrägem Balken. Mit `values` schaltet sie links und rechts um, mit `tag` ist sie sichtbar, aber gesperrt.

signal changed(i: int)
signal refused
var title := ""
var hint := "" ## Erklärung unten, solange die Zeile gewählt ist
var values: PackedStringArray = []
var at := 0
var tag := ""
var note := "" ## Text rechts, zum Beispiel die belegte Taste
var big := false
var lead := false ## wichtigste Zeile der Seite, auch ungewählt eingefärbt
var plate := {} ## Fahrerzeile: farbe, akzent, nummer
var _f := 0.0
var _left := false ## Klick auf den linken Pfeil schaltet zurück


func _ready() -> void:
	custom_minimum_size = Vector2(640, 78 if big else 53); focus_mode = Control.FOCUS_ALL; mouse_entered.connect(grab_focus); focus_entered.connect(queue_redraw); mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accessibility_name = title + (": " + values[at] if values else "")


func _process(delta: float) -> void:
	var to := float(has_focus())
	if _f != to: _f = move_toward(_f, to, delta * 7.0); queue_redraw()


## Weiter- oder zurückschalten
func step(by: int) -> void:
	if tag or values.is_empty(): return
	at = posmod(at + by, values.size()); accessibility_name = title + ": " + values[at]; queue_redraw(); changed.emit(at)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton: _left = Rect2(size.x - 300, 0, 70, size.y).has_point(e.position)
	elif e is InputEventKey or e is InputEventJoypadButton: _left = false
	for a: Array in [["ui_left", -1], ["ui_right", 1]]:
		if values and e.is_action_pressed(a[0], true): accept_event(); step(a[1])


func _pressed() -> void:
	if tag: refused.emit()
	elif values: step(-1 if _left else 1)


func _draw() -> void:
	var k := 1.0 - (1.0 - _f) ** 3; var h := size.y; var off := tag != ""; var bar := Color(0.42, 0.46, 0.55) if off else Look.ACCENT; var full := Rect2(0, 0, size.x, h - 6.0)
	if lead: Look.slab(self, full, Color(Look.ACCENT, 0.30))
	elif not big: Look.slab(self, full, Color(Look.INK, 0.74))
	if k > 0.0: Look.slab(self, Rect2(0, 0, full.size.x * lerpf(0.35, 1.0, k), full.size.y), Color(bar, k))
	var c := (Color(0.52, 0.56, 0.64) if off else Color.WHITE).lerp(Look.INK if not off else Color.WHITE, k if not off else k * 0.8); var x := 34.0 + 12.0 * k
	if plate:
		var p := Rect2(x - 8.0, 5.0, 68.0, h - 16.0); Look.slab(self, p, Look.paint(plate.farbe)); var ac := Look.paint(plate.akzent); draw_rect(Rect2(p.position.x + 4.0, p.end.y - 5.0, p.size.x - 16.0, 5.0), ac)
		Look.write(self, Look.bold, str(int(plate.nummer)), Rect2(p.position, p.size - Vector2(0, 3)), 30, Look.INK if Look.paint(plate.farbe).get_luminance() > 0.5 else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER); x += 80.0
	Look.write(self, Look.bold if big else Look.semi, title.to_upper() if big else title, Rect2(x, 0, size.x - x, full.size.y), 52 if big else 31, c)
	if off: Look.write(self, Look.strong, tag, Rect2(size.x - 250, 0, 220, full.size.y), 21, c, HORIZONTAL_ALIGNMENT_RIGHT)
	elif note: Look.write(self, Look.strong, note, Rect2(size.x - 330, 0, 300, full.size.y), 27, c, HORIZONTAL_ALIGNMENT_RIGHT)
	elif values:
		var r := Rect2(size.x - 300, 0, 280, full.size.y); Look.write(self, Look.strong, values[at], Rect2(r.position.x + 40, 0, 200, r.size.y), 27, c, HORIZONTAL_ALIGNMENT_CENTER)
		for s: float in [-1.0, 1.0]:
			var m := Vector2(r.get_center().x + s * 122.0, full.size.y * 0.5); draw_polyline(PackedVector2Array([m + Vector2(-4 * s, -9), m + Vector2(5 * s, 0), m + Vector2(-4 * s, 9)]), Color(c, 0.35 + 0.65 * k), 3.0, true)
