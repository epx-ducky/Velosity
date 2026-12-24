class_name Rival extends Node3D
## Gegner auf der Ideallinie. Hält das Tempo der Linie mal `pace`, weicht beim Überholen nicht aus.

var track: Track
var pace := 0.9
var s := 0.0
var x := 0.0
var speed := 0.0
var offset := 0.0 ## Versatz zur Ideallinie
var skin: CarSkin
var _spin := 0.0
var _wheels: Array[Node3D] = []


func setup(t: Track, night: bool, detail: String, base: Color, accent: Color) -> void:
	track = t; var body: Node3D = load("res://assets/generated/%s.glb" % detail).instantiate(); add_child(body); skin = CarSkin.new(body, night, base, accent); CarSkin.arms(body, body.find_child("steer")); skin.leds.set_shader_parameter("rev", 0.8)
	for w: String in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]: _wheels.append(body.find_child(w))


func place(at_s: float, v := 0.0) -> void: s = fposmod(at_s, track.length); speed = v; _pose()


func step(delta: float) -> void:
	var want := track.speed[int(s / track.length * track.n + 1) % track.n] * pace; var old := speed
	speed = move_toward(speed, want, delta * (30.0 if want < speed else minf(12.0, 850.0 / maxf(speed, 1.0))))
	skin.tail.emission_energy_multiplier = 26.0 if speed < old - 0.05 else 7.0
	s = fposmod(s + speed * delta, track.length); _spin += speed * delta / 0.36; _pose()


func _pose() -> void:
	x = clampf(track.at(track.d.line, s) + offset, -5.6, 5.6); position = track.point(s, x)
	var a := track.point(s + 1.8, clampf(track.at(track.d.line, s + 1.8) + offset, -5.6, 5.6)); var fw := (a - position).normalized(); var b := track.point(s, x + 1.0) - position
	var up := b.cross(fw).normalized(); basis = Basis(fw.cross(up).normalized(), up, -fw).orthonormalized()
	for i in 4: _wheels[i].basis = Basis(Vector3.RIGHT, -_spin)
	skin.update(track, s, x, speed)
