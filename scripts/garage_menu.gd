class_name GarageMenu extends RefCounted
## Seiten der Garage im Hauptmenü: Teile, Abstimmung, Lackierung. Der Raum dazu ist garage.gd, Zahlen und Spielstand tuning.gd.

var m: Menu
var room: Garage
var open := false
var panel: SpecPanel
var _cam: Camera3D ## Kamera der Strecke, solange die Garage offen ist


func _init(menu: Menu) -> void: m = menu


## Garage betreten und die Strecke solange ausblenden
func enter() -> void:
	if not room: room = Garage.new(); (m.holder if m.holder else m.get_parent()).add_child(room)
	if not open: _cam = m.get_viewport().get_camera_3d(); open = true
	room.visible = true; room.quality(Prefs.get_("grafik")); room.dress(); room.advance(0.0); if not m.vr: room.cam.make_current()
	if m.world: m.world.visible = false
	home()


## Zurück ins Hauptmenü: Teile, Regler und Lack kommen ans Auto
func leave() -> void:
	open = false; room.visible = false
	if m.world: m.world.visible = true
	if is_instance_valid(_cam) and not m.vr: _cam.make_current()
	Tuning.apply(m.car); Tuning.dress(m.car.skin, m.car._body); m.home()


func _status() -> String:
	var n := Tuning.points(); var full := true
	for k: String in Tuning.owned: full = full and Tuning.owned[k] == Tuning.TOP
	return "%s, %s" % [("1 Sieg" if Tuning.wins == 1 else "%d Siege" % Tuning.wins) if Tuning.wins else "Noch kein Sieg", "alles freigeschaltet" if full else "Upgrades unbegrenzt" if Tuning.unlimited else "1 Upgrade frei" if n == 1 else "%d Upgrades frei" % n if n else "jeder Rennsieg bringt %d Upgrades" % int(Tuning.D.regeln.upgrades_pro_sieg)]


func _page(title: String, back: Callable, shot: String, top := 224.0) -> void:
	room.shot = shot; m._open(title, _status(), back, top); _shade(); panel = SpecPanel.new(); panel.place = m.car.track.info.name; m._side.add_child(panel); panel.position = m._screen() - Vector2(96, 118) - SpecPanel.SIZE; _specs()


## Dunkler Verlauf unten, damit Erklärung und Werte auf dem hellen Boden lesbar bleiben
func _shade() -> void:
	var g := Gradient.new(); g.set_color(0, Color(Look.INK, 0.0)); g.set_color(1, Color(Look.INK, 0.9)); var t := GradientTexture2D.new(); t.gradient = g; t.fill_from = Vector2.ZERO; t.fill_to = Vector2(0, 0.75)
	var r := TextureRect.new(); r.texture = t; r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; m._page.add_child(r); m._page.move_child(r, 0); r.position = Vector2(-60, m._screen().y - 300); r.size = Vector2(m._screen().x + 120, 300)


func _specs(next := {}) -> void: panel.put(Tuning.specs(Tuning.car(), m.car.track), next)


func home() -> void:
	_page("Garage", func() -> void: m._cut(leave), "ganz"); var n := Tuning.points()
	var r := m._go("Teile", "Unbegrenzte Upgrades: Bau ein, was du willst" if n and Tuning.unlimited else "%d Upgrades warten auf dich" % n if n > 1 else "1 Upgrade wartet auf dich" if n else "Teile ansehen und umbauen" if Tuning.unlimited else "Teile ansehen und umbauen. Neue gibt es für gewonnene Rennen", parts, true); r.lead = n > 0; r.grab_focus()
	m._go("Abstimmung", "Flügel und Übersetzung einstellen, kostet nichts", setup, true)
	m._go("Lackierung", "Farben, Muster und Startnummer, alles frei", paint, true)
	m._go("Fertig", "Zurück ins Hauptmenü, alles ist gespeichert", func() -> void: m._cut(leave), true, "back")


# ------------------------------------------------------------ Teile
func parts() -> void:
	_page("Teile", home, "motor")
	for p: Dictionary in Tuning.D.teile:
		var r := PartRow.new(); r.id = p.id; r.title = p.name; m._add(r, ""); r.focus_entered.connect(_look.bind(r)); r.changed.connect(func(_i: int) -> void: m._play("tick"); _look(r)); r.wanted.connect(_buy.bind(r))
	if Tuning.unlimited: m._go("Alles voll ausbauen", "Alle Teile auf die höchste Stufe", func() -> void: Tuning.buy_all(); parts(), true)
	(m._list.get_child(0) as PartRow).grab_focus()


