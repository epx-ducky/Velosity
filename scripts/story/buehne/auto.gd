class_name Auto extends Node3D
## Das GT3-Auto aus dem Rennen als Kulisse, auf Wunsch gegen eine Mauer gefahren. Nase nach -z, Ursprung am Boden wie im Rennen.
## Teile, die der Spieler löst, bekommen eigene Netze: `lenkrad`, `gurte`, `schloss`, `koerper`.

const SITZ := -0.36
var netz: Node3D
var skin: CarSkin
var lenkrad: MeshInstance3D
var gurte: MeshInstance3D
var koerper: MeshInstance3D
var schloss: MeshInstance3D
var welle: MeshInstance3D ## Lenksäule, bleibt stehen, wenn das Lenkrad ab ist
var anzeige := Anzeige.new()
var _bild := SubViewport.new()


## licht: Himmelsfarben für die Spiegelungen, wie World.car_light
func _init(stufe: int, licht: Dictionary) -> void:
	Wagen.waehle("gt3", {"stufe": stufe}); World.car_light = licht; netz = load("res://assets/generated/%s.glb" % Wagen.D.modell["quest" if CarSkin.quest else "auto"]).instantiate(); Wagen.ruesten(netz); add_child(netz)
	var body: MeshInstance3D = netz.find_child("body"); var mitte := schloss_ort(); var im_sitz := func(p: Vector3) -> bool: return absf(p.x - SITZ) < 0.17 and p.z > 0.35 and p.z < 0.74 and p.y > 0.41
	schloss = _trenne(body, "schloss", ["metal", "plastic"], func(p: Vector3, _c: Color) -> bool: return p.distance_to(mitte) < 0.042)
	gurte = _trenne(body, "gurte", ["suit", "metal"], func(p: Vector3, c: Color) -> bool: return im_sitz.call(p) and (c.r > c.b * 1.5 or c.get_luminance() > 0.02 and absf(c.r - c.b) < 0.05 and p.y > 0.6))
	koerper = _trenne(body, "koerper", ["suit"], func(p: Vector3, _c: Color) -> bool: return absf(p.x - SITZ) < 0.34 and p.z < 0.78 and p.z > -0.60 and p.y < 0.90)
	lenkrad = netz.find_child("steer"); welle = _trenne(lenkrad, "welle", ["metal", "carbon"], func(p: Vector3, _c: Color) -> bool: return p.z < -0.084)
	for n: String in ["arm_l", "arm_r", "helmet"]: (netz.find_child(n) as Node3D).visible = false
	skin = CarSkin.new(netz, true, Color(0.006, 0.030, 0.16), Color(0.80, 0.045, 0.012))
	for n: MeshInstance3D in netz.find_children("*", "MeshInstance3D", true, false): n.layers = 1
	_bild.size = Vector2i(Dash.SIZE); _bild.disable_3d = true; _bild.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(_bild); anzeige.size = Dash.SIZE; _bild.add_child(anzeige)
	var at: Dictionary = Wagen.D.anzeige; var q := QuadMesh.new(); q.size = Vector2(at.groesse[0], at.groesse[1]); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_texture = _bild.get_texture(); var s := MeshInstance3D.new(); s.mesh = q; s.material_override = m; netz.add_child(s); s.position = Wagen.v3(at.ort); s.rotation.x = at.drehung


static func schloss_ort() -> Vector3: return Vector3(SITZ, 0.515, 0.420)
## Punkt auf der Schalttafel in der Mitte: x nach rechts, y nach oben, vor = Abstand von der Platte
static func tafel(x: float, y: float, vor := 0.0) -> Vector3: return Vector3(0.015, 0.765, -0.335) + tafel_lage() * Vector3(x, y, vor)
static func tafel_lage() -> Basis: return Basis(Vector3.UP, 0.30) * Basis(Vector3.RIGHT, -0.34)


## Strom weg: Anzeige, Schaltleuchten und Scheinwerfer gehen aus
func aus() -> void: anzeige.an = false; skin.lamp.emission_energy_multiplier = 0.0; skin.tail.emission_energy_multiplier = 0.0


