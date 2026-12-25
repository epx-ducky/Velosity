class_name AltesKart extends Kart
## Das Leihkart aus Kapitel 1 als Kulisse: fährt ohne Strecke eine Kurve ab, mit Motor und drehenden Rädern. Nase nach -z.

signal da ## am Ende des Weges angekommen
const SITZ := Vector3(0, 0, 0.31) ## hier sitzt eine Figur mit der Haltung "kart"
var kurve: Curve3D
var gefahren := 0.0
var wunsch := 0.0 ## Tempo in m/s, bremst vor dem Ende von selbst
var tempo := 0.0
var motor := true
var halt := true ## am Ende anhalten
var _aus := 1.0
var _roll := 0.0
var _griff: Array[Node3D] = [null, null]


func _init(farbe: Color, nummer: int) -> void: super("", farbe, Color.WHITE, nummer); person.queue_free(); held = true


## Neuer Weg durch Punkte, sanft verbunden
func fahr(punkte: Array, v: float, anhalten := true, ab := -1.0) -> void:
	kurve = Curve3D.new(); kurve.bake_interval = 0.08; halt = anhalten
	for i in punkte.size(): var t: Vector3 = (punkte[mini(i + 1, punkte.size() - 1)] - punkte[maxi(i - 1, 0)]) * 0.5; var vor: float = punkte[i].distance_to(punkte[maxi(i - 1, 0)]); var nach: float = punkte[i].distance_to(punkte[mini(i + 1, punkte.size() - 1)]); t = t.normalized(); kurve.add_point(punkte[i], -t * vor * 0.36, t * nach * 0.36)
	gefahren = 0.0; wunsch = v; if ab >= 0.0: tempo = ab
	motor = true; _stell()


func rest() -> float: return kurve.get_baked_length() - gefahren if kurve else 0.0
func fahrer(m: Mensch) -> void:
	m.reparent(_body, false); m.transform = Transform3D(Basis.IDENTITY, SITZ); m.snap("kart"); var f := m.get_node_or_null("Fleck") as Node3D; if f: f.visible = false
	lenkt(m)
## Beide Hände ans Lenkrad
func lenkt(m: Mensch) -> void:
	for i in 2:
		var s := 1.0 if i else -1.0; if _griff[i] == null: _griff[i] = Node3D.new(); _steer.add_child(_griff[i]); _griff[i].transform = _rest.affine_inverse() * Transform3D(Mensch._hand_frame(Vector3(-0.15 * s, 0.35, -1.0), Vector3(-s, -0.1, -0.1)), Vector3(0.175 * s, 0.475, -0.155))
		m.reach(i, _griff[i], 0.72)
func koerper() -> Node3D: return _body
func lenkrad() -> Node3D: return _steer


func _stell() -> void:
	var a := kurve.sample_baked(gefahren, true); var n := kurve.sample_baked(minf(gefahren + 0.35, kurve.get_baked_length()), true); var h := kurve.sample_baked(maxf(gefahren - 0.35, 0.0), true); var d := n - h; position = a; if d.length() > 0.02: rotation.y = atan2(-d.x, -d.z)


func _pose(delta: float) -> void:
	if not is_inside_tree(): return
	_t += delta; var ziel := wunsch if kurve else 0.0; if kurve and halt: ziel = minf(ziel, sqrt(maxf(0.0, 2.0 * 2.6 * (rest() - 0.02))))
	throttle = clampf((ziel - tempo) * 0.7 + 0.15 * float(tempo > 1.0), 0.0, 1.0) if motor else 0.0; tempo = move_toward(tempo, ziel, delta * (4.0 if ziel > tempo else 7.0)); vel = Vector2(tempo, 0.0)
	if kurve and tempo > 0.0:
		var vorher := rotation.y; gefahren += tempo * delta; _roll += tempo * delta; _stell(); var kr := angle_difference(vorher, rotation.y) / maxf(tempo * delta, 0.001); _turn = lerpf(_turn, clampf(-kr * 1.1, -1.0, 1.0), 1.0 - exp(-delta * 9.0))
		if rest() < 0.03: tempo = 0.0; kurve = null; da.emit()
	var rau := 0.35 + 0.65 * minf(tempo / 8.0, 1.0); _aus = move_toward(_aus, float(motor), delta * 2.5)
	_body.position = Vector3(0, sin(_t * 71.0) * 0.0014 * rau * _aus, 0); _body.rotation = Vector3(sin(_t * 53.0) * 0.0012 * rau * _aus, 0, sin(_t * 61.0) * 0.0014 * rau * _aus); _steer.transform = _rest * Transform3D(Basis(Vector3.BACK if _rest.basis.z.z > 0.0 else Vector3.FORWARD, -_turn * LOCK), Vector3.ZERO)
	for i in 4: _wheels[i].basis = Basis(Vector3.UP, -_turn * 0.42 if i < 2 else 0.0) * Basis(Vector3.RIGHT, -_roll / (0.13 if i < 2 else 0.14))


func _noise(delta: float) -> void:
	super(delta); _tyre.volume_db = -80.0; if _aus < 0.99: for p: AudioStreamPlayer3D in [_load, _idle]: p.volume_db += linear_to_db(maxf(_aus * _aus, 0.00001)); p.pitch_scale *= 0.45 + 0.55 * _aus
