class_name Taten extends RefCounted
## Die Handgriffe: Dreh (Schraube, Kurbel, Rad), Zug (Hebel, Pumpe, Plane), Ding (nehmen, tragen, ablegen), Platz, Wisch, Klopf, Knopf.


## Drehen um die eigene y-Achse. teil dreht sich mit. grad: wie weit bis fertig, plus = gegen den Uhrzeigersinn von oben gesehen, 0 = ohne Ende
class Dreh extends Tat:
	var grad := 360.0
	var arm := 0.18 ## Abstand der Hand von der Achse
	var ratsche := false ## zählt nur in eine Richtung, zurück geht leer
	var teil: Node3D ## dreht sich sichtbar mit
	var werkzeug: Node3D ## folgt der Hand auch auf dem Leerweg, Stiel zeigt nach +x
	var quer := false ## Faust um den Stiel statt Finger zur Achse
	var hub := 0.0 ## so weit wandert das Teil auf der Achse heraus, bis es fertig ist (Schraube)
	var winkel := 0.0 ## insgesamt, Grad
	var griffwinkel := 0.0 ## Lage des Griffs um die Achse, Grad
	var klick := 30.0 ## Ton und Ruck alle so viel Grad
	var klang := "ratsche"
	var gerade := false ## am Bildschirm zählt jede Mausbewegung: kleine Deckel, die man von der Seite sieht
	var ende := true ## bei fertig loslassen
	var _letzt := 0.0
	var _klick := 0.0
	var _null: Transform3D
	var _da := false

	func _ready() -> void: if teil: _null = teil.transform; _da = true
	func griff(_h: Hand) -> Transform3D:
		var a := deg_to_rad(griffwinkel); var o := Vector3(cos(a), 0, -sin(a)) * arm
		if quer: var x := o.normalized() * (-1.0 if _h and _h.seite == 0 else 1.0); return global_transform.orthonormalized() * Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), o)
		return global_transform.orthonormalized() * Transform3D(Basis.looking_at(-o.normalized() if arm > 0.02 else Vector3.FORWARD, Vector3.UP), o)
	## Von vorn, ohne loszulassen: neues Ziel, Griff bleibt, wo er ist
	func fang_an(ziel: float, bei: float) -> void: neu(); grad = ziel; griffwinkel = bei; winkel = 0.0; if teil: _null = teil.transform; _da = true
	func _process(_d: float) -> void: if werkzeug: werkzeug.basis = Basis(Vector3.UP, deg_to_rad(griffwinkel))
	func _winkel(p: Vector3) -> float: var l := global_transform.orthonormalized().affine_inverse() * p; return rad_to_deg(atan2(-l.z, l.x))
	func nimm(h: Hand) -> void: _letzt = _winkel(h.ort()); if h.maus: _letzt = griffwinkel
	func halte(h: Hand, _delta: float) -> void:
		var d := 0.0
		if h.maus and gerade: d = rad_to_deg(h.weg.length() * 0.5 / maxf(arm, 0.05)) * (signf(grad) if grad != 0.0 else 1.0)
		elif h.maus: # Mausweg entlang der Tangente am Griff
			var a := deg_to_rad(griffwinkel); var t := global_transform.basis.orthonormalized() * Vector3(-sin(a), 0, -cos(a)); d = rad_to_deg(h.weg.dot(t) / maxf(arm, 0.05)); if absf(d) < 0.001 and h.weg.length() > 0.002: d = rad_to_deg(h.weg.length() * 0.3 / maxf(arm, 0.05)) * signf(d)
		else: var w := _winkel(h.ort()); d = rad_to_deg(angle_difference(deg_to_rad(_letzt), deg_to_rad(w))); _letzt = w
		d = clampf(d, -40.0, 40.0); griffwinkel += d; var zaehlt := d if not ratsche or signf(d) == signf(grad) or grad == 0.0 else 0.0
		dreh(zaehlt, h)
	func dreh(d: float, h: Hand = null) -> void:
		if getan and ende: return
		var vor := winkel; winkel += d; if grad > 0.0: winkel = clampf(winkel, 0.0, grad)
		elif grad < 0.0: winkel = clampf(winkel, grad, 0.0)
		d = winkel - vor; _klick += absf(d); if absf(d) > 0.02: Szene.fleiss = maxf(Szene.fleiss, 0.9)
		if _klick > klick: _klick = 0.0; if klang: Tat.ton(self, klang, -8.0); if h: h.ruck(0.25, 0.03)
		if _da: teil.transform = _null * Transform3D(Basis(Vector3.UP, deg_to_rad(winkel)), Vector3(0, hub * absf(winkel) / maxf(absf(grad), 1.0), 0))
		if grad != 0.0: weiter(absf(winkel / grad)); if getan and ende and h: h.ruck(0.7, 0.10); h.lass()
	func probe(t: float) -> Vector3:
		var s := signf(grad) if grad != 0.0 else 1.0; var a := deg_to_rad(griffwinkel) + s * 0.24; if ratsche and fmod(t, 1.0) > 0.7: a = deg_to_rad(griffwinkel) - s * 0.3
		return global_transform.orthonormalized() * (Vector3(cos(a), 0, -sin(a)) * maxf(arm, 0.05))


