shader_type spatial;
#define PAVED
#define NSCALE 0.4
#define DECAL
#include "ground_head.gdshaderinc"

void surface(vec3 lm, vec2 uv, vec2 uv2, vec4 col, out vec3 c, out float r, out float gl, out float m, inout vec3 na) {
	c = col.rgb * (0.65 + 0.3 * lm.b); r = 0.55; gl = 0.8; m = 0.3;
	if (night > 0.5) { float wear = smoothstep(0.35, 0.7, texture(detail, wp.xz / 4.0).b); c = mix(c, vec3(0.05), wear * 0.55); m = 0.7; }
}

#include "ground_body.gdshaderinc"
