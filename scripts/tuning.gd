class_name Tuning extends RefCounted
## Garage des Spielers: Siege, freigeschaltete und eingebaute Teile, Regler, Lack und die Werte daraus. Zahlen: data/tuning.json, Spielstand: user://garage.cfg

const TOP := 4 ## Stufen je Teil
const KEYS := ["leistung", "masse", "luft", "abtrieb", "halt", "bremse", "antritt", "schalten"]
static var D := Prefs.data("tuning")
static var file := "user://garage.cfg"
static var unlimited: bool = D.regeln.unbegrenzt ## jede Stufe sofort einbauen, ohne Siege
static var wins := 0
static var owned := {} ## Teil -> freigeschaltete Stufe
static var fitted := {} ## Teil -> eingebaute Stufe, höchstens die freigeschaltete
static var wing := 0 ## Regler -5 bis 5
static var ratio := 0
static var paint := {}
static var fresh := 0 ## gerade gewonnene Upgrades, für die Ergebnisseite
static var _ready := _load()
static var _specs := {} ## schon gerechnete Werte je Einstellung
static var _bends := {} ## Krümmung der Ideallinie je Strecke


static func _load() -> bool:
	read(Prefs._own)
	for a in OS.get_cmdline_user_args(): # zum Prüfen: --siege=12 fährt voll getunt gegen die stärksten Gegner
		if a.begins_with("--siege=") and not Prefs._own:
			unlimited = false; wins = int(a.get_slice("=", 1))
			while points() > 0: for k: String in owned: buy(k)
	return true


## Spielstand lesen. Fehlendes und Unsinniges fällt auf den Startwagen zurück.
static func read(from_file := true) -> void:
	wins = 0; wing = 0; ratio = 0; fresh = 0; owned = {}; fitted = {}; paint = {}; var c := ConfigFile.new(); var ok := from_file and c.load(file) == OK
	var num := func(sec: String, key: String, def: int, lo: int, hi: int) -> int: var v: Variant = c.get_value(sec, key, def) if ok else def; return clampi(int(v), lo, hi) if v is int or v is float else def
	wins = num.call("stand", "siege", 0, 0, 9999); wing = num.call("regler", "fluegel", 0, -5, 5); ratio = num.call("regler", "uebersetzung", 0, -5, 5)
	for p: Dictionary in D.teile: owned[p.id] = num.call("frei", p.id, 0, 0, TOP); fitted[p.id] = num.call("eingebaut", p.id, 0, 0, owned[p.id])
	for k: String in D.lack.vorgabe: paint[k] = num.call("lack", k, int(D.lack.vorgabe[k]), int(k == "nummer"), 99 if k == "nummer" else (D.lack[{"art": "arten", "muster": "muster"}.get(k, "farben")] as Array).size() - 1)


static func save(force := false) -> void:
	if not Prefs._own and not force: return
	var c := ConfigFile.new(); c.set_value("stand", "siege", wins); c.set_value("regler", "fluegel", wing); c.set_value("regler", "uebersetzung", ratio)
	for k: String in owned: c.set_value("frei", k, owned[k]); c.set_value("eingebaut", k, fitted[k])
	for k: String in paint: c.set_value("lack", k, paint[k])
	if c.save(file) != OK: push_warning("Garage konnte nicht gespeichert werden")


# ------------------------------------------------------------ Freischalten
## Noch offene Upgrades, nie mehr als Stufen übrig sind
static func points() -> int:
	var used := 0
	for k: String in owned: used += owned[k]
	var left := owned.size() * TOP - used; return left if unlimited else clampi(wins * int(D.regeln.upgrades_pro_sieg) - used, 0, left)


## Rennen gewonnen
static func win() -> void: var had := points(); wins += 1; fresh = points() - had; save()


## Nächste Stufe freischalten und einbauen
static func buy(id: String) -> bool:
	if points() < 1 or owned[id] >= TOP: return false
	owned[id] += 1; fitted[id] = owned[id]; save(); return true


## Alles freischalten und einbauen, was die offenen Upgrades hergeben
static func buy_all() -> void:
	for k: String in owned:
		while buy(k): pass
		fit(k, owned[k])


## Andere freigeschaltete Stufe einbauen, kostet nichts
static func fit(id: String, level: int) -> bool:
	if level < 0 or level > owned[id] or level == fitted[id]: return false
	fitted[id] = level; save(); return true


static func part(id: String) -> Dictionary:
	for p: Dictionary in D.teile: if p.id == id: return p
	return {}


