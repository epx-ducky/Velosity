class_name Spieler extends Node3D
## Der Spieler zu Fuß: Augen, zwei Hände, Greifen, Gehen. Brille mit echten Händen, Bildschirm mit Maus (linke Taste halten) und WASD.
## Ursprung ist das Auge. raum: Rechtecke (x, z), in denen man stehen darf. Leer = sitzt oder steht fest.
## Test: --auto lässt eine Hand alle Taten selbst tun, auf demselben Weg wie in der Brille.

const EMPFINDLICH := 0.0022
var szene: Szene
var origin := XROrigin3D.new()
var kopf: Camera3D
var haende: Array[Hand] = []
var vr := false
var auto := "--auto" in OS.get_cmdline_user_args()
var raum: Array[Rect2] = []
var hoehe := 1.66
var blick := Vector2.ZERO ## Bildschirm: Drehung und Neigung
var grenze := 0.0 ## Bildschirm: so weit darf der Blick von der Grunddrehung weg (0 = frei)
var grund := 0.0
var starr := false ## Hände gehorchen nicht (Ende 2)
var tempo := 1.35
var fokus: Tat
var _maus := Vector2.ZERO
var _taste := false
var _klick := false
var _punkte := {}
var _punkt_mat: StandardMaterial3D
var _war := [false, false]
var _dreh := false
var _panel: StoryPanel
var _panel_yaw := 0.0
var _nah := Vector3.ZERO ## Zeiger der Maushand beim Halten
var _links := Transform3D.IDENTITY
var _wartet := 0.0
var _atz: Tat
var _at := 0.0
var _tote := {}
var _schritt := 0.0
var _schuettel := 0.0


func _init(s: Szene) -> void: szene = s; name = "Spieler"


## Schwaches Licht vom Spieler her, nur für Figuren und Dinge: Gesichter im Gegenlicht bleiben lesbar
var gesichtslicht := OmniLight3D.new()
var nahlicht := OmniLight3D.new() ## dasselbe für den gebackenen Raum, nur auf Armlänge


func _ready() -> void:
	gesichtslicht.light_energy = 0.34; gesichtslicht.light_color = Color(1.0, 0.93, 0.85); gesichtslicht.light_specular = 0.1; gesichtslicht.omni_range = 4.0; gesichtslicht.omni_attenuation = 1.0; gesichtslicht.light_cull_mask = 0xFFFFF & ~(Ort.RAUM | 2); gesichtslicht.top_level = true; add_child(gesichtslicht)
	nahlicht.light_energy = 0.10; nahlicht.light_color = Color(1.0, 0.95, 0.88); nahlicht.light_specular = 0.0; nahlicht.omni_range = 2.2; nahlicht.light_cull_mask = Ort.RAUM; nahlicht.top_level = true; add_child(nahlicht)
	if szene.ctx.quest: gesichtslicht.light_energy = 0.42; nahlicht.light_energy = 0.16
	process_mode = PROCESS_MODE_PAUSABLE; process_priority = 3; vr = szene.ctx.vr; add_child(origin); kopf = XRCamera3D.new() if vr and not Vr.fake else Camera3D.new(); kopf.near = 0.03; kopf.far = 3000.0; kopf.fov = 68.0; origin.add_child(kopf); kopf.current = true
	for i in 2:
		var h := Hand.new(self, i); add_child(h); haende.append(h); h.maus = not vr
		if vr and (not Vr.fake or "--robot=brille" in OS.get_cmdline_user_args()): var c := XRController3D.new(); c.tracker = ["left_hand", "right_hand"][i]; origin.add_child(c); h.ctl = c
	_punkt_mat = StandardMaterial3D.new(); _punkt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _punkt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _punkt_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; _punkt_mat.billboard_keep_scale = true; _punkt_mat.no_depth_test = true; _punkt_mat.disable_fog = true; _punkt_mat.render_priority = 40; _punkt_mat.vertex_color_use_as_albedo = true
	var g := Gradient.new(); g.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)]); g.offsets = PackedFloat32Array([0.0, 0.22, 0.30, 0.66, 0.78, 0.92]); var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); gt.width = 96; gt.height = 96; _punkt_mat.albedo_texture = gt; _punkt_mat.albedo_color = Color(1.0, 0.72, 0.42)
	if vr: _tafel()
	elif not auto and DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void: if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Untertitel in der Brille: Tafel, die dem Blick träge folgt