## Schieben oder ziehen entlang einer Richtung im eigenen Raum. teil fährt mit. huebe > 1: so oft hin und zurück (Pumpe, Säge)
class Zug extends Tat:
	signal hub(n: int)
	var richtung := Vector3(0, 0, 1)
	var weg := 0.3
	var teil: Node3D
	var huebe := 1
	var zurueck := 0.0 ## Feder, m je Sekunde, wenn losgelassen
	var schwer := 1.0 ## kleiner = die Hand zieht dem Teil voraus
	var lage := 0.0 ## 0 bis 1
	var griffpunkt := Transform3D.IDENTITY
	var klang := ""
	var _start := Vector3.ZERO
	var _von := 0.0
	var _hin := false
	var _n := 0
	var _null: Transform3D

	func _ready() -> void: if teil: _null = teil.transform
	func griff(_h: Hand) -> Transform3D: return global_transform.orthonormalized() * Transform3D(griffpunkt.basis, griffpunkt.origin + richtung.normalized() * weg * lage)
	func nimm(h: Hand) -> void: _start = h.ort(); _von = lage; if klang: Tat.ton(self, klang, -6.0)
	func halte(h: Hand, delta: float) -> void:
		var r := global_transform.basis.orthonormalized() * richtung.normalized(); var ziel := 0.0
		if h.maus: # auch wer die Maus nach unten zieht statt zu sich, kommt voran, außer das Bild zeigt schon die andere Richtung
			var cam := h.spieler.kopf.global_basis; var k := h.weg.dot(r) / maxf(1.0 - pow(r.dot(cam.z), 2.0), 0.3); if absf(r.dot(cam.z)) > 0.6 and r.dot(cam.y) * signf(r.dot(cam.z)) < 0.3: k += h.weg.dot(-cam.y) * signf(r.dot(cam.z))
			ziel = lage + k / weg * 1.3
		else: ziel = _von + (h.ort() - _start).dot(r) / weg
		var neu_ := clampf(ziel, 0.0, 1.0); neu_ = move_toward(lage, neu_, delta * 6.0 * schwer / maxf(weg, 0.1)); stell(neu_, h)
	func stell(l: float, h: Hand = null) -> void:
		if absf(l - lage) > 0.0005: Szene.fleiss = maxf(Szene.fleiss, 0.9); if h: h.ruck(0.10, 0.03)
		lage = l; if teil: teil.transform = _null * Transform3D(Basis.IDENTITY, richtung.normalized() * weg * lage)
		if huebe <= 1: weiter(maxf(wert, lage) if zurueck > 0.0 else lage)
		else:
			if lage > 0.88 and not _hin:
				_hin = true; _n += 1; hub.emit(_n); if h: h.ruck(0.5, 0.06)
			elif lage < 0.15: _hin = false
			weiter((_n + 0.0) / huebe)
	func neu() -> void: super(); _n = 0; _hin = false
	func _process(delta: float) -> void: if hand == null and zurueck > 0.0 and lage > 0.0: stell(maxf(0.0, lage - delta * zurueck / weg))
	func probe(t: float) -> Vector3:
		var k := t * 0.8 if huebe <= 1 else 0.5 - 0.5 * cos(t * 4.0); return _start + global_transform.basis.orthonormalized() * richtung.normalized() * weg * k * 1.15


