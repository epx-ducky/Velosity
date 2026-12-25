class_name CarSkin extends RefCounted
## Materialien eines Autos. Alle nutzen car.gdshader, nur die Art der Oberfläche unterscheidet sich.

const KINDS := {"paint": 0, "carbon": 1, "rubber": 2, "foam": 3, "suit": 3, "metal": 4, "tyre": 5, "helmet": 6, "visor": 7, "mirror": 8, "hub": 9, "halo": 10, "plastic": 10, "glass": 7}
const GEN := "res://assets/generated/"
const CODES := {"paint": 0, "carbon": 1, "rubber": 2, "foam": 3, "suit": 3, "metal": 4, "tyre": 5, "helmet": 6, "visor": 7, "glass": 7, "mirror": 8, "hub": 9, "plastic": 10, "plate": 11, "tail": 12, "halo": 13, "screen": 14, "lamp": 15} ## Art der Oberfläche in UV.x für car_quest.gdshader
static var quest := OS.has_feature("android") or "--quest" in OS.get_cmdline_user_args()

var mats: Array[ShaderMaterial] = []
var tyre: ShaderMaterial
var leds := ShaderMaterial.new()
var tail := StandardMaterial3D.new()
var named := {} ## Material je Oberfläche
var pane: ShaderMaterial ## Windschutzscheibe: Regen, Schmutz, Wischer
var lamp := StandardMaterial3D.new()
var _lack := {}
var tint: Array[Color] = [] ## Grundfarbe und Akzent, für abgerissene Teile


func _init(root: Node, night: bool, base: Color, accent: Color, lack := Wagen.lack()) -> void:
	tint = [base, accent]; _lack = lack; if not root.has_meta("gegner"): root.set_meta("arms", DriverArms.new(root)) # zusammengefasste Gegner der Quest halten das Lenkrad starr
	if quest and night: _quest(root, base, accent); return
	var made := {}; var sh: Shader = load("res://shaders/car.gdshader")
	for k: String in KINDS:
		var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("kind", KINDS[k]); m.set_shader_parameter("night", float(night)); for q: String in World.car_light: m.set_shader_parameter(q, World.car_light[q])
		m.set_shader_parameter("base", Vector3(base.r, base.g, base.b)); m.set_shader_parameter("accent", Vector3(accent.r, accent.g, accent.b))
		_fit(m)
		m.set_shader_parameter("tyre_tex", load(GEN + "tyre.png")); made[k] = m; mats.append(m)
	named = made; tyre = made.tyre; leds.shader = load("res://shaders/led.gdshader"); made["led"] = leds
	tail.albedo_color = Color(0.2, 0.0, 0.0); tail.emission_enabled = true; tail.emission = Color(1, 0.02, 0.01); tail.emission_energy_multiplier = 9.0; made["tail"] = tail
	_glass(night); made["scheibe"] = pane; made["lamp"] = lamp
	var scr := StandardMaterial3D.new(); scr.albedo_color = Color(0.004, 0.005, 0.008); scr.roughness = 0.15; made["screen"] = scr
	for n: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if night: n.layers = World.CARS
		for i in n.mesh.get_surface_count():
			var k := n.mesh.surface_get_material(i)
			if k: n.set_surface_override_material(i, made.hub if k.resource_name == "paint" and n.name.begins_with("wheel") else made.get(k.resource_name))


## Texturen und Maße der Fahrzeugklasse
func _fit(m: ShaderMaterial) -> void:
	for t: Array in [["livery", _lack.bild], ["livery_n", _lack.relief], ["logos", _lack.logos], ["detail", "detail"]]: m.set_shader_parameter(t[0], load(GEN + t[1] + ".png"))
	var c: Dictionary = Wagen.D.schnitt; var i: Dictionary = Wagen.D.get("innenspiegel", {"mitte": [0, 0], "groesse": [0, 0]}); var a: Dictionary = Wagen.D.spiegel
	m.set_shader_parameter("ends", float(_lack.enden)); m.set_shader_parameter("cut_front", Wagen.v3(c.vorn)); m.set_shader_parameter("rest_front", Wagen.v3(c.vorn_rest)); m.set_shader_parameter("cut_rear", Vector2(c.hinten[0], c.hinten[1])); m.set_shader_parameter("rest_rear", Wagen.v3(c.hinten_rest))
	m.set_shader_parameter("side_mirror", Vector4(a.mitte[0], a.mitte[1], a.groesse[0], a.groesse[1])); m.set_shader_parameter("mid_mirror", Vector4(i.mitte[0], i.mitte[1], i.groesse[0], i.groesse[1])); m.set_shader_parameter("fin", 1.0 if Wagen.ist("f1") else 0.0); m.set_shader_parameter("cabin", Wagen.D.get("innenlicht", 0.0)); m.set_shader_parameter("helm_at", Wagen.v3(Wagen.D.get("helm", [0, 0.795, 0.15])))


