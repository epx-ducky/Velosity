extends Node
## Spielt eine Szene neben der Strecke ohne Mensch durch: story_scene.tscn --fixed-fps 24 -- --teil=<id> --test=szene --auto [--bilder=<Sekunden>] [--schnell] [--kopf=ja|nein]
## PASS, wenn sie endet und keine Tat stecken blieb. Bilder nach <--ordner>/<id>_<nn>.jpg, sonst /tmp/b
var main: Node
var t := 0.0
var alle := 0.0
var naechstes := 0.6
var n := 0
var von := 0.0
var grenze := 600.0
var ordner := "/tmp/b" ## für die Bilder
var fertig := false
var antwort := "" ## ja oder nein: antwortet auf jede Frage mit dem Kopf
var robot := "" ## maus oder brille: bedient die Szene über die echten Eingaben
var sp: Spieler
var ziel: Tat
var zeit := 0.0
var griff := false
var stelle := Vector3.ZERO
var tracker: XRControllerTracker


func _ready() -> void:
	process_priority = -50; sp = main.scene.sp
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bilder="): alle = float(a.get_slice("=", 1))
		if a.begins_with("--ab="): von = float(a.get_slice("=", 1)); naechstes = von + 0.6
		if a.begins_with("--robot="): robot = a.get_slice("=", 1)
		if a.begins_with("--kopf="): antwort = a.get_slice("=", 1)
		if a == "--schnell": main.talk.fast = true
		if a.begins_with("--ordner="): ordner = a.get_slice("=", 1)
		if a.begins_with("--grenze="): grenze = float(a.get_slice("=", 1))
	if alle > 0.0 and von > 0.0: RenderingServer.render_loop_enabled = false
	if alle > 0.0 and "--duenn" in OS.get_cmdline_user_args(): # Softwaregrafik: nur ein Teil des Waldes, ohne Kantenglättung
		for r: Node in main.scene.find_children("*", "ReflectionProbe", true, false): r.queue_free()
		var u: Environment = get_viewport().get_camera_3d().get_world_3d().environment; if u: u.ssao_enabled = false; u.ssil_enabled = false; u.ssr_enabled = false; u.glow_enabled = false
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED; for m: MultiMeshInstance3D in main.scene.find_children("*", "MultiMeshInstance3D", true, false): m.multimesh.visible_instance_count = mini(30, m.multimesh.instance_count)
	DirAccess.make_dir_recursive_absolute(ordner)
	if not "--test=kette" in OS.get_cmdline_user_args(): for c in main.scene.finished.get_connections(): main.scene.finished.disconnect(c.callable)
	main.scene.finished.connect(func(r: Dictionary) -> void: fertig = true; print("PASS %s nach %.0f s, %d Sätze, Ergebnis %s" % [main.scene.get_script().resource_path.get_file().get_basename(), t, main.talk.said.size(), r]); print("Sätze: ", " ".join(main.talk.said)); if not "--test=kette" in OS.get_cmdline_user_args(): get_tree().quit())


func _process(delta: float) -> void:
	t += delta; if robot and not fertig: _bediene(delta)
	if antwort and main.talk.listening: (main.talk.nodded if antwort == "ja" else main.talk.shook).emit()
	if t > grenze and not fertig: fertig = true; print("FAIL Szene endet nicht, zuletzt: ", main.talk.said.slice(-3), " aktiv: ", get_tree().get_nodes_in_group("tat").filter(func(x: Tat) -> bool: return x.aktiv).map(func(x: Tat) -> String: return "%s %.2f %s" % [x.name, x.wert, x.getan]), " Hand: ", main.scene.sp.haende[1].haelt, " sucht: ", main.scene.sp._atz, " Fokus: ", sp.fokus, " Ziel: ", ziel, " Blick: ", sp.blick, " t ", zeit, " Zeiger ", sp.haende[1].zeiger.origin, stelle, " Griff ", sp.haende[1].ctl.get_float("grip") if sp.haende[1].ctl else -1.0, sp._war); get_tree().quit(1)
	if alle > 0.0 and t >= naechstes: naechstes += alle; _knips()


## Dazwischen wird nicht gezeichnet, das spart auf Softwaregrafik fast die ganze Zeit
func _knips() -> void:
	var i := n; n += 1; RenderingServer.render_loop_enabled = true; for k in (6 if i == 0 else 2): await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [ordner, StoryBook.now.id, i], 0.9); print("%5.1f s Bild %d  %s" % [t, i, main.talk.said.slice(-1)]); RenderingServer.render_loop_enabled = false


# ------------------------------------------------------------ Robot mit echten Eingaben
func _dran() -> Tat:
	var alle_: Array = get_tree().get_nodes_in_group("tat"); for x: Tat in alle_.filter(func(q: Tat) -> bool: return not q.wahl) + alle_.filter(func(q: Tat) -> bool: return q.wahl):
		if not x.aktiv or x.getan or x is Taten.Platz or x is Taten.Wisch and (x as Taten.Wisch).mit != "": continue
		if x is Taten.Ding and not (x as Taten.Ding).nur_nehmen and (x as Taten.Ding).wischt() == null and not get_tree().get_nodes_in_group("platz").any(func(p: Taten.Platz) -> bool: return p.nimmt(x)): continue
		return x
	return null


