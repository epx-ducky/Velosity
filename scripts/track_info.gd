class_name TrackInfo extends RefCounted
## Steckbriefe aller Strecken aus data/tracks/*.json: Umriss, Länge, Kurven. Fahrbar ist nur, was "fertig" ist.

static var _all: Array[Dictionary] = []


static func all() -> Array[Dictionary]:
	if _all: return _all
	for f in ResourceLoader.list_directory("res://data/tracks"):
		if f.ends_with(".json"): var d: Dictionary = (load("res://data/tracks/" + f) as JSON).data.duplicate(); d.id = f.get_basename(); d.fertig = d.get("fertig", false); d.umriss = outline(d.kurven); d.laenge = _length(d.umriss); _all.append(d)
	_all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.fertig and not b.fertig or a.fertig == b.fertig and a.name < b.name)
	return _all


static func find(id: String) -> Dictionary:
	for d in all():
		if d.id == id and d.fertig: return d
	return all()[0]


## Gewählte Strecke; --strecke=<id> lädt zum Prüfen auch unfertige
static func chosen() -> Dictionary:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--strecke="): for d in all(): if d.id == a.get_slice("=", 1): return d
	StoryBook.from_args(); return find(StoryBook.now.strecke if StoryBook.driving() else Prefs.get_("strecke"))


## Eckpunkte mit Radius zu einem Linienzug, y zeigt im Bild nach unten (Norden oben)
static func outline(k: Array) -> PackedVector2Array:
	var out := PackedVector2Array(); var n := k.size()
	for i in n:
		var v := Vector2(k[i].x, -k[i].y); var a := (Vector2(k[i - 1].x, -k[i - 1].y) - v).normalized(); var q: Dictionary = k[(i + 1) % n]; var b := (Vector2(q.x, -q.y) - v).normalized(); var half := absf(a.angle_to(b)) * 0.5; var r: float = k[i].radius
		var m := v + (a + b).normalized() * r / sin(half); var p := v + a * r / tan(half) - m; var turn := p.angle_to(v + b * r / tan(half) - m)
		for j in 17: out.append(m + p.rotated(turn * j / 16.0))
	out.append(out[0]); return out


static func _length(p: PackedVector2Array) -> float:
	var l := 0.0
	for i in p.size() - 1: l += p[i].distance_to(p[i + 1])
	return l


## Umriss in ein Rechteck eingepasst zeichnen
static func draw(on: CanvasItem, d: Dictionary, r: Rect2, c: Color, w := 5.0) -> void:
	var box := Rect2(d.umriss[0], Vector2.ZERO); var way := PackedVector2Array()
	for p: Vector2 in d.umriss: box = box.expand(p)
	var f := minf(r.size.x / box.size.x, r.size.y / box.size.y); var fit := func(p: Vector2) -> Vector2: return (p - box.get_center()) * f + r.get_center()
	for p: Vector2 in d.umriss: way.append(fit.call(p))
	on.draw_polyline(way, Color(0, 0, 0, 0.6), w + 6.0, true); on.draw_polyline(way, c, w, true); var s: Vector2 = fit.call(Vector2(d.start[0], -d.start[1])); on.draw_circle(s, w + 2.5, Look.INK, true, -1.0, true); on.draw_circle(s, w, Color.WHITE, true, -1.0, true)
