class_name Track extends RefCounted
## Streckendaten aus assets/generated/<id>/track.json: Position, Höhe, Wände und Untergrund ohne Physik-Engine.

enum { ROAD, KERB, GRASS, GRAVEL, TARMAC }

var n: int
var length: float
var half: float
var start: float
var pos: PackedVector3Array
var right: PackedVector2Array
var d: Dictionary
var info: Dictionary ## Steckbrief aus data/tracks
var dir: String
var speed: PackedFloat32Array ## Zieltempo des Autopiloten je Querschnitt


func _init(which: Dictionary) -> void:
	info = which; dir = "res://assets/generated/%s/" % info.id; d = JSON.parse_string(FileAccess.get_file_as_string(dir + "track.json"))
	n = int(d.n); length = d.length; half = d.half; start = d.start
	for i in n:
		pos.append(Vector3(d.pos[i * 3], d.pos[i * 3 + 1], d.pos[i * 3 + 2]))
		right.append(Vector2(d.right[i * 2], d.right[i * 2 + 1]))
	for k: String in ["bank", "line", "wall_r", "wall_l", "band_r", "band_l", "type_r", "type_l", "kerb_r", "kerb_l", "island", "light_rect", "sun"]:
		d[k] = PackedFloat32Array(d[k])
	speed = plan()


## Größte Querbeschleunigung auf Asphalt (mechanischer Grip plus Abtrieb), m/s²
static func grip(v: float) -> float:
	return minf(17.0 + 0.0046 * v * v, 47.0)


func line_point(i: int) -> Vector2:
	i = posmod(i, n)
	return Vector2(pos[i].x, pos[i].z) + right[i] * d.line[i]


## Spur, die `off` Meter neben der Ideallinie liegt und auf der Fahrbahn bleibt
## wide: so weit darf es neben die weiße Linie gehen
func lane(at_s: float, off: float, wide := 0.0) -> float: return clampf(at(d.line, at_s) + off, -half + 1.35 - wide, half - 1.35 + wide) if off else at(d.line, at_s)


## Meter von der Startlinie bis zur k-ten Kurve
func corner_after_start(k: int) -> float: var l: Array = d.corners.map(func(c: Dictionary) -> float: return fposmod(c.s - start, length)); l.sort(); return l[mini(k, l.size()) - 1]


## Tempoplan einer Spur. corner und brake: Können des Fahrers, 1 = Autopilot
func plan(off := 0.0, corner := 1.0, brake := 1.0) -> PackedFloat32Array:
	var wet := Tyres.base(); var out := PackedFloat32Array(); out.resize(n); var ds := length / n; var way := PackedVector2Array(); way.resize(n)
	for i in n: way[i] = Vector2(pos[i].x, pos[i].z) + right[i] * (clampf(d.line[i] + off, -half + 1.35, half - 1.35) if off else d.line[i])
	for i in n:
		var a := way[posmod(i - 5, n)]; var b := way[i]; var c := way[(i + 5) % n]
		var k := absf((b - a).angle_to(c - b)) / maxf((c - a).length() * 0.5, 0.1)
		out[i] = clampf(sqrt(13.0 * wet / maxf(k - 0.0036 * wet, 0.0001)) * corner, 8.0, 110.0) # auf der Geraden begrenzt nur der Motor, nie der Fahrer
	for r in 2:
		for q in range(n - 1, -1, -1): # rückwärts: rechtzeitig bremsen
			var v := out[(q + 1) % n]
			out[q] = minf(out[q], sqrt(v * v + 2.0 * ds * (14.0 + 0.003 * v * v) * brake * wet))
	return out


## Nächster Punkt der Mittellinie. x = Streckenmeter, y = Querabstand (rechts positiv)
func locate(p: Vector2, hint := -1) -> Vector2:
	var best := 0; var bd := INF
	var from := 0 if hint < 0 else hint - 25; var to := n if hint < 0 else hint + 26
	for q in range(from, to):
		var i := posmod(q, n); var e := p.distance_squared_to(Vector2(pos[i].x, pos[i].z))
		if e < bd: bd = e; best = i
	var r := right[best]; var o := p - Vector2(pos[best].x, pos[best].z)
	var side := o.dot(r); var bend := right[posmod(best - 1, n)].angle_to(right[(best + 1) % n]) * n / (2.0 * length) # innen ist der Weg kürzer: ohne das ruckt das Auto in engen Kehren
	return Vector2(fposmod(best * length / n + o.dot(Vector2(r.y, -r.x)) / maxf(1.0 - bend * side, 0.3), length), side)


func at(a: PackedFloat32Array, s: float) -> float:
	var f := fposmod(s, length) / length * n; var i := int(f) % n
	return lerpf(a[i], a[(i + 1) % n], f - floorf(f))


func height(s: float, x: float) -> float:
	var f := fposmod(s, length) / length * n; var i := int(f) % n
	return lerpf(pos[i].y, pos[(i + 1) % n].y, f - floorf(f)) - at(d.bank, s) * clampf(x, -12.0, 12.0)


func point(s: float, x: float) -> Vector3:
	var f := fposmod(s, length) / length * n; var i := int(f) % n; var j := (i + 1) % n; var t := f - floorf(f)
	var p := pos[i].lerp(pos[j], t); var r := right[i].lerp(right[j], t)
	return Vector3(p.x + r.x * x, height(s, x), p.z + r.y * x)


func heading(s: float) -> float:
	var r := right[int(fposmod(s, length) / length * n) % n]
	return Vector2(r.y, -r.x).angle()


func surface(s: float, x: float) -> int:
	if absf(x) <= half: return ROAD
	var k := "r" if x > 0.0 else "l"; var a := absf(x); var i := int(fposmod(s, length) / length * n) % n
	if a < half + 1.45 * d["kerb_" + k][i]: return KERB
	var t := int(d["type_" + k][i]); if info.kulisse == "hafen": return TARMAC # Pflaster statt Gras
	if a < d["band_" + k][i] and t == 2: return TARMAC
	return GRAVEL if t == 1 and a > half + 1.6 and a < d["band_" + k][i] else GRASS


func in_island(s: float) -> bool:
	var a: float = d.island[0]; return fposmod(s - a, length) < d.island[1] - a
