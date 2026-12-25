class_name Szene extends Node3D
## Grundlage aller Szenen neben der Strecke. Eine Szene überschreibt baue() (Ort, Figuren, Dinge) und spiel() (Ablauf mit await) und gibt ihr Ergebnis in ergebnis zurück.
## Regel: Kein Satz wartet auf einen Klick. beim() lässt ein Gespräch laufen, während der Spieler etwas tut, und stockt, wenn er aufhört.

signal finished(result: Dictionary)
static var fleiss := 0.0 ## 1 = der Spieler tut gerade etwas, klingt in etwa 3 Sekunden ab
var ctx := {}
var sp: Spieler
var ort: Ort
var ergebnis := {}
var leute := {}
var ui: StoryUi
var talk: StoryTalk
var _hint := ""
var _wisch := []
var _schau := Vector3.INF


func setup(c: Dictionary) -> void:
	ctx = c; ui = c.ui; talk = c.talk; fleiss = 0.0; Hand.alle.clear(); sp = Spieler.new(self); add_child(sp); if ctx.vr: talk.head = sp.kopf
	ui.darkness = 1.0; baue(); if ort and ort.umgebung: var w := WorldEnvironment.new(); w.environment = ort.umgebung; add_child(w)


func start() -> void: await get_tree().process_frame; await spiel(); finished.emit(ergebnis)
func baue() -> void: pass
func spiel() -> void: pass
func boden(_p: Vector3) -> float: return 0.0
## Wohin der Selbstlauf schaut, wenn nichts zu tun ist
func schau() -> Vector3:
	if talk.speaker is Mensch: return (talk.speaker as Mensch).eyes()
	return _schau if _schau != Vector3.INF else sp.kopf.global_position - sp.kopf.global_basis.z


# ------------------------------------------------------------ Leute und Worte
func mensch(who: String, at: Vector3, yaw := 0.0, haltung := "stand") -> Mensch:
	var m := Mensch.new(who); add_child(m); m.global_position = at; m.rotation.y = yaw; m.snap(haltung); m.look_to = sp.kopf; _fleck(m); leute[who] = m; return m


## Weicher Schatten unter den Füßen, wo keine Lampe einen wirft
func _fleck(m: Node3D) -> void:
	var g := Gradient.new(); g.colors = PackedColorArray([Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.0)]); var t := GradientTexture2D.new(); t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5); t.width = 64; t.height = 64
	var o := MeshInstance3D.new(); o.name = "Fleck"; var q := PlaneMesh.new(); q.size = Vector2(0.75, 0.62); o.mesh = q; var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.albedo_texture = t; o.material_override = s; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.add_child(o); o.position.y = 0.006


## Dünner Schlauch oder Kabel durch Punkte
func schlauch(kurve: Curve3D, r: float, stoff: Material) -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 28; var k := 8; var l := kurve.get_baked_length()
	for i in n + 1:
		var f := kurve.sample_baked_with_rotation(l * i / n)
		for j in k: var a := TAU * j / k; var d := f.basis * Vector3(cos(a), sin(a), 0); st.set_normal(d); st.add_vertex(f.origin + d * r)
	for i in n: for j in k: var a := i * k + j; var b := i * k + (j + 1) % k; for x: int in [a, b, a + k, b, b + k, a + k]: st.add_index(x)
	var m := MeshInstance3D.new(); m.mesh = st.commit(); m.material_override = stoff; add_child(m); return m


func sag(id: String, wer: Node3D = null) -> void: await talk.say(id, wer)


## Gespräch beim Tun. saetze: [["id", figur], ...], verteilt sich über den Fortschritt aller taten und stockt, wenn der Spieler nichts tut.
## Ein Eintrag darf auch ein Callable sein (Geste, Mimik). stups: Sätze, die kommen, wenn lange nichts geschieht. Endet, wenn alles getan und gesagt ist.
func beim(taten: Array, saetze: Array = [], stups: Array = [], ziel := "") -> void:
	for t: Tat in taten: if not t.selbst: t.aktiv = true
	if ziel: ui.goal(ziel)
	var i := 0; var still := 0.0; var rest := stups.duplicate(); var seit := 0.0
	while is_inside_tree():
		var sum := 0.0; var fertig := true
		for t: Tat in taten: sum += t.wert if not t.getan else 1.0; fertig = fertig and t.getan
		var teil := sum / maxf(taten.size(), 1.0); var dt := get_process_delta_time(); seit += dt; if fleiss > 0.0: still = 0.0
		else: still += dt
		if fertig and ziel: ui.goal(""); ziel = ""
		if i < saetze.size() and talk.quiet() and (fertig or teil >= float(i) / saetze.size() * 0.85 and (still < 3.0 or i == 0)):
			var s: Variant = saetze[i]; i += 1
			if s is Callable: s.call()
			else: talk.say(s[0], s[1] if s.size() > 1 else null)
		elif fertig and i >= saetze.size() and talk.quiet(): break
		elif still > (3.0 if talk.fast else 13.0) and not rest.is_empty() and talk.quiet(): var s: Array = rest.pop_front(); talk.say(s[0], s[1] if s.size() > 1 else null); still = 0.0
		await get_tree().process_frame
	for t: Tat in taten: if not t.selbst: t.aktiv = false


