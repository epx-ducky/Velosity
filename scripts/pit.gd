class_name Pit extends Node3D
## Boxengasse: Tempo 80, Einparken, Radwechsel, Flügeltausch, Strategie der Gegner. Zahlen: data/pit.json, die Lage kommt aus der Boxenmauer der Strecke.

signal told(text: String, good: bool)
static var D := Prefs.data("pit")
var track: Track
var field: Field
var player: Car
var laps := 0
var plans := {} ## Auto -> {box, phase, t, need, stops, next, fined}
var rng := RandomNumberGenerator.new()
var lane := 0.0 ## Querlage der Gasse und der Standplätze
var stand := 0.0
var _in := 0.0 ## Anfang und Ende der Mauer, gezählt ab der Startlinie
var _out := 0.0
var _crews: Array = []
var _sign := Label3D.new()


func setup(t: Track, colours: Array[Color]) -> void:
	track = t; _in = _rel(t.d.island[0]); _out = _rel(t.d.island[1]); lane = t.d.island[3] + D.gasse; stand = t.d.island[3] + D.box
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: float in [D.zone[0], D.zone[1]]:
		_strip(st, z, z + 0.6, t.d.island[3] + 0.4, stand + 3.2, Color(0.85, 0.05, 0.03)); _strip(st, z + 0.6, z + 1.0, t.d.island[3] + 0.4, stand + 3.2, Color(0.8, 0.8, 0.8))
	_strip(st, D.zone[0], D.zone[1], lane + 2.6, lane + 2.75, Color(0.8, 0.8, 0.8))
	for i in 8:
		var b := box(i); var c := colours[i]
		for q: Array in [[-3.4, 3.4, -1.7, -1.55], [-3.4, 3.4, 1.55, 1.7], [3.25, 3.4, -1.7, 1.7], [-3.4, -3.25, -1.7, 1.7]]: _strip(st, b + q[0], b + q[1], stand + q[2], stand + q[3], c)
		var crew: Array[Node3D] = []
		for k in 4: var m := _mechanic(c); add_child(m); crew.append(m)
		_crews.append(crew); _place_crew(i, 0.0)
	st.generate_normals(); var paint := MeshInstance3D.new(); paint.mesh = st.commit(); var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.roughness = 0.6; paint.material_override = mat; paint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(paint)
	_sign.text = "DEINE BOX\n▼"; _sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _sign.font = Look.strong; _sign.font_size = 96; _sign.pixel_size = 0.008; _sign.modulate = Look.ACCENT; _sign.outline_size = 20; _sign.position = track.point(track.start + box(7), stand) + Vector3.UP * 3.0; _sign.visible = false; add_child(_sign)


func _rel(s: float) -> float: return wrapf(s - track.start, -track.length * 0.5, track.length * 0.5)


func box(i: int) -> float: return D.boxen[0] + D.boxen[1] * i


func _strip(st: SurfaceTool, s0: float, s1: float, x0: float, x1: float, c: Color) -> void:
	var n := maxi(1, ceili((s1 - s0) / 6.0)); st.set_color(c.linear_to_srgb()); var up := Vector3.UP * 0.02
	for i in n:
		var a := track.start + lerpf(s0, s1, float(i) / n); var b := track.start + lerpf(s0, s1, float(i + 1) / n)
		for p: Vector2 in [Vector2(a, x0), Vector2(b, x0), Vector2(b, x1), Vector2(a, x0), Vector2(b, x1), Vector2(a, x1)]: st.add_vertex(track.point(p.x, p.y) + up)


## Hockender Mechaniker mit Schlagschrauber, blickt nach -z
static func _mechanic(c: Color) -> Node3D:
	var suit := SurfaceTool.new(); var dark := SurfaceTool.new(); var cap := func(st: SurfaceTool, a: Vector3, b: Vector3, r: float) -> void:
		var m := CapsuleMesh.new(); m.radius = r; m.height = a.distance_to(b) + r * 2.0; m.radial_segments = 12; m.rings = 4; var y := (b - a).normalized(); var x := y.cross(Vector3(0.3, 0.1, 0.9)).normalized(); st.append_from(m, 0, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5))
	cap.call(suit, Vector3(0, 0.45, 0.12), Vector3(0, 0.88, -0.02), 0.17)
	for s: float in [-1.0, 1.0]:
		cap.call(suit, Vector3(0.12 * s, 0.42, 0.10), Vector3(0.20 * s, 0.48, -0.26), 0.085); cap.call(suit, Vector3(0.20 * s, 0.46, -0.27), Vector3(0.20 * s, 0.10, -0.12), 0.065); cap.call(dark, Vector3(0.20 * s, 0.05, -0.08), Vector3(0.20 * s, 0.05, -0.26), 0.055)
		cap.call(suit, Vector3(0.21 * s, 0.86, -0.02), Vector3(0.20 * s, 0.62, -0.22), 0.06); cap.call(suit, Vector3(0.20 * s, 0.62, -0.22), Vector3(0.05 * s, 0.48, -0.46), 0.05)
	cap.call(dark, Vector3(0, 0.46, -0.44), Vector3(0, 0.42, -0.72), 0.055); cap.call(dark, Vector3(0, 0.46, -0.46), Vector3(0, 0.28, -0.44), 0.035)
	var head := SphereMesh.new(); head.radius = 0.14; head.height = 0.30; head.radial_segments = 16; head.rings = 8; dark.append_from(head, 0, Transform3D(Basis(), Vector3(0, 1.10, -0.07)))
	var n := MeshInstance3D.new(); var mesh := suit.commit(); dark.commit(mesh); n.mesh = mesh; n.visibility_range_end = 170.0
	for i in 2: var m := StandardMaterial3D.new(); m.albedo_color = (c * 0.35).linear_to_srgb() if i == 0 else Color(0.09, 0.09, 0.10); m.roughness = 0.85 if i == 0 else 0.3; n.set_surface_override_material(i, m)
	return n


