class_name Hand extends Node3D
## Eine Hand des Spielers: sichtbar mit Fingern und Ärmel. In der Brille am Controller, am Bildschirm von der Maus geführt.

const GRIFF := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3.ZERO)
static var alle: Array[Hand] = []
var spieler: Spieler
var seite := 1 ## 0 links, 1 rechts
var maus := false ## vom Bildschirm geführt
var ctl: XRController3D
var zeiger := Transform3D.IDENTITY ## Mitte der Faust im Weltraum, -z = Finger, -y = Handfläche
var weg := Vector3.ZERO ## Mausbewegung dieses Bildes im Weltraum
var tempo := Vector3.ZERO
var haelt: Tat
var zu := 0.0
var geist := false ## Hände gehen durch alles hindurch (Ende 2)
var zittern := 0.0
var _sk: Skeleton3D
var _bones := {}
var _rest := {}
var _alt := Vector3.ZERO
var _sicht := Transform3D.IDENTITY
var _netze: Array[MeshInstance3D] = []
var _stups := 0.0
var _stups_an := Vector3.ZERO
var _t := 0.0
var _seit := 0.0 ## Sekunden seit dem Zugreifen


func _init(s: Spieler, side: int) -> void:
	spieler = s; seite = side; name = "Hand" + ("R" if side else "L"); top_level = true; alle.append(self); var g: Node3D = load(Mensch.DIR + "spieler.glb").instantiate(); add_child(g); _sk = g.find_children("*", "Skeleton3D", true, false)[0]; var k := "R" if side else "L"
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		if not m.name.ends_with("_" + k): m.queue_free(); continue
		m.layers = 2; m.extra_cull_margin = 2.0; _netze.append(m); for i in m.mesh.get_surface_count(): m.set_surface_override_material(i, _nah(Mensch.look("spieler", m.mesh.surface_get_material(i).resource_name)))
	for i in _sk.get_bone_count(): var n := _sk.get_bone_name(i).replace("_", "."); _bones[n] = i; _rest[n] = _sk.get_bone_global_rest(i)
	var o := func(n: String) -> Vector3: return (_rest[n + "." + k] as Transform3D).origin
	var w: Vector3 = o.call("wrist"); var palm: Vector3 = (o.call("finger2-1") - w).cross(o.call("finger5-1") - w).normalized() * (1.0 if side else -1.0); var fing: Vector3 = (o.call("finger3-1") - w).normalized(); _rest["palm"] = palm; _rest["fing"] = fing
	for f in range(1, 6):
		for j in [1, 2]:
			var n := "finger%d-%d.%s" % [f, j, k]; var dir: Vector3 = (o.call("finger%d-2" % f) - o.call("finger%d-1" % f)).normalized(); var axis := dir.cross(palm).normalized() if f > 1 else dir.cross((palm - fing * 0.3 + (o.call("finger5-1") - o.call("finger2-1")).normalized() * 0.8).normalized()).normalized(); _rest["curl." + n] = ((_rest[n] as Transform3D).basis.inverse() * axis).normalized()
	_rest["nabe"] = Transform3D(Mensch._hand_frame(fing, palm), w + fing * 0.085 + palm * 0.030) # Mitte der Faust im Modell


func _exit_tree() -> void: alle.erase(self)
func ort() -> Vector3: return zeiger.origin
func spitze() -> Vector3: return zeiger * Vector3(-0.025 if seite else 0.025, 0.015, -0.105)
func ruck(k: float, sec: float) -> void: if ctl: ctl.trigger_haptic_pulse("haptic", 0.0, clampf(k * float(Vr.BUZZ[Prefs.get_("vibration")]), 0.0, 1.0), sec, 0.0)
## Handschuhe an oder aus
func handschuh(an: bool) -> void:
	for m in _netze: if m.name.begins_with("haut"): var g: StandardMaterial3D = Mensch.look("spieler", "haut").duplicate(); g.albedo_texture = null; g.albedo_color = Color(0.40, 0.40, 0.42); g.roughness = 0.9; g.subsurf_scatter_enabled = false; g.normal_scale = 1.6; m.set_surface_override_material(0, _nah(g if an else Mensch.look("spieler", "haut")))
## Farbe des Ärmels: zivil statt Rennanzug
func aermel(c: Color) -> void: for m in _netze: if m.name.begins_with("huelle"): var g: StandardMaterial3D = Mensch.look("spieler", "huelle").duplicate(); g.albedo_texture = null; g.albedo_color = c; m.set_surface_override_material(0, _nah(g))
## Was direkt vor dem Auge liegt, löst sich auf
func _nah(m: StandardMaterial3D) -> StandardMaterial3D: var k: StandardMaterial3D = m.duplicate(); k.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER; k.distance_fade_min_distance = 0.20; k.distance_fade_max_distance = 0.34; return k
func durchsichtig(a: float) -> void:
	for m in _netze: for i in m.mesh.get_surface_count(): var s: StandardMaterial3D = m.get_surface_override_material(i).duplicate(); s.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS if a < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED; s.albedo_color.a = a; m.set_surface_override_material(i, s)


