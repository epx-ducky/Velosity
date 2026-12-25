extends Node
## Zusammenstöße: -- --novr --day --test=crash. Prüft Restüberschneidung, Durchrutschen, Leitplanke und das Herausdrehen.
const DT := 1.0 / 120.0
var main: Node3D
var ok := true
var t: Track
var at := 0.0


func _ready() -> void:
	Vehicle.harm = 0.0; main.set_process(false); main.car.set_process(false); t = main.track
	var best := 0.0
	for i in range(0, t.n, 10): # ruhigste Gerade
		var low := INF; var turn := 0.0
		for k in range(0, 200, 5): low = minf(low, t.speed[(i + k) % t.n]); turn = maxf(turn, absf(t.d.line[(i + k) % t.n]))
		if low - turn * 0.1 > best and not t.in_island(i * t.length / t.n): best = low - turn * 0.1; at = i * t.length / t.n
	print("CRASH Gerade ab %d m" % at)
	var probe := Field.new() # Gegenprobe des Messwerkzeugs: 50 cm ineinander muss auffallen
	for d: float in [0.0, Wagen.D.kaesten[0][1] - Wagen.D.kaesten[-1][0] - 0.51]: var c := Vehicle.new(); c.track = t; add_child(c); c.place(at + d); probe.cars.append(c)
	ok = ok and _area(probe) > 0.5; print("CRASH Messwerkzeug: %.2f m² bei 0,5 m Überschneidung" % _area(probe))
	for dv: float in [5.0, 20.0, 60.0, 90.0]: _run("Heck, %d m/s Unterschied" % dv, [[0.0, 0.0, dv + 2.0, 0.0], [9.0, 0.0, 2.0, 0.0]])
	for dv: float in [20.0, 90.0]: _run("Heck versetzt, %d m/s" % dv, [[0.0, 1.2, dv + 2.0, 0.0], [9.0, 0.0, 2.0, 0.0]])
	_run("Frontal, je 45 m/s", [[0.0, 0.0, 45.0, 0.0], [14.0, 0.3, 45.0, PI]])
	_run("Seitlich, 8 m/s quer", [[0.0, 0.0, 60.0, 0.13], [0.0, 2.6, 60.0, 0.0]])
	_run("Schräg, 30 Grad", [[0.0, -1.0, 60.0, 0.5], [6.0, 1.5, 40.0, 0.0]])
	_run("T-Treffer, 70 m/s", [[0.0, 0.0, 70.0, 0.0], [12.0, 0.0, 0.0, PI * 0.5]])
	var wall := t.at(t.d.wall_r, at) - 1.0
	_run("Eingeklemmt an der Wand", [[0.0, wall - 2.4, 50.0, 0.3], [2.0, wall, 45.0, 0.0]])
	_run("Drei Autos an der Wand", [[0.0, wall - 4.6, 55.0, 0.4], [1.5, wall - 2.2, 50.0, 0.1], [2.5, wall, 45.0, 0.0]])
	_run("Vier im Pulk, 60 m/s", [[0.0, 0.0, 70.0, 0.0], [9.0, 0.6, 10.0, 0.0], [16.0, -0.5, 10.0, 0.0], [10.0, 2.8, 10.0, -0.1]])
	_spins(); print("CRASH ", "OK" if ok else "FEHLER"); await get_tree().process_frame; get_tree().quit(0 if ok else 1)


## Autos: [Abstand, Querlage, Tempo, Verdrehung]
func _run(what: String, list: Array) -> void:
	var f := Field.new(); var order: Array = []
	for q: Array in list: var c := Vehicle.new(); c.track = t; add_child(c); c.place(at + q[0], q[1]); c.yaw += q[3]; c.vel = Vector2.from_angle(c.yaw) * q[2]; f.cars.append(c)
	var through := false; var out := 0.0; var area := 0.0; var p0 := _sum(f)
	for i in 360:
		f.advance(DT); area = maxf(area, _area(f))
		for c in f.cars: var h := c.reach(); out = maxf(out, maxf(c.x - (t.at(t.d.wall_r, c.s) - h), -(t.at(t.d.wall_l, c.s) - h) - c.x))
		if absf(f.cars[0].x - f.cars[1].x) < 1.2 and list[0][0] < list[1][0] and f.cars[0].s - f.cars[1].s > 0.5 and f.cars[0].s - f.cars[1].s < 3.0: through = true
	var good := f.contacts > 0 and f.worst < 0.03 and area < 0.06 and out < 0.02 and not through; ok = ok and good
	print("CRASH %-26s Kontakte %d, Restüberschneidung %.1f mm, Fläche %.3f m², über die Planke %.1f mm, Tempo danach %s  %s" % [what, f.contacts, f.worst * 1000.0, area, maxf(out, 0.0) * 1000.0, f.cars.map(func(c: Vehicle) -> int: return roundi(c.vel.length())), "gut" if good else "FEHLER"])
	for c in f.cars: c.queue_free()


