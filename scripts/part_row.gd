class_name PartRow extends MenuRow
## Zeile eines Tuningteils: vier Stufen als Felder. Enter schaltet die nächste frei, links und rechts baut freigeschaltete um.

signal wanted
var id := ""


func _pressed() -> void: wanted.emit()


func step(by: int) -> void:
	if Tuning.fit(id, Tuning.fitted[id] + by): changed.emit(Tuning.fitted[id]); queue_redraw()
	else: refused.emit()


func _gui_input(e: InputEvent) -> void:
	for a: Array in [["ui_left", -1], ["ui_right", 1]]:
		if e.is_action_pressed(a[0]): accept_event(); step(a[1])


func _draw() -> void:
	super(); var c := Color.WHITE.lerp(Look.INK, _f); var have: int = Tuning.owned[id]; var on: int = Tuning.fitted[id]
	for i in Tuning.TOP:
		var r := Rect2(size.x - 330 + 74 * i, (size.y - 6.0) * 0.5 - 9.0, 74, 18); Look.slab(self, r.grow_individual(0, 0, -6, 0), Color(c, 0.16))
		if i < on: Look.slab(self, r.grow_individual(0, 0, -6, 0), Look.ACCENT.lerp(Look.INK, _f))
		elif i < have: Look.slab(self, r.grow_individual(0, 0, -6, 0), Color(c, 0.45))
		elif i == have and Tuning.points() > 0: Look.write(self, Look.strong, "+", Rect2(r.position + Vector2(0, -2), r.size - Vector2(6, 0)), 27, Color(c, 0.6 + 0.4 * _f), HORIZONTAL_ALIGNMENT_CENTER)
