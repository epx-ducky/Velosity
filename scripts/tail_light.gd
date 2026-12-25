class_name TailLight extends MeshInstance3D
## Lichthof der Rücklichter und Scheinwerfer eines Gegners, ein Zeichenaufruf. Orte: data/wagen, "ruecklichter" und "scheinwerfer"; die Formel 1 hat keine.

var _mat := ShaderMaterial.new()
var _on := 0.0


static func make(to: Node3D) -> TailLight:
	var t := TailLight.new(); var red: Array = Wagen.D.get("ruecklichter", []); var white: Array = Wagen.D.get("scheinwerfer", []); to.add_child(t); if red.is_empty() and white.is_empty(): return t
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Array in red + white:
		var back := p in red
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]: st.set_uv(c); st.set_normal(Vector3(0, 0, 1 if back else -1)); st.set_color(Color(1.0, 0.045, 0.02) if back else Color(1.0, 0.95, 0.85)); st.add_vertex(Wagen.v3(p))
	t.mesh = st.commit(); t._mat.shader = load("res://shaders/ruecklicht.gdshader"); t.material_override = t._mat; t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; t.custom_aabb = AABB(Vector3(-3, -1, -4), Vector3(6, 4, 8)); t.power(0.35 if World.car_light.get("sunlit", 0.0) > 0.5 else 1.0); return t


## Helligkeit, 1 = Nacht
func power(much: float) -> void: _mat.set_shader_parameter("power", much)


func shine(on: bool) -> void: if float(on) != _on: _on = float(on); _mat.set_shader_parameter("brake", _on)