func _glass(night: bool) -> void:
	lamp.albedo_color = Color(0.8, 0.82, 0.85); lamp.emission_enabled = true; lamp.emission = Color(1.0, 0.96, 0.88); lamp.emission_energy_multiplier = 9.0 if World.car_light.get("sunlit", 0.0) < 0.5 else 2.5; lamp.roughness = 0.1
	pane = ShaderMaterial.new(); pane.shader = load("res://shaders/scheibe.gdshader"); pane.set_shader_parameter("dark", float(night)); pane.render_priority = 1
	for q: String in ["sky_top", "sky_hor", "sunlit"]: if World.car_light.has(q): pane.set_shader_parameter(q, World.car_light[q])


## Startnummern auf ihre Flächen. bare: ohne Schild, nur Ziffern
static func number(to: Node3D, n: int, accent: Color, bare := false) -> void:
	var m := StandardMaterial3D.new(); m.albedo_color = accent.linear_to_srgb(); m.roughness = 0.35; var dark := accent.get_luminance() > 0.3 and not bare
	for d: Dictionary in Wagen.D.nummern:
		var at := Wagen.schild(d); var p := Node3D.new(); p.name = "Nummer"; p.transform = at; p.position += at.basis.z * 0.009; to.add_child(p); var h: float = d.groesse[1]
		if not bare: var q := MeshInstance3D.new(); var f := QuadMesh.new(); f.size = Vector2(d.groesse[0], h); q.mesh = f; q.material_override = m; q.layers = World.CARS | 1; p.add_child(q)
		var l := Label3D.new(); l.text = str(n); l.font_size = 128; l.outline_size = 0; l.pixel_size = 0.0013 * h / 0.19; l.modulate = Color(0.02, 0.02, 0.03) if dark else Color.WHITE; l.shaded = true; l.double_sided = false; l.layers = World.CARS | 1; l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; l.position.z = 0.002; p.add_child(l)
		if bare: l.font = Look.bold


## Quest: möglichst wenige Materialien. Eigenes Auto: Hauptmaterial, Felgen, Helm, Reifen. Gegner (Netze aus tools/build_quest.gd): eins für alles.
func _quest(root: Node, base: Color, accent: Color) -> void:
	var sh: Shader = load("res://shaders/car_quest.gdshader"); var rival := root.has_meta("gegner"); var part := {}
	for k: String in ["main"] if rival else ["main", "hub", "helmet", "tyre"]:
		var m := ShaderMaterial.new(); m.shader = sh; part[k] = m; mats.append(m); m.set_shader_parameter("base", Vector3(base.r, base.g, base.b)); m.set_shader_parameter("accent", Vector3(accent.r, accent.g, accent.b))
		for q: String in World.car_light: m.set_shader_parameter(q, World.car_light[q])
		_fit(m); m.set_shader_parameter("digits", load(GEN + "digits.png"))
		m.set_shader_parameter("tyre_tex", load(GEN + "tyre.png"))
	for k: String in KINDS: named[k] = part.get(k, part.main)
	tyre = named.tyre; leds.shader = load("res://shaders/led.gdshader"); tail.albedo_color = Color(0.2, 0.0, 0.0); tail.emission_enabled = true; tail.emission = Color(1, 0.02, 0.01); _glass(true)
	for n: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not rival: n.mesh = merged(n.mesh, n.name.begins_with("wheel"))
		for i in n.mesh.get_surface_count(): n.set_surface_override_material(i, part.main if rival else {"led": leds, "tail": tail, "scheibe": pane}.get(n.mesh.surface_get_material(i).resource_name, part.get(n.mesh.surface_get_material(i).resource_name)))


static var _merged := {} ## fertige Netze, Schlüssel ist das Ausgangsnetz

## Oberflächen eines Netzes nach Material zusammenfassen, Art in UV.x
static func merged(mesh: Mesh, wheel := false) -> ArrayMesh:
	if _merged.has(mesh): return _merged[mesh]
	var groups := {}
	for i in mesh.get_surface_count():
		var k := mesh.surface_get_material(i).resource_name if mesh.surface_get_material(i) else "metal"; if wheel and k == "paint": k = "hub"
		var g: String = k if k in ["led", "tail", "scheibe"] else "helmet" if k == "helmet" else "tyre" if k == "tyre" else "hub" if wheel else "main"
		if not groups.has(g): groups[g] = []
		groups[g].append([mesh.surface_get_arrays(i), Transform3D.IDENTITY, CODES.get(k, 10)])
	var out := ArrayMesh.new()
	for g: String in groups:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, join(groups[g])); var m := StandardMaterial3D.new(); m.resource_name = g; out.surface_set_material(out.get_surface_count() - 1, m)
	_merged[mesh] = out; return out


