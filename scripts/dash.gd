class_name Dash extends Control
## Anzeige im Lenkrad (dots = false) und klein unten rechts (dots = true): Gang, Drehzahl, Tempo, Zeit, Schaltpunkte.

const SIZE := Vector2(768, 512)
const GREEN := Color(0.02, 1.0, 0.08); const RED := Color(1.0, 0.03, 0.02); const YELLOW := Color(1.0, 0.62, 0.0)

var car: Car
var dots := false
var _font := ThemeDB.fallback_font


static func dot_color(i: int, lit: int, blink: bool) -> Color:
	if blink: return YELLOW if fmod(Time.get_ticks_msec() / 1000.0, 0.1) < 0.05 else Color.TRANSPARENT
	return Color.TRANSPARENT if i >= lit else GREEN if i < 5 else RED if i < 10 else YELLOW


func _process(_d: float) -> void: queue_redraw()


func _text(t: String, at: Vector2, w: float, px: int, c := Color.WHITE, al := HORIZONTAL_ALIGNMENT_CENTER) -> void: draw_string(_font, at, t, al, w, px, c)


func _draw() -> void:
	var g := car.gears; var lit := g.dots(); var blink := g.limiting(); var shift_now := lit > 10
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.004, 0.005, 0.008, 0.75 if dots else 1.0))
	if dots:
		for i in 15:
			var c := dot_color(i, lit, blink); draw_circle(Vector2(54 + i * 47, -34), 17, c if c.a > 0.0 else Color(0.35, 0.35, 0.35, 0.8))
	# Drehzahl: Zahl und Balken
	var f := clampf((g.rpm - 3000.0) / (Drivetrain.LIMIT - 3000.0), 0.0, 1.0); var c2 := YELLOW if shift_now else Color(0.85, 0.92, 1.0)
	draw_rect(Rect2(24, 20, 720, 54), Color(0.08, 0.09, 0.11)); draw_rect(Rect2(24, 20, 720 * f, 54), YELLOW if shift_now else GREEN if lit < 6 else RED)
	for r in range(4, 10): var x := 24 + 720 * (r * 1000.0 - 3000.0) / (Drivetrain.LIMIT - 3000.0); draw_rect(Rect2(x - 1.5, 20, 3, 54), Color(0, 0, 0, 0.8)); _text(str(r), Vector2(x - 30, 100), 60, 24, Color(0.6, 0.65, 0.7))
	_text("%d" % (roundi(g.rpm / 50.0) * 50), Vector2(234, 164), 300, 62, c2)
	# Gang sehr groß, bei Gelb hinterlegt
	if shift_now and not (blink and fmod(Time.get_ticks_msec() / 1000.0, 0.1) > 0.05): draw_rect(Rect2(254, 184, 260, 308), YELLOW)
	_text("R" if g.gear < 0 else str(g.gear), Vector2(234, 460), 300, 330, Color.BLACK if shift_now else Color.WHITE)
	_text("%d" % (car.vel.length() * 3.6), Vector2(10, 330), 240, 112); _text("km/h", Vector2(10, 382), 240, 44, Color(0.6, 0.65, 0.7)); _text("AUTO" if g.auto else "MANUELL", Vector2(10, 470), 240, 42, Color(0.35, 0.75, 1.0))
	_text(Car.clock(car.lap_time) if car.lap_on else "-:--.---", Vector2(518, 300), 244, 54); var dl := car.lap_delta
	_text("ungültig" if car.lap_bad else "%+.2f" % dl if car.lap_on and dl != INF else "Differenz", Vector2(518, 372), 244, 48, YELLOW if car.lap_bad else Color(0.6, 0.65, 0.7) if dl == INF else GREEN if dl <= 0.0 else RED)
	_text("Best " + (Car.clock(car.best_lap) if car.best_lap > 0.0 else "–"), Vector2(518, 470), 244, 38, Color(0.6, 0.65, 0.7))