func nimm(t: Tat) -> void:
	if t.hand: t.hand.lass()
	haelt = t; t.hand = self; _seit = 0.0; ruck(0.35, 0.05); t.gegriffen.emit(); t.nimm(self)


func lass() -> void: if haelt: var t := haelt; haelt = null; t.hand = null; t.lass(self); t.losgelassen.emit()


## Bildschirm: Hand schnellt zu einem Punkt und zurück
func stups(p: Vector3) -> void: _stups = 1.0; _stups_an = p


## Wird vom Spieler je Bild aufgerufen, nachdem zeiger gesetzt ist
func zeig(delta: float) -> void:
	_t += delta; _seit += delta; tempo = tempo.lerp((zeiger.origin - _alt) / maxf(delta, 0.001), 0.5); _alt = zeiger.origin; if haelt: haelt.halte(self, delta)
	var ziel := haelt.sitz(self) if haelt else zeiger; if _stups > 0.0: _stups -= delta * 4.5; ziel = ziel.interpolate_with(Transform3D(ziel.basis, _stups_an + (spieler.kopf.global_position - _stups_an).normalized() * 0.04), sin(clampf(_stups, 0.0, 1.0) * PI))
	var k := 1.0 - exp(-delta * (26.0 if not maus else 16.0)) if haelt or maus else 1.0; _sicht = _sicht.interpolate_with(ziel.orthonormalized(), k) if _sicht.origin.distance_to(ziel.origin) < 2.0 else ziel.orthonormalized()
	var s := _sicht; if zittern > 0.0: s.origin += Vector3(sin(_t * 47.0), sin(_t * 53.0 + 1.0), sin(_t * 41.0)) * 0.004 * zittern
	global_transform = s * (_rest["nabe"] as Transform3D).affine_inverse(); var want := haelt.griff_form if haelt else 0.24 if maus else maxf(0.16, 0.8 * maxf(spieler.druck(seite, "grip"), 0.0)); zu = lerpf(zu, want, 1.0 - exp(-delta * 14.0)); Mensch.curl_fingers(_sk, _bones, _rest, "R" if seite else "L", zu)
	_arm()


## Arm von der Schulter bis zum Handgelenk: Ellbogen aus den beiden Längen, nach unten außen
func _arm() -> void:
	var k := "R" if seite else "L"; var kopf := spieler.kopf.global_transform; var fl := Basis(Vector3.UP, kopf.basis.get_euler().y); var inv := global_transform.affine_inverse(); var v := 1.0 if seite else -1.0
	var ro: Transform3D = _rest["upperarm01." + k]; var ru: Transform3D = _rest["lowerarm01." + k]; var w: Vector3 = (_rest["wrist." + k] as Transform3D).origin; var s := inv * (kopf.origin + fl * Vector3(0.20 * v, -0.25, 0.14)); var a := ro.origin.distance_to(ru.origin); var b := ru.origin.distance_to(w)
	var d := s.distance_to(w); var zu_s := (s - w) / maxf(d, 0.001); var lang := clampf(d / (a + b - 0.006), 1.0, 1.6); a *= lang; b *= lang; d = clampf(d, absf(a - b) + 0.02, a + b - 0.004) # lieber etwas länger als eine Schulter im Bild
	s = w + zu_s * d; var pol := inv.basis * (fl * Vector3(0.55 * v, -1.0, 0.25)); pol = (pol - zu_s * pol.dot(zu_s)).normalized(); var x := (b * b - a * a + d * d) / (2.0 * d); var e := w + zu_s * x + pol * sqrt(maxf(0.0, b * b - x * x))
	_sk.set_bone_global_pose(_bones["upperarm01." + k], Transform3D(_bogen(ru.origin - ro.origin, e - s) * _schlank(ru.origin - ro.origin, 0.74, lang) * ro.basis, s)); _sk.set_bone_global_pose(_bones["lowerarm01." + k], Transform3D(_bogen(w - ru.origin, w - e) * _schlank(w - ru.origin, 0.84, lang) * ru.basis, e)); _sk.set_bone_global_pose(_bones["wrist." + k], _rest["wrist." + k])


## Quer dünner, längs gestreckt: Aus der Nähe wirkt ein echter Ärmel sonst aufgeblasen
static func _schlank(u: Vector3, quer: float, lang: float) -> Basis: u = u.normalized(); var k := lang - quer; return Basis(Vector3(quer, 0, 0) + u * u.x * k, Vector3(0, quer, 0) + u * u.y * k, Vector3(0, 0, quer) + u * u.z * k)
static func _bogen(von: Vector3, nach: Vector3) -> Basis: return Basis(Quaternion(von.normalized(), nach.normalized()))
