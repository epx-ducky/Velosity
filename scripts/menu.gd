class_name Menu extends CanvasLayer
## Hauptmenü vor dem eigenen Auto, Rennen einstellen, Strecken, Starterliste, Einstellungen, Tastenbelegung, Pause und Ergebnis.
## Hält das Spiel an, solange etwas offen ist. Bedienbar mit Tastatur, Maus und Gamepad.

signal begin(kind: String) ## "rennen" oder "frei"
signal leave ## zurück ins Hauptmenü
signal restart
signal other_track ## gewählte Strecke laden
signal level_changed
signal weather_changed(kind: String)
signal keys_changed
signal look_changed ## Grafik oder Lautstärke geändert

const LEVELS := {"leicht": "Leicht", "mittel": "Mittel", "schwer": "Schwer"}
const GRAPHICS := {"ultra": "Ultra", "hoch": "Hoch", "mittel": "Mittel"}
const GREY := Color(0.62, 0.67, 0.75)
var car: Car
var world: Node3D ## Strecke, in der Garage ausgeblendet
var garage := GarageMenu.new(self)
var vr: Vr ## Brille: andere Bedienhinweise, keine Tasten und kein Fenster
var holder: Node ## hier hängt der Raum der Garage
var hud: CanvasLayer ## Anzeigen der Fahrt, weg solange das Menü offen ist
var stage := Callable() ## führt im Hauptmenü die Kamera ums Auto
var shot := "start" ## gewünschte Kameraeinstellung
var driver := -1 ## Gegner, den die Starterliste gerade zeigt
var at_home := false ## Hauptmenü statt laufender Fahrt
var binding := -1 ## Zeile, die gerade belegt wird, -1 = keine Belegung offen
var draft := {}
var _done := {} ## in diesem Durchgang schon bestätigte Aktionen
var _wait_axis := "" ## Achse muss erst zurück, bevor sie wieder zählt
var _back := Callable() ## Seite für Esc und B
var _from := Callable() ## wohin es von der Tastenliste zurückgeht
var _single := false ## nur eine Taste ändern, nicht alle nacheinander
var _after := Callable() ## geht nach der Tastenbelegung weiter
var _shade := TextureRect.new()
var _dim := ColorRect.new()
var _page := Control.new()
var _list := VBoxContainer.new()
var _side := Control.new()
var _sub: Label ## Zeile unter der Überschrift
var _hint := Look.label("", Look.text, 25, Look.SOFT)
var _keys := Look.label("", Look.strong, 20, Look.SOFT)
var _wipe := Control.new()
static var then := "" ## was nach dem Laden einer anderen Strecke kommt: "rennen" oder "frei"
var _wipe_x := 2.0 ## Lage der schrägen Blende, 0 = deckt alles
var _pad := false
var _snd := {}
var _slide: Tween
var _demo: CarSound ## Hörprobe im Menü
var _demo_g: Drivetrain
var _demo_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; layer = 10; visible = false
	var g := Gradient.new(); g.set_color(0, Color(Look.INK, 0.94)); g.set_color(1, Color(Look.INK, 0.0)); g.add_point(0.42, Color(Look.INK, 0.62)); var t := GradientTexture2D.new(); t.gradient = g; t.fill_to = Vector2(0.72, 0.0)
	_shade.texture = t; _shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _dim.color = Color(Look.INK, 0.5)
	for c: Control in [_dim, _shade, _page, _wipe]: c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(c)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP; _wipe.draw.connect(_draw_wipe); _list.add_theme_constant_override("separation", 6)
	_snd = {"tick": CarSound.tone(func(q: float) -> float: return (sin(TAU * 1900.0 * q) * 0.5 + randf_range(-0.5, 0.5)) * exp(-q * 420.0) * 0.20, 0.03), "ok": CarSound.tone(func(q: float) -> float: return (sin(TAU * 170.0 * q) * exp(-q * 45.0) + sin(TAU * 2400.0 * q) * exp(-q * 260.0) * 0.35) * 0.5, 0.12), "back": CarSound.tone(func(q: float) -> float: return sin(TAU * (260.0 - 900.0 * q) * q) * exp(-q * 50.0) * 0.4, 0.1), "no": CarSound.tone(func(q: float) -> float: return signf(sin(TAU * 120.0 * q)) * exp(-q * 30.0) * 0.12, 0.12)}
	for k: String in _snd: add_child(_snd[k])