## Dreiecke mit Bedingung aus einem Netz lösen und als eigenes Netz daneben hängen
func _trenne(von: MeshInstance3D, name_: String, stoffe: Array, wahl: Callable) -> MeshInstance3D:
	var alt := von.mesh; var rest := ArrayMesh.new(); var neu := ArrayMesh.new()
	for i in alt.get_surface_count():
		var a := alt.surface_get_arrays(i); var mat := alt.surface_get_material(i); if mat.resource_name not in stoffe: rest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); rest.surface_set_material(rest.get_surface_count() - 1, mat); continue
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var c: PackedColorArray = a[Mesh.ARRAY_COLOR]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var x := PackedInt32Array(); var y := PackedInt32Array(); var drin := PackedByteArray(); drin.resize(v.size()); for k in v.size(): drin[k] = int(wahl.call(v[k], c[k]))
		for k in range(0, ix.size(), 3):
			if drin[ix[k]] + drin[ix[k + 1]] + drin[ix[k + 2]] >= 2: y.append_array(ix.slice(k, k + 3))
			else: x.append_array(ix.slice(k, k + 3))
		for paar: Array in [[rest, x], [neu, y]]:
			if (paar[1] as PackedInt32Array).is_empty(): continue
			a[Mesh.ARRAY_INDEX] = paar[1]; var z: ArrayMesh = paar[0]; z.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); z.surface_set_material(z.get_surface_count() - 1, mat)
	von.mesh = rest; var n := MeshInstance3D.new(); n.name = name_; n.mesh = neu; von.get_parent().add_child(n); n.transform = von.transform; return n


## Gegen eine Mauer fahren. punkt und normale: Mauerfläche im Raum des Autos, tief = so weit reicht die Knautschzone
func zerdruecken(punkt: Vector3, normale: Vector3, tief := 1.15) -> void:
	for n: MeshInstance3D in netz.find_children("*", "MeshInstance3D", true, false):
		if n.name.begins_with("wheel") or n.name in ["steer", "paddle_l", "paddle_r", "arm_l", "arm_r", "helmet", "scheibe", "wischer", "koerper", "gurte", "schloss", "riss"] or not n.mesh or n.position.length() > 0.01: continue
		var neu := ArrayMesh.new()
		for i in n.mesh.get_surface_count():
			var a := n.mesh.surface_get_arrays(i); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var no: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; const E := 0.012
			for k in v.size():
				var p := v[k]; if p.z > -0.62 or (p - punkt).dot(normale) > tief: continue
				var q := no[k]; var s := (q.cross(Vector3.UP) if absf(q.y) < 0.9 else q.cross(Vector3.RIGHT)).normalized(); var t := q.cross(s); var o := _knautsch(p, punkt, normale, tief); var nn := (_knautsch(p + s * E, punkt, normale, tief) - o).cross(_knautsch(p + t * E, punkt, normale, tief) - o); v[k] = o; if nn.length_squared() > 1e-12: no[k] = nn.normalized() * signf(s.cross(t).dot(q))
			a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = no; neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); neu.surface_set_material(i, n.mesh.surface_get_material(i))
		var stoffe := range(n.mesh.get_surface_count()).map(func(i: int) -> Material: return n.get_surface_override_material(i)); n.mesh = neu; for i in stoffe.size(): n.set_surface_override_material(i, stoffe[i])
	for w: String in ["wheel_fl", "wheel_fr"]: # Räder werden nur verschoben und verdreht
		var r: Node3D = netz.find_child(w); var p := _knautsch(r.position + Vector3(0, 0, -0.33), punkt, normale, tief); var weg := maxf(0.0, p.z - r.position.z + 0.33); r.position.z += weg * 0.55; r.rotation.y = weg * (-1.6 if w == "wheel_fr" else 0.7); r.position.x += weg * (0.10 if w == "wheel_fr" else -0.05)


