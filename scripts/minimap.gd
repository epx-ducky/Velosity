class_name MiniMap extends Control
## Streckenkarte aus den Streckendaten, Norden oben. Eigenes Auto als Pfeil, Gegner als Punkte in Wagenfarbe mit Platz.

const SIZE := Vector2(250, 250)
const ACCENT := Color(1.0, 0.36, 0.22)
var track: Track
var car: Car
var rivals: Array[Rival] = []
var field: Field
var _way: PackedVector2Array
var _pit: PackedVector2Array
var _f := 1.0
var _mid := Vector2.ZERO
var _font := ThemeDB.fallback_font
var _t := 0.0


func _ready() -> void:
	size = SIZE; mouse_filter = MOUSE_FILTER_IGNORE; var box := Rect2(track.pos[0].x, track.pos[0].z, 0, 0); var raw := PackedVector2Array()
	for i in range(0, track.n, 6): var p := Vector2(track.pos[i].x, track.pos[i].z); raw.append(p); box = box.expand(p)
	raw.append(raw[0]); _mid = box.get_center(); _f = minf((SIZE.x - 40.0) / maxf(box.size.x, 1.0), (SIZE.y - 40.0) / maxf(box.size.y, 1.0))
	size = Vector2(SIZE.x, box.size.y * _f + 40.0) # nur so hoch wie nötig, damit der Halo frei bleibt
	var a: float = track.d.island[0]; var l: float = track.d.island[1] - a # Boxengasse, zur Lesbarkeit weiter abgesetzt als in echt
	for k in 21: var s := a + l * k / 20.0; var i := int(fposmod(s, track.length) / track.length * track.n) % track.n; _pit.append(_at(Vector2(track.pos[i].x, track.pos[i].z)) + track.right[i] * (0.0 if k in [0, 20] else 7.0))
	for p in raw: _way.append(_at(p))


func _at(p: Vector2) -> Vector2: return (p - _mid) * _f + size * 0.5


func _process(delta: float) -> void:
	_t += delta
	if _t > 0.05 and is_visible_in_tree(): _t = 0.0; queue_redraw()


func _draw() -> void:
	draw_polyline(_way, Color(0, 0, 0, 0.65), 9.0, true); draw_polyline(_way, Color(0.93, 0.95, 1.0, 0.95), 4.0, true)
	draw_polyline(_pit, Color(0.45, 0.75, 1.0, 0.95), 2.0, true)
	var i := int(track.start / track.length * track.n) % track.n; var c := _at(Vector2(track.pos[i].x, track.pos[i].z)); draw_line(c - track.right[i] * 9.0, c + track.right[i] * 9.0, ACCENT, 3.0, true)
	var list := field.order() if field else ([] as Array[Vehicle]); list.reverse()
	for v in list:
		if v == car: continue
		var p := _at(Vector2(v.position.x, v.position.z)); var col := (v as Rival).colour; var t := str(list.size() - list.find(v)); var bright := col.get_luminance() > 0.45
		draw_circle(p, 8.5, Color.WHITE, true, -1.0, true); draw_circle(p, 7.0, col, true, -1.0, true); draw_string(_font, p + Vector2(-7, 4), t, HORIZONTAL_ALIGNMENT_CENTER, 14, 11, Color.BLACK if bright else Color.WHITE)
	var m := _at(Vector2(car.position.x, car.position.z)); var f := Vector2.from_angle(car.yaw); var r := Vector2(-f.y, f.x)
	draw_colored_polygon(PackedVector2Array([m + f * 16.0, m - f * 10.0 + r * 11.0, m - f * 5.0, m - f * 10.0 - r * 11.0]), Color.WHITE); draw_colored_polygon(PackedVector2Array([m + f * 12.5, m - f * 7.6 + r * 7.8, m - f * 3.4, m - f * 7.6 - r * 7.8]), ACCENT)
