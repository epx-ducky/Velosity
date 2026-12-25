class_name KartField extends Field
## Zusammenstöße wie im Rennen, Windschatten für das kleine Tempo der Karts


func _tow() -> void:
	for a in cars:
		var best := 0.0
		if a.vel.length_squared() > 100.0:
			for b in cars:
				var gap := fposmod(b.s - a.s, a.track.length) - 1.9
				if b != a and gap > -0.4 and gap < 9.0 and b.vel.length_squared() > 100.0: best = maxf(best, (1.0 - maxf(gap, 0.0) / 9.0) * clampf(1.0 - (absf(b.x - a.x) - 0.5) / 0.9, 0.0, 1.0))
		a.drag_k = 1.0 - 0.55 * best
