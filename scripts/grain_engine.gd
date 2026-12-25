class_name GrainEngine extends AudioStreamPlayer
## Motorton aus kurzen Körnern einer echten Aufnahme (tools/build_engine_d.py). Sucht laufend zufällig Körner nahe der
## Drehzahl, nie dasselbe kurz hintereinander, und blendet sie im Takt der Zündung über. Rechnet in einem eigenen Thread.

const FILES := {"E": "private_audio/engine_e"} ## .wav und .json, gekauft und deshalb nie im Spielpaket
const GAIN := {"E": 0.93} ## gleich laut wie B2
var kind: String
var rpm := 4000.0
var on := false ## Last oder Schub
var level := 0.0
var sounding := false
var _pops: Array[float] = []
var _lock := Mutex.new()
var _thread := Thread.new()
var _quit := false
var _movie := Engine.get_write_movie_path() != ""
var _pb: AudioStreamGeneratorPlayback
var _cap := 0
var _d: PackedFloat32Array = []
var _g: Array = [] ## Start, Drehzahl, Abtastwerte je Arbeitsspiel, 0 Last / 1 Schub, Stelle in der Aufnahme
var _follow: Array = []
var _pop_at: Array = []
var _sorted: Array = [[], []] ## Körner je Zustand nach Drehzahl
var _speeds: Array = [[], []]
var _cycles := 4
var _fade: PackedFloat32Array = []
var _rng := RandomNumberGenerator.new()
var _last: Array[int] = []
# laufendes Korn a, ausklingendes Korn b
var _a := -1
var _pa := 0.0
var _ea := 0.0
var _ga := 1.0
var _b := -1
var _pb_pos := 0.0
var _gb := 1.0
var _u := 1.0
var _r := 4000.0
var _lv := 0.0
var _pop_pos := -1
var _pop_end := 0
var _pop_amp := 0.0


## Wo der Klang liegt: im Projektordner, sonst auf der Brille im eigenen Ordner der App (tools/quest_motor_e.sh legt ihn dort ab). "" = nicht da
static func bank(k: String) -> String:
	var at: Array[String] = ["res://", "user://"]; if OS.has_feature("android"): at.append(OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS, false) + "/")
	for a in at:
		var b: String = a + FILES[k]
		if FileAccess.file_exists(b + ".json") and (ResourceLoader.exists(b + ".wav") or FileAccess.file_exists(b + ".wav")): return b
	return ""


func _init(k: String) -> void:
	kind = k; var gen := AudioStreamGenerator.new(); gen.mix_rate = 44100.0; gen.buffer_length = 0.12; stream = gen


func _ready() -> void:
	play(); _pb = get_stream_playback(); _cap = _pb.get_frames_available()
	if _movie: _read(); sounding = true
	else: _thread.start(_run)


func _exit_tree() -> void:
	_quit = true
	if _thread.is_started(): _thread.wait_to_finish()


func _process(delta: float) -> void:
	if _movie: _fill(2.0 * delta)


func pop(amp: float) -> void: _lock.lock(); _pops.append(amp); _lock.unlock()


func _run() -> void:
	_read(); sounding = true
	while not _quit: _fill(0.04); OS.delay_msec(3)


func _read() -> void:
	var at := bank(kind); var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(at + ".json"))
	var w: AudioStreamWAV = load(at + ".wav") if ResourceLoader.exists(at + ".wav") else AudioStreamWAV.load_from_file(at + ".wav", {"compress/mode": 0})
	assert(w.format == AudioStreamWAV.FORMAT_16_BITS, "unkomprimiert importieren"); var raw := w.data; var n := raw.size() / 2; _d.resize(n)
	for i in n: _d[i] = raw.decode_s16(i * 2) / 32768.0
	_g = j.grains; _follow = j.follow; _pop_at = j.pops; _cycles = int(j.cycles); _rng.randomize()
	for i in 258: _fade.append((minf(i, 256.0) / 256.0) ** 0.75)
	for i in _g.size(): _sorted[int(_g[i][3])].append(i)
	for k in 2:
		_sorted[k].sort_custom(func(x: int, y: int) -> bool: return _g[x][1] < _g[y][1])
		for i: int in _sorted[k]: _speeds[k].append(_g[i][1])


