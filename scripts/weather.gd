class_name Weather extends Node3D
## Wetter: fallender Regen, Gischt hinter allen Autos, Rücklichter mit Spiegelung, Blitz, Ton und das Wasser im Fahrmodell. Zahlen: data/wetter.json
## Himmel, Licht und Nebel stellt World.air() passend dazu ein, die nasse Straße rechnen die Shader aus wet_level.

static var D: Dictionary = Prefs.data("wetter").lagen
static var kind := "trocken"
static var murk := false ## schlechte Sicht: Rücklichter blinken wie bei Regen
var W: Dictionary = D.trocken ## Werte der laufenden Wetterlage
var world: World
var track: Track
var cars: Array[Vehicle] = [] ## erstes ist das eigene Auto
var veil := 0.0 ## Gischt vor den Augen, 0 freie Sicht bis 1 fast blind
var flash := 0.0 ## Helligkeit eines Blitzes
var clock := 0.0
var visor := Visor.new()
var own_spray := true ## eigene Fahne zeigen: in der Brille sieht sie niemand
var _ran := false
var _roof := Vector2.ZERO ## Tunnel: Anfang und Länge
var _cover := 0.0 ## 1 = Kopf unter dem Tunneldach
var _rain := MultiMeshInstance3D.new()
var _spray := MultiMeshInstance3D.new()
var _lights := MultiMeshInstance3D.new()
var _bolt := MeshInstance3D.new()
var _next := 0 ## nächster Platz im Ring der Wolken
var _left := {} ## Auto -> Meter bis zur nächsten Wolke
var _seen := {} ## Auto -> Lage im letzten Bild
var _drift := Vector3.ZERO
var _eye := Vector3.INF
var _storm := 6.0 ## Sekunden bis zum nächsten Blitz
var _pulse := PackedFloat32Array()
var _thunder: Array[AudioStreamPlayer] = []
var _late := -1.0 ## Sekunden bis zum Donner
var _patter := _loop("rain_loop")
var _hiss := _loop("spray_loop")
var _rng := RandomNumberGenerator.new() ## eigener Zufall, damit Rennen mit festem Startwert gleich bleiben
const BOX := Vector3(16, 11, 16)
const FALL := 9.5 ## m/s
const LAMPS := [[Vector3(0, 0.345, 2.74), 0.95, 1.0], [Vector3(-0.46, 0.80, 2.52), 0.55, 0.7], [Vector3(0.46, 0.80, 2.52), 0.55, 0.7]] ## Ort am Auto, Größe, Helligkeit: Heck und beide Seiten des Heckflügels


## Gewünschte Wetterlage: --wetter=<name> geht vor
static func chosen() -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--wetter=") and D.has(a.get_slice("=", 1)): return a.get_slice("=", 1)
	return Prefs.get_("wetter") if D.has(Prefs.get_("wetter")) else "trocken"


func setup(w: World) -> void:
	world = w; track = w.track; process_mode = PROCESS_MODE_ALWAYS; process_priority = 2; own_spray = not w.quest; _roof = w.roof(); _rng.seed = 11
	var low := 25 if w.quest else 0 # am Bildschirm muss alles nach post.gdshader kommen, in der Brille vor den Tafeln und der Blende (Vr.LAYER)
	add_child(visor); visor.setup(w.quest, 124 - low)
	var quad := QuadMesh.new(); quad.size = Vector2(1, 1); var drop := QuadMesh.new(); drop.size = Vector2(1, 1)
	_many(_rain, drop, 1300 if w.quest else 6000, "rain", 123 - low); _many(_spray, quad, 220 if w.quest else 1500, "spray", 122 - low); var big := QuadMesh.new(); big.size = Vector2(2, 2); _many(_lights, big, 40, "taillight", 121 - low, true)
	for i in _rain.multimesh.instance_count: _rain.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(_rng.randf(), _rng.randf(), _rng.randf())))
	_mat(_rain).set_shader_parameter("box", BOX); _mat(_spray).set_shader_parameter("tex", load(World.GEN + "spray.png")); _mat(_spray).set_shader_parameter("soft", float(not w.quest)); _calm()
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(6.0, 6.6, 8.0); m.disable_fog = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; _bolt.material_override = m; _bolt.visible = false; _bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_bolt)
	for i in 2: var p := AudioStreamPlayer.new(); p.stream = load(CarSound.DIR + "thunder_%d.wav" % (i + 1)); p.bus = "Effekte"; add_child(p); _thunder.append(p)
	add_child(_patter); add_child(_hiss)


static func _mat(n: GeometryInstance3D) -> ShaderMaterial: return n.material_override


