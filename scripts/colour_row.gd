class_name ColourRow extends MenuRow
## Zeile mit Farbfeld neben dem Namen der Farbe


func _draw() -> void:
	super(); var r := Rect2(size.x - 372, 9, 62, size.y - 24); Look.slab(self, r.grow(2.0), Color(1, 1, 1, 0.55).lerp(Look.INK, _f)); Look.slab(self, r, Tuning.colour(at).linear_to_srgb())
