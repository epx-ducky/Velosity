class_name Kart extends Vehicle
## Leihkart mit Fahrer: gleiches Fahrmodell wie die Rennwagen, aber leicht, ohne Gänge und ohne Totalschaden. Fahrer am Computer lenken sich selbst.

const EYE := Vector3(0, 0.80, 0.30) ## Augen des Kindes im Sitz
const LOCK := 1.15 ## sichtbarer Lenkeinschlag in Bogenmaß
var who := ""
var person: Person
var me := false
var go := false
var skill := 0.9
var power := 1.0
var lane := 0.0 ## eigene Vorliebe neben der Ideallinie
var others: Array = [] ## Karts, denen es ausweicht
var bot := true
var limit := INF ## Tempo, das der Fahrer sich selbst setzt
var buzz := Vector3.ZERO
var colour := Color.WHITE
var _plan: PackedFloat32Array
var _off := 0.0
var _body: Node3D
var _steer: Node3D
var _rest: Transform3D
var _wheels: Array[Node3D] = []
var _turn := 0.0
var _stand := 0.0 ## so lange will ein Fahrer schon los und kommt nicht weg
var _sway := 0.0
var _load: AudioStreamPlayer3D
var _idle: AudioStreamPlayer3D
var _tyre: AudioStreamPlayer3D
var _rev := 0.0
var _gas := 0.0
var _t := 0.0


func _init(name_: String, paint: Color, suit: Color, number: int, tall := 0.80, head := "") -> void:
	who = name_; colour = paint; boxes = [[-0.93, 0.93, 0.62]]; nose = 0.93; edge = 0.85; hold_flat = 15.5; hold_wing = 0.0; air = 0.0036
	_body = load("res://assets/generated/kart.glb").instantiate(); add_child(_body); _steer = _body.find_child("steer"); _rest = _steer.transform
	for w: String in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]: _wheels.append(_body.find_child(w))
	_paint(paint, number); person = Person.new(suit, tall, head); person.base = PackedVector3Array(); _body.add_child(person)
	_load = _sound("kart_last"); _idle = _sound("kart_leer"); _tyre = _sound("tyre_squeal_loop", "res://assets/audio/")


func _paint(c: Color, number: int) -> void:
	var mats := {}
	for a: Array in [["lack", c, 0.0, 0.28], ["lack2", c.lerp(Color(0.95, 0.93, 0.88), 0.86), 0.0, 0.32], ["metal", Color(0.05, 0.05, 0.055), 0.55, 0.42], ["chrome", Color(0.62, 0.62, 0.64), 0.95, 0.26], ["guss", Color(0.33, 0.33, 0.34), 0.7, 0.55], ["blech", Color(0.42, 0.42, 0.42), 0.8, 0.45], ["plastik", Color(0.035, 0.035, 0.04), 0.0, 0.55], ["schwarz", Color(0.03, 0.03, 0.03), 0.0, 0.5], ["sitz", Color(0.05, 0.05, 0.055), 0.0, 0.38], ["griff", Color(0.028, 0.028, 0.03), 0.0, 0.85], ["reifen", Color(0.035, 0.034, 0.034), 0.0, 0.92], ["felge", Color(0.60, 0.60, 0.61), 0.85, 0.34], ["rot", Color(0.55, 0.04, 0.03), 0.2, 0.4], ["rost", Color(0.24, 0.13, 0.08), 0.5, 0.8], ["tank", Color(0.72, 0.68, 0.58), 0.0, 0.45], ["pedal", Color(0.45, 0.45, 0.46), 0.8, 0.4]]:
		var m := StandardMaterial3D.new(); m.albedo_color = a[1]; m.metallic = a[2]; m.roughness = a[3]; mats[a[0]] = m
		if a[0] in ["lack", "lack2"]: m.clearcoat_enabled = not CarSkin.quest; m.clearcoat = 0.7; m.clearcoat_roughness = 0.12
		if not CarSkin.quest and a[0] in ["lack", "lack2", "reifen", "metal", "blech", "sitz", "plastik", "griff"]: # Kratzer, Staub und Abrieb
			m.detail_enabled = true; m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX; m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * 1.3; m.roughness_texture = load("res://assets/generated/detail.png"); m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN; m.roughness = minf(a[3] * 1.6, 1.0); m.detail_enabled = false
	for n: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		for i in n.mesh.get_surface_count(): n.set_surface_override_material(i, mats.get(n.mesh.surface_get_material(i).resource_name.get_slice(".", 0), mats.metal))
	for a: Array in [[Vector3(0, 0.40, -0.548), Vector3(0.18, PI, 0), 0.0011], [Vector3(-0.625, 0.165, 0.0), Vector3(0, -PI * 0.5, 0), 0.0009], [Vector3(0.625, 0.165, 0.0), Vector3(0, PI * 0.5, 0), 0.0009]]:
		var l := Label3D.new(); l.text = str(number); l.font = Look.bold; l.font_size = 150; l.outline_size = 0; l.pixel_size = a[2]; l.modulate = Color(0.05, 0.05, 0.06) if a[0].x == 0.0 or c.get_luminance() > 0.45 else Color(0.95, 0.94, 0.9); l.shaded = true; l.position = a[0]; l.rotation = a[1]; l.double_sided = false; _body.add_child(l)