## near 0: Mannschaft wartet mit Abstand, 1: an den Rädern
func _place_crew(i: int, near: float) -> void:
	for k in 4:
		var side := -1.0 if k % 2 == 0 else 1.0; var s := track.start + box(i) + (1.75 if k < 2 else -1.75); var p := track.point(s, stand + side * lerpf(2.5, 1.72, near)); var r := track.right[int(fposmod(s, track.length) / track.length * track.n) % track.n]
		_crews[i][k].transform = Transform3D(Basis.looking_at(Vector3(r.x, 0, r.y) * -side, Vector3.UP), p)


## Rennen über n Runden, 0 = freies Fahren ohne Verschleiß
func begin(cars: Array[Vehicle], own: Car, n: int, seed_ := 0) -> void:
	stop(); laps = n; player = own; rng.seed = seed_ if seed_ else randi()
	for c in cars:
		var p := {"box": 7, "phase": "", "t": 0.0, "need": 0.0, "stops": [], "fined": false, "warned": false}; var start: String = Prefs.get_("startreifen")
		if c is Rival:
			var care: float = c.who.get("reifen", 0.6); p.box = cars.find(c); start = ("mittel" if rng.randf() < 0.5 else "hart") if n < 5 else "weich" if care < 0.45 else "mittel" if care < 0.85 else "hart"
			if n >= 5: p.stops = [clampi(roundi(n * (float(Pit.D.sorten[start].dauer) * 0.85 + rng.randf_range(-0.06, 0.06))), 2, n - 1)]
		plans[c] = p; c.tyres.fit(start, _life(c)); c.skin.compound(start)


func _life(c: Vehicle) -> float: return maxi(laps, 5) * track.length * ((0.92 + 0.16 * float(c.who.get("reifen", 0.5))) if c is Rival else 1.0) if laps else INF


func stop() -> void:
	for c: Vehicle in plans:
		if plans[c].phase != "": c.pilot = Callable(); c.held = false
		c.cap = INF; c.penalty = 0.0; c.skin.change(c._wheels, 0.0); c.tyres.fit("mittel", INF); c.skin.compound("mittel")
	if player: player.limiter = false
	plans.clear(); _sign.visible = false


func inside(c: Vehicle) -> bool: var r := _rel(c.s); return c.x > track.d.island[3] and r > _in - 40.0 and r < _out + 20.0


func advance(delta: float) -> void:
	if player and player in plans: player.cap = D.tempo if player.limiter else INF; _sign.visible = inside(player) and _rel(player.s) < box(7) + 5.0
	for c: Vehicle in plans:
		if c not in field.cars and c != player or c.out: continue
		var p: Dictionary = plans[c]; var r := _rel(c.s); var v := c.vel.length()
		if inside(c) and r > D.zone[0] + 3.0 and r < D.zone[1] and v > D.tempo + 1.4 and not p.fined and p.phase in ["", "ein"]:
			p.fined = true; c.penalty += D.strafe; if c == player: told.emit("Zu schnell in der Boxengasse: %d Sekunden Strafe" % roundi(D.strafe), false)
		elif not inside(c) and p.phase == "": p.fined = false
		match p.phase:
			"":
				if c is Rival:
					if laps and r > _in + D.ein[0] - 130.0 and r < _in + D.ein[0] - 20.0 and _wants(c, p): p.phase = "ein"; p.from = c.x; c.pilot = _guide.bind(p)
				elif inside(c) and r > box(p.box) - 58.0 and r < box(p.box) - 12.0: p.phase = "ein"; p.from = c.x; c.pilot = _guide.bind(p)
			"stopp":
				p.t += delta; var k: float = minf(p.t / D.stopp, 1.0); c.skin.change(c._wheels, k); _place_crew(p.box, minf(1.0, p.t * 4.0))
				if k > 0.5 and not p.fitted: p.fitted = true; c.tyres.fit(p.next, _life(c)); c.tyres.fill(D.neu); c.skin.compound(p.next)
				if p.t >= p.need and _clear(c):
					c.wing = [0.0, 0.0, 0.0]; c.skin.wounds(c, c._wheels); c.skin.change(c._wheels, 0.0); p.phase = "raus"; c.held = false; _place_crew(p.box, 0.0)
					if c == player: player.limiter = true; told.emit("%s, %.1f Sekunden. Los!" % [D.sorten[p.next].name, p.t], true)