## Ein Gegenstand zum Nehmen und Tragen. Nichts geht verloren: Losgelassen ohne Platz liegt er wieder dort, wo er war.
class Ding extends Tat:
	signal gelegt(platz: Platz)
	var in_hand := Transform3D.IDENTITY ## Lage des Dings in der Hand (-z = Finger, -y = Handfläche, Ursprung = Mitte der Faust)
	var platz: Platz ## liegt gerade hier
	var heim := Transform3D.IDENTITY
	var griffe: Array[Transform3D] = [Transform3D.IDENTITY] ## mögliche Greifstellen im eigenen Raum
	var frei := false ## darf ohne Platz losgelassen werden und fällt auf boden
	var boden := 0.0
	var nur_nehmen := false ## getan, sobald man es in der Hand hat
	var vor := Vector3(0.16, -0.20, -0.52) ## Bildschirm: hier schwebt die Hand vor dem Auge
	var fallend := 0.0
	var _greif := 0.0
	var _von := Transform3D.IDENTITY

	func _init() -> void: fest = false
	func _ready() -> void: heim = global_transform; if punkt == null: pass
	func griff(h: Hand) -> Transform3D:
		var best := global_transform.orthonormalized() * griffe[0]
		if h: for g in griffe: var w := global_transform.orthonormalized() * g; if w.origin.distance_to(h.ort()) < best.origin.distance_to(h.ort()): best = w
		return best
	func sitz(h: Hand) -> Transform3D: return h.zeiger
	func nimm(h: Hand) -> void:
		if griffe.size() > 1: in_hand = (global_transform.orthonormalized().affine_inverse() * griff(h)).affine_inverse()
		_greif = 0.0; _von = global_transform; fallend = 0.0; if platz: platz.ding = null; platz = null
		if nur_nehmen: weiter(1.0)
	func halte(h: Hand, delta: float) -> void: _greif = minf(1.0, _greif + delta * 5.0); global_transform = _von.interpolate_with(h.zeiger * in_hand, smoothstep(0.0, 1.0, _greif)); if h.tempo.length() > 0.3: Szene.fleiss = maxf(Szene.fleiss, 0.5)
	func lass(_h: Hand) -> void:
		var best: Platz = null; var nah := 9.0
		for p: Platz in get_tree().get_nodes_in_group("platz"):
			var d := p.global_position.distance_to(global_position); if p.nimmt(self) and d < p.weite and d < nah: best = p; nah = d
		if best: leg(best)
		elif frei: fallend = 0.01
		else: var t := create_tween(); t.tween_property(self, "global_transform", heim, 0.45).set_trans(Tween.TRANS_SINE)
	func leg(p: Platz) -> void:
		platz = p; p.ding = self; heim = p.global_transform; var t := create_tween(); t.tween_property(self, "global_transform", p.global_transform, 0.16); if p.klang: Tat.ton(p, p.klang, -4.0)
		weiter(1.0); gelegt.emit(p); p.weiter(1.0); p.belegt.emit(self)
	func _process(delta: float) -> void:
		if hand == null and fallend > 0.0: fallend += delta * 9.8; global_position.y -= fallend * delta; if global_position.y <= boden: global_position.y = boden; fallend = 0.0; heim = global_transform; Tat.ton(self, "ablegen", -6.0)
	## Fläche, die gerade mit diesem Ding zu wischen ist
	func wischt() -> Wisch:
		for w: Tat in get_tree().get_nodes_in_group("tat"): if w is Wisch and w.aktiv and not w.getan and (w as Wisch).mit == name: return w
		return null
	## Test: trägt das Ding zum ersten freien Platz
	func probe(t: float) -> Vector3:
		var w := wischt(); if w: return w.probe(maxf(0.0, t - 0.6)) - (global_position - hand.zeiger.origin if hand else Vector3.ZERO)
		for p: Platz in get_tree().get_nodes_in_group("platz"): if p.nimmt(self): return _von.origin.lerp(p.global_position - (global_position - hand.zeiger.origin if hand else Vector3.ZERO), clampf(t * 0.9, 0.0, 1.0))
		return _von.origin


## Hier darf ein Ding hin. nur: Namen der Dinge, leer = alle
class Platz extends Tat:
	signal belegt(ding: Ding)
	var nur: Array[String] = []
	var ding: Ding
	var klang := "ablegen"
	func _init() -> void: weite = 0.22; add_to_group("platz")
	func nimmt(d: Ding) -> bool: return aktiv and ding == null and (nur.is_empty() or d.name in nur)


