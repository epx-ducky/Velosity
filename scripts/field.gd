class_name Field extends RefCounted
## Alle Autos im selben Rechenschritt: fahren, dann Zusammenstöße mit Impuls und Drehmoment lösen, bis sich nichts mehr überschneidet.

static var DT := 1.0 / 72.0 if CarSkin.quest else 1.0 / 120.0 ## die Brille rechnet je Bild einen Schritt
var cars: Array[Vehicle] = []
var contacts := 0 ## neue Berührungen
var worst := 0.0 ## größte Restüberschneidung in Metern
var log_: Array = [] ## [Auto, Auto, Tempoänderung] der Berührungen, liest das Rennen aus
var drs: Drs
var _touching := {}
var _left := 0.0


func advance(delta: float) -> void:
	_left += minf(delta, 0.1); var n := ceili(_left / DT - 0.01); var dt := _left / maxi(n, 1); _left = 0.0
	for _i in n:
		var m := _parts(dt)
		for _k in m: tick(dt / m)


## Nahe Autos mit viel Tempounterschied feiner rechnen: höchstens 20 cm Annäherung je Schritt
func _parts(dt: float) -> int:
	var most := 0.0
	for i in cars.size():
		for j in range(i + 1, cars.size()):
			if cars[i].position.distance_squared_to(cars[j].position) < 64.0: most = maxf(most, cars[i].vel.distance_to(cars[j].vel))
	return maxi(1, ceili(most * dt / 0.2))


func tick(dt: float) -> void:
	_tow()
	if drs: drs.clock += dt
	for c in cars: c.step(dt)
	solve(dt)


## Windschatten: hinter einem Auto sinkt der Luftwiderstand, für alle gleich
func _tow() -> void:
	var p := Vehicle.P
	for a in cars:
		var best := 0.0
		if a.vel.length_squared() > 900.0:
			for b in cars:
				var gap := fposmod(b.s - a.s, a.track.length) - 5.5
				if b != a and gap > -1.0 and gap < p.windschatten_laenge and b.vel.length_squared() > 900.0: best = maxf(best, (1.0 - maxf(gap, 0.0) / p.windschatten_laenge) * clampf(1.0 - (absf(b.x - a.x) - 0.7) / 1.6, 0.0, 1.0))
		a.drag_k = 1.0 - p.windschatten * best


## Reihenfolge, Führender zuerst
func order() -> Array[Vehicle]: var o := cars.duplicate(); o.sort_custom(func(a: Vehicle, b: Vehicle) -> bool: return a.gone > b.gone); return o


func rank(c: Vehicle) -> int: return order().find(c) + 1


func solve(dt: float) -> void:
	for k: int in _touching.keys():
		_touching[k] -= dt
		if _touching[k] <= 0.0: _touching.erase(k)
	var near: Array = []
	for i in cars.size():
		for j in range(i + 1, cars.size()):
			var a := cars[i]; var b := cars[j]; var d := a.position - b.position
			if d.x * d.x + d.z * d.z < 42.0: near.append([a, b])
	if near.is_empty(): return
	var deep := 0.0
	for k in 16:
		deep = 0.0
		for q: Array in near:
			var h := overlap(q[0], q[1])
			if h.is_empty(): continue
			deep = maxf(deep, h[1])
			if k == 0: _impulse(q[0], q[1], h[0], h[2])
			var a: Vehicle = q[0]; var b: Vehicle = q[1]; var ax := a.x; var bx := b.x; var n: Vector2 = h[0] * (h[1] + 0.002)
			a.shove(-n * 0.5); b.shove(n * 0.5) # wer an der Wand steht, gibt den Rest weiter
			var pa := Vector2(a.position.x, a.position.z); var pb := Vector2(b.position.x, b.position.z)
			if a.walls(ax): b.shove(Vector2(a.position.x, a.position.z) - pa)
			if b.walls(bx): a.shove(Vector2(b.position.x, b.position.z) - pb)
		if deep < 0.004: break
	if deep >= 0.004:
		deep = 0.0
		for q: Array in near: var h := overlap(q[0], q[1]); deep = maxf(deep, h[1] if h else 0.0)
	worst = maxf(worst, deep)


func _key(a: Vehicle, b: Vehicle) -> int: return a.get_instance_id() ^ b.get_instance_id()


