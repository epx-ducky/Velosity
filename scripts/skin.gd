class_name CarSkin extends RefCounted
## Materialien eines Autos. Alle nutzen car.gdshader, nur die Art der Oberfläche unterscheidet sich.

const KINDS := {"paint": 0, "carbon": 1, "rubber": 2, "foam": 3, "suit": 3, "metal": 4, "tyre": 5, "helmet": 6, "visor": 7, "mirror": 8, "hub": 9, "halo": 10, "plastic": 10, "glass": 7}
const GEN := "res://assets/generated/"

var mats: Array[ShaderMaterial] = []
var tyre: ShaderMaterial
var leds := ShaderMaterial.new()
var tail := StandardMaterial3D.new()
var tint: Array[Color] = [] ## Grundfarbe und Akzent, für abgerissene Teile


func _init(root: Node, night: bool, base: Color, accent: Color) -> void:
	tint = [base, accent]; var made := {}; var sh: Shader = load("res://shaders/car.gdshader")
	for k: String in KINDS:
		var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("kind", KINDS[k]); m.set_shader_parameter("night", float(night))
		m.set_shader_parameter("base", Vector3(base.r, base.g, base.b)); m.set_shader_parameter("accent", Vector3(accent.r, accent.g, accent.b))
		for t: String in ["livery", "livery_n", "detail"]: m.set_shader_parameter(t, load(GEN + t + ".png"))
		m.set_shader_parameter("tyre_tex", load(GEN + "tyre.png")); made[k] = m; mats.append(m)
	tyre = made.tyre; leds.shader = load("res://shaders/led.gdshader"); made["led"] = leds
	tail.albedo_color = Color(0.2, 0.0, 0.0); tail.emission_enabled = true; tail.emission = Color(1, 0.02, 0.01); tail.emission_energy_multiplier = 9.0; made["tail"] = tail
	var scr := StandardMaterial3D.new(); scr.albedo_color = Color(0.004, 0.005, 0.008); scr.roughness = 0.15; made["screen"] = scr
	for n: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if night: n.layers = World.CARS
		for i in n.mesh.get_surface_count():
			var k := n.mesh.surface_get_material(i)
			if k: n.set_surface_override_material(i, made.hub if k.resource_name == "paint" and n.name.begins_with("wheel") else made.get(k.resource_name))


## Lage auf der Strecke, damit sich die Lampenreihen im Lack mitbewegen.
func update(t: Track, s: float, x: float, speed: float) -> void:
	var i := int(s / t.length * t.n) % t.n; var r := Vector3(t.right[i].x, 0, t.right[i].y); var f := Vector3(r.z, 0, -r.x)
	var fr := Basis(r, Vector3.UP, f).transposed(); var gap: float = t.length / roundf(t.length / 54.0) * 2.0
	for m in mats: m.set_shader_parameter("frame", fr); m.set_shader_parameter("along", Vector4(fposmod(s, gap), x, gap, 21.5))
	tyre.set_shader_parameter("blur", clampf(speed / 40.0, 0.0, 1.0))


var _rest: Array[Vector3] = []


## Radwechsel: k von 0 bis 1, alte Räder nach außen, neue hinein
func change(wheels: Array[Node3D], k: float) -> void:
	if _rest.is_empty(): for w in wheels: _rest.append(w.position)
	var out := smoothstep(0.12, 0.45, k) * (1.0 - smoothstep(0.58, 0.9, k))
	for i in 4: wheels[i].position = _rest[i] + Vector3(-1.0 if i % 2 == 0 else 1.0, 0.0, 0.0) * out * 0.75; wheels[i].visible = out < 0.98


func compound(kind: String) -> void: var c: Array = Pit.D.sorten[kind].farbe; tyre.set_shader_parameter("band", Vector3(c[0], c[1], c[2]))


## Fehlende Flügel und Räder zeigen
func wounds(c: Vehicle, wheels: Array[Node3D]) -> void:
	for m in mats: m.set_shader_parameter("broken", Vector3(c.wing[0], c.wing[1], c.wing[2]))
	for i in 4: wheels[i].visible = i != c.lost


## Unterarme vom Ellbogen zum Handschuh ausrichten und strecken.
static func arms(body: Node3D, steer: Node3D) -> void:
	for a: Array in [["arm_l", -1.0], ["arm_r", 1.0]]:
		var arm: Node3D = body.find_child(a[0]); var wrist: Vector3 = steer.transform * Vector3(a[1] * 0.188, -0.040, 0.060); var d := wrist - arm.position
		arm.basis = Basis.looking_at(d.normalized(), Vector3.UP) * Basis.from_scale(Vector3(1, 1, d.length() / 0.26))
