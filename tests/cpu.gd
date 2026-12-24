extends Node
## Rechenzeit je Bild ohne Grafik, damit sich die Last auf der Quest abschätzen lässt: --headless -- --novr --quest --test=cpu
var main: Node3D
var _t := 0.0
var _sum := {}
var _n := 0

func _time(k: String, f: Callable) -> void: var a := Time.get_ticks_usec(); f.call(); _sum[k] = _sum.get(k, 0) + Time.get_ticks_usec() - a

func _ready() -> void:
	main.begin("rennen"); main.form.stop(); main.pit.stop(); main.set_process(false); main.car.set_process(false); main.car.autopilot = true
	for r: Rival in main.rivals: r.go = true

func _process(_d: float) -> void:
	var dt := 1.0 / 72.0; var c: Car = main.car
	_time("fahren", func() -> void: c._drive(); main.field.advance(dt))
	_time("auto", func() -> void: c._pose(dt); c._feedback(dt))
	_time("haupt", func() -> void: main._process(dt))
	_time("gegner_bild", func() -> void: for r: Rival in main.rivals: r.show_pose(dt))
	_n += 1
	if _n == 1500: for k: String in _sum: print("CPU %s %.3f ms je Bild" % [k, _sum[k] / 1000.0 / _n]); get_tree().quit()
