class_name CarSound extends Node
## Ton des eigenen Autos aus echten Aufnahmen (assets/audio, Quellen in CREDITS.md).
## Alle Motorloops laufen dauernd im selben Takt mit, hörbar sind nur die Nachbarn der aktuellen Drehzahl.

const DIR := "res://assets/audio/"
const LOAD: Array[int] = [4580, 5130, 5350, 6040, 6270, 6900]
const COAST: Array[int] = [4470, 5240, 5870, 6210, 6700]
const NAMES := {"B2": "B2  V12", "E": "E  Rennmotor"}
static var choice := "B2" ## Motorsound: B2 = Loops, sonst Körner echter Aufnahmen
var _grain: GrainEngine
var _gas := 0.0
var _banks: Array = [] ## je Zustand: [Drehzahlen, Abspieler]
var _wind := _player("wind_loop", true)
var _tyre := _player("tyre_squeal_loop", true)
var _kerb := _player("kerb_loop", true)
var _pop := _player("crackle", false)
var _thump := _make(func(t: float) -> float: return (sin(TAU * (55.0 * t + 55.0 / 30.0 * (1.0 - exp(-t * 30.0)))) + 0.35 * randf_range(-1, 1)) * exp(-t * 28.0) * 0.7, 0.2)
var _beep := _make(func(t: float) -> float: return signf(sin(TAU * 330.0 * t)) * 0.25 * float(fmod(t, 0.09) < 0.06), 0.18)
var _ready_tone := _make(func(t: float) -> float: return sin(TAU * 1250.0 * t) * 0.22 * minf(1.0, minf(t, 0.13 - t) * 200.0), 0.13) ## Heckflügel darf auf
var _flap_tone := _make(func(t: float) -> float: return (randf_range(-1, 1) * 0.5 + sin(TAU * 210.0 * t)) * exp(-t * 60.0) * 0.6 + randf_range(-1, 1) * 0.10 * sin(PI * minf(t / 0.22, 1.0)), 0.22) ## Schlag der Klappe und kurzes Rauschen
var _next_pop := 0.0
var _soft := _player("impact_light", false)
var _hard := _player("impact_heavy", false)


func _init() -> void:
	if OS.has_feature("android"): print("TON Motorsounds: ", choices(), ", eigene Dateien nach ", OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS, false), "/private_audio")
	if OS.has_feature("android") and "E" in choices() and not Prefs.get_("motor_e_neu"): Prefs.put("motor_e_neu", true); Prefs.put("motorsound", "E") # auf die Brille kopiert, also gewollt: beim ersten Mal gleich wählen
	choice = Prefs.get_("motorsound") if Prefs.get_("motorsound") in choices() else "B2"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--motor=") and arg.substr(8) in choices(): choice = arg.substr(8)
	if AudioServer.get_bus_index("Motor") < 0: # etwas Raum um den Motor, Begrenzer gegen Übersteuern
		AudioServer.add_bus(); AudioServer.set_bus_name(1, "Motor"); var rv := AudioEffectReverb.new(); rv.room_size = 0.35; rv.damping = 0.6; rv.wet = 0.14; rv.dry = 1.0; rv.predelay_msec = 20.0; AudioServer.add_bus_effect(1, rv)
		AudioServer.add_bus(); AudioServer.set_bus_name(2, "Effekte"); var lim := AudioEffectHardLimiter.new(); lim.ceiling_db = -1.0; AudioServer.add_bus_effect(0, lim)
	for b: Array in [["last", LOAD], ["schub", COAST]]:
		var list: Array[AudioStreamPlayer] = []
		for r: int in b[1]: list.append(_player("engine_b_%s_%05d" % [b[0], r], true))
		_banks.append([b[1], list])


func _ready() -> void:
	for p: AudioStreamPlayer in get_children():
		if (p.stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED: p.play()


func _player(file: String, loop: bool) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); var st: AudioStreamWAV = load(DIR + file + ".wav").duplicate(); p.stream = st; add_child(p)
	p.bus = "Motor" if file.begins_with("engine") else "Effekte"
	if loop: st.loop_mode = AudioStreamWAV.LOOP_FORWARD; st.loop_end = int(st.get_length() * st.mix_rate); p.volume_db = -80.0
	return p


static func _vol(p: AudioStreamPlayer, a: float) -> void: p.volume_db = linear_to_db(maxf(a, 0.0001))


## Kurzer erzeugter Ton
func _make(f: Callable, sec: float) -> AudioStreamPlayer: var p := tone(f, sec); p.bus = "Effekte"; add_child(p); return p