func _play(k: String) -> void: (_snd[k] as AudioStreamPlayer).play()


# ------------------------------------------------------------ Bausteine
func _clear() -> void:
	for c in _page.get_children():
		_page.remove_child(c)
		if c not in [_list, _side, _hint, _keys]: c.queue_free()
	for box: Control in [_list, _side]:
		for c in box.get_children(): box.remove_child(c); c.queue_free()


## Neue Seite: Überschrift, darunter die Zeilen, weich von links herein
func _open(title: String, sub: String, back: Callable, top := 250.0) -> void:
	var fresh := title != str(_page.get_meta("titel", "")); _page.set_meta("titel", title); binding = -1; _back = back; _clear(); _hint.text = ""; _dim.visible = not at_home or vr != null; _dim.color.a = 0.92 if vr else 0.5; _show(true)
	var logo := title == ""; var mark := Control.new(); mark.position = Vector2(96, 92); _page.add_child(mark); mark.draw.connect(func() -> void: Look.slab(mark, Rect2(0, 0, 40, 92 if logo else 64), Look.ACCENT); Look.slab(mark, Rect2(30, 0, 27, 92 if logo else 64), Color(Look.ACCENT, 0.45)))
	var h := Look.label("VELOSITY" if logo else title.to_upper(), Look.bold, 118 if logo else 78); h.position = Vector2(164, 66 if logo else 76); _page.add_child(h)
	var s := Look.label(sub, Look.text, 27, Look.SOFT); _sub = s; s.position = Vector2(170 if logo else 168, 198 if logo else 166); _page.add_child(s)
	_list.add_theme_constant_override("separation", 3 if vr else 6); _list.size = Vector2.ZERO; _list.position = Vector2(96, top - (6.0 if vr else 0.0)); _page.add_child(_list); _side.set_anchors_preset(Control.PRESET_FULL_RECT); _side.mouse_filter = Control.MOUSE_FILTER_IGNORE; _page.add_child(_side)
	var foot := Vector2(100, _screen().y); _hint.position = foot - Vector2(0, 104); _page.add_child(_hint); _keys.position = foot - Vector2(0, 58); _page.add_child(_keys); _show_keys()
	if fresh:
		if _slide: _slide.kill()
		_page.modulate.a = 0.0; _page.position.x = -46.0; _slide = create_tween().set_parallel(); _slide.tween_property(_page, "modulate:a", 1.0, 0.22); _slide.tween_property(_page, "position:x", 0.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _screen() -> Vector2: return get_viewport().get_visible_rect().size


func _show_keys() -> void:
	if vr: _keys.text = "Zeigen oder Stick  Auswählen      Trigger oder A  Bestätigen" + ("      B  Zurück" if _back else ""); return
	_keys.text = "Steuerkreuz  Auswählen      A  Bestätigen" + ("      B  Zurück" if _back else "") if _pad else "Pfeiltasten  Auswählen und ändern      Enter  Bestätigen" + ("      Esc  Zurück" if _back else "")


func _add(r: MenuRow, hint: String) -> MenuRow:
	r.hint = hint; r.focus_entered.connect(func() -> void: _hint.text = r.hint; if r.is_visible_in_tree() and _page.modulate.a > 0.5: _play("tick"))
	r.refused.connect(_play.bind("no")); _list.add_child(r); return r


## Zeile, die etwas öffnet oder auslöst
func _go(title: String, hint: String, f: Callable, big := false, sound := "ok") -> MenuRow:
	var r := MenuRow.new(); r.title = title; r.big = big; r.pressed.connect(func() -> void: _play(sound); f.call()); return _add(r, hint)


## Zeile zum Umschalten. names: Schlüssel -> Anzeige, f bekommt den gewählten Schlüssel
func _pick(title: String, hint: String, names: Dictionary, now: Variant, f: Callable) -> MenuRow:
	var r := MenuRow.new(); r.title = title; var keys := names.keys()
	for k: Variant in keys: r.values.append(names[k])
	r.at = maxi(keys.find(now), 0); r.changed.connect(func(i: int) -> void: _play("tick"); f.call(keys[i])); return _add(r, hint)


func _onoff(title: String, hint: String, k: String, f := Callable()) -> MenuRow:
	return _pick(title, hint, {true: "An", false: "Aus"}, Prefs.get_(k), func(v: bool) -> void: Prefs.put(k, v); if f: f.call())


func _later(title: String, hint: String, big := false) -> void:
	var r := MenuRow.new(); r.title = title; r.tag = "KOMMT NOCH"; r.big = big; _add(r, hint)


func _gap(px := 14.0) -> void: var c := Control.new(); c.custom_minimum_size.y = px; _list.add_child(c)


func _show(on: bool) -> void:
	visible = on; get_tree().paused = on
	if hud: hud.visible = not on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_HIDDEN


func close() -> void: binding = -1; at_home = false; _page.set_meta("titel", "-"); _show(false)


## Schräge Blende über den Bildschirm, in der Mitte passiert f
func _cut(f: Callable) -> void:
	var t := create_tween(); _wipe_x = -1.0; t.tween_property(self, "_wipe_x", 0.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN); t.tween_callback(f); t.tween_interval(0.08); t.tween_callback(func() -> void: visible = true); t.tween_property(self, "_wipe_x", 1.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void: _wipe_x = 2.0; visible = get_tree().paused; _page.visible = true)


func _draw_wipe() -> void:
	if absf(_wipe_x) >= 1.0: return
	var z := _wipe.size; var k := z.y * 0.24; var x := _wipe_x * (z.x + k * 2.0 + 60.0)
	for a: Array in [[60.0, Look.ACCENT], [0.0, Look.INK]]:
		var e: float = a[0]; _wipe.draw_colored_polygon(PackedVector2Array([Vector2(x - k - e + k, 0), Vector2(x + z.x + k + e + k, 0), Vector2(x + z.x + k + e, z.y), Vector2(x - k - e, z.y)]), a[1])


# ------------------------------------------------------------ Hauptmenü
## Nach dem Laden: Hauptmenü, oder nach einem Streckenwechsel dort weiter, wo man gewählt hat
func arrive() -> void:
	var go := then; then = ""
	if go == "rennen": race()
	else: home()
	if go == "frei": _start(go)


func home() -> void:
	at_home = true; shot = "start"; driver = -1; _open("", "Vollgas durch die Nacht", Callable(), 268.0)
	_go("Rennen", "Runden, Gegner und Strecke wählen, dann ab in die Startaufstellung", race, true).grab_focus()
	_go("Freies Fahren", "Strecke wählen und allein fahren, ohne Rundenziel. Wetter: %s, einstellen unter Rennen" % Weather.D[Weather.kind].name, tracks.bind(true), true)
	_go("Garage", ("%d Upgrades frei: " % Tuning.points() if Tuning.points() > 1 and not Tuning.unlimited else "") + "Auto gestalten, tunen und Werte ansehen", _garage, true)
	_go("Einstellungen", _about(), settings, true)
	_go("Beenden", "Spiel schließen", func() -> void: get_tree().quit(), true); _version()


## Klein unten rechts: welcher Stand läuft.
func _version() -> void:
	var l := Look.label("Version " + str(ProjectSettings.get_setting("application/config/version", "?")), Look.text, 20, Look.SOFT)
	_page.add_child(l); l.position = _screen() - Vector2(l.get_minimum_size().x + 40.0, 54.0)


func _about() -> String: return "Lautstärke, Motorsound und Steuerung" if vr else "Tasten, Grafik, Lautstärke und Motorsound"


func _garage() -> void:
	if absf(_wipe_x) >= 1.0: _cut(garage.enter)


func _start(kind: String) -> void:
	if binding >= 0 or absf(_wipe_x) < 1.0: return
	if vr and not Prefs.get_("vr_hilfe"): Prefs.put("vr_hilfe", true); controls(home, _start.bind(kind)); return # vor der ersten Fahrt die Controller erklären
	if not vr and not FileAccess.file_exists(Keys.FILE) and Prefs._own: _after = _start.bind(kind); Keys.write(); bind(); return # vor der allerersten Fahrt Tasten wählen
	_cut(func() -> void: close(); begin.emit(kind); _page.visible = false)


func race() -> void:
	shot = "heck"; driver = -1; _open("Rennen", "Stell dein Rennen zusammen", home, 212.0)
	var tr := TrackInfo.find(Prefs.get_("strecke"))
	_pick("Runden", ("%.1f Kilometer je Runde" % (tr.laenge / 1000.0)).replace(".", ","), {3: "3 Runden", 5: "5 Runden", 10: "10 Runden"}, int(Prefs.get_("runden")), func(v: int) -> void: Prefs.put("runden", float(v))).grab_focus()
	_pick("Gegnerstärke", "Wie schnell und wie sicher die sieben Gegner fahren", LEVELS, Prefs.get_("gegner_staerke"), func(v: String) -> void: Prefs.put("gegner_staerke", v); level_changed.emit())
	_go("Strecke", "Strecke wählen, gewählt ist " + tr.name, tracks); _go("Starterliste", "Wer mitfährt und wie", starters)
	_onoff("Aufwärmrunde", "Eine Runde hinter dem Feld: Schlangenlinien und Bremsen wärmen die Reifen vor", "aufwaermrunde"); var tyre := _pick("Startreifen", _tyre_hint(), {"weich": "Weich", "mittel": "Mittel", "hart": "Hart", "inter": "Intermediate", "regen": "Regen"}, Prefs.get_("startreifen"), func(v: String) -> void: Prefs.put("startreifen", v))
	var names := {}; for k: String in Weather.D: names[k] = Weather.D[k].name
	var sky: MenuRow = _pick("Wetter", Weather.D[Weather.kind].text, names, Weather.kind, func(v: String) -> void: _weather(v, tyre)); _list.move_child(sky, 3); sky.name = "wetter"
	_pick("Heckflügel (DRS)", "Auf jeder Geraden. Oder nur unter 1 Sekunde Abstand und ab Runde 2, wie in der Formel 1 bis 2025", Drs.RULES, Prefs.get_("drs_regel"), func(v: String) -> void: Prefs.put("drs_regel", v))
	_gap(6.0); _go("Rennen starten", "%s, du startest von Platz 8" % tr.name, _start.bind("rennen"), true).lead = true
	var c := _card(tr); c.disabled = true; c.position = Vector2(_screen().x - 96 - 338, 90); _side.add_child(c)


## Wetter sofort zeigen, passende Reifen mit einstellen
func _weather(v: String, tyre: MenuRow) -> void:
	Prefs.put("wetter", v); weather_changed.emit(v); var fit := Tyres.suited(); var now: String = Prefs.get_("startreifen")
	if fit: Prefs.put("startreifen", fit)
	elif Tyres.rainy(now): Prefs.put("startreifen", "mittel")
	tyre.at = ["weich", "mittel", "hart", "inter", "regen"].find(Prefs.get_("startreifen")); tyre.hint = _tyre_hint(); tyre.queue_redraw(); var row := _list.get_node("wetter") as MenuRow; row.hint = Weather.D[v].text; _hint.text = row.hint


func _tyre_hint() -> String: return "Weich hat mehr Halt, ist aber schneller abgefahren. Bei 5 und 10 Runden lohnt sich ein Stopp" if Tyres.suited() == "" else "Slicks rutschen im Nassen. Hier passt: %s" % Pit.D.sorten[Tyres.suited()].name


func _card(d: Dictionary) -> TrackCard: var c := TrackCard.new(); c.info = d; c.best = (Prefs.get_("bestzeiten") as Dictionary).get(d.id, 0.0); c.chosen = d.id == TrackInfo.find(Prefs.get_("strecke")).id; return c


## alone: Freies Fahren, die gewählte Karte startet gleich die Fahrt
func tracks(alone := false) -> void:
	shot = "weit"; _open("Freies Fahren" if alone else "Strecke", "Wo willst du fahren?" if alone else "%d Kurse, davon fahrbar: %d" % [TrackInfo.all().size(), TrackInfo.all().filter(func(t: Dictionary) -> bool: return t.fertig).size()], home if alone else race); var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 18); _list.add_child(row)
	for d in TrackInfo.all():
		var c := _card(d); c.disabled = not d.fertig; row.add_child(c)
		if d.fertig: c.pressed.connect(_take.bind(d, alone))
		if c.chosen: c.grab_focus()
	_hint.text = ("Trigger oder A" if vr else "Enter") + (" startet die Fahrt." if alone else " übernimmt die Strecke.") + ("" if TrackInfo.all().all(func(t: Dictionary) -> bool: return t.fertig) else " Die anderen Kurse sind entworfen und werden noch gebaut.")