func _sound(file: String, dir := "res://assets/audio/story/") -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new(); var st: AudioStreamWAV = load(dir + file + ".wav").duplicate(); st.loop_mode = AudioStreamWAV.LOOP_FORWARD; st.loop_end = int(st.get_length() * st.mix_rate)
	p.stream = st; p.bus = "Motor" if file.begins_with("kart") else "Effekte"; p.unit_size = 3.2; p.max_distance = 160.0; p.volume_db = -80.0; p.position = Vector3(0.3, 0.3, 0.4); p.attenuation_filter_cutoff_hz = 9000.0; add_child(p); return p


func setup(t: Track, s_: float, x_: float) -> void:
	track = t; tyres.fill(90.0); _plan = track.plan(lane, skill, 0.52); place(s_, x_); _pose(1.0)


func _ready() -> void:
	for p in [_load, _idle, _tyre]: p.play(randf() * 1.5)


func place(at_s: float, at_x := 0.0, v := 0.0) -> void: super(at_s, at_x, v); _off = 0.0; _turn = 0.0; _rev = 0.0; _pose(1.0)


# ------------------------------------------------------------ Fahren
func max_yaw(v: float) -> float: return minf(maxf(v, 0.4) / 3.7, hold(v) / maxf(v, 3.0))
func hold(_v: float) -> float: return hold_flat * grip_k


func drive(dt: float, vl: float, mu: float) -> float:
	var v := absf(vl); var a := throttle * minf(6.2 * mu, 56.0 * power / maxf(v, 1.5))
	if brake > 0.0:
		if v > 0.05: a -= signf(vl) * minf(brake * 9.5 * mu, v / dt)
		elif throttle < 0.05 and me: a = -1.5 * brake
	if me and brake > 0.4 and vl < 0.3 and throttle < 0.05: a = -2.2 if vl > -2.0 else 0.0 # rückwärts vom Reifenstapel weg
	return a


## Karts haben rundum Stoßfänger: es rumst, aber nichts bricht
func _hurt(dv: float, _toward: Vector2) -> void: if dv > 1.2: broke.emit("funken", Vector3(0, 0.15, -0.9), dv)


func think(dt: float) -> void:
	if not go: throttle = 0.0; brake = 0.6; steer = 0.0; return
	var i := int(s / track.length * track.n); var want: float = minf(_plan[(i + 3) % track.n], limit); var aim := lane; var v := vel.length()
	for o: Kart in others:
		if o == self: continue
		var gap := wrapf(o.s - s, -track.length * 0.5, track.length * 0.5); var side := o.x - x
		if gap > -1.7 and gap < 1.9 and absf(side) < 1.9: aim = _off - signf(side) * 1.2 # nebeneinander Platz lassen
		elif gap >= 1.9 and gap < 3.0 + v * 0.45 and absf(side) < 1.4 and v > o.vel.length() - 0.6:
			aim = (o.x - track.at(track.d.line, s)) + (1.75 if o.x < 0.0 else -1.75)
			if gap < 2.7: want = minf(want, o.vel.length() + (gap - 2.2) * 1.5)
	_off = move_toward(_off, clampf(aim, -2.6, 2.6), dt * 2.6); _follow(want)


