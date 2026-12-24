extends SceneTree
## Netze für die Quest: Gegner in drei Stufen (rival_quest.scn), Mechaniker (crew_quest.res) und Palmen (palms_quest.res).
## Nach Änderungen an car_quest.glb, crew.glb oder palms.glb neu bauen: sh tools/run.sh --headless --xr-mode off -s tools/build_quest.gd
const GEN := "res://assets/generated/"


func _init() -> void: _cars(); _crew(); _palms(); quit()


## Vereinfacht auf höchstens want Dreiecke und wirft unbenutzte Punkte weg
func _slim(a: Array, want: int, bones := false) -> Array:
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", 0); im.generate_lods(60.0, 60.0, [])
	var sizes := []
	var best: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in im.get_surface_lod_count(0):
		var l := im.get_surface_lod_indices(0, i)
		sizes.append(l.size() / 3)
		if best.size() / 3 > want and l.size() / 3 >= want * 0.6: best = l
	print("  ", (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, " -> ", best.size() / 3, "  (Ziel ", want, ") ", sizes)
	var map := {}; var ix := PackedInt32Array(); var keep := PackedInt32Array()
	for i in best:
		if not map.has(i): map[i] = keep.size(); keep.append(i)
		ix.append(map[i])
	var o := []; o.resize(Mesh.ARRAY_MAX); o[Mesh.ARRAY_INDEX] = ix; var count: int = a[Mesh.ARRAY_VERTEX].size()
	for k in Mesh.ARRAY_MAX:
		if k == Mesh.ARRAY_INDEX or a[k] == null or a[k].size() == 0: continue
		var w: int = a[k].size() / count; var r: Variant = a[k].duplicate(); r.resize(keep.size() * w)
		for i in keep.size(): for q in w: r[i * w + q] = a[k][keep[i] * w + q]
		o[k] = r
	return o


func _named(a: Array) -> ArrayMesh: var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m


func _add(root: Node3D, name_: String, m: Mesh, from: float, to: float) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.name = name_; n.mesh = m; n.visibility_range_begin = from; n.visibility_range_end = to; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(n); n.owner = root; return n


func _cars() -> void:
	var lib: Node3D = load(GEN + "car_quest.glb").instantiate(); var body := []; var all := []; var root := Node3D.new(); root.name = "gegner"; var wheels := {}
	for n: MeshInstance3D in lib.find_children("*", "MeshInstance3D", true, false):
		var x := Transform3D.IDENTITY; var p: Node = n
		while p != lib: x = (p as Node3D).transform * x; p = p.get_parent()
		var wheel := n.name.begins_with("wheel"); var parts := []
		for i in n.mesh.get_surface_count():
			var k := n.mesh.surface_get_material(i).resource_name; if wheel and k == "paint": k = "hub"
			if k == "led": k = "plastic"
			var a := n.mesh.surface_get_arrays(i); a[Mesh.ARRAY_BONES] = null; a[Mesh.ARRAY_WEIGHTS] = null # Arme in Ruhehaltung, Hände am geraden Lenkrad
			parts.append([a, Transform3D.IDENTITY if wheel else x, CarSkin.CODES.get(k, 10)])
		if wheel:
			wheels[n.name] = [CarSkin.join(parts), x]
			# In der fernen Stufe steckt das Rad am Auto: Seitenwand rechnet mit Radmitte, daher nur dunkler Gummi
			for q: Array in parts: all.append([q[0], x, 2])
		else: body.append_array(parts); all.append_array(parts)
	for b: Basis in [Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -PI * 0.5 - 0.17), Basis(Vector3.UP, PI * 0.5), Basis(Vector3.UP, -PI * 0.5)]: # Nummernschilder
		var nose := absf(b.z.y) > 0.5; var q := QuadMesh.new(); q.size = Vector2(0.21 if nose else 0.29, 0.19); var a := q.get_mesh_arrays(); a[Mesh.ARRAY_TEX_UV2] = a[Mesh.ARRAY_TEX_UV]; a[Mesh.ARRAY_COLOR] = null
		body.append([a, Transform3D(b, (Vector3(0, 0.525, -1.95) if nose else Vector3(0, 0.86, 1.73)) + b.z * 0.011), CarSkin.CODES.plate])
	print("Gegner"); var full := CarSkin.join(body); _add(root, "nah", _named(_slim(full, 15000)), 0.0, 16.0); _add(root, "mittel", _named(_slim(full, 6000)), 16.0, 55.0); _add(root, "fern", _named(_slim(CarSkin.join(all), 1500)), 55.0, 0.0)
	for w: String in wheels: _add(root, w, _named(_slim(wheels[w][0], 700)), 0.0, 55.0).transform = wheels[w][1]
	var s := PackedScene.new(); s.pack(root); print(error_string(ResourceSaver.save(s, GEN + "rival_quest.scn", ResourceSaver.FLAG_COMPRESS))); lib.free(); root.free()


func _crew() -> void:
	print("Mechaniker"); var lib: Node3D = load(GEN + "crew.glb").instantiate(); var m := (lib.find_child("mechaniker") as MeshInstance3D).mesh; ResourceSaver.save(_named(_slim(m.surface_get_arrays(0), 1600)), GEN + "crew_quest.res", ResourceSaver.FLAG_COMPRESS); lib.free()


func _palms() -> void:
	print("Palmen"); var lib: Node3D = load(GEN + "palms.glb").instantiate()
	for i in 2: ResourceSaver.save(_named(_slim((lib.find_child("palm%d" % i) as MeshInstance3D).mesh.surface_get_arrays(0), 420)), GEN + "palm%d_quest.res" % i, ResourceSaver.FLAG_COMPRESS)
	lib.free()