func _many(n: MultiMeshInstance3D, mesh: Mesh, count: int, shader: String, order: int, custom := false) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = custom; mm.mesh = mesh; mm.instance_count = count; n.multimesh = mm; var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % shader); m.render_priority = order; n.material_override = m
	n.custom_aabb = AABB(Vector3.ONE * -9e3, Vector3.ONE * 18e3); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)


func _loop(file: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); var st: AudioStreamWAV = load(CarSound.DIR + file + ".wav").duplicate(); st.loop_mode = AudioStreamWAV.LOOP_FORWARD; st.loop_end = int(st.get_length() * st.mix_rate); p.stream = st; p.bus = "Effekte"; p.volume_db = -80.0; return p


## Alle Wolken löschen
func _calm() -> void:
	for i in _spray.multimesh.instance_count: _spray.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(-99, 0.01, 0), Vector3.ZERO), Vector3.ZERO))
	_next = 0; _left.clear(); _seen.clear(); veil = 0.0; visor.dry()


## Wetterlage einstellen: Fahrmodell, Himmel, Regen
func change(to: String) -> void:
	kind = to; W = D[to]; murk = W.nebel > 0.005; Tyres.water = W.wasser; track.speed = track.plan(); world.air(W); _calm(); _storm = 5.0; flash = 0.0; _pulse.clear(); _late = -1.0; _bolt.visible = false
	RenderingServer.global_shader_parameter_set("wet_level", W.wasser); RenderingServer.global_shader_parameter_set("rain_level", W.regen)
	_rain.visible = W.regen > 0.0; _spray.visible = W.wasser > 0.0; _rain.multimesh.visible_instance_count = int(_rain.multimesh.instance_count * W.regen)
	var c: Vector3 = world.haze(); RenderingServer.global_shader_parameter_set("wet_sky", c); _mat(_rain).set_shader_parameter("tone", c * 1.9); visor.tint(c); _mat(_spray).set_shader_parameter("tone", c); _mat(_lights).set_shader_parameter("tone", c)


## Rücklicht eines Autos, 0 bis 1. Wie in der Formel 1: auf Regenreifen und bei schlechter Sicht blinkt es dauernd, vier Mal je Sekunde,
## und beim Bremsen, wenn der Elektromotor Strom zurückholt, in jeder Wetterlage schnell. Auch mit Begrenzer in der Boxengasse blinkt es.
static func lamp(c: Vehicle, t: float) -> float:
	if c.out: return 0.0
	var shift := phase(c)
	if c.brake > 0.08 and c.vel.length() > 3.0: return 1.0 if fposmod(t * 9.0 + shift, 1.0) < 0.55 else 0.12
	if murk or Tyres.rainy(c.tyres.kind) or c.cap < 25.0 and c.cap > 0.0 and c.vel.length() > 3.0: return 1.0 if fposmod(t * 4.0 + shift, 1.0) < 0.5 else 0.0
	return 0.0


static func phase(c: Vehicle) -> float: return fposmod(c.get_instance_id() * 0.618034, 1.0)


func roofed(s: float) -> bool: return _roof.y > 0.0 and fposmod(s - _roof.x, track.length) < _roof.y


## Jedes Bild: eye = Kopf oder Kamera
func advance(delta: float, eye: Transform3D, seat: bool, inside := false) -> void:
	_ran = true; clock += delta; if clock > 3000.0: clock = 0.0; _calm()
	RenderingServer.global_shader_parameter_set("wet_time", clock)
	var own := cars[0]; var fast := (eye.origin - _eye) / maxf(delta, 1e-4) if _eye != Vector3.INF else Vector3.ZERO; _eye = eye.origin
	if fast.length() > 130.0: fast = Vector3.ZERO # Kamera ist gesprungen
	_cover = move_toward(_cover, float(seat and roofed(own.s)), delta * 5.0); _show_rain(delta, eye.origin, fast)
	if W.wasser > 0.0: for c in cars: _throw(c, delta, c == own, seat)
	_tail(); _blind(delta, own if seat else null); _lightning(delta, eye.origin)
	if seat: visor.advance(delta, W.regen * (1.0 - _cover), veil, own.vel.length(), inside, _glow(own))
	else: visor.visible = false
	var v := own.vel.length() if seat else 0.0; var open := (1.0 - 0.85 * _cover) * (1.0 if seat else 0.45); _sound(_patter, W.regen ** 0.6 * open * (0.55 + 0.35 * minf(v / 60.0, 1.0))); _sound(_hiss, W.wasser * (1.0 - _cover) * (minf(v / 85.0, 1.0) ** 1.4 * 0.62 + veil * 0.35)); _hiss.pitch_scale = 0.8 + minf(v / 90.0, 1.0) * 0.45


func _sound(p: AudioStreamPlayer, a: float) -> void:
	if a > 0.002 and not p.playing: p.play()
	elif a <= 0.002 and p.playing: p.stop()
	p.volume_db = linear_to_db(maxf(a, 0.0001))


