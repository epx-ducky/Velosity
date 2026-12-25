class_name StoryTalk extends Node
## Alles, was gesprochen wird: Sätze aus data/story/*.json mit Stimme und Untertitel, dazu Musik und die Antworten des Spielers durch Nicken, Kopfschütteln oder Klopfen.
## Regel: Kein Gespräch wartet auf "weiter". Der Spieler hat immer etwas in der Hand oder fährt.

signal nodded
signal shook
signal knocked
signal never ## Szene wird gerade abgeräumt: hier endet jeder Satz

static var lines := {}
var ui: StoryUi
var fast := false ## Tests: ohne Wartezeit
var said: Array[String] = []
var listening := false ## Gesten zählen gerade
var speaker: Node3D ## wer gerade im Raum spricht
var knocks := 0
var _radio := AudioStreamPlayer.new()
var _music := AudioStreamPlayer.new()
var _knock := AudioStreamPlayer.new()
var _queue: Array = []
var _run := false
var _track := [] ## letzte Blickrichtungen des Headsets
var head: Node3D ## Headset, sonst null


static func buses() -> void:
	if AudioServer.get_bus_index("Motor") < 0: CarSound.new().free()
	if AudioServer.get_bus_index("Stimmen") < 0: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, "Stimmen")
	for b: String in ["Motor", "Effekte"]: AudioServer.set_bus_mute(AudioServer.get_bus_index(b), false)
	CarSound.levels()


static func sound(n: String) -> AudioStream: var p := "res://assets/audio/story/%s.ogg" % n; return load(p).duplicate() if ResourceLoader.exists(p) else null


func _init(u: StoryUi) -> void: ui = u


static func _load() -> void:
	if not lines.is_empty(): return
	for f in ResourceLoader.list_directory("res://data/story"):
		if f.get_extension() == "json": var d: Variant = Prefs.data("story/" + f.get_basename()); if d is Dictionary and d.has("saetze"): lines.merge(d.saetze)


static func text(id: String) -> String: _load(); return lines.get(id, ["", ""])[1]


func _ready() -> void:
	buses(); _load()
	for a: Array in [[_radio, "", "Stimmen", 0.0], [_music, "", "Stimmen", -7.0], [_knock, "klopfen", "Effekte", -3.0]]:
		var p: AudioStreamPlayer = a[0]; p.bus = a[2]; p.volume_db = a[3]; add_child(p); if a[1]: p.stream = sound(a[1])


## Ein Satz. by: Figur im Raum, sonst Funk im Helm. Sätze reihen sich ein, await wartet bis zum Ende.
func say(id: String, by: Node3D = null) -> void:
	if not is_inside_tree(): await never
	var me := [id]; _queue.append(me)
	while me in _queue and (_queue[0] != me or _run):
		await get_tree().process_frame
		if not is_inside_tree(): await never
	if me not in _queue: return # jemand ist dazwischengegangen
	_run = true; var l: Array = lines.get(id, ["", "[" + id + "]"]); said.append(id); ui.line(l[0], l[1]); var st := sound(id); var sec := st.get_length() if st else 1.2 + String(l[1]).length() * 0.055; speaker = by
	if by: by.say(st)
	else: _radio.stream = st; _radio.play()
	var t := 0.0
	while t < sec + 0.25 and me in _queue:
		await get_tree().process_frame
		if not is_inside_tree(): await never
		t += get_process_delta_time() * (40.0 if fast else 1.0)
	if by and is_instance_valid(by) and by.has_method("quiet"): by.quiet()
	speaker = null; ui.line("", ""); _run = false; _queue.erase(me)


## Dazwischenrufen: bricht alles ab, was gerade gesagt wird oder noch wartet
func cut(id: String) -> void: _queue.clear(); _radio.stop(); await say(id)


func quiet() -> bool: return _queue.is_empty()


## Antwort durch Geste: 1 = Nicken, -1 = Kopfschütteln, 0 = nichts getan. Schweigen ist auch eine Antwort.
func gesture(sec := 5.0) -> int:
	if fast: return 1
	var got := [0]; var yes := func() -> void: got[0] = 1
	var no := func() -> void: got[0] = -1
	listening = true; _track.clear(); ui.hint("Nicken oder den Kopf schütteln" if head else "%s nicken    %s Kopf schütteln" % ["J", "N"]); nodded.connect(yes); shook.connect(no); var t := 0.0
	while got[0] == 0 and t < sec: await get_tree().process_frame; t += get_process_delta_time()
	listening = false; ui.hint(""); nodded.disconnect(yes); shook.disconnect(no); return got[0]


## Wartet, bis der Spieler zweimal klopft. false = Zeit vorbei
func knock_back(sec := 12.0) -> bool:
	if fast: return true
	knocks = 0; ui.hint("Klopf zweimal zurück" + (": Hand an den Helm oder A" if head else ": zweimal Leertaste")); var t := 0.0
	while knocks < 2 and t < sec: await get_tree().process_frame; t += get_process_delta_time()
	ui.hint(""); return knocks >= 2


func knock() -> void: _knock.pitch_scale = 1.0; _knock.play()
## ein einzelner Klopfer des Spielers
func tap() -> void: knocks += 1; knocked.emit(); var p := AudioStreamPlayer.new(); p.stream = sound("klopfer"); p.bus = "Effekte"; add_child(p); p.play(); p.finished.connect(p.queue_free)


func music(n: String, sec := 3.0) -> void:
	if n: _music.stream = sound(n); _music.volume_db = -7.0; _music.play()
	else: create_tween().tween_property(_music, "volume_db", -60.0, sec)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_J: nodded.emit()
		elif e.physical_keycode == KEY_N: shook.emit()
		elif e.physical_keycode == KEY_SPACE: tap()
	elif e is InputEventJoypadButton and e.pressed:
		if e.button_index == JOY_BUTTON_A: tap()
		elif e.button_index == JOY_BUTTON_DPAD_UP or e.button_index == JOY_BUTTON_DPAD_DOWN: nodded.emit()
		elif e.button_index == JOY_BUTTON_DPAD_LEFT or e.button_index == JOY_BUTTON_DPAD_RIGHT: shook.emit()


## Kopfbewegung im Headset: zwei Wechsel der Richtung innerhalb von gut einer Sekunde
func _process(_delta: float) -> void:
	if head == null or not listening: return
	var e := head.transform.basis.get_euler(); _track.append(Vector2(e.x, e.y)); if _track.size() > 90: _track.pop_front()
	for axis in 2:
		var turns := 0; var from: float = _track[0][axis]; var way := 0.0
		for q: Vector2 in _track:
			var d := angle_difference(from, q[axis])
			if way == 0.0 and absf(d) > 0.10 or way != 0.0 and signf(d) != way and absf(d) > 0.10: way = signf(d); from = q[axis]; turns += 1
			elif way != 0.0 and signf(d) == way: from = q[axis]
		if turns >= 3: _track.clear(); (nodded if axis == 0 else shook).emit(); return
