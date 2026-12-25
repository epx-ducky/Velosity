class_name Visor extends Node3D
## Wasser auf dem Helmvisier: Regen und Gischt sammeln sich, der Fahrtwind drückt sie nach außen weg, beim Beschleunigen am stärksten.
## Je Bild kommen nur die neuen Tropfen dazu, ihren Weg rechnet shaders/visor.gdshader. Zahlen: visier in data/wetter.json

static var D: Dictionary = Prefs.data("wetter").visier
var film := 0.0 ## Wasserfilm, 0 klar bis 1 voll
var flow := 0.0 ## Summe des Fahrtwinds, die alle Tropfen nach außen treibt
var wind := 0.0 ## Fahrtwind in diesem Moment
var red := 0.0
var _sag := 0.0
var _now := 0.0
var _due := 0.0
var _next := 0
var _was := 0.0 ## Tempo im letzten Bild
var _gain := 0.0 ## geglättete Beschleunigung
var _drops := MultiMeshInstance3D.new()
var _sheet := MeshInstance3D.new()
var _quest := false
var _rng := RandomNumberGenerator.new()


func setup(quest: bool, order: int) -> void:
	_quest = quest; _rng.seed = 23; _drops.multimesh = MultiMesh.new(); _drops.multimesh.transform_format = MultiMesh.TRANSFORM_3D; _drops.multimesh.mesh = QuadMesh.new(); _drops.multimesh.instance_count = 520 if quest else 1400; _drops.material_override = _shade("visor", order); _whole(_drops)
	_sheet.mesh = QuadMesh.new(); _sheet.material_override = _shade("visor_film", order if quest else order - 4); (_sheet.material_override as ShaderMaterial).set_shader_parameter("tex", load(World.GEN + "visor.png")); _whole(_sheet)
	dry()


func _shade(n: String, order: int) -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % n); m.render_priority = order; return m


func _whole(n: GeometryInstance3D) -> void: n.custom_aabb = AABB(Vector3.ONE * -9e3, Vector3.ONE * 18e3); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)


func _give(k: String, v: Variant) -> void:
	(_drops.material_override as ShaderMaterial).set_shader_parameter(k, v)
	(_sheet.material_override as ShaderMaterial).set_shader_parameter(k, v)


func tint(c: Vector3) -> void: _give("tone", c)


## Trockenes Visier
func dry() -> void:
	film = 0.0; flow = 0.0; wind = 0.0; red = 0.0; _sag = 0.0; _now = 0.0; _due = 0.0; _next = 0; _was = 0.0; _gain = 0.0; visible = false
	for i in _drops.multimesh.instance_count: _drops.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO))


## rain und mist: Regen und fremde Gischt 0 bis 1, v: Tempo in m/s, on: Blick durch das Visier
func advance(delta: float, rain: float, mist: float, v: float, on: bool, glow: float) -> void:
	if _now > 1800.0: dry()
	if rain <= 0.0 and mist <= 0.0 and film < 0.01 and _due == 0.0: visible = false; return
	visible = on; _now += delta; _gain = lerpf(_gain, clampf((v - _was) / maxf(delta, 1e-3), -40.0, 40.0), 1.0 - exp(-delta * 5.0)); _was = v
	wind = (v / D.wind) ** 2 * (1.0 + D.schub * clampf(_gain / 12.0, 0.0, 1.0)); flow += wind * delta; _sag += delta / (1.0 + wind * 6.0)
	film = clampf(film + (D.regen * rain + D.gischt * mist - film * (0.05 + D.klar * wind)) * delta, 0.0, 1.0); red = lerpf(red, glow, 1.0 - exp(-delta * 25.0))
	_due = minf(_due + (D.tropfen * rain * (1.0 + v / 15.0) * (0.45 if _quest else 1.0) + D.spritzer * mist * (0.8 if _quest else 1.0)) * delta, 40.0) if rain > 0.0 or mist > 0.0 else 0.0
	while _due >= 1.0: _due -= 1.0; _hit(mist)
	_give("flow", flow); _give("sag", _sag); _give("red", red); var m := _drops.material_override as ShaderMaterial; m.set_shader_parameter("now", _now); m.set_shader_parameter("wind", wind)
	_sheet.visible = film > 0.03; (_sheet.material_override as ShaderMaterial).set_shader_parameter("film", film)


func _hit(mist: float) -> void:
	var p := Vector2(_rng.randf_range(-1.45, 1.45), _rng.randf_range(-0.95, 1.0)); var size := lerpf(0.007, 0.042, _rng.randf() ** 3.0) * (1.0 + 0.35 * mist)
	if _quest and p.length() < 0.30: size *= 0.6 # Mitte des Blicks in der Brille ruhiger
	_drops.multimesh.set_instance_transform(_next, Transform3D(Basis(Vector3(p.x, p.y, size), Vector3(flow, _now, _rng.randf()), Vector3(_sag, 0, 0)), Vector3.ZERO)); _next = (_next + 1) % _drops.multimesh.instance_count
