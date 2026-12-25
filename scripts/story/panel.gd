class_name StoryPanel extends Node3D
## Untertitel und Schwarz in der Brille: Tafel hinter dem Lenkrad und Blende vor den Augen

const PIXELS := Vector2i(1600, 900)
var ui: StoryUi
var board := MeshInstance3D.new()
var black := MeshInstance3D.new()


static func flat(order: int, c := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.no_depth_test = true; m.disable_fog = true; m.render_priority = order; m.albedo_color = c; return m


func _init(u: StoryUi, head: Node3D) -> void:
	ui = u; process_mode = PROCESS_MODE_ALWAYS; process_priority = 6; var screen := SubViewport.new(); screen.size = PIXELS; screen.disable_3d = true; screen.transparent_bg = true; screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(screen); ui.vr = true; screen.add_child(ui)
	var q := QuadMesh.new(); q.size = Vector2(1.75, 1.75 * 9.0 / 16.0); board.mesh = q; var m := flat(100); m.albedo_texture = screen.get_texture(); m.blend_mode = BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA; board.material_override = m; add_child(board)
	var b := QuadMesh.new(); b.size = Vector2(4, 4); black.mesh = b; black.material_override = flat(90, Color.BLACK); black.position.z = -0.3; head.add_child(black)


## Tafel vor einen Sitz hängen
func follow(seat: Transform3D, eye: Vector3) -> void: board.global_transform = seat * Transform3D(Basis(Vector3.RIGHT, -0.10), eye + Vector3(0, 0.16, -1.75))


func _process(_delta: float) -> void: (black.material_override as StandardMaterial3D).albedo_color.a = ui.darkness; black.visible = ui.darkness > 0.001