func _take(d: Dictionary, alone: bool) -> void:
	_play("ok"); Prefs.put("strecke", d.id)
	if d.id != car.track.info.id: then = "frei" if alone else "rennen"; _switch(d)
	elif alone: _start("frei")
	else: race()


func _switch(d: Dictionary) -> void:
	_open("%s wird geladen" % d.name, d.beschreibung, Callable())
	for i in 3: await get_tree().process_frame
	other_track.emit()


func starters() -> void:
	_open("Starterliste", "Sieben Gegner, von vorn nach hinten, du startest dahinter auf Platz 8", race); var all: Array = Prefs.data("drivers").fahrer
	for i in all.size():
		var r := MenuRow.new(); r.title = all[i].name; r.plate = all[i]; _add(r, all[i].stil); r.focus_entered.connect(_driver.bind(i, all[i]))
	(_list.get_child(0) as MenuRow).grab_focus()


## Rechts die Werte des gewählten Fahrers, dahinter fährt die Kamera zu seinem Auto
func _driver(i: int, w: Dictionary) -> void:
	driver = i; shot = "gegner"
	for c in _side.get_children(): c.queue_free()
	var p := Control.new(); p.position = Vector2(_screen().x - 96 - 420, 84); _side.add_child(p); p.draw.connect(func() -> void:
		p.draw_rect(Rect2(0, 0, 420, 262), Color(Look.INK, 0.80)); p.draw_rect(Rect2(0, 0, 420, 6), Look.paint(w.farbe)); Look.write(p, Look.bold, w.name, Rect2(26, 16, 380, 50), 38, Color.WHITE)
		var y := 82.0
		for q: Array in [["Gerade", inverse_lerp(0.93, 1.07, w.gerade)], ["Kurven", inverse_lerp(0.94, 1.03, w.kurve)], ["Bremsen", inverse_lerp(0.90, 1.11, w.bremsen)], ["Angriff", w.aggressiv]]:
			Look.write(p, Look.text, q[0], Rect2(26, y, 110, 30), 23, Look.SOFT); Look.slab(p, Rect2(140, y + 9, 250, 12), Color(1, 1, 1, 0.14)); Look.slab(p, Rect2(140, y + 9, 250 * clampf(q[1], 0.06, 1.0), 12), Look.ACCENT); y += 41.0)