func _sum(f: Field) -> Vector2:
	var p := Vector2.ZERO
	for c in f.cars: p += c.vel
	return p


## Unabhängige Gegenprobe über Vielecke statt über Field.overlap
func _area(f: Field) -> float:
	var most := 0.0
	for i in f.cars.size():
		for j in range(i + 1, f.cars.size()):
			if f.cars[i].position.distance_to(f.cars[j].position) > 7.0: continue
			for a: PackedVector2Array in _boxes(f.cars[i]):
				for b: PackedVector2Array in _boxes(f.cars[j]):
					for p: PackedVector2Array in Geometry2D.intersect_polygons(a, b):
						var s2 := 0.0
						for k in p.size(): s2 += (p[k] - p[0]).cross(p[(k + 1) % p.size()] - p[0])
						most = maxf(most, absf(s2) * 0.5)
	return most


func _boxes(c: Vehicle) -> Array:
	var f := Vector2.from_angle(c.yaw); var r := Vector2(-f.y, f.x); var o := Vector2(c.position.x, c.position.z)
	return c.boxes.map(func(q: Array) -> PackedVector2Array: return PackedVector2Array([o + f * q[0] - r * q[2], o + f * q[1] - r * q[2], o + f * q[1] + r * q[2], o + f * q[0] + r * q[2]]))


## Gegner fährt geradeaus, ein Auto stößt seitlich gegen Hinterachse, Mitte oder Vorderachse
func _spins() -> void:
	var full := 60.0 if Wagen.ist("gt3") else 90.0 # der schwere GT3 mit Rädern an den Ecken dreht sich nach demselben Stoß weniger weit
	# Nase des Rammenden: 1 m neben dem Heck, Mitte, 40 cm vor der Nase des Getroffenen. Maße der gewählten Klasse, sonst treffen sich kürzere Autos gar nicht
	var k: Array = Wagen.D.kaesten; var tip: float = k[0][1]; var tail: float = k[-1][0]; var wide: float = k.map(func(q: Array) -> float: return q[2]).max(); var waist: float = k[1][2]
	for v: float in [40.0, 70.0]:
		for dv: float in [2.0, 5.0, 10.0]:
			for where: Array in [["hinten", tail + 1.01 - tip, wide * 2.0 - 0.015], ["Mitte", 0.88 - tip, k[0][2] + waist + 0.01 if k.size() > 2 else wide * 2.0 - 0.015], ["vorn", 0.4, wide * 2.0 - 0.015]]:
				var f := Field.new(); var r: Rival = main.rivals[0]; r.field = f; r.drive_as(r.who, 1.0, 1); r.place(at, r.lane(at), v); r.go = true
				# Der Rammende zeigt fast parallel und trifft mit der Nase (Kontakt am vorderen Kasten)
				var c := Vehicle.new(); c.track = t; add_child(c); c.place(at + where[1], r.x - where[2], v); c.vel += t.right[int(at / t.length * t.n)] * dv; f.cars.assign([r, c])
				var most := 0.0; var line := ""; var before := c.vel.length(); var back := -1.0
				for i in 3000:
					f.advance(DT); var off := absf(angle_difference(t.heading(r.s), r.yaw)); if i < 480: most = maxf(most, off)
					if i in [30, 60, 120, 180, 300]: line += " %.2f s:%d°" % [i * DT, roundi(rad_to_deg(off))]
					if i == 60: c.position += Vector3(0, 0, 500); f.cars.erase(c) # danach nur noch den Getroffenen beobachten
					if back < 0.0 and i > 60 and off < 0.35 and r.vel.length() > 30.0 and absf(r.x - r.lane(r.s)) < 1.5: back = i * DT
				var deg := rad_to_deg(most); var good := r.rescues == 0 and (deg < 25.0 if dv < 3.0 else (deg > full if where[0] == "hinten" else true)) and back > 0.0 and f.contacts > 0; ok = ok and good
				print("DREHER %d m/s, quer %d m/s, %-6s: größter Winkel %3d°, Verlauf%s, wieder unterwegs nach %.1f s  %s" % [v, dv, where[0], roundi(deg), line, back, "gut" if good else "FEHLER"]); c.queue_free()