func _pick() -> int:
	var k := 0 if on else 1; var good: Array[int] = []
	if _a >= 0 and int(_g[_a][3]) == k:
		for i: int in _follow[_a]:
			if absf(_g[i][1] / _r - 1.0) < 0.03 and not _last.has(int(_g[i][4])): good.append(i)
	if good.size() < 3: # sonst die 16 nächsten nach Drehzahl
		good.clear(); var s: Array = _sorted[k]; var hi: int = _speeds[k].bsearch(_r); var lo := hi - 1
		for _i in 16:
			var up: bool = hi < s.size() and (lo < 0 or _speeds[k][hi] - _r < _r - _speeds[k][lo]); var c: int = s[hi] if up else s[lo]
			if up: hi += 1
			else: lo -= 1
			if not _last.has(int(_g[c][4])): good.append(c)
	var c: int = good[_rng.randi() % good.size()]; _last.append(int(_g[c][4]))
	if _last.size() > 5: _last.pop_front()
	return c


func _next() -> void:
	var over := 0.0 if _a < 0 else (_pa - _ea) / float(_g[_a][2]); _b = _a; _pb_pos = _pa; _gb = _ga
	_a = _pick(); var spc: float = _g[_a][2]; _pa = over * spc; _ea = _rng.randi_range(2, _cycles) * spc; _ga = _rng.randf_range(0.93, 1.07); _u = over if _b >= 0 else 1.0


func _fill(ahead: float) -> void:
	var need := int(ahead * 44100.0) - (_cap - _pb.get_frames_available())
	while need > 0 and _pb.can_push_buffer(128): need -= 128; _pb.push_buffer(_chunk(128))


func _chunk(n: int) -> PackedVector2Array:
	var out := PackedVector2Array(); out.resize(n); var d := _d; var fade := _fade
	_r += (clampf(rpm, 3600.0, 10200.0) - _r) * 0.3; var lv := _lv; _lv += (level * float(GAIN[kind]) - _lv) * 0.4; var dl := (_lv - lv) / n # etwa 8 ms geglättet
	_r *= 1.0 + _rng.randfn(0.0, 0.0006) # natürliche Unruhe
	if _a < 0: _next()
	if (int(_g[_a][3]) == 0) != on: _ea = minf(_ea, maxf(1.0, ceilf(_pa / _g[_a][2])) * float(_g[_a][2])) # Gaswechsel: am nächsten Arbeitsspiel
	if _pop_pos < 0:
		_lock.lock(); var amp: float = _pops.pop_front() if _pops else 0.0; _lock.unlock()
		if amp > 0.0: var c: Array = _pop_at[_rng.randi() % _pop_at.size()]; _pop_pos = int(c[0]); _pop_end = _pop_pos + int(c[1]); _pop_amp = amp
	var a0 := int(_g[_a][0]); var sa: float = _r / _g[_a][1]; var du: float = sa / _g[_a][2]; var b0 := 0; var sb := 0.0
	if _u < 1.0: b0 = int(_g[_b][0]); sb = _r / _g[_b][1]
	for i in n:
		var k := int(_pa); var x := d[a0 + k]; x = (x + (d[a0 + k + 1] - x) * (_pa - k)) * _ga; _pa += sa
		if _u < 1.0:
			k = int(_pb_pos); var y := d[b0 + k]; y = (y + (d[b0 + k + 1] - y) * (_pb_pos - k)) * _gb; _pb_pos += sb
			x = x * fade[int(_u * 256.0)] + y * fade[256 - int(_u * 256.0)]; _u += du
		x *= lv; lv += dl
		if _pop_pos >= 0:
			x += d[_pop_pos] * _pop_amp; _pop_pos += 1
			if _pop_pos >= _pop_end: _pop_pos = -1
		out[i] = Vector2(x, x)
		if _pa >= _ea: _next(); a0 = int(_g[_a][0]); sa = _r / _g[_a][1]; du = sa / _g[_a][2]; b0 = int(_g[_b][0]); sb = _r / _g[_b][1]
	return out
