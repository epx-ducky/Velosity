extends SceneTree
## Netze für die Quest: Gegner jeder Fahrzeugklasse in drei Stufen (rival_quest.scn, f2_gegner_quest.scn, gt3_gegner_quest.scn; nur eine: -- --nur=gt3), Mechaniker (crew_quest.res) und Palmen (palms_quest.res).
## Nach Änderungen an car_quest.glb, f2_quest.glb, gt3_quest.glb, crew.glb oder palms.glb neu bauen: sh tools/run.sh --headless --xr-mode off -s tools/build_quest.gd
const GEN := "res://assets/generated/"


func _init() -> void:
	var only := ""; for a in OS.get_cmdline_user_args(): if a.begins_with("--nur="): only = a.get_slice("=", 1)
	for k: String in ["f1", "f2", "gt3"]: if only in ["", k]: Wagen.waehle(k); _cars()
	if only == "": _crew(); _palms()
	quit()


## Dreiecke weg, die ganz in einem Kasten liegen
func _outside(a: Array, box: AABB) -> Array:
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var keep := PackedInt32Array()
	for i in range(0, ix.size(), 3): if not (box.has_point(v[ix[i]]) and box.has_point(v[ix[i + 1]]) and box.has_point(v[ix[i + 2]])): keep.append_array(ix.slice(i, i + 3))
	a[Mesh.ARRAY_INDEX] = keep; return a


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
	var lib: Node3D = load(GEN + "%s.glb" % Wagen.D.modell.quest).instantiate(); Wagen.ruesten(lib, true); var room: Array = Wagen.D.get("innenraum", []); var body := []; var all := []; var root := Node3D.new(); root.name = "gegner"; var wheels := {}
	for n: MeshInstance3D in lib.find_children("*", "MeshInstance3D", true, false):
		var x := Transform3D.IDENTITY; var p: Node = n
		while p != lib: x = (p as Node3D).transform * x; p = p.get_parent()
		if room and n.name in ["steer", "arm_l", "arm_r", "helmet", "paddle_l", "paddle_r"]: continue # hinter dunklen Scheiben sieht man sie nicht
		var wheel := n.name.begins_with("wheel"); var parts := []
		for i in n.mesh.get_surface_count():
			var k := n.mesh.surface_get_material(i).resource_name; if wheel and k == "paint": k = "hub"
			if k == "led": k = "plastic"
			var a := n.mesh.surface_get_arrays(i); a[Mesh.ARRAY_BONES] = null; a[Mesh.ARRAY_WEIGHTS] = null # Arme in Ruhehaltung, Hände am geraden Lenkrad
			if room and k not in ["paint", "glass"]: a = _outside(a, AABB(Wagen.v3(room[0]), Wagen.v3(room[1])))
			parts.append([a, Transform3D.IDENTITY if wheel else x, CarSkin.CODES.get(k, 10)])
		if wheel:
			wheels[n.name] = [CarSkin.join(parts), x]
			# In der fernen Stufe steckt das Rad am Auto: Seitenwand rechnet mit Radmitte, daher nur dunkler Gummi
			for q: Array in parts: all.append([q[0], x, 2])
		else: body.append_array(parts); all.append_array(parts)
	for d: Dictionary in Wagen.D.nummern: # Nummernschilder
		var at := Wagen.schild(d); at.origin += at.basis.z * 0.011; var q := QuadMesh.new(); q.size = Vector2(d.groesse[0], d.groesse[1]); var a := q.get_mesh_arrays(); a[Mesh.ARRAY_TEX_UV2] = a[Mesh.ARRAY_TEX_UV]; a[Mesh.ARRAY_COLOR] = null; body.append([a, at, CarSkin.CODES.plate])
	print("Gegner ", Wagen.id); var full := CarSkin.join(body); _add(root, "nah", _named(_slim(full, 15000)), 0.0, 16.0); _add(root, "mittel", _named(_slim(full, 6000)), 16.0, 55.0); _add(root, "fern", _named(_slim(CarSkin.join(all), 1500)), 55.0, 0.0)
	for w: String in wheels: _add(root, w, _named(_slim(wheels[w][0], 700)), 0.0, 55.0).transform = wheels[w][1]
	var s := PackedScene.new(); s.pack(root); print(error_string(ResourceSaver.save(s, GEN + Wagen.D.modell.gegner_quest + ".scn", ResourceSaver.FLAG_COMPRESS))); lib.free(); root.free()


func _crew() -> void:
	print("Mechaniker"); var lib: Node3D = load(GEN + "crew.glb").instantiate(); var m := (lib.find_child("mechaniker") as MeshInstance3D).mesh; ResourceSaver.save(_named(_slim(m.surface_get_arrays(0), 1600)), GEN + "crew_quest.res", ResourceSaver.FLAG_COMPRESS); lib.free()


func _palms() -> void:
	print("Palmen"); var lib: Node3D = load(GEN + "palms.glb").instantiate()
	for i in 2: ResourceSaver.save(_named(_slim((lib.find_child("palm%d" % i) as MeshInstance3D).mesh.surface_get_arrays(0), 420)), GEN + "palm%d_quest.res" % i, ResourceSaver.FLAG_COMPRESS)
	lib.free()
