class_name Drs extends RefCounted
## Klappbarer Heckflügel: auf jeder Geraden, nie in Kurven und nie bei Nässe oder Nebel. Auf Wunsch wie in der Formel 1 bis 2025 nur mit weniger als
## einer Sekunde Rückstand an der Messlinie und erst ab Runde 2. Bremsen oder Gas wegnehmen schließt ihn. Zahlen: data/drs.json, Bewegung und Wirkung: vehicle.gd

const RULES := {"immer": "Jede Gerade", "abstand": "Unter 1 Sekunde"} ## Einstellung im Menü
const SOON := "DRS nur auf Geraden"
static var D := Prefs.data("drs")
var track: Track
var rule := "immer" ## "immer" ohne Abstand und ab Runde 1, "abstand" mit allen Rennregeln
var clock := 0.0 ## Rennuhr, läuft in Field.tick
var zones: Array = [] ## [Messlinie, Anfang, Länge], Messlinie und Anfang als Streckenmeter
var _passed: Array[float] = [] ## wann zuletzt jemand über die Messlinie fuhr
var _measure: Array[Node3D] = [] ## Messlinien und ihre Tafeln, nur mit Abstandsregel zu sehen


func _init(t: Track) -> void:
	track = t
	var g: Dictionary = D.gerade; var all := straights(t, g.radius, g.laenge)
	for i in all.size():
		var from := all[i].x + float(g.nach_kurve); var free := from - all[i - 1].x - all[i - 1].y + float(g.vor_kurve) # bis zum Ende der Geraden davor
		zones.append([fposmod(from - minf(g.messung, fposmod(free, t.length) if all.size() > 1 else INF), t.length), fposmod(from, t.length), all[i].y - float(g.nach_kurve) - float(g.vor_kurve)]); _passed.append(-INF)


## Geraden der Ideallinie in Fahrtrichtung: x = Anfang als Streckenmeter, y = Länge
static func straights(t: Track, radius: float, least: float) -> Array[Vector2]:
	var bent: Array[bool] = []; var ds := t.length / t.n; var out: Array[Vector2] = []
	for i in t.n:
		var a := t.line_point(i - 5); var b := t.line_point(i); var c := t.line_point(i + 5); bent.append(absf((b - a).angle_to(c - b)) / maxf((c - a).length() * 0.5, 0.1) > 1.0 / radius)
	var first := bent.find(true); var run := 0
	for q in range(1, t.n + 1): # in einer Kurve anfangen, dann wird keine Gerade an der Naht zerschnitten
		var i := (first + q) % t.n
		if not bent[i]: run += 1; continue
		if run * ds >= least: out.append(Vector2(posmod(i - run, t.n) * ds, run * ds))
		run = 0
	return out


## Neues Rennen oder freies Fahren
func begin(rule_: String) -> void:
	rule = rule_; clock = 0.0; _passed.fill(-INF)
	for m in _measure: m.visible = rule == "abstand"


## Bereich, in dem ein Streckenmeter liegt, sonst -1
func zone(s: float) -> int:
	for i in zones.size(): if fposmod(s - zones[i][1], track.length) < zones[i][2]: return i
	return -1


## Warum der Flügel gerade zu bleibt, "" = er darf auf
func why(c: Vehicle) -> String:
	if c.out or c.wing[2] > 0.0: return "Heckflügel beschädigt"
	if Tyres.water >= 0.05: return "DRS bei Nässe gesperrt"
	if Weather.murk: return "DRS bei Nebel gesperrt"
	if rule == "abstand" and c.gone < track.length * (D.ab_runde - 1.0): return "DRS erst ab Runde %d" % int(D.ab_runde)
	if zone(c.s) < 0 or absf(c.x) > track.half + 2.0: return SOON
	if c.vel.length() < D.ab_tempo: return "DRS erst ab %d km/h" % roundi(D.ab_tempo * 3.6)
	if rule == "abstand" and not c.flap_ok: return "DRS nur unter 1 Sekunde Abstand"
	if c.pilot.is_valid() or c.cap < INF or c.loose or c.brake > 0.05 or c.throttle < D.gas_ab: return "DRS nur mit Vollgas"
	return ""


