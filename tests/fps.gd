extends Node
## Echte Bildrate auf diesem Rechner: -- --novr --autopilot --test=fps. Mit --box steht das Auto in der Box und das Rad wird dauernd gewechselt. Ohne VSync, 40 s Fahrt aus dem Stand.
var main: Node3D
var _t := 0.0
var _f: PackedFloat32Array = []
var _last := 0

func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); 
	if get_window().mode == Window.MODE_WINDOWED: get_window().borderless = true; get_window().size = Vector2i(1920, 1080)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--grafik="): main.world.quality(a.get_slice("=", 1), get_viewport())
	get_window().grab_focus()

func _process(delta: float) -> void:
	if "--box" in OS.get_cmdline_user_args():
		var c: Car = main.car; var pit: Pit = main.pit
		if not c.held: c.place(main.track.start + pit.box(7), pit.stand); c.held = true; pit._crews[7].take(c, c._wheels, "weich")
		pit._crews[7].show_at(fposmod(_t, 3.5) - 0.5, 2.5)
	_t += delta; var now := Time.get_ticks_usec()
	if _t > 4.0: _f.append((now - _last) / 1000.0) # Aufwärmen nicht mitzählen
	_last = now
	if _t < 44.0: return
	_f.sort(); var sum := 0.0
	for v in _f: sum += v
	var vp := get_viewport()
	print("BILDRATE %s  Vollbild %s  Fenster %s  Skalierung %.2f  Schnitt %.1f FPS  Median %.1f ms  1%%-Wert %.1f ms (%.0f FPS)  Bilder %d  ab 60 FPS: %.0f %%" % [RenderingServer.get_current_rendering_method(), get_window().mode != Window.MODE_WINDOWED, get_window().size, vp.scaling_3d_scale, 1000.0 * _f.size() / sum, _f[_f.size() / 2], _f[int(_f.size() * 0.99)], 1000.0 / _f[int(_f.size() * 0.99)], _f.size(), 100.0 * _f.bsearch(16.7) / _f.size()]); get_tree().quit()
