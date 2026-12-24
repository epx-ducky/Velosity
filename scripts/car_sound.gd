class_name CarSound extends Node
## Ton des eigenen Autos aus echten Aufnahmen (assets/audio, Quellen in CREDITS.md).
## Alle Motorloops laufen dauernd im selben Takt mit, hörbar sind nur die Nachbarn der aktuellen Drehzahl.

const DIR := "res://assets/audio/"
const LOAD: Array[int] = [4580, 5130, 5350, 6040, 6270, 6900]
const COAST: Array[int] = [4470, 5240, 5870, 6210, 6700]
const IDLE := 4000.0
const TOP := 9600.0

var rpm := IDLE
var _gas := 0.0
var _gear := 1
var _cut := 0.0
var _banks: Array = [] ## je Zustand: [Drehzahlen, Abspieler]
var _wind := _player("wind_loop", true)
var _tyre := _player("tyre_squeal_loop", true)
var _kerb := _player("kerb_loop", true)
var _pop := _player("crackle", false)
var _soft := _player("impact_light", false)
var _hard := _player("impact_heavy", false)


func _init() -> void:
	for b: Array in [["last", LOAD], ["schub", COAST]]:
		var list: Array[AudioStreamPlayer] = []
		for r: int in b[1]: list.append(_player("engine_%s_%05d" % [b[0], r], true))
		_banks.append([b[1], list])


func _ready() -> void:
	for p: AudioStreamPlayer in get_children():
		if (p.stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED: p.play()


func _player(file: String, loop: bool) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); var st: AudioStreamWAV = load(DIR + file + ".wav").duplicate(); p.stream = st; add_child(p)
	if loop: st.loop_mode = AudioStreamWAV.LOOP_FORWARD; st.loop_end = int(st.get_length() * st.mix_rate); p.volume_db = -80.0
	return p


static func _vol(p: AudioStreamPlayer, a: float) -> void: p.volume_db = linear_to_db(maxf(a, 0.0001))


func hit(strength: float) -> void:
	var p := _hard if strength > 0.5 else _soft; _vol(p, 0.3 + 0.7 * strength); p.play()


## rev 0..1 im Gang, squeal 0..1 Rutschen
func update(delta: float, rev: float, gear: int, gas: float, v: float, ground: int, squeal: float) -> void:
	if gear != _gear and v > 5.0:
		if gear > _gear: _cut = 0.05
		_vol(_pop, 0.30 if gear > _gear else 0.22); _pop.pitch_scale = randf_range(0.85, 1.15); _pop.play()
	_gear = gear; _cut = maxf(0.0, _cut - delta)
	rpm = lerpf(rpm, maxf(IDLE, rev * TOP) + (900.0 * gas if v < 5.0 else 0.0), 1.0 - exp(-delta * 24.0))
	_gas = move_toward(_gas, 0.0 if _cut > 0.0 else gas, delta * 14.0)
	var loud := 0.45 + 0.35 * (rpm - IDLE) / (TOP - IDLE)
	for k in 2:
		var rates: Array[int] = _banks[k][0]; var players: Array[AudioStreamPlayer] = _banks[k][1]; var side := sqrt(_gas) if k == 0 else 0.8 * sqrt(1.0 - _gas); var at := 0.0
		for i in rates.size() - 1: at += clampf(log(rpm / rates[i]) / log(float(rates[i + 1]) / rates[i]), 0.0, 1.0)
		for i in rates.size(): players[i].pitch_scale = rpm / rates[i]; _vol(players[i], side * loud * cos(minf(absf(at - i), 1.0) * PI * 0.5))
	_vol(_wind, (v / 95.0) ** 1.6 * 0.6); _wind.pitch_scale = 0.7 + v / 110.0
	_vol(_kerb, 0.35 if ground == Track.KERB and v > 4.0 else 0.0); _kerb.pitch_scale = clampf(v / 25.0, 0.3, 3.5)
	_vol(_tyre, squeal * 0.22)
