class_name TrackCard extends BaseButton
## Karte einer Strecke mit Umriss, Länge, Kurvenzahl und Bestzeit

var info: Dictionary
var best := 0.0
var chosen := false
var _f := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(338, 500); focus_mode = Control.FOCUS_ALL if not disabled else Control.FOCUS_NONE
	if not disabled: mouse_entered.connect(grab_focus); mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accessibility_name = "%s%s" % [info.name, "" if info.fertig else ", kommt bald"]


func _process(delta: float) -> void:
	var to := float(has_focus() and not disabled)
	if _f != to: _f = move_toward(_f, to, delta * 7.0); queue_redraw()


func _draw() -> void:
	var open: bool = info.fertig; var w := size.x; var tint := Color(info.farbe) if open else Color(info.farbe).lerp(Color(0.45, 0.48, 0.55), 0.6); var dim := 1.0 if open else 0.6
	draw_rect(Rect2(Vector2.ZERO, size), Color(Look.INK, 0.84)); draw_rect(Rect2(0, 0, w, 6), tint)
	if _f > 0.0: draw_rect(Rect2(Vector2.ZERO, size).grow(-2.0), Color(Look.ACCENT, _f), false, 4.0)
	TrackInfo.draw(self, info, Rect2(44, 40, w - 88, 196), tint)
	Look.write(self, Look.bold, info.name, Rect2(26, 250, w - 40, 50), 38, Color(1, 1, 1, dim))
	draw_multiline_string(Look.text, Vector2(26, 322), info.beschreibung, HORIZONTAL_ALIGNMENT_LEFT, w - 50, 20, 3, Color(Look.SOFT, maxf(dim, 0.75)))
	var y := 402.0
	for q: Array in [["Länge", ("%.1f km" % (info.laenge / 1000.0)).replace(".", ",")], ["Kurven", str(info.kurven.size())], ["Bestzeit", Car.clock(best) if best > 0.0 else "–"]]:
		var x: float = 26.0 + {"Länge": 0.0, "Kurven": 102.0, "Bestzeit": 180.0}[q[0]]; Look.write(self, Look.text, q[0], Rect2(x, y, 130, 22), 18, Color(Look.SOFT, dim)); Look.write(self, Look.strong, q[1], Rect2(x, y + 22, 140, 30), 26, Color(1, 1, 1, dim))
	if not open: Look.slab(self, Rect2(w - 156, 18, 144, 32), Color(0.30, 0.33, 0.40)); Look.write(self, Look.strong, "KOMMT BALD", Rect2(w - 156, 18, 144, 32), 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	elif chosen: Look.slab(self, Rect2(w - 142, 18, 130, 32), Look.ACCENT); Look.write(self, Look.strong, "GEWÄHLT", Rect2(w - 142, 18, 130, 32), 19, Look.INK, HORIZONTAL_ALIGNMENT_CENTER)
