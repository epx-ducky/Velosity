extends Node
## Prüft Arme und sichtbares Lenkrad: Hände fest am Griff, feste Armlängen, keine Sprünge, gleiche Bewegung bei jeder Bildrate: sh tools/quiet_test.sh 120 arms
var main: Node3D
var bad := 0

func _check(ok: bool, t: String) -> void: print("OK     " if ok else "FEHLER ", t); bad += int(not ok)


func _ready() -> void:
	main.set_process(false); main.car.set_process(false)
	for m: String in ["car", "car_quest"]:
		var b: Node3D = load("res://assets/generated/%s.glb" % m).instantiate(); add_child(b); var st: Node3D = b.find_child("steer"); var rest := st.transform; var arms := DriverArms.new(b); var sk := b.find_child("arm_r").get_parent() as Skeleton3D
		var grip := 0.0; var length := 0.0; var jump := 0.0; var gap := 0.0; var before := {}; var top := rad_to_deg(DriverArms.LOCK)
		for i in 221:
			st.basis = rest.basis * Basis(Vector3.BACK, -deg_to_rad(lerpf(-top, top, i / 220.0))); arms.pose(st)
			for k: String in ["_l", "_r"]:
				var at := {}; var rs := {}
				for n: String in ["upper", "fore", "twist", "hand"]: var id := sk.find_bone(n + k); at[n] = sk.get_bone_global_pose(id); rs[n] = sk.get_bone_global_rest(id)
				grip = maxf(grip, ((st.transform.affine_inverse() * at.hand).origin - (rest.affine_inverse() * rs.hand).origin).length()); length = maxf(length, absf(at.upper.origin.distance_to(at.fore.origin) - rs.upper.origin.distance_to(rs.fore.origin)) + absf(at.fore.origin.distance_to(at.hand.origin) - rs.fore.origin.distance_to(rs.hand.origin)))
				gap = maxf(gap, (at.fore * rs.fore.affine_inverse() * rs.hand.origin).distance_to(at.hand.origin))
				if before.has(k): for n: String in at: jump = maxf(jump, at[n].origin.distance_to(before[k][n].origin) + at[n].basis.get_rotation_quaternion().angle_to(before[k][n].basis.get_rotation_quaternion()) * 0.1)
				before[k] = at
		_check(grip < 0.0005, "%s: Hand am Griff, größte Abweichung %.2f mm" % [m, grip * 1000]); _check(length < 0.001, "%s: Armlängen fest, größte Abweichung %.2f mm" % [m, length * 1000]); _check(gap < 0.001, "%s: Unterarm endet am Handgelenk, %.2f mm" % [m, gap * 1000]); _check(jump < 0.012, "%s: keine Sprünge, größter Schritt je halbes Grad %.1f mm" % [m, jump * 1000]); b.queue_free()
	var ends := []
	for fps: float in [30.0, 72.0, 144.0]: # 0,3 s voll links, 0,3 s voll rechts tippen
		var w := DriverArms.Wheel.new(); var peak := 0.0; var over := 0.0; var t := 0.0
		while t < 2.0:
			var to := (-DriverArms.LOCK if fmod(t, 0.6) < 0.3 else DriverArms.LOCK) if t < 1.2 else 0.0; var was := w.at; w.follow(to, 1.0 / fps); t += 1.0 / fps; peak = maxf(peak, absf(w.at - was) * fps); over = maxf(over, absf(w.at) - DriverArms.LOCK)
		ends.append(w.at); _check(rad_to_deg(peak) < 420.0 and over < 0.001, "%d Bilder je Sekunde: schnellste Drehung %.0f Grad je Sekunde" % [fps, rad_to_deg(peak)]); _check(absf(w.at) < 0.01, "steht danach gerade")
	var c: Car = main.car; c.steer = 1.0; c.vel = Vector2.from_angle(c.yaw) * 60.0; c._pose(0.016); _check(c.steer == 1.0, "Lenkwert des Fahrmodells bleibt unberührt")
	print("ERGEBNIS ", "alles gut" if bad == 0 else "%d Fehler" % bad); get_tree().quit(int(bad > 0))