## Führt niemand das Wetter weiter, ist Pause oder die Garage offen
func _process(_d: float) -> void:
	if not _ran: hush()
	_ran = false


func hush() -> void: _sound(_patter, 0.0); _sound(_hiss, 0.0); _eye = Vector3.INF


func _show_rain(delta: float, eye: Vector3, fast: Vector3) -> void:
	if not _rain.visible: return
	var fall := Vector3(1.6, -FALL, 0.9); _drift = (_drift + fall * delta).posmodv(BOX); var m := _mat(_rain); var ahead := fast.limit_length(1.0) * minf(fast.length() * 0.05, 4.0)
	m.set_shader_parameter("centre", eye + ahead + Vector3(0, 1.5, 0)); m.set_shader_parameter("drift", _drift); m.set_shader_parameter("rel", fall - fast); m.set_shader_parameter("strength", (0.75 + 0.25 * W.regen) * (1.0 - _cover))


## Gischt: alle paar Meter eine neue Wolke hinter den Hinterrädern, dazu feine Tropfen vom eigenen Vorderrad
func _throw(c: Vehicle, delta: float, own: bool, seat: bool) -> void:
	var now := c.global_transform; var was: Transform3D = _seen.get(c, now); _seen[c] = now; var v := c.vel.length(); var way := now.origin.distance_to(was.origin)
	if not c.visible or v < 9.0 or way > 12.0 or way <= 0.0 or c.ground == Track.GRAVEL or roofed(c.s): return
	var gap := 7.0 if world.quest else 3.2; var left: float = _left.get(c, 0.0) - way; var power: float = W.wasser * smoothstep(9.0, 65.0, v)
	while left <= 0.0:
		var f := clampf(1.0 + left / way, 0.0, 1.0); left += gap * (0.8 + 0.4 * _rng.randf()); var at := was.interpolate_with(now, f); var born := clock - delta * (1.0 - f); var run := Vector3(c.vel.x, 0, c.vel.y)
		if not own or own_spray or not seat:
			var sides: Array[float] = [-0.74, 0.74]; if world.quest: sides = [-0.62 if _next % 2 else 0.62]
			for x: float in sides: # zwei Fahnen von den Rädern, der Heckflügel zieht sie hoch
				_puff(at * Vector3(x, 0.35, 2.15), run * _rng.randf_range(0.42, 0.62) + Vector3.UP * (1.6 + v * 0.055) * _rng.randf_range(0.7, 1.3) + at.basis.x * (x * 0.9 + _rng.randf_range(-1.1, 1.1)), born, _rng.randf_range(1.1, 1.8) * (0.75 if world.quest else 1.0), _rng.randf_range(0.75, 1.15) * (1.7 if world.quest else 1.0), power * (1.0 if world.quest else 0.42), phase(c), 0.0)
			if not world.quest: _puff(at * Vector3(0, 0.30, 2.6), run * 0.72 + Vector3.UP * (0.6 + v * 0.02), born, 1.0, 1.0, power * 0.40, phase(c), 0.0) # aus dem Diffusor
		if own and seat and _next % 2 == 0: # vor dir: die Vorderräder werfen Wasser nach außen
			var x := 0.86 * (1.0 if _rng.randf() < 0.5 else -1.0); _puff(at * Vector3(x, 0.52, -1.75), run * 0.80 + Vector3.UP * _rng.randf_range(1.5, 4.0) + at.basis.x * signf(x) * _rng.randf_range(1.0, 3.5), born, 0.34, 0.20, power * 0.50, 0.0, 1.0)
	_left[c] = left


func _puff(at: Vector3, v: Vector3, born: float, life: float, size: float, power: float, beat: float, fine: float) -> void:
	_spray.multimesh.set_instance_transform(_next, Transform3D(Basis(v, Vector3(born, life, size), Vector3(power, beat, fine)), at)); _next = (_next + 1) % _spray.multimesh.instance_count


