extends Node
## Fährt eine Story-Fahrt mit dem Autopiloten bis zum nächsten Teil, ohne Bild:
## --headless --fixed-fps 60 res://scenes/main.tscn -- --novr --teil=k2_nacht --test=story_drive [--schnell] [--lupfen] [--grenze=400]
static var done := false ## nur einen Teil fahren, außer mit --weiter
var main: Node3D
var _t := 0.0
var _max := 420.0
var _from := 0.0
var _args := OS.get_cmdline_user_args()
var _id := ""
var _hit := false


func _ready() -> void:
	if done and not "--weiter" in _args or main.get("drama") == null: get_tree().quit(); set_process(false); return
	done = true; process_priority = -5; _id = StoryBook.now.id; 
	for a in _args:
		if a.begins_with("--grenze="): _max = float(a.get_slice("=", 1))
		elif a.begins_with("--ab="): _from = float(a.get_slice("=", 1))
	if "--kurz" in _args: StoryBook.now.runden = 1 # Finale: nur die letzte Runde
	await get_tree().process_frame; main.drama.talk.fast = "--schnell" in _args; main.car.autopilot = true; tree_exiting.connect(func() -> void: print("ENDE %s nach %.0f s, weiter mit %s, Stand %s" % [_id, _t, StoryBook.now.get("id", "-"), StorySave._v]))


func _process(delta: float) -> void:
	_t += delta; var d: StoryDrive = main.drama; if d == null or d.car == null: return
	if _from > 0.0 and d.car.gone > 40.0: # --ab=<Meter>: alle Autos nach vorn setzen, damit das Ende schnell kommt
		for v: Vehicle in main.field.cars: var g := v.gone; v.place(v.s + _from, v.x, v.vel.length()); v.gone = g + _from
		_from = 0.0
	var c := d.car; if _id in ["k2_nacht", "k3_probe", "k5_tormenta"] and d.elias.pilot.is_valid() and not "b2" in d.talk.said and not d._told.has("frei"): c.cap = maxf(d.elias.vel.length() + (d.ahead(d.elias) - 15.0) * 0.5, 5.0)
	elif _id in ["k3_probe"]: c.cap = INF
	if d._told.has("b2") or "b2" in d.talk.said and not "b3" in d.talk.said:
		c.autopilot = d.kmh() < 170.0
		if not c.autopilot: c.throttle = 0.0; c.brake = 1.0
	elif "--lupfen" in _args and (d._told.has("w9") or "w9" in d.talk.said): d._told.w9 = true; c.autopilot = false; c.throttle = 0.0; c.brake = 0.3
	else: c.autopilot = true
	if "--mensch" in _args and d.on_step.is_valid(): c.cap = c.track.speed[int(c.s / c.track.length * c.track.n) % c.track.n] * 0.93 # etwas langsamer als der perfekte Autopilot
	if fmod(_t, 20.0) < delta or c.out and not _hit:
		_hit = c.out; print("  %4.0f s  %5.0f m  %3.0f km/h  x %4.1f  Elias %4.0f m  '%s' '%s' schwarz %.1f raus %s G%d cap %.0f verbogen %.1f Boden %d pilot %s %s" % [_t, c.gone, d.kmh(), c.x, d.ahead(d.elias), d.ui._goal, d.ui._hud, d.ui.darkness, c.out, c.gears.gear, c.cap, c.bent, c.ground, c.pilot.is_valid(), " ".join(d.talk.said)]); d.talk.said.clear()
	if _t > _max: print("FEHLER hängt in ", _id); get_tree().quit(1)