func _bediene(delta: float) -> void:
	zeit += delta; var h := sp.haende[1]; if main.ui.darkness > 0.3: return
	if h.haelt == null and (ziel == null or not is_instance_valid(ziel) or not ziel.aktiv or ziel.getan): ziel = _dran(); zeit = 0.0; griff = false
	if h.haelt and h.haelt.dauer and h.haelt.wahl: # nebenbei gehalten, jetzt ist anderes dran: loslassen
		var x := _dran()
		if x and x != h.haelt: ziel = x; zeit = 0.0; griff = false; h.lass()
	if robot == "maus": _maus(h, delta)
	else: _brille(h, delta)


## Punkt, zu dem das gehaltene Ding soll
func _wohin(d: Taten.Ding) -> Tat:
	if d.wischt(): return d.wischt()
	for p: Taten.Platz in get_tree().get_nodes_in_group("platz"): if p.nimmt(d): return p
	return null


func _maus(h: Hand, delta: float) -> void:
	var k := sp.kopf; var z: Tat = h.haelt if h.haelt else ziel; if z == null: sp._taste = false; return
	if h.haelt is Taten.Ding:
		if z == ziel: ziel = null; sp._taste = false; zeit = 0.0; return
		z = _wohin(h.haelt)
		if z == null:
			sp._taste = false; if zeit > 1.0: sp._klick = true; zeit = 0.0
			return
		if z is Taten.Wisch and sp._taste: _schau(z.probe(zeit), 30.0 * delta); return
	elif h.haelt: # ziehen, wie es ein Mensch täte
		var v := z.probe(zeit) - (z.griff(h).origin if not z is Taten.Zug else h.ort()); var q := k.global_basis.inverse() * v; var r := (z.global_basis.orthonormalized() * (z as Taten.Zug).richtung.normalized()) if z is Taten.Zug else Vector3.ZERO; if absf(r.dot(k.global_basis.z)) > 0.6 and r.dot(k.global_basis.y) * signf(r.dot(k.global_basis.z)) < 0.3: q.y -= q.z # zu sich ziehen heißt mit der Maus nach unten
		sp._maus += Vector2(q.x, -q.y).limit_length(0.4 * delta) / 0.00165; sp._taste = not z.getan; return
	_schau(z.griff(null).origin, 4.0 * delta); if sp.fokus == z and zeit > 0.4: sp._klick = true; sp._taste = not z is Taten.Platz; zeit = 0.0


func _schau(p: Vector3, wie: float) -> void:
	var d := (p - sp.kopf.global_position).normalized(); var y := atan2(-d.x, -d.z); var n_ := asin(d.y); sp._maus += Vector2(-angle_difference(sp.blick.x, y), sp.blick.y - n_).limit_length(maxf(wie, 0.02)) / Spieler.EMPFINDLICH


## Gibt dem rechten Controller Lage und Grifftaste, als hinge er an einer echten Brille
func _brille(h: Hand, delta: float) -> void:
	if tracker == null: tracker = XRControllerTracker.new(); tracker.name = "right_hand"; tracker.type = XRServer.TRACKER_CONTROLLER; XRServer.add_tracker(tracker); stelle = sp._ruhe(1).origin
	var z: Tat = h.haelt if h.haelt else ziel; var zu := 0.0; var wo := sp._ruhe(1)
	if h.haelt is Taten.Ding:
		var p := _wohin(h.haelt); zu = 1.0; wo.basis = h.zeiger.basis
		if p == null: zu = 0.0
		else:
			var soll := p.global_transform if not p is Taten.Wisch else Transform3D(h.haelt.global_basis, p.probe(zeit)); wo.origin = h.ort() + soll.origin - h.haelt.global_position
			if p is Taten.Platz: wo.basis = (soll * (h.haelt as Taten.Ding).in_hand.affine_inverse()).basis; zu = 0.0 if h.haelt.global_position.distance_to(soll.origin) < 0.05 else 1.0
	elif h.haelt: zu = 0.0 if z.getan and not z == main.scene.get("auf") else 1.0; wo = Transform3D(z.griff(h).basis, z.probe(zeit) if not z.getan else h.ort())
	elif z is Taten.Klopf: wo = Transform3D(z.griff(h).basis, z.global_position + Vector3(0, 0.05 + 0.2 * absf(sin(zeit * 5.0)), 0))
	elif z is Taten.Knopf: wo.origin = h.ort() + z.global_position + z.global_basis.y.normalized() * 0.07 * maxf(0.0, sin(zeit * 6.0)) - h.spitze()
	elif z: wo = z.griff(h); zu = 1.0 if h.ort().distance_to(wo.origin) < 0.03 else 0.0; if zu > 0.0 and not griff: griff = true; zeit = 0.0
	if h.haelt == null and griff and zeit > 0.6: griff = false; zu = 0.0
	if "--laut" in OS.get_cmdline_user_args(): print("DBG %.2f %s %s zu %.0f Hand %s Ort %s soll %s" % [t, z.name if z else "-", griff, zu, h.haelt, h.ort(), wo.origin])
	stelle = stelle.move_toward(wo.origin, delta * 2.2); var lage := Transform3D(wo.basis.orthonormalized(), stelle); var ctl := sp.origin.global_transform.affine_inverse() * lage * Transform3D(Basis.from_euler(Vector3(-0.55, 0, -0.35)), Vector3(0, 0.005, 0.045)).affine_inverse(); tracker.set_pose("default", ctl, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH); tracker.set_input("grip", zu)