# ------------------------------------------------------------ Werte
## Fahrwerte zu Teilen und Reglern
static func car(levels := fitted, wing_ := wing, ratio_ := ratio) -> Dictionary:
	var c := {}
	for k: String in KEYS: c[k] = float(D.basis[k])
	for p: Dictionary in D.teile:
		for i in int(levels[p.id]):
			for k: String in KEYS: c[k] += float(p.stufen[i].get(k, 0.0))
	c.abtrieb += D.regler.fluegel.abtrieb * wing_ / 5.0; c.luft += D.regler.fluegel.luft * wing_ / 5.0
	var stock: Dictionary = D.basis; c.lang = ((c.leistung / c.luft) / (stock.leistung / stock.luft)) ** (1.0 / 3.0) * (1.0 + D.regler.uebersetzung.laenge * ratio_ / 5.0) # Gänge wachsen mit der möglichen Spitze mit
	c.neigung = D.regler.uebersetzung.zug * ratio_ / 5.0; c.kraft = c.leistung / c.masse / (stock.leistung / stock.masse); return c


## Tuning auf ein Auto übertragen. Regler und Teile, für die Gegner siehe equip.
static func apply(to: Car, c := car()) -> void:
	to.hold_flat = c.halt; to.hold_wing = c.abtrieb / c.masse; to.air = c.luft / c.masse; to.stop_flat = c.bremse; to.traction = c.antritt; to.tyres.firm = c.halt / float(D.basis.halt); to.tyres.bite = c.antritt / Drivetrain.TRACTION
	to.gears.tune(c.kraft, c.lang, c.schalten, to.air, c.neigung, c.antritt)


## Gegner bekommen denselben Ausbau wie dein Auto, nur deine Regler nicht: Der Start und die Geraden sind damit gleich schnell.
## Gibt zurück, wie viel stärker die Bremse gewachsen ist als das Kurventempo, das braucht der Tempoplan.
static func equip(r: Rival) -> float:
	var c := car(fitted, 0, 0); var b: Dictionary = D.basis
	r.hold_flat = c.halt; r.hold_wing = c.abtrieb / c.masse; r.air = c.luft / c.masse; r.stop_flat = c.bremse; r.traction = c.antritt; r.power = c.kraft * D.gegner.schalten; r.tyres.firm = c.halt / float(b.halt); r.tyres.bite = c.antritt / Drivetrain.TRACTION
	return _stop(c, 45.0) / _stop(b, 45.0) * _hold(b, 45.0) / _hold(c, 45.0)


## Anzeigewerte, gerechnet mit demselben Getriebe wie im Rennen. t: Strecke für die Rundenzeit
static func specs(c: Dictionary, t: Track = null) -> Dictionary:
	var key := hash([c, t.info.id if t else ""])
	if _specs.has(key): return _specs[key]
	var g := Drivetrain.new(); var air: float = c.luft / c.masse; g.tune(c.kraft, c.lang, c.schalten, air, c.neigung, c.antritt); var tr: float = c.antritt
	var o := {"spitze": 0.0, "auf100": 0.0, "auf200": 0.0, "bremsweg": 0.0, "kurve": 0.0, "ps": c.leistung * 1.35962, "kg": c.masse, "runde": 0.0}; var v := 0.0; var time := 0.0; const DT := 1.0 / 120.0
	while v < 200.0 / 3.6 and time < 20.0:
		if g.gear < 8 and g.dots() >= 10: g.shift(true, v)
		v += (g.step(DT, v, 1.0, tr) - air * v * v - 0.15) * DT; time += DT
		if o.auf100 == 0.0 and v >= 100.0 / 3.6: o.auf100 = time
	o.auf200 = time; var top := 40.0
	while top < 140.0 and _pull(g, top) > air * top * top + 0.15: top += 0.05
	o.spitze = top * 3.6; v = 200.0 / 3.6
	while v > 0.0: v -= (_stop(c, v) + air * v * v) * DT; o.bremsweg += maxf(v, 0.0) * DT
	o.kurve = _hold(c, 200.0 / 3.6) / 9.81
	if t: o.runde = _lap(c, g, tr, top, t)
	_specs[key] = o; return o


static func _hold(c: Dictionary, v: float) -> float: return minf(c.halt + c.abtrieb / c.masse * v * v, 47.0)
static func _stop(c: Dictionary, v: float) -> float: return c.bremse + 0.004 * v * v


