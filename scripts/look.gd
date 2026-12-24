class_name Look extends RefCounted
## Farben, Schriften und schräge Flächen der Oberfläche an einer Stelle

const ACCENT := Color(1.0, 0.30, 0.16)
const INK := Color(0.022, 0.028, 0.045)
const SOFT := Color(0.66, 0.71, 0.80)
const SLANT := 0.24 ## Versatz oben gegen unten je Pixel Höhe
static var bold: Font = load("res://assets/fonts/BarlowCondensed-BoldItalic.ttf")
static var semi: Font = load("res://assets/fonts/BarlowCondensed-SemiBoldItalic.ttf")
static var text: Font = load("res://assets/fonts/BarlowCondensed-Medium.ttf")
static var strong: Font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")


static func label(t: String, f: Font, px: int, c := Color.WHITE) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_override("font", f); l.add_theme_font_size_override("font_size", px); l.add_theme_color_override("font_color", c); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l


## Parallelogramm mit schrägen Seiten in einem Rechteck
static func slab(on: CanvasItem, r: Rect2, c: Color) -> void:
	var k := r.size.y * SLANT
	if r.size.x > k: on.draw_colored_polygon(PackedVector2Array([r.position + Vector2(k, 0), r.position + Vector2(r.size.x, 0), r.end - Vector2(k, 0), Vector2(r.position.x, r.end.y)]), c)


## Text mit senkrecht mittiger Lage im Rechteck
static func write(on: CanvasItem, f: Font, t: String, r: Rect2, px: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	on.draw_string(f, Vector2(r.position.x, r.get_center().y + f.get_ascent(px) * 0.5 - f.get_descent(px) * 0.5), t, align, r.size.x, px, c)


## Wagenfarbe aus data/drivers.json (linear) für die Oberfläche
static func paint(a: Array) -> Color: return Color(a[0], a[1], a[2]).linear_to_srgb()