## Nach der Messlinie: im nächsten Bereich darf er auf
func soon(c: Vehicle) -> bool: return c.flap_ok and rule == "abstand" and why(c) == SOON


## Rechenschritt eines Autos: Messlinien, von selbst schließen, Klappe bewegen
func step(c: Vehicle, old_s: float, dt: float) -> void:
	for i in zones.size():
		if fposmod(old_s - zones[i][0], track.length) > track.length * 0.9 and fposmod(c.s - zones[i][0], track.length) < track.length * 0.1:
			c.flap_ok = clock - _passed[i] < D.abstand; _passed[i] = clock
	if c.flap_open and why(c) != "": c.flap_open = false
	c.flap = move_toward(c.flap, float(c.flap_open), dt / (D.auf if c.flap_open else D.zu))


## Gegner und Autopilot: erst wenn sich das Feld nach dem Start verteilt hat und nur auf Geraden, auf denen es sich lohnt
func use(c: Vehicle) -> void:
	if c.flap_open or c.throttle <= 0.9 or c.gone < track.length * (D.ab_runde - 1.0): return
	var i := zone(c.s)
	if i >= 0 and zones[i][2] >= D.gegner_ab and why(c) == "": c.flap_open = true


## Zuschlag zum Tempoplan mit offener Klappe: der Plan endet bei 90 m/s, sonst nähme der Fahrer auf der Geraden das Gas weg
static func more(want: float, open: float) -> float: return D.zuschlag * open if want > 85.0 else 0.0


## Linien auf der Fahrbahn und Tafeln daneben: grün = ab hier darf er auf, weiß = Messlinie der Abstandsregel
func signs() -> Node3D:
	var root := Node3D.new()
	for k in 2:
		var kind := Node3D.new(); root.add_child(kind); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
		for z: Array in zones:
			var s: float = z[k]
			for i in 8: # der Querneigung folgen
				var a := lerpf(-track.half + 0.2, track.half - 0.2, i / 8.0); var b := lerpf(-track.half + 0.2, track.half - 0.2, (i + 1) / 8.0)
				for p: Vector2 in [Vector2(s, a), Vector2(s + 0.4, a), Vector2(s + 0.4, b), Vector2(s, a), Vector2(s + 0.4, b), Vector2(s, b)]: st.add_vertex(track.point(p.x, p.y) + Vector3.UP * 0.018)
			for side: float in [-1.0, 1.0]: _board(kind, s, side, k == 1)
		var paint := MeshInstance3D.new(); paint.mesh = st.commit(); var m := StandardMaterial3D.new(); m.albedo_color = Color(0.02, 0.75, 0.16) if k else Color(0.85, 0.85, 0.85); m.roughness = 0.6; paint.material_override = m; paint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; kind.add_child(paint)
		if k == 0: kind.visible = rule == "abstand"; _measure.append(kind)
	return root


func _board(root: Node3D, s: float, side: float, green: bool) -> void:
	var wall := track.at(track.d.wall_r if side > 0.0 else track.d.wall_l, s); var at := track.point(s, side * maxf(wall - 0.5, track.half + 1.0)); var f := (track.point(s + 1.0, 0) - track.point(s - 1.0, 0)).normalized(); var plate := MeshInstance3D.new(); var box := BoxMesh.new(); box.size = Vector3(1.5, 0.75, 0.05); plate.mesh = box
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(0.0, 0.42, 0.10) if green else Color(0.55, 0.56, 0.58); plate.material_override = m; plate.transform = Transform3D(Basis.looking_at(f, Vector3.UP), at + Vector3.UP * 1.75); plate.visibility_range_end = 260.0; plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(plate)
	var l := Label3D.new(); l.text = "DRS" if green else "DRS MESSUNG"; l.font = Look.bold; l.font_size = 120 if green else 52; l.outline_size = 0; l.pixel_size = 0.005; l.modulate = Color.WHITE if green else Color(0.03, 0.03, 0.04); l.position.z = 0.03; l.visibility_range_end = 260.0; plate.add_child(l)