# ------------------------------------------------------------ Einstellungen und Pause
func settings() -> void:
	if at_home: shot = "seite"
	_open("Einstellungen", "Gilt sofort und wird gespeichert", home if at_home else pause, 224.0)
	if vr: _go("Steuerung", "Was welcher Knopf macht, Knopf für den Heckflügel (DRS) wählen", controls.bind(settings)).grab_focus()
	else: _go("Tasten belegen", "Jede Fahrtaste einzeln ändern, auch den Heckflügel (DRS)", keys).grab_focus()
	if not vr: _pick("Grafik", "Hoch und Mittel laufen flüssiger, Ultra sieht am besten aus", GRAPHICS, Prefs.get_("grafik"), func(v: String) -> void: Prefs.put("grafik", v); look_changed.emit())
	if not vr: _onoff("Bewegungsunschärfe", "Die Umgebung verwischt bei hohem Tempo, kostet etwas Bildrate", "unschaerfe")
	if not vr: _onoff("Vollbild", "Aus: Fenster, das auf den Bildschirm passt", "vollbild", func() -> void: Prefs.screen(get_window()))
	var steps := {}
	for i in 11: steps[float(i * 10)] = "%d %%" % (i * 10)
	for a: Array in [["Lautstärke gesamt", "laut_gesamt"], ["Lautstärke Motor", "laut_motor"], ["Lautstärke Effekte", "laut_effekte"]]: _pick(a[0], "Wind, Reifen, Randsteine und Stöße" if a[1] == "laut_effekte" else "0 % ist stumm", steps, float(Prefs.get_(a[1])), func(v: float) -> void: Prefs.put(a[1], v); look_changed.emit())
	var names := {}
	for k in CarSound.choices(): names[k] = CarSound.NAMES[k]
	_pick("Motorsound", "Beim Umschalten hörst du den Motor kurz hochdrehen", names, CarSound.choice, func(k: String) -> void: CarSound.choice = k; Prefs.put("motorsound", k); _preview()).name = "motorsound"
	_pick("Tempogefühl", "Wie stark alles zittert und das Bild zieht, je schneller du fährst" if not vr else "Wie stark das Cockpit zittert, je schneller du fährst", {"aus": "Aus", "normal": "Normal", "stark": "Stark"}, Prefs.get_("ruetteln"), func(k: String) -> void: Prefs.put("ruetteln", k))
	if vr: _steering()
	if vr: _pick("Vibration", "Die Controller vibrieren stärker, je schneller du fährst", {"aus": "Aus", "normal": "Normal", "stark": "Stark"}, Prefs.get_("vibration"), func(k: String) -> void: Prefs.put("vibration", k))
	_onoff("Schalthinweise", "Sagt nach jedem Gang, ob du zu früh oder zu spät geschaltet hast", "schalthinweise"); _onoff("Minikarte", "Streckenkarte rechts oben" if vr else "Streckenkarte oben rechts", "minikarte")


