shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, world_vertex_coords, fog_disabled;
// Regen rund um den Fahrer: Jeder Tropfen fällt in einem Kasten, der sich endlos wiederholt. So ist die Luft bei jedem Tempo gleich voll.
// Die Streifen zeigen in die Richtung, aus der die Tropfen auf das fahrende Auto zukommen.
uniform vec3 center; // Auge des Fahrers
uniform vec3 speed; // Tempo des Autos in m/s
uniform vec3 fall = vec3(1.2, -9.5, 0.6);
uniform vec3 box = vec3(16.0, 9.0, 16.0);
uniform float strength = 0.55;
uniform vec3 tint : source_color = vec3(0.74, 0.80, 0.90);
varying float a;

vec3 hash3(float n) { return fract(sin(vec3(n, n + 19.19, n + 47.7) * vec3(12.9898, 78.233, 37.719)) * 43758.5453); }

void vertex() {
	vec3 seed = hash3(float(INSTANCE_ID) * 0.731 + 1.0); vec3 p = seed * box + fall * mod(TIME, 1000.0) * (0.85 + 0.3 * seed.z); p = mod(p - center, box) - box * 0.5 + center;
	vec3 rel = fall - speed; float len = clamp(length(rel) * 0.022, 0.16, 1.1); vec3 dir = normalize(rel); vec3 look = p - center; float far = length(look);
	vec3 side = normalize(cross(dir, look) + vec3(1e-4, 0.0, 0.0)); float w = max(0.0035, far * 0.0011);
	a = strength * smoothstep(1.4, 2.6, far) * smoothstep(box.x * 0.5, box.x * 0.30, far) * 0.0042 / max(w, 0.0042);
	VERTEX = p + dir * (UV.y - 0.5) * len + side * (UV.x - 0.5) * w * 2.0; NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() { ALBEDO = tint; ALPHA = a * (1.0 - abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.7, UV.y) * 1.6; }
