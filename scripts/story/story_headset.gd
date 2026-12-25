class_name StoryHeadset extends Node3D
## Brille in der Story: Kopf sitzt im Kart, Untertitel und Antworten stehen als Tafel hinter dem Lenkrad. Ohne Headset ansehen: -- --brille

const PANEL := Vector2i(1600, 900)
var story: Node3D
var origin := XROrigin3D.new()
var head: Camera3D
var hands: Array[XRController3D] = []
var screen := SubViewport.new()
var _panel := MeshInstance3D.new()
var _black := MeshInstance3D.new()
var _held := false
var _at_head := [false, false]
var _pull := false
var _knock := 0.0


func start(s: Node3D, ui: StoryUi) -> void:
	story = s; process_mode = PROCESS_MODE_ALWAYS; process_priority = 5; add_child(origin); head = Camera3D.new() if Vr.fake else XRCamera3D.new(); head.near = 0.04; head.far = 6000.0; origin.add_child(head); head.current = true
	for h: String in ["left_hand", "right_hand"]: var c := XRController3D.new(); c.tracker = h; origin.add_child(c); hands.append(c); c.button_pressed.connect(_press.bind(hands.size() - 1))
	screen.size = PANEL; screen.disable_3d = true; screen.transparent_bg = true; screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(screen); ui.vr = true; screen.add_child(ui)
	var q := QuadMesh.new(); q.size = Vector2(1.75, 1.75 * 9.0 / 16.0); _panel.mesh = q; var m := _flat(100); m.albedo_texture = screen.get_texture(); m.blend_mode = BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA; _panel.material_override = m; add_child(_panel)
	var b := QuadMesh.new(); b.size = Vector2(4, 4); _black.mesh = b; _black.material_override = _flat(90); _black.position.z = -0.3; head.add_child(_black)
	if not Vr.fake: var xr := XRServer.find_interface("OpenXR") as OpenXRInterface; xr.pose_recentered.connect(recenter); recenter.call_deferred()


func recenter() -> void: XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, false)


func _flat(order: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.no_depth_test = true; m.disable_fog = true; m.render_priority = order; m.albedo_color = Color.WHITE if order == 100 else Color.BLACK; return m


func gas() -> float: return hands[1].get_float("trigger")
func brake() -> float: return hands[0].get_float("trigger")
func steer() -> float:
	var x := 0.0
	for h in hands: if absf(h.get_vector2("primary").x) > absf(x): x = h.get_vector2("primary").x
	return signf(x) * ((absf(x) - 0.08) / 0.92) ** 1.5 if absf(x) > 0.08 else 0.0


func knock(k: float) -> void: _knock = maxf(_knock, k)


func _press(b: String, _hand: int) -> void:
	if b == "ax_button" and story.ui.open: story.ui.confirm()
	elif b == "ax_button": story.talk.tap()
	elif b in ["by_button", "menu_button"]: story.pause()


func _process(delta: float) -> void:
	var me: Kart = story.me; var ui: StoryUi = story.ui; if me == null: return
	origin.global_transform = me.global_transform * Transform3D(Basis.IDENTITY, Kart.EYE) # Höhe und Horizont bleiben ruhig, nur das Kart zittert
	_panel.global_transform = me.global_transform * Transform3D(Basis(Vector3.RIGHT, -0.10), Kart.EYE + Vector3(0, 0.16, -1.75)); (_black.material_override as StandardMaterial3D).albedo_color.a = ui.darkness; _black.visible = ui.darkness > 0.001
	var y := 0.0
	for h in hands: if absf(h.get_vector2("primary").y) > absf(y): y = h.get_vector2("primary").y
	if absf(y) > 0.6 and not _held: ui.move(-1 if y > 0.0 else 1)
	_held = absf(y) > 0.35; var pull := gas() > 0.6; if pull and not _pull: ui.confirm()
	_pull = pull; _knock = move_toward(_knock, 0.0, delta * 2.4); var v := me.vel.length(); var hum := (0.05 + 0.25 * minf(v / 25.0, 1.0)) * float(v > 2.0 and not get_tree().paused)
	for i in 2: # Hand schnell an den Helm: ein Klopfer
		var near := hands[i].get_is_active() and hands[i].position.distance_to(head.position) < 0.20
		if near and not _at_head[i]: story.talk.tap()
		_at_head[i] = near
	for h in hands: h.trigger_haptic_pulse("haptic", 0.0, clampf(maxf(hum, _knock) * float(Vr.BUZZ[Prefs.get_("vibration")]), 0.0, 1.0), 0.08, 0.0)