## Teil gewählt: Kamera hin, unten erklären, rechts die Wirkung der nächsten Stufe
func _look(r: PartRow) -> void:
	room.shot = r.id; var p := Tuning.part(r.id); var have: int = Tuning.owned[r.id]; var on: int = Tuning.fitted[r.id]; var now_: String = p.stufen[on - 1].name if on else "Serienteil"
	r.hint = "%s. Eingebaut: %s." % [p.zweck, now_]; r.accessibility_name = "%s, Stufe %d von %d" % [p.name, on, Tuning.TOP]
	if have < Tuning.TOP:
		var up := Tuning.fitted.duplicate(); up[r.id] = have + 1; _specs(Tuning.specs(Tuning.car(up), m.car.track)); r.hint += "  Nächste Stufe: %s, %s" % [p.stufen[have].name, ("Klick schaltet frei" if m.vr else "Enter schaltet frei") if Tuning.points() else "dafür brauchst du einen Rennsieg"]
	else: _specs()
	m._hint.text = r.hint


func _buy(r: PartRow) -> void:
	if not Tuning.buy(r.id): m._play("no"); return
	m._play("ok"); r.queue_redraw(); _look(r); _sub()
	for q in m._list.get_children(): (q as Control).queue_redraw()


## Zeile unter der Überschrift erneuern
func _sub() -> void: m._sub.text = _status()


# ------------------------------------------------------------ Abstimmung
func setup() -> void:
	_page("Abstimmung", home, "seite")
	var steps := {}; var gear := {}
	for i in range(-5, 6): steps[i] = "Mitte" if i == 0 else "%s %d" % ["Steil" if i > 0 else "Flach", absi(i)]; gear[i] = "Mitte" if i == 0 else "%s %d" % ["Lang" if i > 0 else "Kurz", absi(i)]
	var a := m._pick("Flügel", "Flach: mehr Spitze auf der Geraden. Steil: mehr Halt in Kurven", steps, Tuning.wing, func(v: int) -> void: Tuning.wing = v; Tuning.save(); _specs()); a.focus_entered.connect(func() -> void: room.shot = "aero"); a.grab_focus()
	var b := m._pick("Übersetzung", "Kurz: stärkerer Antritt aus den Kurven. Lang: mehr Spitze auf der Geraden", gear, Tuning.ratio, func(v: int) -> void: Tuning.ratio = v; Tuning.save(); _specs()); b.focus_entered.connect(func() -> void: room.shot = "getriebe")
	m._gap(); m._go("Alles auf Mitte", "Beide Regler zurückstellen", func() -> void: Tuning.wing = 0; Tuning.ratio = 0; Tuning.save(); setup())


# ------------------------------------------------------------ Lackierung
func paint() -> void:
	_page("Lackierung", home, "ganz", 212.0); panel.visible = false; var l: Dictionary = Tuning.D.lack; var names := {}
	for i in (l.farben as Array).size(): names[i] = l.farben[i][0]
	for k: String in l.flaechen:
		var r := ColourRow.new(); r.title = l.flaechen[k]; for i: int in names: r.values.append(names[i])
		r.at = Tuning.paint[k]; r.changed.connect(_spray.bind(k)); m._add(r, "Links und rechts wechselt die Farbe"); r.focus_entered.connect(func() -> void: room.shot = {"halo": "halo", "felgen": "bremsen", "helm": "helm"}.get(k, "ganz"))
	for a: Array in [["Lackart", "art", "arten", "ganz"], ["Muster", "muster", "muster", "seite"]]:
		var w := {}
		for i in (l[a[2]] as Array).size(): w[i] = l[a[2]][i]
		m._pick(a[0], "Links und rechts wechselt", w, Tuning.paint[a[1]], func(v: int) -> void: _spray(v, a[1], false)).focus_entered.connect(func() -> void: room.shot = a[3])
	var nums := {}
	for i in range(1, 100): nums[i] = str(i)
	m._pick("Startnummer", "1 bis 99, Taste halten läuft durch", nums, Tuning.paint.nummer, func(v: int) -> void: _spray(v, "nummer", false)).focus_entered.connect(func() -> void: room.shot = "nummer")
	(m._list.get_child(0) as MenuRow).grab_focus()


func _spray(v: int, k: String, sound := true) -> void:
	if sound: m._play("tick")
	Tuning.paint[k] = v; Tuning.save(); room.dress()