## Brille: wie gelenkt wird
func _steering() -> void: _pick("Lenken", "Lenkrad greifen: Hände ans Lenkrad im Auto und drehen. Frei: drehen, wo du die Hände hältst", VrDrive.WAYS, Prefs.get_("vr_lenkung"), func(k: String) -> void: Prefs.put("vr_lenkung", k))


func pause() -> void:
	at_home = false; _open("Pause", vr.speed() if vr else "", close, 224.0)
	_go("Weiterfahren", "Zurück ins Auto", close, true).grab_focus()
	_go("Neustart", "Alle zurück in die Startaufstellung", func() -> void: _cut(func() -> void: close(); restart.emit(); _page.visible = false), true)
	_go("Einstellungen", _about(), settings, true)
	_go("Hauptmenü", "Die laufende Fahrt wird beendet", func() -> void: _cut(func() -> void: leave.emit(); home()), true, "back")
	if vr: _steering()
	if vr: _go("Sitz zentrieren", "Bequem hinsetzen, nach vorn schauen, bestätigen", func() -> void: vr.recenter(); close()); _pick("Autopilot", "Das Auto fährt selbst. Ein Sieg zählt dann nicht", {false: "Aus", true: "An"}, car.autopilot, func(on: bool) -> void: car.autopilot = on)
	_go("Beenden", "Spiel schließen", func() -> void: get_tree().quit(), not vr)


