class_name Wagen extends RefCounted
## Fahrzeugklasse der ganzen Szene: Formel 1, GT3 oder Formel 2. Zahlen: data/wagen/<id>.json, alles Fehlende kommt aus f1.json.
## Vor dem Laden der Rennszene wählen: Wagen.waehle("gt3", {"stufe": 0}). Zum Prüfen: --wagen=gt3 --stufe=0 --teile=motor,bremsen

static var id := "f1"
static var D := {} ## alle Angaben der Klasse
static var teile := {} ## Teil -> eingebaut? Leer bei Klassen ohne Umbau
static var team := {} ## "farbe", "akzent", "linie", "nummer" des eigenen Teams, leer = wie in der Klasse
# Fahrwerte, die in jedem Rechenschritt gebraucht werden
static var halt := 17.0 ## Seitenhalt in m/s², dazu abtrieb mal Tempo², höchstens most
static var abtrieb := 0.0046
static var most := 47.0
static var bremse := 18.0
static var bremse_v := 0.004
static var wendig := 8.5 ## kleinster Wendekreis in Metern
static var plan := [13.0, 0.0036, 90.0, 14.0, 0.003] ## Tempoplan: Halt, Abtrieb, Höchsttempo, Bremse, Bremse mal Tempo²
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
	teile = {}; team = opt.get("team", {}); var list: Array = D.get("umbau", []); var n: int = opt.get("stufe", list.size())
	for i in list.size(): teile[list[i].id] = (list[i].id in opt.teile) if opt.has("teile") else i < n
	var f: Dictionary = D.fahren; halt = f.halt; abtrieb = f.abtrieb; most = f.hoechstens; bremse = f.bremse; bremse_v = f.bremse_tempo; wendig = f.wendekreis; plan = f.plan
	Drivetrain.use(D.antrieb if D.antrieb is Dictionary else Prefs.data(D.antrieb))


static func v3(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
static func auge() -> Vector3: return v3(D.auge)
static func ist(which: String) -> bool: return id == which