func _tafel() -> void:
	_panel = StoryPanel.new(szene.ctx.ui, kopf); add_child(_panel); _panel.board.top_level = true
	if not Vr.fake: var xr := XRServer.find_interface("OpenXR") as OpenXRInterface; xr.pose_recentered.connect(mitte); mitte.call_deferred()


func mitte() -> void: XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, false)


## An einen Ort stellen: Fußpunkt, Drehung, Augenhöhe
func stell(fuss: Vector3, yaw := 0.0, h := 1.66) -> void:
	hoehe = h; origin.global_transform = Transform3D(Basis(Vector3.UP, yaw if vr else 0.0), fuss + Vector3.UP * h); grund = yaw; blick = Vector2(yaw, 0.0); _panel_yaw = yaw
	if not vr: kopf.rotation = Vector3(0, yaw, 0)
	for i in 2: haende[i].zeiger = _ruhe(i); haende[i]._sicht = haende[i].zeiger


func fuss() -> Vector3: return kopf.global_position - Vector3.UP * hoehe
func schuettel(k: float) -> void: _schuettel = maxf(_schuettel, k)


func druck(i: int, was: String) -> float:
	if auto: return 1.0 if haende[i].haelt else 0.0
	if haende[i].ctl: return haende[i].ctl.get_float(was)
	return 1.0 if _taste else 0.0


func _unhandled_input(e: InputEvent) -> void:
	if vr or auto or szene.ctx.ui.open: return
	if e is InputEventMouseMotion: _maus += e.relative
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: _taste = e.pressed; if e.pressed: _klick = true; if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _ruhe(i: int) -> Transform3D:
	var s := 1.0 if i else -1.0; var k := kopf.global_transform; return k * Transform3D(Basis.from_euler(Vector3(0.45, 0.25 * s, 0.5 * s)), Vector3(0.27 * s, -0.37 + 0.004 * sin(Time.get_ticks_msec() * 0.0017), -0.46))


func _process(delta: float) -> void:
	Szene.fleiss = maxf(0.0, Szene.fleiss - delta * 0.35); _schuettel = move_toward(_schuettel, 0.0, delta * 1.5)
	if auto: _automat(delta)
	elif vr: _brille(delta)
	else: _bildschirm(delta)
	if szene.ctx.vr: _tafel_folgt(delta)
	for h in haende: h.zeig(delta)
	gesichtslicht.global_position = kopf.global_position + Vector3(0.0, 0.45, 0.0); nahlicht.global_position = kopf.global_position + Vector3(0.0, 0.25, 0.0)
	_leuchte(delta)


