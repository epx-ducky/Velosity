class_name CarSound extends Node
## Ton des eigenen Autos aus echten Aufnahmen (assets/audio, Quellen in CREDITS.md).
## Alle Motorloops laufen dauernd im selben Takt mit, hörbar sind nur die Nachbarn der aktuellen Drehzahl.
## Welche Loops, steht im Block "ton" der Fahrzeugklasse (data/wagen). extra: Zusatztöne mit ihrer Lautstärke, was fehlt, gibt es nicht:
## getriebe (Heulen nach Tempo), turbo und abblasen (nach Gas), klappern (nach krank), knall (Fehlzündung), kabine (geschlossenes Auto: 0 bis 1)

const DIR := "res://assets/audio/"
const POPS := 0.65625 ## ab diesem Anteil von LIMIT knallt es im Schub
const NAMES := {"B2": "B2  V12", "E": "E  Rennmotor"}
static var choice := "B2" ## Motorsound der Formel 1: B2 = Loops, sonst Körner echter Aufnahmen
var krank := 0.0 ## 0 gesund bis 1 Wrack: läuft unrund und klappert
var regen := 0.0 ## Regen auf dem Dach, 0 bis 1
var _extra: Dictionary = Wagen.D.get("ton", {}).get("extra", {})
var _own := Wagen.ist("f1") ## nur die Formel 1 hat wählbare Motoren
var _x := {} ## Zusatztöne nach Namen
var _boost := 0.0 ## Ladedruck 0 bis 1
var _kick := 0.0 ## so lange setzt der Motor noch aus
var _run := 1.0 ## Rundlauf: 1 ruhig
var _run_to := 1.0
var _next_run := 0.0
var _grain: GrainEngine
var _gas := 0.0
var _banks: Array = [] ## je Zustand: [Drehzahlen, Abspieler]
var _wind := _player("wind_loop", true)
var _tyre := _player("tyre_squeal_loop", true)
var _kerb := _player("kerb_loop", true)
var _pop := _player("crackle", false)
var _thump := _make(func(t: float) -> float: return (sin(TAU * (55.0 * t + 55.0 / 30.0 * (1.0 - exp(-t * 30.0)))) + 0.35 * randf_range(-1, 1)) * exp(-t * 28.0) * 0.7, 0.2)
var _beep := _make(func(t: float) -> float: return signf(sin(TAU * 330.0 * t)) * 0.25 * float(fmod(t, 0.09) < 0.06), 0.18)
var _next_pop := 0.0
var _soft := _player("impact_light", false)
var _hard := _player("impact_heavy", false)


func _init() -> void:
	choice = Prefs.get_("motorsound") if Prefs.get_("motorsound") in choices() else "B2"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--motor=") and arg.substr(8) in choices(): choice = arg.substr(8)
	if AudioServer.get_bus_index("Motor") < 0: # etwas Raum um den Motor, Begrenzer gegen Übersteuern
		AudioServer.add_bus(); AudioServer.set_bus_name(1, "Motor"); var rv := AudioEffectReverb.new(); rv.room_size = 0.35; rv.damping = 0.6; rv.wet = 0.14; rv.dry = 1.0; rv.predelay_msec = 20.0; AudioServer.add_bus_effect(1, rv)
		AudioServer.add_bus(); AudioServer.set_bus_name(2, "Effekte"); var lim := AudioEffectHardLimiter.new(); lim.ceiling_db = -1.0; AudioServer.add_bus_effect(0, lim)
	if AudioServer.get_bus_index("Aussen") < 0: # Wind und Reifen, im geschlossenen Auto gedämpft; dazu Dröhnen der Karosserie auf "Motor"
		var at := AudioServer.bus_count; AudioServer.add_bus(); AudioServer.set_bus_name(at, "Aussen"); AudioServer.set_bus_send(at, "Effekte"); AudioServer.add_bus_effect(at, AudioEffectLowPassFilter.new())
		var body := AudioEffectEQ6.new(); body.set_band_gain_db(1, 3.0); body.set_band_gain_db(2, 1.5); AudioServer.add_bus_effect(AudioServer.get_bus_index("Motor"), body)
	var closed: float = _extra.get("kabine", 0.0); var out := AudioServer.get_bus_index("Aussen"); AudioServer.set_bus_effect_enabled(out, 0, closed > 0.0); (AudioServer.get_bus_effect(out, 0) as AudioEffectLowPassFilter).cutoff_hz = lerpf(12000.0, 1500.0, closed)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Motor"), 1, closed > 0.0)
	if closed > 0.0:
		for p: AudioStreamPlayer in [_wind, _tyre, _kerb]: p.bus = "Aussen"
	var ton: Dictionary = Wagen.D.ton
	for kind: String in ["last", "schub"]:
		var list: Array[AudioStreamPlayer] = []; var rates: Array[int] = []; rates.assign(ton[kind])
		for r in rates: list.append(_player("%s_%s_%05d" % [ton.datei, kind, r], true, "Motor"))
		_banks.append([rates, list])
	for k: String in ["getriebe", "turbo", "klappern"]:
		if _extra.has(k): _x[k] = _player("x_" + k, true)
	if _extra.has("abblasen"): _x.abblasen = _player("x_abblasen", false)
	if _extra.has("knall"): _x.knall = [_player("x_knall_1", false), _player("x_knall_2", false)]


func _ready() -> void:
	for p: AudioStreamPlayer in get_children():
		if (p.stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED: p.play()


func _player(file: String, loop: bool, bus := "Effekte") -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); var st: AudioStreamWAV = load(DIR + file + ".wav").duplicate(); p.stream = st; add_child(p)
	p.bus = bus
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
	for k: String in GrainEngine.BANK:
		if FileAccess.file_exists(GrainEngine.BANK[k] + ".json") and ResourceLoader.exists(GrainEngine.BANK[k] + ".wav") or FileAccess.file_exists(GrainEngine.BANK[k] + ".wav"): a.append(k)
	return a