## Ein Punkt der Karosserie nach dem Aufprall: zur Mauer hin gestaucht, Haube und Kotflügel falten sich
static func _knautsch(p: Vector3, punkt: Vector3, normale: Vector3, tief: float) -> Vector3:
	var t := (p - punkt).dot(normale); if t >= tief: return p
	var nase := Vector3(p.x, p.y, -2.36 + 0.16 * p.x * p.x); var vor := maxf(0.0, 0.03 - (nase - punkt).dot(normale)); if vor <= 0.0: return p
	var f := (tief - t) / (tief + vor); var schub := vor * f * sqrt(maxf(f, 0.0)); var g := schub * smoothstep(0.0, 0.25, f); var oben := smoothstep(0.52, 0.74, p.y); var seite := smoothstep(0.55, 0.85, absf(p.x)) * (1.0 - oben * 0.5)
	var falte := 0.5 * sin(p.x * 7.0 + t * 9.0 + 0.6) + 0.3 * sin(t * 23.0 - p.x * 5.0) + 0.2 * sin(p.x * 31.0 + p.y * 17.0 + t * 13.0); var o := p + normale * schub
	o.y += oben * g * (0.95 * exp(-pow((t - 0.52 + 0.10 * p.x) / 0.16, 2.0)) - 0.24 * exp(-pow((t - 0.86) / 0.10, 2.0)) - 0.30 * smoothstep(0.35, -0.1, t)) + g * falte * 0.10
	o.x += signf(p.x) * seite * g * (0.36 * exp(-pow((t - 0.40) / 0.22, 2.0)) + falte * 0.16); o += normale * g * falte * 0.12
	var ab := (o - punkt).dot(normale); return o + normale * maxf(0.0, 0.015 + 0.02 * absf(falte) - ab)


## Anzeige am Armaturenbrett: Motor aus, alles blinkt
class Anzeige extends Control:
	var an := true
	var _font := ThemeDB.fallback_font
	var _t := 0.0
	func _process(d: float) -> void: _t += d; queue_redraw()
	func _wort(t: String, at: Vector2, w: float, px: int, c := Color.WHITE, al := HORIZONTAL_ALIGNMENT_CENTER) -> void: draw_string(_font, at, t, al, w, px, c)
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Dash.SIZE), Color(0.006, 0.008, 0.012) if an else Color(0.002, 0.002, 0.003)); if not an: return
		var grau := Color(0.55, 0.60, 0.66); var hell := fmod(_t, 0.6) < 0.38; for i in 36: var f := (i + 0.5) / 36.0; var h := 22.0 + 46.0 * f * f; draw_rect(Rect2(20 + i * 20.3, 78 - h, 15, h), Color(0.07, 0.08, 0.09))
		_wort("N", Vector2(284, 306), 200, 240); _wort("0", Vector2(284, 398), 200, 74); for x: float in [282.0, 484.0]: draw_rect(Rect2(x, 112, 2, 292), Color(0.16, 0.18, 0.2))
		var i := 0; for z: Array in [["WASSER", "%d°" % int(121.0 - _t * 0.12), true], ["ÖL", "0,0", true], ["BREMSE", "---", true]]:
			var y := 116 + i * 66; if z[2] and hell: draw_rect(Rect2(14, y, 260, 58), Dash.RED)
			_wort(z[0], Vector2(22, y + 40), 120, 27, grau if not hell else Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT); _wort(z[1], Vector2(130, y + 46), 140, 50, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT); i += 1
		draw_rect(Rect2(14, 318, 260, 84), Dash.RED if not hell else Color(0.12, 0.02, 0.02)); _wort("MOTOR AUS", Vector2(14, 374), 260, 38, Color.WHITE); _wort("1:47.206", Vector2(494, 166), 264, 54); _wort("ungültig", Vector2(494, 218), 264, 40, Dash.YELLOW); _wort("BREMSDRUCK", Vector2(494, 300), 264, 34, grau); _wort("0 bar", Vector2(494, 366), 264, 62, Dash.RED if hell else Color.WHITE)