# ------------------------------------------------------------ Bildschirm
func _bildschirm(delta: float) -> void:
	var rel := _maus; _maus = Vector2.ZERO; var h := haende[1]; var l := haende[0]; var fest := (h.haelt != null and h.haelt.fest) or (l.haelt != null and l.haelt.fest)
	if not fest:
		blick.x -= rel.x * EMPFINDLICH; blick.y = clampf(blick.y - rel.y * EMPFINDLICH, -1.45, 1.3); if grenze > 0.0: blick.x = clampf(blick.x, grund - grenze, grund + grenze)
	kopf.rotation = Vector3(blick.y + randf_range(-1, 1) * 0.006 * _schuettel, blick.x, randf_range(-1, 1) * 0.005 * _schuettel); _gehen(Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down") + Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))), kopf.global_basis, delta)
	fokus = null if starr else _such(); var weg := kopf.global_basis * Vector3(rel.x, -rel.y, 0.0) * 0.00165
	for i in 2:
		var x := haende[i]; x.weg = weg if x.haelt and x.haelt.fest else Vector3.ZERO
		if x.haelt == null: x.zeiger = x.zeiger.interpolate_with(_ruhe(i), 1.0 - exp(-delta * 9.0))
		elif x.haelt is Taten.Ding: var d: Taten.Ding = x.haelt; var v := d.vor; x.zeiger = kopf.global_transform * Transform3D(Basis.from_euler(Vector3(0.15, 0, 0)), Vector3(v.x if i else -v.x, v.y, v.z))
		else: x.zeiger.origin += x.weg
	if _klick:
		_klick = false; var trag := h.haelt as Taten.Ding
		if fokus:
			if trag and fokus is Taten.Platz: trag.leg(fokus); h.haelt = null; trag.hand = null; trag.losgelassen.emit()
			else:
				var x := h if h.haelt == null else l
				if trag and fokus is Taten.Wisch and fokus.mit == trag.name: szene.wisch_mit(trag, fokus) # Lappen bleibt in der Hand
				elif x.haelt == null: x.zeiger = fokus.griff(x); x.nimm(fokus)
		elif trag: h.lass()
	elif not _taste: for x in haende: if x.haelt and not x.haelt is Taten.Ding: x.lass()


func _such() -> Tat:
	var best: Tat = null; var wert := 0.20; var o := kopf.global_position; var v := -kopf.global_basis.z; var trag := haende[1].haelt as Taten.Ding
	for t: Tat in get_tree().get_nodes_in_group("tat"):
		if not t.aktiv or t.hand or not t.is_visible_in_tree(): continue
		if t is Taten.Platz and (trag == null or not (t as Taten.Platz).nimmt(trag)): continue
		if t is Taten.Ding and trag: continue
		if t is Taten.Wisch and (t as Taten.Wisch).mit != "" and (trag == null or trag.name != (t as Taten.Wisch).mit): continue
		var p := t.griff(null).origin; if t is Taten.Wisch: var hit: Variant = Plane(t.global_basis.z.normalized(), t.global_position).intersects_ray(o, v); if hit != null: haende[1].zeiger.origin = haende[1].zeiger.origin; p = _in_flaeche(t, hit)
		var d := p - o; if d.length() > t.fern: continue
		var a := v.angle_to(d) + d.length() * 0.015; if a < wert: wert = a; best = t
	return best


func _in_flaeche(t: Taten.Wisch, p: Vector3) -> Vector3: var l := t.global_transform.orthonormalized().affine_inverse() * p; return t.global_transform.orthonormalized() * Vector3(clampf(l.x, -t.flaeche.x * 0.5, t.flaeche.x * 0.5), clampf(l.y, -t.flaeche.y * 0.5, t.flaeche.y * 0.5), 0.0)


# ------------------------------------------------------------ Brille
func _brille(delta: float) -> void:
	for i in 2:
		var h := haende[i]; if h.ctl == null: h.zeiger = _ruhe(i); continue
		h.zeiger = h.ctl.global_transform * Transform3D(Basis.from_euler(Vector3(-0.55, 0, (-0.35 if i else 0.35))), Vector3(0, 0.005, 0.045)); var zug := maxf(h.ctl.get_float("grip"), h.ctl.get_float("trigger"))
		if zug > 0.55 and not _war[i]:
			_war[i] = true; if not starr: _fass(h)
		elif zug < 0.30 and _war[i]: _war[i] = false; h.lass()
	var g := haende[0].ctl.get_vector2("primary") if haende[0].ctl else Vector2.ZERO; _gehen(Vector2(g.x, -g.y), kopf.global_basis, delta); var r := haende[1].ctl.get_vector2("primary").x if haende[1].ctl else 0.0
	if absf(r) > 0.7 and not _dreh and not raum.is_empty(): _dreh = true; var p := kopf.global_position; origin.global_transform = Transform3D(Basis(Vector3.UP, -signf(r) * PI / 6.0), Vector3.ZERO) * origin.global_transform.translated(-p); origin.global_position += p
	elif absf(r) < 0.4: _dreh = false


func _fass(h: Hand) -> void:
	var best: Tat = null; var wert := 9.0
	for t: Tat in get_tree().get_nodes_in_group("tat"):
		if not t.aktiv or t.hand or t is Taten.Platz or t is Taten.Knopf or t is Taten.Klopf or t is Taten.Wisch and (t as Taten.Wisch).mit != "" or not t.is_visible_in_tree(): continue
		var d := minf(t.griff(h).origin.distance_to(h.ort()), t.griff(h).origin.distance_to(h.spitze()) + 0.03); if d < t.weite and d < wert: best = t; wert = d
	if best: h.nimm(best)


func _tafel_folgt(delta: float) -> void:
	var y := kopf.global_basis.get_euler().y; var d := angle_difference(_panel_yaw, y); if absf(d) > 0.38: _panel_yaw += (absf(d) - 0.30) * signf(d) * (1.0 - exp(-delta * 4.0))
	var b := Basis(Vector3.UP, _panel_yaw); _panel.board.global_transform = Transform3D(b * Basis(Vector3.RIGHT, -0.12), kopf.global_position + b * Vector3(0, -0.12, -1.9))


# ------------------------------------------------------------ Gehen
func _gehen(v: Vector2, b: Basis, delta: float) -> void:
	if raum.is_empty() or v.length() < 0.15: return
	var f := b * Vector3(v.x, 0, v.y); f.y = 0.0; f = f.normalized() * minf(v.length(), 1.0) * tempo * delta; var p := kopf.global_position
	for q: Vector3 in [p + f, p + Vector3(f.x, 0, 0), p + Vector3(0, 0, f.z)]:
		if raum.any(func(r: Rect2) -> bool: return r.has_point(Vector2(q.x, q.z))): origin.global_position += q - p; _schritt += (q - p).length(); break
	if _schritt > 0.72: _schritt = 0.0; Tat.ton(self, "schritt", -14.0)
	if not vr: origin.global_position.y = lerpf(origin.global_position.y, szene.boden(origin.global_position) + hoehe + 0.012 * sin(_schritt / 0.72 * PI), 1.0 - exp(-delta * 12.0))


## Kleiner Leuchtring an allem, was gerade zu greifen ist
func _leuchte(_delta: float) -> void:
	var t0 := Time.get_ticks_msec() * 0.001; var trag := haende[0].haelt is Taten.Ding or haende[1].haelt is Taten.Ding
	for t: Tat in get_tree().get_nodes_in_group("tat"):
		var an: bool = t.aktiv and t.hand == null and not t.stumm and not t.getan and not starr and t.is_visible_in_tree() and szene.ctx.ui.darkness < 0.5 and (not t is Taten.Platz or trag and (t as Taten.Platz).nimmt((haende[1].haelt if haende[1].haelt is Taten.Ding else haende[0].haelt) as Taten.Ding))
		if not _punkte.has(t):
			if not an: continue
			var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE * 0.05; m.mesh = q; m.material_override = _punkt_mat; m.top_level = true; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); _punkte[t] = m
		var m: MeshInstance3D = _punkte[t]; m.visible = an
		if an: var p := t.griff(null).origin; var d := p.distance_to(kopf.global_position); m.global_position = p + (kopf.global_position - p).normalized() * 0.05; m.scale = Vector3.ONE * (0.75 + 0.12 * sin(t0 * 4.0) + (0.55 if t == fokus else 0.0)) * clampf(d, 0.4, 2.2)
	for t: Variant in _punkte.keys(): if not is_instance_valid(t): (_punkte[t] as Node).queue_free(); _punkte.erase(t)
	if not vr and not auto: szene.fass_hinweis(fokus, haende[1].haelt)
	elif vr: szene.fass_hinweis(null, null)