## Warten, bis Zeit um ist oder die Bedingung stimmt
func bis(wenn: Callable, sec := 9999.0) -> bool:
	var t := 0.0
	while is_inside_tree() and t < sec:
		if wenn.call(): return true
		await get_tree().process_frame; t += get_process_delta_time() * (4.0 if talk.fast else 1.0)
	return false


func warte(sec: float) -> void: await bis(func() -> bool: return false, sec)
func hell(sec := 1.5) -> void: await ui.dark(0.0, sec)
func dunkel(sec := 1.5) -> void: await ui.dark(1.0, sec)
## Ort wechseln: kurz schwarz, damit in der Brille nichts springt
func woanders(fuss: Vector3, yaw := 0.0, h := 1.66, sec := 0.6) -> void: await dunkel(sec); sp.stell(fuss, yaw, h); await hell(sec)


## Bildschirm: Wie greife ich das?
func fass_hinweis(t: Tat, traegt: Tat) -> void:
	var s := ""
	if t: s = ("Klick: " if t is Taten.Ding or t is Taten.Platz or t is Taten.Knopf or t is Taten.Klopf else "Maustaste halten: ") + t.hinweis if t.hinweis else ""
	elif traegt and traegt.fest and traegt.hinweis: s = traegt.hinweis
	if s != _hint and not talk.listening: _hint = s; ui.hint(s)


func wisch_mit(d: Taten.Ding, w: Taten.Wisch) -> void: _wisch = [d, w]
func _process(delta: float) -> void:
	for h in sp.haende: # Brille: Lappen in der Hand
		if h.maus or not h.haelt is Taten.Ding: continue
		var f := (h.haelt as Taten.Ding).wischt(); if f == null: continue
		var q := f.global_transform.orthonormalized().affine_inverse() * h.haelt.global_position; if absf(q.z) < 0.07 and absf(q.x) < f.flaeche.x * 0.7 and absf(q.y) < f.flaeche.y * 0.7: f.wische(Vector2(q.x, q.y), h, delta)
		else: f._letzt = Vector2(9, 9)
	if _wisch.is_empty(): return
	var d: Taten.Ding = _wisch[0]; var w: Taten.Wisch = _wisch[1]
	if d.hand == null or not sp._taste or not w.aktiv: _wisch = []; w._letzt = Vector2(9, 9); return
	var hit: Variant = Plane(w.global_basis.z.normalized(), w.global_position).intersects_ray(sp.kopf.global_position, -sp.kopf.global_basis.z)
	if hit != null: var l := w.global_transform.orthonormalized().affine_inverse() * (hit as Vector3); d.hand.zeiger.origin = hit; if absf(l.x) < w.flaeche.x * 0.55 and absf(l.y) < w.flaeche.y * 0.55: w.wische(Vector2(l.x, l.y), d.hand, delta)


# ------------------------------------------------------------ Bauen
func ding(name_: String, netz: Node3D, wo: Transform3D, griffe: Array = [], hinweis := "nehmen") -> Taten.Ding:
	var d := Taten.Ding.new(); d.name = name_; add_child(d); d.global_transform = wo; d.heim = wo; if netz: d.add_child(netz)
	if griffe: d.griffe.assign(griffe)
	d.in_hand = d.griffe[0].affine_inverse(); d.hinweis = hinweis; return d


func platz(name_: String, wo: Transform3D, nur: Array = [], weite := 0.22) -> Taten.Platz:
	var p := Taten.Platz.new(); p.name = name_; add_child(p); p.global_transform = wo; p.nur.assign(nur); p.weite = weite; p.hinweis = "ablegen"; return p


func stell_auf(t: Tat, name_: String, wo: Transform3D, hinweis := "") -> Tat: t.name = name_; add_child(t); t.global_transform = wo; t.hinweis = hinweis; return t


## Lage aus Punkt, Achse (y) und Richtung (-z)
static func lage(p: Vector3, y := Vector3.UP, vorn := Vector3.FORWARD) -> Transform3D:
	y = y.normalized(); if absf(y.dot(vorn.normalized())) > 0.98: vorn = Vector3(vorn.y, vorn.z, vorn.x)
	var z := -(vorn - y * vorn.dot(y)).normalized(); return Transform3D(Basis(y.cross(z), y, z), p)
