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
	if not dots and Wagen.D.anzeige.art == "gt3": _gt3()
	elif not dots and Wagen.D.anzeige.art == "f2": _f2()
	else: _f1()


## Warnfeld: blinkt, solange on wahr ist
func _alarm(r: Rect2, t: String, on: bool, c := RED) -> void:
	var lit := on and fmod(Time.get_ticks_msec() / 1000.0, 0.6) < 0.38; draw_rect(r, c if lit else Color(0.07, 0.075, 0.085)); _text(t, r.position + Vector2(0, r.size.y * 0.5 + 14), r.size.x, 38, Color.BLACK if lit else Color(0.30, 0.32, 0.35))


## GT3: Drehzahlbogen aus Balken, Gang, Wasser, Öl, Bremsen, Reifen
func _gt3() -> void:
	var care := car.care; var g := car.gears; draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.006, 0.008, 0.012))
	if care and care.flimmern: return
	var dim := Color(0.55, 0.60, 0.66); var lit := g.dots(); var blink := g.limiting(); var part := clampf(g.rpm / Drivetrain.LIMIT, 0.0, 1.0)
	for i in 36: # Balken werden zum Begrenzer hin höher
		var f := (i + 0.5) / 36.0; var h := 22.0 + 46.0 * f * f; var c := GREEN if f < 0.70 else YELLOW if f < 0.93 else RED; draw_rect(Rect2(20 + i * 20.3, 78 - h, 15, h), c if f < part else Color(0.07, 0.08, 0.09))
	for k in range(1, int(Drivetrain.LIMIT / 1000.0) + 1): _text(str(k), Vector2(20 + 730.0 * k * 1000.0 / Drivetrain.LIMIT - 30, 106), 60, 24, dim)
	var now := lit > 8 or blink; if now: draw_rect(Rect2(292, 116, 184, 212), RED if lit > 10 or blink and fmod(Time.get_ticks_msec() / 1000.0, 0.1) < 0.05 else YELLOW)
	_text("R" if g.gear < 0 else str(g.gear), Vector2(284, 306), 200, 240, Color.BLACK if now else Color.WHITE)
	_text("%d" % (car.vel.length() * 3.6), Vector2(284, 398), 200, 74); draw_rect(Rect2(282, 112, 2, 292), Color(0.16, 0.18, 0.2)); draw_rect(Rect2(484, 112, 2, 292), Color(0.16, 0.18, 0.2))
	var water := care.wasser if care else 90.0; var oil := water + 13.0; var hot := care.heiss * 620.0 + 180.0 if care else 180.0; var rows := [["WASSER", "%d°" % roundi(water), water > 104.0], ["ÖL", "%d°" % roundi(oil), oil > 119.0], ["BREMSE", "%d°" % (roundi(hot / 5.0) * 5), hot > 520.0]]
	for i in 3: var y := 116 + i * 66; if rows[i][2] and fmod(Time.get_ticks_msec() / 1000.0, 0.6) < 0.38: draw_rect(Rect2(14, y, 260, 58), RED)
	for i in 3: var y := 116 + i * 66; _text(rows[i][0], Vector2(22, y + 40), 120, 27, dim, HORIZONTAL_ALIGNMENT_LEFT); _text(rows[i][1], Vector2(130, y + 46), 140, 50, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	_alarm(Rect2(14, 318, 126, 84), "MOTOR", care != null and (water > 108.0 or care.z.krank > 0.4)); _alarm(Rect2(148, 318, 126, 84), "REGEN" if car.regen > 0.0 else "BOX" if car.limiter else "TEMPO", car.regen > 0.0 or car.limiter, Color(0.1, 0.45, 1.0))
	_text(Car.clock(car.lap_time) if car.lap_on else "-:--.---", Vector2(494, 166), 264, 54); var dl := car.lap_delta; _text("ungültig" if car.lap_bad else "%+.2f" % dl if car.lap_on and dl != INF else "Best " + (Car.clock(car.best_lap) if car.best_lap > 0.0 else "–"), Vector2(494, 218), 264, 40, YELLOW if car.lap_bad else dim if dl == INF else GREEN if dl <= 0.0 else RED); _tyres(Vector2(506, 236))


## Formel 2: schwarz-weiß, nur das Nötigste
func _f2() -> void:
	var g := car.gears; var lit := g.dots(); var blink := g.limiting(); var now := lit > 8; var dim := Color(0.6, 0.65, 0.7); draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.004, 0.005, 0.008)); var f := clampf((g.rpm - 2000.0) / (Drivetrain.LIMIT - 2000.0), 0.0, 1.0)
	draw_rect(Rect2(0, 0, 768, 30), Color(0.08, 0.09, 0.11)); draw_rect(Rect2(0, 0, 768 * f, 30), Color.WHITE if lit < 6 else YELLOW if lit < 11 else RED)
	if now and not (blink and fmod(Time.get_ticks_msec() / 1000.0, 0.1) > 0.05): draw_rect(Rect2(268, 42, 232, 270), RED if lit > 10 else YELLOW)
	_text("R" if g.gear < 0 else str(g.gear), Vector2(234, 290), 300, 300, Color.BLACK if now else Color.WHITE); _text("%d" % (car.vel.length() * 3.6), Vector2(234, 396), 300, 84); _text("%d" % (roundi(g.rpm / 50.0) * 50), Vector2(10, 100), 240, 56, dim)
	_tyres(Vector2(6, 120)); _text("U/MIN", Vector2(180, 60), 80, 20, dim); _text("LADEDRUCK", Vector2(14, 338), 240, 26, dim); draw_rect(Rect2(14, 352, 236, 40), Color(0.08, 0.09, 0.11)); draw_rect(Rect2(14, 352, 236 * car.sound._boost, 40), Color(0.1, 0.6, 1.0))
	_text(Car.clock(car.lap_time) if car.lap_on else "-:--.---", Vector2(508, 104), 256, 56); var dl := car.lap_delta; _text("ungültig" if car.lap_bad else "%+.2f" % dl if car.lap_on and dl != INF else "–", Vector2(508, 190), 256, 74, YELLOW if car.lap_bad else dim if dl == INF else GREEN if dl <= 0.0 else RED)
	_text("Best " + (Car.clock(car.best_lap) if car.best_lap > 0.0 else "–"), Vector2(508, 252), 256, 38, dim); _text(car.note if car.note_t > 0.0 and car.note.length() < 11 else "LIMIT 80" if car.limiter else "", Vector2(508, 340), 256, 44, (GREEN if car.note_good else YELLOW) if car.note_t > 0.0 else Color(0.35, 0.75, 1.0))