## Körnermotor passend zur Auswahl, null bei B2 und solange er noch lädt
func _grains() -> GrainEngine:
	if not _own: return null
	if _grain and _grain.kind != choice: _grain.queue_free(); _grain = null
	if not _grain and choice != "B2": _grain = GrainEngine.new(choice); _grain.bus = "Motor"; add_child(_grain)
	return _grain if _grain and _grain.sounding else null


func shift(up: bool) -> void:
	if up: _blow()
	if _grain: _grain.pop(0.3 if up else 0.25); return # ohne gerechneten Schaltschlag
	_vol(_thump, 0.55 if up else 0.4); _thump.pitch_scale = randf_range(0.93, 1.07) * (1.0 if up else 0.88); _thump.play()


func deny() -> void: _vol(_beep, 0.5); _beep.play()


func hit(strength: float) -> void:
	var p := _hard if strength > 0.5 else _soft; _vol(p, 0.3 + 0.7 * strength); p.play()


## Fehlzündung: Schlag aus dem Auspuff, der Motor setzt dabei kurz aus
func fehlzuendung(strength := 1.0) -> void:
	_kick = randf_range(0.04, 0.16) * strength
	if not _x.has("knall"): _vol(_pop, 0.4 * strength); _pop.pitch_scale = randf_range(0.6, 0.9); _pop.play(); return
	var p: AudioStreamPlayer = _x.knall[randi() % 2]; _vol(p, float(_extra.knall) * strength * randf_range(0.8, 1.1)); p.pitch_scale = randf_range(0.85, 1.12); p.play()


## Anlasser: gut = springt sofort an (5,6 s), sonst dreht er lange, zündet fehl und fängt sich kaum (9,2 s). Gibt die Dauer zurück.
func anlasser(gut: bool) -> float: return _once("anlasser_gut" if gut else "anlasser_schlecht", 0.8)


## Ein Zug des Scheibenwischers
func wischer() -> void: _once("wischer", 0.35)


func _once(name_: String, vol: float) -> float:
	if not _x.has(name_): _x[name_] = _player("x_" + name_, false)
	var p: AudioStreamPlayer = _x[name_]; _vol(p, vol); p.play(); return p.stream.get_length()


## Abblasventil: Gas weg bei Ladedruck
func _blow() -> void:
	if not _x.has("abblasen") or _boost < 0.45: return
	var p: AudioStreamPlayer = _x.abblasen; _vol(p, float(_extra.abblasen) * _boost); p.pitch_scale = randf_range(0.92, 1.08); p.play(); _boost *= 0.35


## Zusatztöne der Fahrzeugklasse
func _extras(delta: float, rpm: float, gas: float, v: float) -> void:
	if _x.has("getriebe"): _vol(_x.getriebe, float(_extra.getriebe) * clampf(v / 25.0, 0.0, 1.0) * (0.48 + 0.52 * _gas)); _x.getriebe.pitch_scale = 0.35 + v / 42.0
	if _x.has("klappern"): _vol(_x.klappern, float(_extra.klappern) * krank * (0.33 + 0.67 * clampf(v / 60.0, 0.0, 1.0)) * randf_range(0.85, 1.0)); _x.klappern.pitch_scale = 0.85 + v / 300.0
	if _x.has("turbo"):
		var want := gas * clampf((rpm / Drivetrain.LIMIT - 0.3) / 0.5, 0.0, 1.0)
		if gas < 0.05: _blow()
		_boost = lerpf(_boost, want, 1.0 - exp(-delta * (4.6 if want > _boost else 12.0))); _vol(_x.turbo, float(_extra.turbo) * _boost ** 1.5); _x.turbo.pitch_scale = 0.55 + 0.75 * _boost
	if regen > 0.0 and not _x.has("regen"): _x.regen = _player("x_regen", true); _x.regen.play()
	if _x.has("regen"): _vol(_x.regen, 0.55 * regen * (1.0 if _extra.has("kabine") else 0.6))


## squeal 0..1 Rutschen
func update(delta: float, g: Drivetrain, gas: float, v: float, ground: int, squeal: float) -> void:
	var rpm := g.rpm; _kick -= delta; var on := gas if g.cut <= 0.0 and g.bounce <= 0.0 and _kick <= 0.0 else 0.0
	_gas = move_toward(_gas, on, delta * (30.0 if on < _gas else 18.0))
	_next_pop -= delta # Knallen im Schub
	if gas < 0.05 and rpm > Drivetrain.LIMIT * POPS and _next_pop < 0.0: 
		_next_pop = randf_range(0.05, 0.35)
		if _grain: _grain.pop(randf_range(0.1, 0.35))
		else: _vol(_pop, randf_range(0.06, 0.2)); _pop.pitch_scale = randf_range(0.7, 1.2); _pop.play()
	var loud := 0.8 * (0.75 + 0.45 * (rpm - Drivetrain.IDLE) / (Drivetrain.LIMIT - Drivetrain.IDLE))
	if krank > 0.0: # unrunder Lauf: einzelne Zündungen fehlen
		_next_run -= delta
		if _next_run < 0.0: _next_run = 0.045; _run_to = randf_range(1.0 - 0.5 * krank, 1.0)
		_run = move_toward(_run, _run_to, delta * 12.0); loud *= _run; rpm *= 1.0 - 0.03 * krank * (1.0 - _run)
	_extras(delta, rpm, gas, v)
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