## Hängt Netze aneinander. parts: [Arrays, Lage, Art oder -1 (UV bleibt)]
static func join(parts: Array) -> Array:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	for p: Array in parts:
		var a: Array = p[0]; var at := v.size(); var x: Transform3D = p[1]; var count: int = a[Mesh.ARRAY_VERTEX].size()
		if x == Transform3D.IDENTITY: v.append_array(a[Mesh.ARRAY_VERTEX]); n.append_array(a[Mesh.ARRAY_NORMAL])
		else: v.append_array(x * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)); n.append_array(Transform3D(x.basis.orthonormalized(), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		if p[2] >= 0: var u := PackedVector2Array(); u.resize(count); u.fill(Vector2(p[2], 0)); uv.append_array(u)
		else: uv.append_array(a[Mesh.ARRAY_TEX_UV])
		if a[Mesh.ARRAY_TEX_UV2]: uv2.append_array(a[Mesh.ARRAY_TEX_UV2])
		else: var u := PackedVector2Array(); u.resize(count); uv2.append_array(u)
		if a[Mesh.ARRAY_COLOR]: c.append_array(a[Mesh.ARRAY_COLOR])
		else: var w := PackedColorArray(); w.resize(count); w.fill(Color.WHITE); c.append_array(w)
		var old: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var from := ix.size(); ix.append_array(old)
		if at: for i in range(from, ix.size()): ix[i] += at
	var bones := PackedInt32Array(); var weights := PackedFloat32Array()
	if parts.all(func(p: Array) -> bool: return p[0][Mesh.ARRAY_BONES] != null): for p: Array in parts: bones.append_array(p[0][Mesh.ARRAY_BONES]); weights.append_array(p[0][Mesh.ARRAY_WEIGHTS]) # Arme mit Skelett
	var o := []; o.resize(Mesh.ARRAY_MAX); o[Mesh.ARRAY_VERTEX] = v; o[Mesh.ARRAY_NORMAL] = n; o[Mesh.ARRAY_TEX_UV] = uv; o[Mesh.ARRAY_TEX_UV2] = uv2; o[Mesh.ARRAY_COLOR] = c; o[Mesh.ARRAY_INDEX] = ix
	if bones: o[Mesh.ARRAY_BONES] = bones; o[Mesh.ARRAY_WEIGHTS] = weights
	return o


## Bremslicht
func brake(on: bool) -> void:
	tail.emission_energy_multiplier = (3.0 if on else 0.9) if quest else 26.0 if on else 7.0 # auf der Quest gibt es kein Überstrahlen, zu viel wird dort weiß
	if quest: named.paint.set_shader_parameter("brake", float(on))


## Lage auf der Strecke, damit sich die Lampenreihen im Lack mitbewegen.
func update(t: Track, s: float, x: float, speed: float) -> void:
	var i := int(s / t.length * t.n) % t.n; var r := Vector3(t.right[i].x, 0, t.right[i].y); var f := Vector3(r.z, 0, -r.x)
	var fr := Basis(r, Vector3.UP, f).transposed(); var gap: float = maxf(t.d.lamp_gap, 1.0); var high: float = t.info.masten.hoehe - 0.5 if t.info.masten else 21.5
	for m in mats: m.set_shader_parameter("frame", fr); m.set_shader_parameter("along", Vector4(fposmod(s, gap), x, gap, high))
	tyre.set_shader_parameter("blur", clampf(speed / 40.0, 0.0, 1.0))


func compound(kind: String) -> void: var c: Array = Pit.D.sorten[kind].farbe; tyre.set_shader_parameter("band", Vector3(c[0], c[1], c[2]))


## Fehlende Flügel und Räder zeigen
func wounds(c: Vehicle, wheels: Array[Node3D]) -> void:
	for m in mats: m.set_shader_parameter("broken", Vector3(c.wing[0], c.wing[1], c.wing[2]))
	for i in 4: wheels[i].visible = i != c.lost


## Arme des Fahrers zur Lage des Lenkrads stellen. pull: gezogene Schaltwippen links, rechts
static func arms(body: Node3D, steer: Node3D, pull := [0.0, 0.0]) -> void:
	(body.get_meta("arms") as DriverArms).pose(steer, pull)