## Knöpfe der Controller
func controls(back: Callable, go := Callable()) -> void:
	_open("Steuerung", "So fährst du mit den Controllern", back, 224.0); _go("Losfahren" if go else "Zurück", "Diese Seite findest du auch unter Einstellungen", go if go else back, true).grab_focus(); var p := Control.new()
	_pick("Knopf für DRS", "Womit der Heckflügel auf- und zugeht. Bei X wechselst du die Reifen mit dem linken Stick", Vr.drs_names(), Prefs.get_("vr_drs"), func(k: String) -> void: Prefs.put("vr_drs", k); p.queue_redraw())
	if Vr.turning(): _pick("Schalten", "Während beide Hände am Lenkrad sind: Stick kurz antippen oder den Griff drücken", Vr.SHIFT, Prefs.get_("vr_schalten"), func(k: String) -> void: Prefs.put("vr_schalten", k); p.queue_redraw())
	p.position = Vector2(96, 448 if Vr.turning() else 382); _side.add_child(p); p.draw.connect(func() -> void:
		var rows := Vr.help()
		for i in rows.size(): var y := i * (33.0 if Vr.turning() else 40.0); Look.slab(p, Rect2(0, y, 1180, 31 if Vr.turning() else 36), Color(Look.INK, 0.78)); Look.write(p, Look.semi, rows[i][0], Rect2(34, y, 470, 31 if Vr.turning() else 36), 25, Look.ACCENT); Look.write(p, Look.text, rows[i][1], Rect2(520, y, 640, 31 if Vr.turning() else 36), 24, Color.WHITE))


## Totalschaden: Rennen vorbei. how: "feuer" nach dem Feuerball, "tod" nach dem Frontalaufprall mit Höchsttempo
func retired(mode: String, how := "") -> void:
	var text: Array = {"tod": ["Du bist tot", "Frontal in die Bande, das überlebt keiner"], "feuer": ["Rennen vorbei", "Mit Vollgas in die Bande, vom Auto ist nichts übrig"]}.get(how, ["Ausgeschieden", "Totalschaden, das Auto fährt nicht mehr"]); at_home = false; _open(text[0], text[1], Callable(), 224.0)
	_go("Neu starten", "Heiles Auto, alle zurück in die Startaufstellung" if mode == "rennen" else "Heiles Auto, zurück an den Start", func() -> void: _cut(func() -> void: close(); restart.emit(); _page.visible = false), true).grab_focus()
	_go("Hauptmenü", "Zurück zum Anfang", func() -> void: _cut(func() -> void: leave.emit(); home()), true, "back")