## Tiefste Überschneidung zweier Autos: [Richtung von a nach b, Tiefe, Kontaktpunkt] oder leer
static func overlap(a: Vehicle, b: Vehicle) -> Array:
	var fa := Vector2.from_angle(a.yaw); var ra := Vector2(-fa.y, fa.x); var fb := Vector2.from_angle(b.yaw); var rb := Vector2(-fb.y, fb.x); var o := Vector2(b.position.x - a.position.x, b.position.z - a.position.z)
	var best: Array = []; var deep := 0.0; var c := absf(fa.dot(fb)); var e := absf(fa.dot(rb))
	for p: Array in Vehicle.P.kaesten:
		var la: float = (p[1] - p[0]) * 0.5; var wa: float = p[2]; var ma: Vector2 = fa * ((p[0] + p[1]) * 0.5)
		for q: Array in Vehicle.P.kaesten:
			var lb: float = (q[1] - q[0]) * 0.5; var wb: float = q[2]; var d: Vector2 = o + fb * ((q[0] + q[1]) * 0.5) - ma; if d.length_squared() > (la + wa + lb + wb) ** 2: continue
			var least := INF; var axis := Vector2.ZERO
			for t: Array in [[fa, la + lb * c + wb * e], [ra, wa + lb * e + wb * c], [fb, lb + la * c + wa * e], [rb, wb + la * e + wa * c]]:
				var g: float = d.dot(t[0]); var pen: float = t[1] - absf(g)
				if pen <= 0.0: least = -1.0; break
				if pen < least: least = pen; axis = t[0] * (1.0 if g >= 0.0 else -1.0)
			if least > deep: deep = least; best = [axis, least, Vector2(a.position.x, a.position.z) + _contact(ma, fa, ra, la, wa, ma + d, fb, rb, lb, wb)]
	return best


## Mitte der gemeinsamen Fläche: Ecken des einen Kastens, die im anderen liegen
static func _contact(ma: Vector2, fa: Vector2, ra: Vector2, la: float, wa: float, mb: Vector2, fb: Vector2, rb: Vector2, lb: float, wb: float) -> Vector2:
	var sum := Vector2.ZERO; var n := 0
	for u: float in [-1.0, 1.0]:
		for w: float in [-1.0, 1.0]:
			var p := ma + fa * la * u + ra * wa * w; var q := mb + fb * lb * u + rb * wb * w
			if absf((p - mb).dot(fb)) <= lb and absf((p - mb).dot(rb)) <= wb: sum += p; n += 1
			if absf((q - ma).dot(fa)) <= la and absf((q - ma).dot(ra)) <= wa: sum += q; n += 1
	return sum / n if n else (ma + mb) * 0.5


func _impulse(a: Vehicle, b: Vehicle, n: Vector2, at: Vector2) -> void:
	var ra := at - Vector2(a.position.x, a.position.z); var rb := at - Vector2(b.position.x, b.position.z); var k := _key(a, b); var fresh := not _touching.has(k); _touching[k] = 0.3
	var rel := b.vel + Vector2(-rb.y, rb.x) * b.yaw_rate - a.vel - Vector2(-ra.y, ra.x) * a.yaw_rate; var into := -rel.dot(n)
	if into <= 0.0: return
	var i: float = Vehicle.P.traegheit; var hard := fresh or into > 1.5 # Aufschlag, nicht Aneinanderreiben
	var ca := ra.cross(n); var cb := rb.cross(n); var j: float = (1.0 + (Vehicle.P.rueckprall if hard else 0.0)) * into / (2.0 + (ca * ca + cb * cb) / i)
	var t := Vector2(-n.y, n.x); var slide := rel.dot(t); var imp := n * j - t * signf(slide) * minf(absf(slide) * 0.5, j * Vehicle.P.reibung)
	var pa := a.vel.dot(n); var pb := -b.vel.dot(n); var ga := _forgiven(a, pb > pa); var gb := _forgiven(b, pa > pb) # schuld ist, wer schneller auf den anderen zufährt
	_take(a, -imp, ra, hard, ga); _take(b, imp, rb, hard, gb)
	if fresh: contacts += 1; log_.append([a, b, j])
	if fresh or j > 1.0: a.struck(j * (Vehicle.H.schuld_gegner if ga else 1.0), false, ra); b.struck(j * (Vehicle.H.schuld_gegner if gb else 1.0), false, rb)


## Dein Auto, und der andere ist schuld: weniger Schaden, nur ein Wackler statt eines Drehers
static func _forgiven(c: Vehicle, others_fault: bool) -> bool: return others_fault and c is Car


## Stoß am Kontaktpunkt: hinten seitlich bricht das Heck aus, vorn schiebt das Auto eher zur Seite
func _take(c: Vehicle, imp: Vector2, at: Vector2, hard: bool, forgiven := false) -> void:
	c.vel += imp; var f := Vector2.from_angle(c.yaw); var r := Vector2(-f.y, f.x); var lever := at.dot(f); var p := Vehicle.P
	var turn: float = lever * imp.dot(r) * (lerpf(1.0, p.drall_hinten if lever < 0.0 else p.drall_vorn, clampf(absf(lever) / 1.7, 0.0, 1.0) * float(hard))) - at.dot(r) * imp.dot(f) * p.drall_versatz
	if forgiven: c.yaw_rate += clampf(turn / p.traegheit * p.drall_unschuldig, -p.drall_unschuldig_hoechstens, p.drall_unschuldig_hoechstens); return # Schub bleibt, Hinterachse hält
	c.yaw_rate = clampf(c.yaw_rate + turn / p.traegheit, -p.drall_hoechstens, p.drall_hoechstens)
	if hard: c._kick = p.nachwirkung