static func tone(f: Callable, sec: float) -> AudioStreamPlayer:
	var st := AudioStreamWAV.new(); st.format = AudioStreamWAV.FORMAT_16_BITS; st.mix_rate = 24000; var b := PackedByteArray(); b.resize(int(sec * 24000) * 2)
	for i in b.size() / 2: b.encode_s16(i * 2, int(clampf(f.call(i / 24000.0), -1.0, 1.0) * 32000.0))
	st.data = b; var p := AudioStreamPlayer.new(); p.stream = st; return p


## Lautstärken aus den Einstellungen, 100 = wie aufgenommen
static func levels() -> void:
	for a: Array in [["Master", "laut_gesamt"], ["Motor", "laut_motor"], ["Effekte", "laut_effekte"]]: AudioServer.set_bus_volume_db(AudioServer.get_bus_index(a[0]), linear_to_db(maxf((Prefs.get_(a[1]) / 100.0) ** 1.6, 0.00001)))


## Wählbare Motorsounds, Namen in NAMES. E (gekaufte Sounds) gibt es nur, wenn die Dateien lokal da sind.
static func choices() -> Array[String]:
	var a: Array[String] = ["B2"]
	for k: String in GrainEngine.FILES: if GrainEngine.bank(k): a.append(k)
	return a


## Körnermotor passend zur Auswahl, null bei B2 und solange er noch lädt
func _grains() -> GrainEngine:
	if _grain and _grain.kind != choice: _grain.queue_free(); _grain = null
	if not _grain and choice != "B2": _grain = GrainEngine.new(choice); _grain.bus = "Motor"; add_child(_grain)
	return _grain if _grain and _grain.sounding else null


func shift(up: bool) -> void:
	if _grain: _grain.pop(0.3 if up else 0.25); return # ohne gerechneten Schaltschlag
	_vol(_thump, 0.55 if up else 0.4); _thump.pitch_scale = randf_range(0.93, 1.07) * (1.0 if up else 0.88); _thump.play()


func deny() -> void: _vol(_beep, 0.5); _beep.play()


func ready_beep() -> void: _vol(_ready_tone, 0.6); _ready_tone.play()


func flap(open: bool) -> void: _vol(_flap_tone, 0.5); _flap_tone.pitch_scale = 1.15 if open else 0.85; _flap_tone.play()


func hit(strength: float) -> void:
	var p := _hard if strength > 0.5 else _soft; _vol(p, 0.3 + 0.7 * strength); p.play()


## squeal 0..1 Rutschen
func update(delta: float, g: Drivetrain, gas: float, v: float, ground: int, squeal: float) -> void:
	var rpm := g.rpm; var on := gas if g.cut <= 0.0 and g.bounce <= 0.0 else 0.0
	_gas = move_toward(_gas, on, delta * (30.0 if on < _gas else 18.0))
	_next_pop -= delta # Knallen im Schub
	if gas < 0.05 and rpm > 6300.0 and _next_pop < 0.0: 
		_next_pop = randf_range(0.05, 0.35)
		if _grain: _grain.pop(randf_range(0.1, 0.35))
		else: _vol(_pop, randf_range(0.06, 0.2)); _pop.pitch_scale = randf_range(0.7, 1.2); _pop.play()
	var loud := 0.8 * (0.75 + 0.45 * (rpm - Drivetrain.IDLE) / (Drivetrain.LIMIT - Drivetrain.IDLE))
	var gr := _grains()
	if gr: gr.rpm = rpm; gr.on = on > 0.35; gr.level = loud * (0.8 + 0.2 * _gas if on > 0.35 else 1.0)
	for k in 2:
		var rates: Array[int] = _banks[k][0]; var players: Array[AudioStreamPlayer] = _banks[k][1]; var side := 0.0 if gr else sqrt(_gas) if k == 0 else sqrt(1.0 - _gas); var at := 0.0
		for i in rates.size() - 1: at += clampf(log(rpm / rates[i]) / log(float(rates[i + 1]) / rates[i]), 0.0, 1.0)
		for i in rates.size(): players[i].pitch_scale = rpm / rates[i]; _vol(players[i], side * loud * cos(minf(absf(at - i), 1.0) * PI * 0.5))
	var t := Time.get_ticks_msec() * 0.001; var gust := sin(t * 2.3) * 0.5 + sin(t * 5.1 + 1.0) * 0.3 + sin(t * 9.7) * 0.2 # Böen am Helm
	var fast := v / 95.0; _vol(_wind, fast ** 1.7 * 0.72 * (1.0 + 0.16 * gust * minf(fast, 1.0))); _wind.pitch_scale = 0.7 + v / 100.0 + 0.03 * gust
	_vol(_kerb, 0.35 if ground == Track.KERB and v > 4.0 else 0.0); _kerb.pitch_scale = clampf(v / 25.0, 0.3, 3.5)
	_vol(_tyre, squeal * 0.22)