# ------------------------------------------------------------ Selbstlauf für Tests
func _automat(delta: float) -> void:
	var h := haende[1]; h.maus = false; haende[0].zeiger = _ruhe(0); _wartet += delta
	if h.haelt:
		_at += delta; var ziel := h.haelt.probe(_at); h.zeiger.origin = h.zeiger.origin.move_toward(ziel, delta * 4.0); if h.haelt is Taten.Ding: h.zeiger.basis = h.zeiger.basis.orthonormalized().slerp(Basis(kopf.global_basis.orthonormalized()), 0.2)
		var fert := h.haelt.getan and not h.haelt is Taten.Ding
		if h.haelt is Taten.Ding:
			var wi: Taten.Wisch = (h.haelt as Taten.Ding).wischt(); if wi == null and h.haelt.has_meta("wischte"): fert = true; h.haelt.remove_meta("wischte")
			elif wi: h.haelt.set_meta("wischte", 1)
			for p: Taten.Platz in get_tree().get_nodes_in_group("platz"): if p.nimmt(h.haelt) and p.global_position.distance_to(h.haelt.global_position) < 0.10: fert = true
		var lang := _at > (90.0 if h.haelt.dauer else 14.0)
		if lang: _tote[h.haelt] = Time.get_ticks_msec(); print("AUTO kommt nicht voran: ", h.haelt.name, " ", h.haelt.wert)
		if h.haelt.dauer and h.haelt.wahl: # nur nebenbei gehalten: loslassen, wenn anderes ansteht
			for t: Tat in get_tree().get_nodes_in_group("tat"): fert = fert or (t.aktiv and not t.getan and not t.wahl and not t is Taten.Platz)
		if fert or lang: h.lass(); _atz = null
	else:
		if not is_instance_valid(_atz) or not _atz.aktiv or _atz.getan: _atz = null
		if _atz == null and not starr:
			for wahl: bool in [false, true]:
				for t: Tat in get_tree().get_nodes_in_group("tat"):
					if _atz or not t.aktiv or t.getan or t.wahl != wahl or t is Taten.Platz or not t.is_visible_in_tree() or Time.get_ticks_msec() - int(_tote.get(t, -99999)) < 6000: continue
					if t is Taten.Wisch and (t as Taten.Wisch).mit: continue
					if t is Taten.Ding and not (t as Taten.Ding).nur_nehmen and (t as Taten.Ding).wischt() == null and not get_tree().get_nodes_in_group("platz").any(func(p: Taten.Platz) -> bool: return p.nimmt(t)): continue
					if wahl and _wartet < 4.0: continue
					_atz = t; _at = 0.0
		if _atz:
			_wartet = 0.0; _at += delta; var g := _atz.griff(h); if not raum.is_empty() and Vector2(g.origin.x - kopf.global_position.x, g.origin.z - kopf.global_position.z).length() > 0.75: var w := (g.origin - kopf.global_position).normalized(); _gehen(Vector2(0, -1), Basis.looking_at(Vector3(w.x, 0, w.z).normalized()), delta)
			if _atz is Taten.Klopf: h.zeiger = Transform3D(g.basis, _atz.global_position + Vector3(0, 0.05 + 0.20 * absf(sin(_at * 5.0)), 0.0))
			elif _atz is Taten.Knopf: h.zeiger.origin += (_atz.global_position + _atz.global_basis.y.normalized() * 0.07 * maxf(0.0, sin(_at * 6.0)) - h.spitze()).limit_length(delta * 2.0)
			else:
				h.zeiger.origin = h.zeiger.origin.move_toward(g.origin, delta * 3.0); h.zeiger.basis = h.zeiger.basis.orthonormalized().slerp(g.basis.orthonormalized(), 0.3); if h.zeiger.origin.distance_to(g.origin) < minf(minf(0.04, _atz.weite), (_atz as Taten.Dreh).arm * 0.3 if _atz is Taten.Dreh else 1.0): h.nimm(_atz); _at = 0.0
		else: h.zeiger = h.zeiger.interpolate_with(_ruhe(1), 0.1)
	var an: Vector3 = _atz.griff(null).origin if _atz else h.haelt.global_position if h.haelt else szene.schau(); var tief := kopf.global_transform.looking_at(an, Vector3.UP) if an.distance_to(kopf.global_position) > 0.1 else kopf.global_transform; kopf.global_basis = kopf.global_basis.orthonormalized().slerp(tief.basis.orthonormalized(), 1.0 - exp(-delta * 3.0)); blick = Vector2(kopf.rotation.y, kopf.rotation.x)
