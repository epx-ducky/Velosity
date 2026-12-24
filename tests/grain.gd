extends Node
## Körnermotor: -- --novr --solo --test=grain. Umschalten im Menü, Tonfluss, Nachstimmung, Wiederholung, Klicks, Rechenzeit. Aussetzer zählen nur mit echtem Tontreiber (--audio-driver CoreAudio): der stumme von --headless holt größere Stücke, als vorgehalten werden.
var main: Node3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; var ok := true; var kinds := CarSound.choices(); print("GRAIN Auswahl ", kinds)
	await get_tree().create_timer(1.0).timeout
	for k: String in kinds.slice(1):
		var e := GrainEngine.new(k); e._movie = true; add_child(e); e._movie = false; e.stream_paused = true # ohne eigenen Füller, hier von Hand
		var t := Time.get_ticks_usec(); var worst := 0.0; var peak := 0.0; var jump := 0.0; var prev := 0.0; var repeat := 0; var was := -1; var n := 0; var quiet := 0
		for c in 6000: # rund 17 s: hochdrehen, Gaswechsel, Schub
			var s := fmod(c / 700.0, 1.0); e.on = s < 0.75 and c % 90 > 3; e.rpm = 4000.0 + 5600.0 * (s / 0.75 if s < 0.75 else (1.0 - s) / 0.25); e.level = 0.8
			var out := e._chunk(128); if c % 200 == 0: e.pop(0.3)
			if e._a != was: worst = maxf(worst, absf(e._r / e._g[e._a][1] - 1.0)); repeat += int(was >= 0 and e._g[was][4] == e._g[e._a][4]); was = e._a; n += 1
			var sum := 0.0
			for v in out: peak = maxf(peak, absf(v.x)); jump = maxf(jump, absf(v.x - prev)); prev = v.x; sum += v.x * v.x
			quiet += int(c > 20 and sum / 128.0 < 1e-5)
		var us := (Time.get_ticks_usec() - t) / (6000 * 128 / 44100.0) / 1000.0; var good := worst < 0.06 and repeat == 0 and peak < 1.0 and peak > 0.1 and is_finite(peak) and quiet == 0 and us < 200.0; ok = ok and good
		print("GRAIN %s: %d Körner gehört, größte Nachstimmung %.1f %%, Wiederholung %d, Spitze %.2f, größter Sprung %.2f, stille Stücke %d, %.0f ms Rechenzeit je Sekunde Ton (mit Prüfung) %s" % [k, n, worst * 100, repeat, peak, jump, quiet, us, "gut" if good else "FEHLER"]); e.queue_free()
	for k: String in kinds.slice(1) + ["B2"]: # über den Menüknopf
		main.menu.pause(); main.menu.settings(); var row: MenuRow = main.menu._list.get_node("motorsound")
		while CarSound.choice != k or not is_instance_valid(main.menu._demo): row.step(1)
		var loud := 0.0
		for _i in 40: await get_tree().create_timer(0.05).timeout; loud = maxf(loud, db_to_linear(AudioServer.get_bus_peak_volume_left_db(0, 0)))
		ok = ok and loud > 0.1; print("GRAIN Hörprobe %s: Spitze %.1f dB" % [k, linear_to_db(loud)]); main.menu.close(); await get_tree().create_timer(1.0).timeout
		var s: CarSound = main.car.sound; var loops := 0; var skips := s._grain._pb.get_skips() if s._grain else 0 # Aussetzer beim Laden zählen nicht
		await get_tree().create_timer(4.0).timeout; skips = (s._grain._pb.get_skips() if s._grain else 0) - skips
		for b: Array in s._banks:
			for p: AudioStreamPlayer in b[1]: loops += int(p.volume_db > -40.0)
		var good := CarSound.choice == k and (loops > 0 and s._grain == null if k == "B2" else loops == 0 and s._grain.sounding and s._grain._lv > 0.1 and (skips == 0 or AudioServer.get_driver_name() == "Dummy")); ok = ok and good
		print("GRAIN Menü -> %s, Loops hörbar %d, Aussetzer %s %s" % [CarSound.choice, loops, skips, "gut" if good else "FEHLER"])
	print("GRAIN ", "OK" if ok else "FEHLER"); get_tree().quit(0 if ok else 1)