## Ergebnis nach der letzten Runde. rows: [Platz, Name, Zeit oder Rückstand, bin ich es, Farbe]
func result(rows: Array, sub: String) -> void:
	at_home = false; var me := 1
	for r: Array in rows: if r[3]: me = r[0]
	_open("Platz %d" % me, sub, Callable(), 224.0); _go("Noch einmal", "Gleiches Rennen, neue Startaufstellung", func() -> void: _cut(func() -> void: close(); restart.emit(); _page.visible = false), true).grab_focus()
	if Tuning.fresh:
		_go("In die Garage", "Rennen gewonnen: %d neue Upgrades für dein Auto" % Tuning.fresh, func() -> void: Tuning.fresh = 0; _cut(func() -> void: leave.emit(); home(); garage.enter()), true).lead = true
		var w := Look.label("SIEG!  +%d UPGRADES" % Tuning.fresh, Look.semi, 40, Look.ACCENT); w.position = Vector2(100, _screen().y - 172); _page.add_child(w)
	_go("Hauptmenü", "Zurück zum Anfang", func() -> void: _cut(func() -> void: leave.emit(); home()), true, "back")
	var p := Control.new(); p.position = Vector2(_screen().x - 96 - 660, 224); _side.add_child(p); p.draw.connect(func() -> void:
		for i in rows.size():
			var r: Array = rows[i]; var q := Rect2(0, i * 60.0, 660, 54); var c: Color = Look.INK if r[3] else Color.WHITE; Look.slab(p, q, Look.ACCENT if r[3] else Color(Look.INK, 0.8)); Look.slab(p, Rect2(64, i * 60.0 + 10, 26, 34), r[4])
			Look.write(p, Look.bold, str(r[0]), Rect2(10, q.position.y, 48, 54), 34, c, HORIZONTAL_ALIGNMENT_CENTER); Look.write(p, Look.semi, r[1], Rect2(106, q.position.y, 300, 54), 30, c); Look.write(p, Look.strong, r[2], Rect2(400, q.position.y, 232, 54), 27, c, HORIZONTAL_ALIGNMENT_RIGHT))


## Kurzes Hochdrehen und Gaswegnehmen mit dem gewählten Sound, auch bei angehaltenem Spiel
func _preview() -> void:
	if is_instance_valid(_demo): _demo.queue_free()
	_demo = CarSound.new(); add_child(_demo); _demo_t = -0.3; _demo_g = Drivetrain.new()


func _process(delta: float) -> void:
	if absf(_wipe_x) < 1.0 or _wipe_x == 2.0: _wipe.queue_redraw()
	if at_home and visible and stage: (garage.room.advance if garage.open else stage).call(delta)
	if not is_instance_valid(_demo): return
	_demo_t += delta; var on := _demo_t < 1.9; _demo_g.rpm = clampf(5200.0 + 2300.0 * _demo_t, 5200.0, 9500.0) if on else 9500.0 - 2600.0 * (_demo_t - 1.9)
	_demo.update(delta, _demo_g, 1.0 if on else 0.0, 0.0, Track.ROAD, 0.0)
	if _demo_t > 3.0 or not visible: _demo.queue_free()


# ------------------------------------------------------------ Belegung
## Alle Fahrtasten als Liste, Enter oder Klick ändert genau eine
func keys() -> void:
	_from = settings if visible else close
	if not visible: at_home = false
	_key_list(0)


func _key_list(row: int) -> void:
	_open("Tasten belegen", "Taste auswählen und neu belegen, F1 öffnet diese Seite auch während der Fahrt", _from, 214.0); _list.add_theme_constant_override("separation", 2)
	for i in Keys.ACTIONS.size():
		var r := _go(Keys.ACTIONS[i][1], "Enter oder Klick, dann die neue Taste drücken", _bind_one.bind(i)); r.note = Keys.label(Keys.map[Keys.ACTIONS[i][0]]); r.custom_minimum_size.y = 50
	var all := _go("Alle nacheinander", "Fragt alle Fahrtasten der Reihe nach ab", bind); all.custom_minimum_size.y = 50; (_list.get_child(row) as MenuRow).grab_focus()


func _bind_one(i: int) -> void: draft = Keys.map.duplicate(); _done = {}; _single = true; _draw_bind("", i); _back = _key_list.bind(i)


## Alle der Reihe nach, auch vor der allerersten Fahrt
func bind() -> void:
	_single = false; draft = Keys.map.duplicate(); _done = {}
	if not visible: at_home = false
	var from := visible; _draw_bind("", 0); _back = settings if from else close


