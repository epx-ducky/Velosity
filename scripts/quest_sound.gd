class_name QuestSound extends Node
## Nach dem Absetzen der Brille gilt die Tonausgabe von Android manchmal als gestartet, bleibt aber stumm. Sobald das Spiel wieder
## vorn ist, wird sie deshalb kurz angehalten und neu gestartet, und noch einmal, falls Godot danach keinen Ton mehr mischt.

const DUE: Array[float] = [1.0, 4.0] ## Sekunden nach der Rückkehr ins Spiel
const STALE := 0.5 ## so viele Sekunden ohne Mischen heißt: die Ausgabe steht

var kicks := 0 ## Neustarts der Ausgabe, für Test und Protokoll
var _t := -1.0 ## Sekunden seit der Rückkehr, negativ = nichts zu tun
var _step := 0
var _slept := false
var _off := false ## gerade angehalten


func _ready() -> void: process_mode = PROCESS_MODE_ALWAYS


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED: _slept = true; print("TON Spiel angehalten")


## Das Spiel hat in der Brille wieder das Bild
func back() -> void:
	if not _slept: return
	_slept = false; _t = 0.0; _step = 0; print("TON Rückkehr, letztes Mischen vor %.2f s" % AudioServer.get_time_since_last_mix())


func _process(delta: float) -> void:
	if _off: _off = false; _output("focusin"); print("TON Ausgabe neu gestartet"); return
	if _t < 0.0: return
	_t += delta
	if _t < DUE[_step]: return
	var idle := AudioServer.get_time_since_last_mix(); print("TON Prüfung %d, letztes Mischen vor %.2f s, stumm: %s" % [_step + 1, idle, AudioServer.is_bus_mute(AudioServer.get_bus_index("Motor"))])
	if _step == 0 or idle > STALE: kicks += 1; _off = true; _output("focusout")
	_step += 1
	if _step >= DUE.size(): _t = -1.0


## Godot hält die Ausgabe auf Android bei focusout an und startet sie bei focusin
func _output(call_: String) -> void:
	if not OS.has_feature("android"): return
	var lib := JavaClassWrapper.wrap("org.godotengine.godot.GodotLib")
	if lib: lib.call(call_)
	else: push_warning("TON GodotLib nicht gefunden")
