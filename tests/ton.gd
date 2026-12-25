extends Node
## Prüft den Ton jeder Fahrzeugklasse: alle Loops da, Drehzahlband ohne Lücke, Fehlzündung, Turbo, Regen, kranker Motor: sh tools/quiet_test.sh 60 ton
var main: Node3D
var bad := 0

func _check(ok: bool, t: String) -> void: print("OK     " if ok else "FEHLER ", t); bad += int(not ok)
func _amp(p: AudioStreamPlayer) -> float: return db_to_linear(p.volume_db)


func _ready() -> void:
	if main: main.set_process(false); main.car.set_process(false)
	var was := Wagen.id
	for id: String in ["f1", "gt3", "f2"]:
		if not FileAccess.file_exists("res://data/wagen/%s.json" % id): print("fehlt  ", id); continue
		Wagen.waehle(id); var ton: Dictionary = Wagen.D.ton; var s := CarSound.new(); s._own = false; add_child(s); var g := Drivetrain.new(); var ex: Dictionary = ton.extra # ohne Körnermotor messen
		_check(s._banks[0][1].size() == ton.last.size() and s._banks[1][1].size() == ton.schub.size() and (id == "f1" or ton.datei == id), "%s: %d Loops unter Last, %d im Schub (%s)" % [id, ton.last.size(), ton.schub.size(), ton.datei])
		var ends := 0
		for b: Array in s._banks:
			for p: AudioStreamPlayer in b[1]: var st := p.stream as AudioStreamWAV; ends += int(st.loop_mode == AudioStreamWAV.LOOP_FORWARD and st.loop_end > 20000 and p.playing and p.bus == "Motor")
		_check(ends == ton.last.size() + ton.schub.size(), "%s: alle Loops laufen auf dem Motorbus" % id)
		for gas: float in [1.0, 0.0]:
			for i in 40: s.update(0.05, g, gas, 0.0, 0, 0.0) # Gas einschwingen lassen
			var low := 9.0; var high := 0.0; var stretch := 1.0; var jump := 0.0; var before := -1.0; var r := Drivetrain.IDLE
			while r <= Drivetrain.LIMIT:
				g.rpm = r; s.update(0.016, g, gas, 40.0, 0, 0.0); var power := 0.0
				for b: Array in s._banks:
					for p: AudioStreamPlayer in b[1]: 
						power += _amp(p) ** 2
						if _amp(p) > 0.1: stretch = maxf(stretch, maxf(p.pitch_scale, 1.0 / p.pitch_scale))
				var a := sqrt(power); low = minf(low, a); high = maxf(high, a); jump = maxf(jump, absf(a - before) if before >= 0.0 else 0.0); before = a; r += 25.0
			_check(low > 0.5 and high < 1.05 and jump < 0.05, "%s %s: Lautstärke %.2f bis %.2f, größter Sprung %.3f" % [id, "Last" if gas > 0.5 else "Schub", low, high, jump]); _check(stretch < 2.05, "%s: Loops höchstens um %.2f gestimmt" % [id, stretch])
		if ex.has("turbo"):
			g.rpm = Drivetrain.LIMIT * 0.9
			for i in 120: s.update(0.016, g, 1.0, 50.0, 0, 0.0)
			var loud := _amp(s._x.turbo); _check(s._boost > 0.8 and loud > 0.03, "%s: Turbo pfeift, Ladedruck %.2f" % [id, s._boost]); s.update(0.016, g, 0.0, 50.0, 0, 0.0); _check(s._x.abblasen.playing and s._boost < 0.5, "%s: Ventil bläst beim Gaswegnehmen ab" % id)
		if ex.has("getriebe"): s.update(0.016, g, 0.0, 0.0, 0, 0.0); var still := _amp(s._x.getriebe); s.update(0.016, g, 0.0, 60.0, 0, 0.0); _check(still < 0.001 and _amp(s._x.getriebe) > 0.02, "%s: Getriebe heult nur in Fahrt" % id)
		if ex.has("klappern"):
			g.rpm = Drivetrain.LIMIT * 0.7; s.krank = 0.0; s.update(0.016, g, 1.0, 40.0, 0, 0.0); var healthy := _amp(s._x.klappern); s.krank = 1.0; var a0 := 9.0; var a1 := 0.0
			for i in 200:
				s.update(0.016, g, 1.0, 40.0, 0, 0.0); var a: float = 0.0
				for p: AudioStreamPlayer in s._banks[0][1]: a += _amp(p) ** 2
				if i > 30: a0 = minf(a0, sqrt(a)); a1 = maxf(a1, sqrt(a))
			_check(healthy < 0.001 and _amp(s._x.klappern) > 0.05 and a1 / a0 > 1.3, "%s: krank klappert und läuft unrund, Schwankung %.2f" % [id, a1 / a0]); s.krank = 0.0; s._run = 1.0
		s.fehlzuendung(); s.update(0.016, g, 1.0, 40.0, 0, 0.0); _check(s._kick > 0.0 and (not s._x.has("knall") or s._x.knall[0].playing or s._x.knall[1].playing), "%s: Fehlzündung knallt" % id)
		s.regen = 1.0; s.update(0.016, g, 0.0, 0.0, 0, 0.0); _check(s._x.regen.playing and _amp(s._x.regen) > 0.2, "%s: Regen" % id); s.wischer(); _check(s.anlasser(true) > 5.0 and s.anlasser(false) > 8.0, "%s: Anlasser" % id)
		var closed: bool = ex.get("kabine", 0.0) > 0.0; _check(AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index("Aussen"), 0) == closed and (s._wind.bus == "Aussen") == closed, "%s: %s" % [id, "geschlossen, Wind gedämpft" if closed else "offen, Wind wie aufgenommen"]); s.free()
	Wagen.waehle(was); print("TON OK" if bad == 0 else "TON FEHLER %d" % bad); get_tree().quit(bad)
