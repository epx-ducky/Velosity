class_name Wagen extends RefCounted
## Fahrzeugklasse der ganzen Szene: Formel 1, GT3 oder Formel 2. Zahlen: data/wagen/<id>.json, alles Fehlende kommt aus f1.json.
## Vor dem Laden der Rennszene wählen: Wagen.waehle("gt3", {"stufe": 0}). Zum Prüfen: --wagen=gt3 --stufe=0 --teile=motor,bremsen

const HEIL := {"kraft": 1.0, "halt": 1.0, "abtrieb": 1.0, "luft": 1.0, "bremse": 1.0, "antritt": 1.0, "schalten": 1.0, "krank": 0.0, "rauch": 0.0, "hitze": 0.0, "zug": 0.0, "hitzig": 0.0, "weich": 0.0}
static var id := "f1"
static var D := {} ## alle Angaben der Klasse
static var teile := {} ## Teil -> eingebaut? Leer bei Klassen ohne Umbau
static var zustand: Dictionary = HEIL ## Folgen der fehlenden Teile am eigenen Auto, Bedeutung siehe gt3.json
static var team := {} ## "farbe", "akzent", "linie", "nummer" des eigenen Teams, leer = wie in der Klasse
# Fahrwerte, die in jedem Rechenschritt gebraucht werden
static var halt := 17.0 ## Seitenhalt in m/s², dazu abtrieb mal Tempo², höchstens most
static var abtrieb := 0.0046
static var most := 47.0
static var bremse := 18.0
static var bremse_v := 0.004
static var wendig := 8.5 ## kleinster Wendekreis in Metern
static var plan := [13.0, 0.0036, 90.0, 14.0, 0.003] ## Tempoplan: Halt, Abtrieb, Höchsttempo, Bremse, Bremse mal Tempo²
static var schnell := 1.0 ## Höchsttempo gegenüber der Formel 1, für Tempogrenzen im Verhalten der Gegner
static var waerme := 1.0 ## so stark heizt diese Klasse ihre Reifen
static var stoss := {} ## Zusammenstöße: physics.json, je Klasse mit eigenen Zahlen unter "stoss"
static var _ready := _start()


static func _start() -> bool:
	var which := "f1"; var opt := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wagen="): which = a.get_slice("=", 1)
		if a.begins_with("--stufe="): opt.stufe = int(a.get_slice("=", 1))
		if a.begins_with("--teile="): opt.teile = Array(a.get_slice("=", 1).split(",", false))
	waehle(which, opt); return true


## opt: "stufe" = so viele Umbauten in der Reihenfolge der Datei, oder "teile" = Liste ihrer Namen, dazu "team"
static func waehle(which: String, opt := {}) -> void:
	id = which; D = Prefs.data("wagen/f1").duplicate(true)
	if which != "f1": D.merge(Prefs.data("wagen/" + which), true)
	stoss = Prefs.data("physics").duplicate(); stoss.merge(D.get("stoss", {}), true)
	teile = {}; team = opt.get("team", {}); zustand = HEIL.duplicate(); var list: Array = D.get("umbau", []); var n: int = opt.get("stufe", list.size())
	for i in list.size():
		var p: Dictionary = list[i]; teile[p.id] = (p.id in opt.teile) if opt.has("teile") else i < n
		if not teile[p.id]: for k: String in p.fehlt: zustand[k] = zustand[k] * p.fehlt[k] if HEIL[k] == 1.0 else zustand[k] + p.fehlt[k]
	var f: Dictionary = D.fahren; halt = f.halt; abtrieb = f.abtrieb; most = f.hoechstens; bremse = f.bremse; bremse_v = f.bremse_tempo; wendig = f.wendekreis; plan = f.plan; schnell = plan[2] / 90.0; waerme = f.get("waerme", 1.0)
	Drivetrain.use(D.antrieb if D.antrieb is Dictionary else Prefs.data(D.antrieb))


static func v3(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
static func auge() -> Vector3: return v3(D.auge)
static func ist(which: String) -> bool: return id == which
static func ausgebaut() -> bool: return teile.values().all(func(on: bool) -> bool: return on)


## Lackierung: alter Lack, solange "lack" nicht eingebaut ist. Gegner tragen ihren eigenen, Teamkameraden unseren
static func lack(gegner := false) -> Dictionary: return D.get("lack_gegner", D.lack) if gegner else D.lack_alt if D.has("lack_alt") and not teile.get("lack", true) else D.lack


## Umbauteile am Netz: was nicht zu sehen ist, wird entfernt. gegner: voll ausgebaut, dunkle Scheiben, ohne Kram im Innenraum
static func ruesten(body: Node3D, gegner := false) -> void:
	var weg: Array = D.get("nur_innen", []).duplicate() if gegner else ["glas_dunkel"]
	for p: Dictionary in D.get("umbau", []): weg.append_array(p.versteckt if gegner or teile[p.id] else p.zeigt)
	for n: String in weg: var x := body.find_child(n); if x: x.get_parent().remove_child(x); x.free()
	if D.has("schattendach") and not gegner and not CarSkin.quest: # unsichtbarer Klotz im Dach: das dünne Blech lässt sonst Sonnensprenkel auf den Käfig durch
		var q := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = v3(D.schattendach[1]); q.mesh = m; q.position = v3(D.schattendach[0]); q.name = "schattendach"; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; q.layers = World.CARS; body.add_child(q)


## Lage einer Startnummer: Fläche und Blickrichtung
static func schild(n: Dictionary) -> Transform3D:
	var b := Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -PI * 0.5 - float(n.get("neigung", 0.0))) if n.seite == "oben" else Basis(Vector3.UP, PI * 0.5 * (1.0 if n.seite == "rechts" else -1.0)); return Transform3D(b, v3(n.ort))