## Schein der Rücklichter und ihre Spiegelung auf der nassen Straße
func _tail() -> void:
	var mm := _lights.multimesh; var any := false
	for i in 8:
		var c: Vehicle = cars[i] if i < cars.size() else null; var on := lamp(c, clock) if c and c.is_visible_in_tree() else 0.0; any = any or on > 0.0
		var body := i * 5 + 4; var gloss: float = W.wasser * float(world.quest and c != null and c.is_visible_in_tree() and not roofed(c.s)) if c else 0.0 # Quest: gerechnete Spiegelung der Karosserie, am Bildschirm macht das SSR
		if gloss > 0.0: any = true; mm.set_instance_transform(body, Transform3D(c.global_basis, c.global_transform * Vector3(0, 0.30, 1.9))); mm.set_instance_custom_data(body, Color(gloss, 2.0, 0.30, _paint(c)))
		else: mm.set_instance_custom_data(body, Color(0, 0, 0))
		for k in 4:
			var j := i * 5 + k
			if on <= 0.0: mm.set_instance_custom_data(j, Color(0, 0, 0)); continue
			var l: Array = LAMPS[k % 3]
			if k == 3: # Spiegelung unter dem mittleren Licht
				mm.set_instance_transform(j, Transform3D(c.global_basis, c.global_transform * l[0])); mm.set_instance_custom_data(j, Color(on, 1.0, l[0].y))
			else: mm.set_instance_transform(j, Transform3D(c.global_basis, c.global_transform * l[0])); mm.set_instance_custom_data(j, Color(on * l[2], 0.0, l[1], l[0].y))
	_lights.visible = any; _mat(_lights).set_shader_parameter("veil", clampf(veil + W.wasser * 0.35 + float(murk) * 0.5, 0.0, 1.0))


## Wagenfarbe in einer Zahl: je drei Stellen für Rot, Grün und Blau zu 0 bis 7
static func _paint(c: Vehicle) -> float: var t: Color = (c.get("skin") as CarSkin).tint[0]; return roundf(sqrt(clampf(t.r, 0, 1)) * 7.0) + roundf(sqrt(clampf(t.g, 0, 1)) * 7.0) * 8.0 + roundf(sqrt(clampf(t.b, 0, 1)) * 7.0) * 64.0


## Dicht hinter anderen fährst du blind: je näher und je mehr auf einer Spur, desto dichter die Gischt
func _blind(delta: float, own: Vehicle) -> void:
	var sum := 0.0
	if own and W.wasser > 0.0:
		for c in cars:
			if c == own or not c.visible: continue
			var gap := wrapf(c.s - own.s, -track.length * 0.5, track.length * 0.5)
			if gap > 3.0 and gap < 120.0: sum += W.wasser * smoothstep(12.0, 60.0, c.vel.length()) * exp(-gap / 42.0) * smoothstep(3.0, 9.0, gap) * exp(-((c.x - own.x) / (2.2 + gap * 0.05)) ** 2)
	veil = lerpf(veil, minf(sum, 1.0) * (1.0 - _cover), 1.0 - exp(-delta * 3.0)); world.dim(veil)


## Rotes Licht des Autos voraus, das sich in den Tropfen auf dem Visier bricht
func _glow(own: Vehicle) -> float:
	var best := 0.0
	if veil < 0.02: return best
	for c in cars:
		var gap := wrapf(c.s - own.s, -track.length * 0.5, track.length * 0.5)
		if c != own and c.visible and gap > 3.0 and gap < 60.0: best = maxf(best, lamp(c, clock) * exp(-gap / 25.0))
	return best


## Blitz: zwei kurze, gedämpfte Pulse, Donner je nach Entfernung später
func _lightning(delta: float, eye: Vector3) -> void:
	if not W.has("blitz"): world.lit(0.0); return
	_storm -= delta; _late -= delta
	if _storm <= 0.0:
		_storm = _rng.randf_range(W.blitz[0], W.blitz[1]); var far := _rng.randf_range(700.0, 2400.0); _late = far / 700.0; _pulse = [0.0, 0.16 + _rng.randf() * 0.1]; _bolt.mesh = _zigzag(); var a := _rng.randf() * TAU; _bolt.global_position = Vector3(eye.x + cos(a) * far, 0, eye.z + sin(a) * far); _bolt.rotation.y = -a + PI * 0.5; _bolt.scale = Vector3.ONE * 1.0
	flash = move_toward(flash, 0.0, delta * 6.0); for i in _pulse.size(): _pulse[i] -= delta
	while _pulse and _pulse[0] <= 0.0: _pulse.remove_at(0); flash = 1.0 if _pulse else 0.6
	_bolt.visible = flash > 0.25; world.lit(flash * (1.0 - _cover))
	if _late <= 0.0 and _late > -1.0: _late = -2.0; var p := _thunder[_rng.randi() % 2]; p.volume_db = linear_to_db(0.9 - 0.5 * _cover); p.pitch_scale = _rng.randf_range(0.85, 1.05); p.play()


func _zigzag() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); _branch(st, Vector3(0, 900, 0), 14, 2.6); return st.commit()


func _branch(st: SurfaceTool, from: Vector3, steps: int, w: float) -> void:
	for i in steps:
		var to := from + Vector3(_rng.randf_range(-42, 42), -_rng.randf_range(45, 85), 0); var a := Vector3(w, 0, 0); var b := a * 0.9
		for p: Vector3 in [from - a, from + a, to + b, from - a, to + b, to - b]: st.add_vertex(p)
		if w > 1.5 and _rng.randf() < 0.3: _branch(st, to, 4, w * 0.45)
		from = to; w *= 0.96