## Reifentemperaturen, blau zu kalt, grün richtig, rot zu heiß
func _tyres(from: Vector2) -> void:
	for i in 4:
		var t: float = car.tyres.heat[i]; var at := from + Vector2((i % 2) * 124, (i / 2) * 86); draw_rect(Rect2(at, Vector2(116, 78)), Tyres.tint(t)); _text("%d°" % roundi(t), at + Vector2(0, 57), 120, 52, Color.BLACK)
		draw_rect(Rect2(at + Vector2(5, 68), Vector2(106, 6)), Color(0, 0, 0, 0.5)); draw_rect(Rect2(at + Vector2(5, 68), Vector2(106 * clampf(1.0 - car.tyres.wear[i], 0.0, 1.0), 6)), Color.WHITE)


## Formel 1, auch die kleine Einblendung außerhalb des Cockpits
func _f1() -> void:
	var g := car.gears; var lit := g.dots(); var blink := g.limiting(); var late := lit > 10; var shift_now := lit > 8; var mark := RED if late else YELLOW
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.004, 0.005, 0.008, 0.75 if dots else 1.0))
	if dots:
		for i in 15:
			var c := dot_color(i, lit, blink); draw_circle(Vector2(54 + i * 47, -34), 17, c if c.a > 0.0 else Color(0.35, 0.35, 0.35, 0.8))
	# Drehzahl: Zahl und Balken
	var f := clampf((g.rpm - 3000.0) / (Drivetrain.LIMIT - 3000.0), 0.0, 1.0); var c2 := mark if shift_now else Color(0.85, 0.92, 1.0); var dim := Color(0.6, 0.65, 0.7)
	draw_rect(Rect2(20, 12, 728, 46), Color(0.08, 0.09, 0.11)); draw_rect(Rect2(20, 12, 728 * f, 46), GREEN if lit < 6 else YELLOW if not late else RED)
	for r in range(4, int(Drivetrain.LIMIT / 1000.0) + 1): var x := 20 + 728 * (r * 1000.0 - 3000.0) / (Drivetrain.LIMIT - 3000.0); draw_rect(Rect2(x - 1.5, 12, 3, 46), Color(0, 0, 0, 0.8)); _text(str(r), Vector2(x - 30, 86), 60, 28, dim)
	# Gang sehr groß, im Schaltfenster gelb hinterlegt, zu spät rot
	if shift_now and not (blink and fmod(Time.get_ticks_msec() / 1000.0, 0.1) > 0.05): draw_rect(Rect2(262, 152, 244, 258), mark)
	_text("%d" % (roundi(g.rpm / 50.0) * 50), Vector2(234, 141), 300, 58, c2)
	_text("R" if g.gear < 0 else str(g.gear), Vector2(234, 386), 300, 300, Color.BLACK if shift_now else Color.WHITE)
	_text("%d" % (car.vel.length() * 3.6), Vector2(6, 206), 180, 92); _text("km/h", Vector2(168, 206), 94, 30, dim)
	for i in 4: # Reifen: Temperatur je Rad, blau zu kalt, grün richtig, rot zu heiß
		var t: float = car.tyres.heat[i]; var at := Vector2(14 + (i % 2) * 122, 236 + (i / 2) * 86); draw_rect(Rect2(at, Vector2(114, 78)), Tyres.tint(t)); _text("%d°" % roundi(t), at + Vector2(0, 57), 120, 52, Color.BLACK); draw_rect(Rect2(at + Vector2(5, 68), Vector2(104, 6)), Color(0, 0, 0, 0.5)); draw_rect(Rect2(at + Vector2(5, 68), Vector2(104 * clampf(1.0 - car.tyres.wear[i], 0.0, 1.0), 6)), Color.WHITE) # Balken: Rest des Reifens
	_text(car.note if car.note_t > 0.0 and car.note.length() < 11 else "LIMIT 80" if car.limiter else "AUTO" if g.auto else "MANUELL", Vector2(512, 396), 250, 40, (GREEN if car.note_good else YELLOW) if car.note_t > 0.0 else Color(0.35, 0.75, 1.0))
	_text(Car.clock(car.lap_time) if car.lap_on else "-:--.---", Vector2(512, 216), 250, 56); var dl := car.lap_delta
	_text("ungültig" if car.lap_bad else "%+.2f" % dl if car.lap_on and dl != INF else "Differenz", Vector2(512, 282), 250, 50, YELLOW if car.lap_bad else dim if dl == INF else GREEN if dl <= 0.0 else RED)
	_text("Best " + (Car.clock(car.best_lap) if car.best_lap > 0.0 else "–"), Vector2(512, 340), 250, 40, dim)
