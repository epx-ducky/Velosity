class_name SpecPanel extends Control
## Werte des Autos als Balken. `next` zeigt daneben, was sich mit dem nächsten Teil ändern würde.

## Schlüssel, Name, Einheit, Nachkommastellen, Balken von, bis (bis ist immer besser)
const ROWS := [["spitze", "Spitze", "km/h", 0, 290.0, 400.0], ["ps", "Leistung", "PS", 0, 850.0, 1360.0], ["kg", "Gewicht", "kg", 0, 820.0, 740.0], ["auf100", "0 auf 100", "s", 2, 2.7, 1.7], ["auf200", "0 auf 200", "s", 2, 6.0, 3.6], ["bremsweg", "Bremsen 200 auf 0", "m", 1, 72.0, 50.0], ["kurve", "Kurve bei 200", "g", 2, 2.7, 4.0]]
const SIZE := Vector2(860, 172)
const GOOD := Color(0.25, 0.92, 0.45)
const BAD := Color(1.0, 0.42, 0.30)
var now := {}
var next := {}
var place := "" ## Strecke der Rundenzeit
var _shown := {}


func _ready() -> void: size = SIZE; mouse_filter = Control.MOUSE_FILTER_IGNORE


func put(now_: Dictionary, next_ := {}) -> void: now = now_; next = next_; queue_redraw()


func _process(delta: float) -> void:
	var moved := false
	for k: String in now:
		var v: float = _shown.get(k, now[k])
		if absf(v - now[k]) > 0.0005: _shown[k] = lerpf(v, now[k], 1.0 - exp(-delta * 9.0)); moved = true
		else: _shown[k] = now[k]
	if moved: queue_redraw()


static func num(v: float, n: int) -> String: return String.num(v, n).pad_decimals(n).replace(".", ",")


func _draw() -> void:
	if now.is_empty(): return
	draw_rect(Rect2(Vector2.ZERO, size), Color(Look.INK, 0.82)); draw_rect(Rect2(0, 0, size.x, 5), Look.ACCENT); var w := (size.x - 24.0) / 4.0
	for i in ROWS.size():
		var r: Array = ROWS[i]; var at := Vector2(24.0 + w * (i % 4), 14.0 + 78.0 * (i / 4)); var v: float = _shown.get(r[0], now[r[0]]); var f := func(q: float) -> float: return clampf(inverse_lerp(r[4], r[5], q), 0.03, 1.0)
		var bar := Rect2(at + Vector2(0, 56), Vector2(w - 24.0, 8)); Look.slab(self, bar, Color(1, 1, 1, 0.13)); var a: float = f.call(v); var d: float = next[r[0]] - now[r[0]] if next else 0.0; var t := num(v, r[3])
		if absf(d) >= 0.5 * 10.0 ** -r[3]:
			var b: float = f.call(next[r[0]]); var tint := GOOD if (d > 0.0) == (r[5] > r[4]) else BAD; Look.slab(self, Rect2(bar.position, Vector2(bar.size.x * maxf(a, b), 8)), tint); a = minf(a, b); _delta(d, r[3], at, w, tint)
		Look.slab(self, Rect2(bar.position, Vector2(bar.size.x * a, 8)), Look.ACCENT); _cell(r[1], t, r[2], at, w)
	var at := Vector2(24.0 + w * 3.0, 92.0); _cell("Runde " + place, Car.clock(_shown.get("runde", now.runde)).replace(".", ","), "", at, w); Look.write(self, Look.text, "gerechnet", Rect2(at + Vector2(0, 48), Vector2(w, 20)), 16, Color(Look.SOFT, 0.75))
	if next and absf(next.runde - now.runde) > 0.005: _delta(next.runde - now.runde, 2, at, w, BAD if next.runde > now.runde else GOOD)


func _cell(title: String, t: String, unit: String, at: Vector2, w: float) -> void:
	Look.write(self, Look.text, title, Rect2(at, Vector2(w - 10.0, 20)), 18, Look.SOFT); Look.write(self, Look.bold, t, Rect2(at + Vector2(0, 21), Vector2(w, 32)), 31, Color.WHITE)
	Look.write(self, Look.text, unit, Rect2(at + Vector2(Look.bold.get_string_size(t, 0, -1, 31).x + 7.0, 25), Vector2(60, 28)), 18, Look.SOFT)


func _delta(d: float, n: int, at: Vector2, w: float, c: Color) -> void: Look.write(self, Look.strong, ("+" if d > 0.0 else "−") + num(absf(d), n), Rect2(at + Vector2(0, 23), Vector2(w - 26.0, 30)), 22, c, HORIZONTAL_ALIGNMENT_RIGHT)