## Wischen: Die Hand (oder der Lappen darin) fährt über eine Fläche. flaeche in Metern, liegt in x und y des eigenen Raums, Vorderseite +z
class Wisch extends Tat:
	var flaeche := Vector2(0.6, 0.4)
	var breite := 0.09
	var mit := "" ## Name des Dings, das man dafür in der Hand braucht
	var bild: Image ## 1 = schmutzig, 0 = sauber, für einen Shader über maske()
	var genug := 0.82
	var klang := "wischen"
	var _tex: ImageTexture
	var _sauber := 0
	var _ziel := 1
	var _letzt := Vector2(9, 9)
	var _leise := 0.0
	const N := 48

	func _init() -> void: bild = Image.create(N, N, true, Image.FORMAT_L8); bild.fill(Color.WHITE); bild.generate_mipmaps(); _tex = ImageTexture.create_from_image(bild); _ziel = N * N
	func maske() -> Texture2D: return _tex
	func griff(h: Hand) -> Transform3D:
		var p := Vector3.ZERO if h == null else global_transform.orthonormalized().affine_inverse() * h.ort(); p = Vector3(clampf(p.x, -flaeche.x * 0.5, flaeche.x * 0.5), clampf(p.y, -flaeche.y * 0.5, flaeche.y * 0.5), 0.02); return global_transform.orthonormalized() * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p)
	func nimm(_h: Hand) -> void: _letzt = Vector2(9, 9)
	func halte(h: Hand, delta: float) -> void:
		var l := global_transform.orthonormalized().affine_inverse() * h.ort(); if h.maus: l = global_transform.orthonormalized().affine_inverse() * h.zeiger.origin
		if absf(l.z) > 0.16: return
		wische(Vector2(l.x, l.y), h, delta)
	func wische(p: Vector2, h: Hand, delta: float) -> void:
		_leise -= delta; if _letzt.x > 8.0: _letzt = p
		var weg := p.distance_to(_letzt); if weg < 0.004: return
		Szene.fleiss = maxf(Szene.fleiss, 0.9); if h: h.ruck(clampf(weg * 6.0, 0.05, 0.3), 0.03)
		if _leise <= 0.0 and klang: _leise = 0.45; Tat.ton(self, klang, -10.0)
		var r := breite * 0.5; var n := maxi(1, ceili(weg / (r * 0.5)))
		for i in range(1, n + 1):
			var q := _letzt.lerp(p, float(i) / n); var a := (q / flaeche + Vector2(0.5, 0.5)) * N; var rr := Vector2(r, r) / flaeche * N
			for y in range(maxi(0, floori(a.y - rr.y)), mini(N, ceili(a.y + rr.y) + 1)):
				for x in range(maxi(0, floori(a.x - rr.x)), mini(N, ceili(a.x + rr.x) + 1)):
					var k := Vector2((x - a.x) / rr.x, (y - a.y) / rr.y).length(); if k > 1.0: continue
					var alt := bild.get_pixel(x, N - 1 - y).r; var neu_ := maxf(0.0, alt - (1.0 - k * k) * 0.9); if alt > 0.3 and neu_ <= 0.3: _sauber += 1
					bild.set_pixel(x, N - 1 - y, Color(neu_, neu_, neu_))
		_letzt = p; _tex.update(bild) if not bild.has_mipmaps() else _neu(); weiter(float(_sauber) / _ziel / genug)
	func _neu() -> void: bild.generate_mipmaps(); _tex.update(bild)
	func probe(t: float) -> Vector3: var y := fmod(t * 0.28, 1.0); return global_transform.orthonormalized() * Vector3(sin(t * 7.0) * flaeche.x * 0.5, (0.5 - y) * flaeche.y, 0.0)


## Klopfen: in der Brille mit Schwung antippen, am Bildschirm klicken
class Klopf extends Tat:
	signal geklopft(n: int)
	var zahl := 2
	var klang := "klopfer"
	var n := 0
	var _drin := [false, false]
	var _pause := 0.0
	func _init() -> void: fest = false; griff_form = 0.9; weite = 0.13
	func _process(delta: float) -> void:
		_pause -= delta; if not aktiv: return
		for h: Hand in Hand.alle:
			if h.maus: continue
			var i := h.seite; var d := h.ort().distance_to(global_position)
			if d < weite and not _drin[i]:
				_drin[i] = true; if h.tempo.length() > 0.22: klopf(h)
			elif d > weite * 1.25: _drin[i] = false
	func nimm(h: Hand) -> void: if h.maus: klopf(h); h.stups(global_position)
	func halte(h: Hand, _d: float) -> void: h.lass()
	func klopf(h: Hand = null) -> void:
		if _pause > 0.0 or not aktiv: return
		_pause = 0.13; n += 1; Szene.fleiss = 1.0; if klang: Tat.ton(self, klang, 0.0); if h: h.ruck(0.9, 0.05)
		geklopft.emit(n); if zahl > 0: weiter(float(n) / zahl)
	func neu() -> void: super(); n = 0


## Drücken: berühren in der Brille, klicken am Bildschirm
class Knopf extends Tat:
	signal gedrueckt
	var teil: Node3D
	var tief := 0.006
	var zahl := 1 ## so oft
	var n := 0
	var klang := "knopf"
	var _war := false
	func _init() -> void: fest = false; weite = 0.05; griff_form = 0.6
	func _process(_d: float) -> void:
		if not aktiv: return
		var an := false; for h: Hand in Hand.alle: if not h.maus and h.spitze().distance_to(global_position) < 0.028: an = true
		if an and not _war: druck()
		_war = an
	func nimm(h: Hand) -> void: if h.maus: h.stups(global_position); druck()
	func halte(h: Hand, _d: float) -> void: h.lass()
	func druck() -> void:
		if klang: Tat.ton(self, klang, -4.0)
		n += 1; Szene.fleiss = 1.0; if teil: var a := teil.position; var t := teil.create_tween(); t.tween_property(teil, "position", a - teil.basis.y.normalized() * tief, 0.05); t.tween_property(teil, "position", a, 0.10)
		gedrueckt.emit(); weiter(float(n) / zahl)
	func neu() -> void: super(); n = 0
