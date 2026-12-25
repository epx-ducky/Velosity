class_name Dash extends Control
## Anzeige im Lenkrad (dots = false) und klein unten rechts (dots = true): Gang, Drehzahl, Tempo, Zeit, Schaltpunkte.

const SIZE := Vector2(768, 416)
const GREEN := Color(0.02, 1.0, 0.08); const RED := Color(1.0, 0.03, 0.02); const YELLOW := Color(1.0, 0.62, 0.0)

var car: Car
var dots := false
var _font := ThemeDB.fallback_font


static func dot_color(i: int, lit: int, blink: bool) -> Color:
	if blink: return RED if fmod(Time.get_ticks_msec() / 1000.0, 0.1) < 0.05 else Color.TRANSPARENT
	return Color.TRANSPARENT if i >= lit else GREEN if i < 5 else YELLOW if i < 10 else RED


func _process(_d: float) -> void: queue_redraw()


func _text(t: String, at: Vector2, w: float, px: int, c := Color.WHITE, al := HORIZONTAL_ALIGNMENT_CENTER) -> void: draw_string(_font, at, t, al, w, px, c)


func _draw() -> void:
	var g := car.gears; var lit := g.dots(); var blink := g.limiting(); var late := lit > 10; var shift_now := lit > 8; var mark := RED if late else YELLOW
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.004, 0.005, 0.008, 0.75 if dots else 1.0))
	if dots:
		for i in 15:
			var c := dot_color(i, lit, blink); draw_circle(Vector2(54 + i * 47, -34), 17, c if c.a > 0.0 else Color(0.35, 0.35, 0.35, 0.8))
	# Drehzahl: Zahl und Balken
	var f := clampf((g.rpm - 3000.0) / (Drivetrain.LIMIT - 3000.0), 0.0, 1.0); var c2 := mark if shift_now else Color(0.85, 0.92, 1.0); var dim := Color(0.6, 0.65, 0.7)
	draw_rect(Rect2(20, 12, 728, 46), Color(0.08, 0.09, 0.11)); draw_rect(Rect2(20, 12, 728 * f, 46), GREEN if lit < 6 else YELLOW if not late else RED)
	for r in range(4, 10): var x := 20 + 728 * (r * 1000.0 - 3000.0) / (Drivetrain.LIMIT - 3000.0); draw_rect(Rect2(x - 1.5, 12, 3, 46), Color(0, 0, 0, 0.8)); _text(str(r), Vector2(x - 30, 86), 60, 28, dim)
	# Gang sehr groß, im Schaltfenster gelb hinterlegt, zu spät rot
	if shift_now and not (blink and fmod(Time.get_ticks_msec() / 1000.0, 0.1) > 0.05): draw_rect(Rect2(262, 152, 244, 258), mark)
	_text("%d" % (roundi(g.rpm / 50.0) * 50), Vector2(234, 141), 300, 58, c2)
	_text("R" if g.gear < 0 else str(g.gear), Vector2(234, 386), 300, 300, Color.BLACK if shift_now else Color.WHITE)
	_text("%d" % (car.vel.length() * 3.6), Vector2(6, 206), 180, 92); _text("km/h", Vector2(168, 206), 94, 30, dim)
	_drs(dim)
	for i in 4: # Reifen: Temperatur je Rad, blau zu kalt, grün richtig, rot zu heiß
		var t: float = car.tyres.heat[i]; var at := Vector2(14 + (i % 2) * 122, 236 + (i / 2) * 86); draw_rect(Rect2(at, Vector2(114, 78)), Tyres.tint(t)); _text("%d°" % roundi(t), at + Vector2(0, 57), 120, 52, Color.BLACK); draw_rect(Rect2(at + Vector2(5, 68), Vector2(104, 6)), Color(0, 0, 0, 0.5)); draw_rect(Rect2(at + Vector2(5, 68), Vector2(104 * clampf(1.0 - car.tyres.wear[i], 0.0, 1.0), 6)), Color.WHITE) # Balken: Rest des Reifens
	_text(car.note if car.note_t > 0.0 and car.note.length() < 11 else "LIMIT 80" if car.limiter else "AUTO" if g.auto else "MANUELL", Vector2(512, 396), 250, 40, (GREEN if car.note_good else YELLOW) if car.note_t > 0.0 else Color(0.35, 0.75, 1.0))
	_text(Car.clock(car.lap_time) if car.lap_on else "-:--.---", Vector2(512, 216), 250, 56); var dl := car.lap_delta
	_text("ungültig" if car.lap_bad else "%+.2f" % dl if car.lap_on and dl != INF else "Differenz", Vector2(512, 282), 250, 50, YELLOW if car.lap_bad else dim if dl == INF else GREEN if dl <= 0.0 else RED)
	_text("Best " + (Car.clock(car.best_lap) if car.best_lap > 0.0 else "–"), Vector2(512, 340), 250, 40, dim)


## Heckflügel: grau gesperrt, gelb gleich, grüner Rahmen darf auf, grün gefüllt offen
func _drs(dim: Color) -> void:
	if not car.drs or car.drs.rule == "immer" and not car.flap_open and car.drs.zone(car.s) < 0: return # in Kurven ist nichts zu sehen
	var box := Rect2(520, 100, 234, 54); var can := car.drs.why(car) == ""; var c := GREEN if car.flap_open or can else YELLOW if car.drs.soon(car) else Color(dim, 0.45)
	if car.flap_open: draw_rect(box, GREEN)
	elif not can or fmod(Time.get_ticks_msec() / 1000.0, 0.3) < 0.2: draw_rect(box, c, false, 5.0)
	_text("DRS OFFEN" if car.flap_open else "DRS", Vector2(520, 141), 234, 38, Color.BLACK if car.flap_open else c)