## bester Zug über alle Gänge
static func _pull(g: Drivetrain, v: float) -> float:
	var best := 0.0
	for k in range(1, 9): if g.at_revs(v, k) < Drivetrain.LIMIT - Drivetrain.SOFT: best = maxf(best, g.force(v, k))
	return best


## Rundenzeit auf der Ideallinie mit derselben Reserve in Kurven, die der Autopilot lässt
static func _lap(c: Dictionary, g: Drivetrain, tr: float, top: float, t: Track) -> float:
	var ds := t.length / t.n
	if not _bends.has(t.info.id):
		var b := PackedFloat32Array(); b.resize(t.n)
		for i in t.n: var p := t.line_point(i - 5); var q := t.line_point(i); var r := t.line_point(i + 5); b[i] = absf((q - p).angle_to(r - q)) / maxf((r - p).length() * 0.5, 0.1)
		_bends[t.info.id] = b
	var bend: PackedFloat32Array = _bends[t.info.id]; var v := PackedFloat32Array(); v.resize(t.n); var down: float = c.abtrieb / c.masse; var air: float = c.luft / c.masse; const EDGE := 0.77
	for i in t.n: v[i] = minf(top, sqrt(minf(c.halt * EDGE / maxf(bend[i] - down * EDGE, 0.0001), 47.0 * EDGE / maxf(bend[i], 0.0001))))
	var pull := PackedFloat32Array(); for u in int(top) + 2: pull.append(minf(tr, _pull(g, maxf(u, 1.0))) - air * u * u - 0.15)
	for r in 2:
		var gear := 8
		for i in t.n:
			var u := v[i - 1]; v[i] = minf(v[i], sqrt(maxf(u * u + 2.0 * ds * pull[int(u)], 1.0)))
			while gear > 1 and v[i] < Drivetrain.GEARS[gear - 2] * c.lang * 0.9: gear -= 1
			if gear < 8 and v[i] > Drivetrain.GEARS[gear - 1] * c.lang * 0.95: gear += 1; v[i] = maxf(v[i] - pull[int(v[i])] * Drivetrain.S.gelb * c.schalten, 1.0) # Gangwechsel kostet Zug
		for i in range(t.n - 1, -1, -1): var u := v[(i + 1) % t.n]; v[i] = minf(v[i], sqrt(u * u + 2.0 * ds * _stop(c, u) * 0.78))
	var sum := 0.0
	for u in v: sum += ds / u
	return sum


# ------------------------------------------------------------ Lack
static func colour(i: int) -> Color: var f: Array = D.lack.farben[i]; return Color(f[1], f[2], f[3])


## Auto nach den gewählten Farben lackieren
static func dress(skin: CarSkin, body: Node3D) -> void:
	var base := colour(paint.grund); var accent := colour(paint.akzent); var trim := colour(paint.linien); var v := func(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b)
	skin.tint[0] = base; skin.tint[1] = accent
	for m in skin.mats: for q: Array in [["base", base], ["accent", accent], ["trim", trim]]: m.set_shader_parameter(q[0], v.call(q[1]))
	for m in skin.mats: m.set_shader_parameter("finish", paint.art); m.set_shader_parameter("design", paint.muster); m.set_shader_parameter("own", 1.0)
	skin.named.hub.set_shader_parameter("base", v.call(colour(paint.felgen))); skin.named.helmet.set_shader_parameter("accent", v.call(colour(paint.helm))); skin.named.halo.set_shader_parameter("tint", v.call(colour(paint.halo))); skin.named.halo.set_shader_parameter("tinted", 1.0)
	_number(body, str(paint.nummer), trim)


## Startnummer auf Nase und Finne
static func _number(body: Node3D, n: String, c: Color) -> void:
	for i in 3:
		var l: Label3D = body.get_node_or_null("nummer%d" % i)
		if not l:
			l = Label3D.new(); l.name = "nummer%d" % i; l.font = Look.bold; l.font_size = 150; l.outline_size = 0; l.shaded = true; l.double_sided = false; l.layers = World.CARS | 1; l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; body.add_child(l)
			l.basis = [Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -PI * 0.5 - 0.17), Basis(Vector3.UP, PI * 0.5), Basis(Vector3.UP, -PI * 0.5)][i]; l.position = (Vector3(0, 0.525, -1.95) if i == 0 else Vector3(0, 0.80, 1.72)) + l.basis.z * 0.011
			l.pixel_size = 0.00135
		l.text = n; l.modulate = c.linear_to_srgb()