func _draw_bind(msg: String, row := binding) -> void:
	var back := _back; _open("Tasten belegen", "Taste auf der Tastatur oder Knopf am Gamepad", back, 312.0); binding = row
	var ask := Look.label("Drücke jetzt:  %s" % Keys.ACTIONS[binding][1], Look.semi, 44, Look.ACCENT); ask.position = Vector2(100, 226); _page.add_child(ask)
	for i in Keys.ACTIONS.size():
		var a: Array = Keys.ACTIONS[i]; var r := Control.new(); r.custom_minimum_size = Vector2(640, 42); _list.add_child(r)
		r.draw.connect(func() -> void:
			var on := i == row; var c := Look.INK if on else Color.WHITE if _done.has(a[0]) and not _single else GREY; Look.slab(r, Rect2(0, 0, 640, 38), Look.ACCENT if on else Color(Look.INK, 0.62)); Look.write(r, Look.semi, a[1], Rect2(30, 0, 320, 38), 26, c); Look.write(r, Look.strong, Keys.label(draft[a[0]]), Rect2(350, 0, 262, 38), 25, c, HORIZONTAL_ALIGNMENT_RIGHT))
	_hint.text = msg if msg else "Ist die Taste schon vergeben, tauschen die beiden." if _single else "Passt der Vorschlag? Enter übernimmt alle Tasten auf einmal."; _hint.add_theme_color_override("font_color", Color(1.0, 0.62, 0.35) if msg else Look.SOFT); _keys.text = "Esc  Abbrechen" if _single else "Enter  Alles übernehmen      Esc  Abbrechen"


## Belegt die aktuelle Zeile. Gibt den Grund zurück, wenn es nicht geht.
func assign(c: String) -> String:
	var act: String = Keys.ACTIONS[binding][0]
	if c[0] == "k" and Keys.FIXED_NAMES.has(int(c.substr(1))): return "%s ist fest für %s vergeben. Bitte eine andere Taste." % [Keys.label(c), Keys.FIXED_NAMES[int(c.substr(1))]]
	for a: Array in Keys.ACTIONS:
		if a[0] != act and draft[a[0]] == c:
			if _done.has(a[0]): return "%s ist schon mit „%s“ belegt. Bitte eine andere Taste." % [Keys.label(c), a[1]]
			draft[a[0]] = draft[act] if _single else "" # einzeln: tauschen. Sonst: Vorschlag einer späteren Zeile weicht, sie wird noch gefragt
	draft[act] = c; _done[act] = true; binding += 1; _play("tick")
	if _single or binding >= Keys.ACTIONS.size(): accept()
	return ""


func accept() -> void:
	if "" in draft.values(): _draw_bind("Es fehlt noch eine Taste."); return
	Keys.map = draft.duplicate(); Keys.write(); Keys.apply(); keys_changed.emit(); binding = -1; _play("ok"); _leave_bind()


func _leave_bind() -> void:
	binding = -1; var f := _after if _after else _back; _after = Callable(); _hint.add_theme_color_override("font_color", Look.SOFT); f.call()


func _input(e: InputEvent) -> void:
	if not visible: return
	if absf(_wipe_x) < 1.0: get_viewport().set_input_as_handled(); return # während der Blende nichts annehmen
	var pad := e is InputEventJoypadButton or e is InputEventJoypadMotion and absf(e.axis_value) > 0.5
	if pad != _pad and (pad or e is InputEventKey or e is InputEventMouseButton): _pad = pad; if binding < 0: _show_keys()
	if binding < 0:
		if (e.is_action_pressed("ui_cancel") or e.is_action_pressed("menu")) and _back: get_viewport().set_input_as_handled(); _play("back"); _back.call()
		return
	if e is InputEventJoypadMotion:
		var ax := "a%d" % e.axis
		if absf(e.axis_value) < 0.3 and _wait_axis == ax: _wait_axis = ""
		if _wait_axis == ax: return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		if _single: _draw_bind("Enter ist fest für das Menü vergeben. Bitte eine andere Taste.")
		else: accept()
		return
	if e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE: get_viewport().set_input_as_handled(); _play("back"); _leave_bind(); return
	var c := Keys.code(e)
	if c == "": return
	get_viewport().set_input_as_handled()
	if c[0] == "a": _wait_axis = c.substr(0, c.length() - 1)
	var why := assign(c)
	if binding >= 0: _draw_bind(why)