## Wie Vehicle.follow, aber mit dem kurzen Blick eines Karts
func _follow(want: float) -> void:
	var v := vel.length(); var look := 2.4 + v * 0.30; var at := s + look; var to3 := track.point(at, clampf(track.at(track.d.line, at) + _off, -track.half + edge, track.half - edge)); var to := Vector2(to3.x - position.x, to3.z - position.z)
	steer = clampf(2.0 * sin(angle_difference(yaw, to.angle())) * v / maxf(to.length(), 0.5) / max_yaw(v), -1.0, 1.0); throttle = clampf((want - v) * 0.9, 0.0, 1.0); brake = clampf((v - want) * 0.6, 0.0, 1.0)


func step(dt: float) -> void:
	if bot and not held:
		think(dt); _stand = _stand + dt if go and throttle > 0.3 and vel.length() < 0.6 else 0.0
		if _stand > 2.5: _stand = 0.0; place(s, clampf(x, -1.5, 1.5), 1.5) # hängt am Reifenstapel: schiebt sich zurück auf die Strecke
	super(dt)


# ------------------------------------------------------------ Bild und Ton
func _process(delta: float) -> void: _pose(delta); _noise(delta)


func _pose(delta: float) -> void:
	if track == null: return
	var f := Vector2.from_angle(yaw); var fw := Vector3(f.x, 0, f.y); var rt := Vector3(-f.y, 0, f.x); _t += delta
	var high := func(d: Vector3) -> float: var q := track.locate(Vector2(position.x + d.x, position.z + d.z), int(s / track.length * track.n)); return track.height(q.x, q.y)
	level(delta, (rt * 1.1 + Vector3.UP * (high.call(rt * 0.55) - high.call(rt * -0.55))).cross(fw * 1.04 + Vector3.UP * (high.call(fw * 0.52) - high.call(fw * -0.52))).normalized())
	var v := vel.length(); var rough: float = [0.35, 1.0, 1.5, 2.2, 0.4][ground] * minf(v / 14.0, 1.0); _shake = move_toward(_shake, 0.0, delta * 3.0)
	for i in 3: buzz[i] = (sin(_t * (67.0 + 11.0 * i)) * 0.6 + sin(_t * (103.0 - 19.0 * i) + i) * 0.4) * (rough + 0.10) + randf_range(-1, 1) * _shake * 2.0
	_body.position = Vector3(0, buzz.y * 0.0022, 0); _body.rotation = Vector3(buzz.z * 0.0018, 0, buzz.x * 0.0022)
	_turn = lerpf(_turn, steer * lerpf(1.0, 0.45, minf(v / 25.0, 1.0)), 1.0 - exp(-delta * 14.0)); _steer.transform = _rest * Transform3D(Basis(Vector3.UP, -_turn * LOCK), Vector3.ZERO)
	for i in 4: _wheels[i].basis = Basis(Vector3.UP, -_turn * 0.42 if i < 2 else 0.0) * Basis(Vector3.RIGHT, -_spin * 0.36 / (0.13 if i < 2 else 0.14))
	_sway = lerpf(_sway, clampf(yaw_rate * v / 15.0, -1.0, 1.0), 1.0 - exp(-delta * 7.0))
	if is_inside_tree(): person.show_pose(Person.seated(person.man.transform.affine_inverse() * _steer.transform.orthonormalized(), throttle, brake, _sway))


func _noise(delta: float) -> void:
	var v := vel.length(); var rpm := maxf(1700.0 + 900.0 * _gas * float(v < 3.0), 1500.0 + v * 185.0); _rev = lerpf(_rev, rpm, 1.0 - exp(-delta * 9.0)); _gas = move_toward(_gas, throttle, delta * 7.0)
	for a: Array in [[_load, sqrt(_gas) * 0.9], [_idle, sqrt(1.0 - _gas) * 0.55]]: a[0].pitch_scale = clampf(_rev / 3000.0, 0.4, 2.6); a[0].volume_db = linear_to_db(maxf(a[1] * (0.42 if me else 0.8), 0.0001))
	var skid := clampf(absf(yaw_rate) / maxf(max_yaw(v), 0.1) - 0.86, 0.0, 0.14) * 7.0 if v > 7.0 else 0.0; _tyre.volume_db = linear_to_db(maxf(skid * 0.16 * float(ground == Track.ROAD), 0.0001)); _tyre.pitch_scale = 1.25