## Will der Gegner am Ende dieser Runde an die Box?
func _wants(c: Rival, p: Dictionary) -> bool:
	var done := int(floorf(c.gone / track.length)) + 1; var left := laps - done
	if left < 1: return false
	var broken: bool = c.wing.max() >= 0.6 and left >= 2
	if not broken and (p.stops.is_empty() or done < p.stops[0]): return false
	p.stops = []; return true


func _next(left: int) -> String:
	for k: String in ["weich", "mittel"]: if float(left) / maxi(laps, 5) <= D.sorten[k].dauer * 0.98: return k
	return "hart"


## Ist die Gasse zum Losfahren frei?
func _clear(c: Vehicle) -> bool:
	for o in field.cars:
		var gap := _rel(o.s) - _rel(c.s)
		if o != c and inside(o) and not o.held and absf(o.x - lane) < 2.6 and gap > -26.0 and gap < 9.0: return false
	return true


## Weg durch die Gasse: Querlage an einer Stelle
func _path(r: float, p: Dictionary) -> float:
	var b := box(p.box); var x := lerpf(p.from, lane, smoothstep(_in + D.ein[0], _in + D.ein[1], r)) if p.phase == "ein" and r < b - 60.0 else lane
	if p.phase == "ein": return lerpf(x, stand, smoothstep(b - 27.0, b - 7.0, r))
	if r < b + 30.0: return lerpf(stand, lane, smoothstep(b + 3.0, b + 24.0, r))
	return lerpf(lane, D.aus[2], smoothstep(_out + D.aus[0], _out + D.aus[1], r))


func _guide(c: Vehicle, _dt: float, p: Dictionary) -> void:
	var r := _rel(c.s); var v := c.vel.length(); var b := box(p.box); var i := int(c.s / track.length * track.n + 1) % track.n; var want := track.speed[i] * c.pace(v); var look := 4.0 + v * 0.16; var side := _path(r + look, p)
	if p.phase == "ein":
		if r < _in + D.ein[0] + 60.0 and _beside(c, side): side = c.x; want = minf(want, v - 2.0) # erst einscheren, wenn rechts frei ist
		want = minf(want, sqrt(D.tempo ** 2 + 2.0 * 15.0 * maxf(D.zone[0] - 6.0 - r, 0.0))) * (0.97 if r > D.zone[0] - 8.0 else 1.0); want = minf(want, sqrt(10.0 * maxf(b - r - 0.15, 0.0)))
	elif r < D.zone[1] + 2.0: want = minf(want, D.tempo * 0.97)
	for o in field.cars:
		var gap := _rel(o.s) - r
		if o != c and inside(o) and gap > 0.0 and gap < 45.0 and absf(o.x - _path(r + minf(gap, 30.0), p)) < 2.6: want = minf(want, maxf(0.0, o.vel.length() + (gap - 9.0) * 0.6))
	c.steer_to(look, side, want)
	if p.phase == "ein" and r > b - 3.0 and (b - r < 0.35 or v < 0.3):
		p.phase = "stopp"; p.t = 0.0; p.fitted = false; p.next = _next(laps - roundi(c.gone / track.length)) if c is Rival else player.next_tyre; p.need = D.stopp + (rng.randf() * D.streuung if c is Rival else 0.0) + (D.fluegel if c.wing.max() > 0.0 else 0.0)
		c.held = true; c.place(track.start + b, stand); if c == player and c.wing.max() > 0.0: told.emit("Neue Flügel, das dauert %d Sekunden länger" % roundi(D.fluegel), true)
	elif p.phase == "raus" and (c is Rival and r > _out + D.aus[1] + 5.0 or c == player and r > b + 27.0):
		p.phase = ""; c.pilot = Callable()
		if c is Rival: c.offset = c.x - track.at(track.d.line, c.s); c.aim = c.offset


## Fährt rechts daneben jemand?
func _beside(c: Vehicle, to: float) -> bool:
	for o in field.cars:
		var gap := wrapf(o.s - c.s, -track.length * 0.5, track.length * 0.5)
		if o != c and absf(gap) < 9.0 + maxf(o.vel.length() - c.vel.length(), 0.0) * float(gap < 0.0) and o.x > c.x - 0.5 and o.x < to + 2.4: return true
	return false
