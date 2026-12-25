class_name Formation extends Node3D
## Rennablauf vor dem Start: Aufwärmrunde hinter dem Feld, einparken, fünf rote Lichter, los. Zahlen: data/tyres.json, Abschnitt aufwaermen

signal started
const GAP := 0.95 ## Abstand der Lampen an der Startbrücke, wie in tools/build_track.py
static var W: Dictionary = Tyres.D.aufwaermen
var phase := "" ## "", "runde", "ampel" oder "los"
var row: Array[Vehicle] = [] ## Startreihenfolge, Platz 1 zuerst
var player: Car
var lit := 0 ## leuchtende Ampelpaare
var panel := Control.new() ## Ampel als Einblendung, solange sie an ist
var _t := 0.0
var _off_at := 0.0
var _lamps: Array[MeshInstance3D] = []
var _on := StandardMaterial3D.new()
var _dark := StandardMaterial3D.new()


func setup(t: Track, night: bool) -> void:
	_on.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _on.albedo_color = Color(6.0, 0.18, 0.12) if night else Color(1.6, 0.05, 0.03); _dark.albedo_color = Color(0.03, 0.008, 0.008)
	var i := int((t.start + 8.0) / t.length * t.n + 0.5) % t.n; var at := i * t.length / t.n; var r := Vector3(t.right[i].x, 0, t.right[i].y); var f := Vector3(r.z, 0, -r.x)
	var mid: float = ((t.d.island[3] + 0.8 if t.in_island(at) else t.at(t.d.wall_r, at) + 1.2) - t.at(t.d.wall_l, at) - 1.2) * 0.5
	for k in 5:
		var q := MeshInstance3D.new(); var m := QuadMesh.new(); m.size = Vector2(0.52, 1.24); q.mesh = m; q.material_override = _on; add_child(q); q.position = t.pos[i] + r * (mid + (k - 2) * GAP) + Vector3.UP * 5.55 - f * 1.47; q.basis = Basis(r, Vector3.UP, -f); _lamps.append(q)
	panel.custom_minimum_size = Vector2(420, 84); panel.size = panel.custom_minimum_size; panel.draw.connect(_draw_panel); _show(5)


func _draw_panel() -> void:
	panel.draw_rect(Rect2(0, 0, 420, 84), Color(0.01, 0.012, 0.02, 0.85))
	for k in 5: panel.draw_circle(Vector2(50 + k * 80, 42), 29, Color(1.0, 0.05, 0.03) if k < lit else Color(0.16, 0.05, 0.05))


func _show(n: int) -> void:
	lit = n; panel.queue_redraw()
	for k in _lamps.size(): _lamps[k].material_override = _on if k < n else _dark


func slot(i: int) -> float: return -10.5 - 8.0 * i


func side(i: int) -> float: return -3.1 if i % 2 == 0 else 3.1


## Alle stehen schon auf ihren Plätzen
func begin(cars: Array[Vehicle], own: Car, lap: bool) -> void:
	row = cars; player = own; _t = 0.0
	for c in row: c.tyres.fill(Tyres.D.kalt); c.held = not lap
	if lap:
		phase = "runde"; _show(0)
		for i in row.size(): row[i].pilot = _lead.bind(i) if row[i] != player else Callable()
	else: _lights()


func stop() -> void:
	for c in row: c.held = false; c.pilot = Callable(); c.cap = INF
	phase = ""; row = []; _show(5)


func _lights() -> void:
	phase = "ampel"; _t = 0.0; _off_at = 6.0 + randf_range(0.3, 2.2); _show(0)
	for i in row.size(): var c := row[i]; c.pilot = Callable(); c.cap = INF; c.held = true; c.place(c.track.start + slot(i), side(i)); c.gone = slot(i)


func advance(delta: float) -> void:
	if phase == "": return
	_t += delta
	match phase:
		"runde":
			var me := row.find(player); var rest := slot(me) + player.track.length - player.gone
			if me > 0: player.cap = clampf(row[me - 1].vel.length() + (row[me - 1].gone - player.gone - 11.0 - (6.0 * Tyres.water if rest > 220.0 else 0.0)) * 0.6, 0.0, W.hinten) # bleibt von selbst hinter dem Vordermann
			else: player.cap = W.spitze
			if rest < 140.0 and not player.pilot.is_valid() and not player.out: player.pilot = _lead.bind(me)
			if row.all(func(c: Vehicle) -> bool: return c.held or c.out) or _t > W.hoechstens: _lights()
		"ampel":
			var n := clampi(int(_t), 0, 5)
			if n != lit: _show(n)
			if _t >= _off_at:
				phase = "los"; _t = 0.0; _show(0)
				for c in row:
					c.held = false
					if c is Rival: c.go = false; c.offset = c.x - c.track.at(c.track.d.line, c.s); c.aim = c.offset # von der eigenen Startseite losfahren statt zu warten
				started.emit()
		"los":
			for c in row: if c is Rival and _t >= (c as Rival).who.reaktion: c.go = true
			if _t > 2.0: panel.visible = false


## Steuert ein Auto durch die Aufwärmrunde: Abstand halten, Schlangenlinien, dann auf den Startplatz
func _lead(c: Vehicle, _dt: float, i: int) -> void:
	var t := c.track; var v := c.vel.length(); var rest := slot(i) + t.length - c.gone; var line := t.at(t.d.line, c.s); var plan := t.speed[int(c.s / t.length * t.n + 1) % t.n] * 0.8 * c.pace(v); var want: float = W.spitze
	if i > 0: var gap := row[i - 1].gone - c.gone; want = clampf(row[i - 1].vel.length() + (gap - W.abstand - 8.0 * Tyres.water) * 0.5, 0.0, W.hinten)
	elif row[-1].gone < c.gone - 260.0: want = 22.0 # Nachzügler aufschließen lassen
	var off := 0.0
	if rest < 220.0: off = side(i) - line; want = minf(sqrt(9.0 * maxf(rest - 0.1, 0.0)), want if rest > 90.0 else INF)
	elif plan > 45.0 and v > 14.0:
		off = sin(TAU * _t / W.schlangen_takt + i * 1.7) * W.schlangen_weite * (1.0 - absf(line) / 14.0) * (1.0 - 0.6 * Tyres.water) # im Nassen sanfter, kalte Reifen halten sonst nicht
		if fmod(_t + i * 1.3, W.bremsen_takt) < 0.9: want *= 0.55 # Bremsen und Beschleunigen heizt auch
	c.follow(off if off != 0.0 else 0.001, minf(want, plan))
	if rest < 0.4 or rest < 3.0 and v < 0.25: c.held = true; c.place(t.start + slot(i), side(i)); c.gone = slot(i) + t.length
