extends Node3D
## Figuren ansehen: --headless geht nicht. res://tests/figuren.tscn -- --wer=elias,mila --pose=stand,sitz --cam=nah
func arg(n: String, d := "") -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--" + n + "="): return a.get_slice("=", 1)
	return d

func _ready() -> void:
	StoryTalk.buses(); var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.22, 0.23, 0.25); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.6, 0.68, 0.8); e.ambient_light_energy = 0.45; e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_white = 6.0; e.ssao_enabled = true; we.environment = e; add_child(we)
	var l := SpotLight3D.new(); l.position = Vector3(1.8, 2.7, -2.6); l.light_energy = 5.0; l.spot_range = 9.0; l.spot_angle = 50.0; l.light_color = Color(1.0, 0.92, 0.82); l.shadow_enabled = true; add_child(l); l.look_at(Vector3(0, 1.0, 0))
	var r := OmniLight3D.new(); r.position = Vector3(-2.2, 2.0, 1.4); r.light_energy = 2.0; r.light_color = Color(0.6, 0.75, 1.0); add_child(r)
	var f := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(12, 12); f.mesh = pm; add_child(f)
	var who := arg("wer", "elias").split(","); var ps := arg("pose", "stand").split(","); var near := arg("cam") == "nah"; var cam := Camera3D.new(); add_child(cam); cam.current = true
	for i in who.size():
		var m := Mensch.new(who[i]); add_child(m); m.position.x = (i - (who.size() - 1) * 0.5) * (0.62 if near else 1.0); m.snap(ps[mini(i, ps.size() - 1)]); m.look_to = cam
		if arg("miene"): m.mood = {arg("miene"): 1.0}
		if arg("red"): m._silent = 99.0
		if arg("geh"): m.walking = true; m._phase = i * 0.8
		if arg("mund"): m.set_process(true)
	cam.position = Vector3(0.0, 1.62, -1.5) if near else Vector3(0.5, 1.35, -3.6); cam.look_at(Vector3(0, 1.55 if near else 0.95, 0)); cam.fov = 38.0
	for i in 25: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/b/%s.png" % arg("out", "g")); get_tree().quit()
