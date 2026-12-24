// Erwartet surface(): c Farbe, r Rauheit, gl Glanz im flachen Winkel, m Stärke der Normalmap
void fragment() {
	vec2 luv = (wp.xz - light_rect.xy) / light_rect.zw;
	vec2 e = smoothstep(vec2(0.0), vec2(0.03), luv) * smoothstep(vec2(1.0), vec2(0.97), luv);
	vec3 lm = mix(vec3(1.0, 1.0, 0.5), texture(light_map, luv).rgb, e.x * e.y);
	vec3 c; float r; float gl; float m;
	surface(lm, UV, UV2, COLOR, c, r, gl, m);
	vec3 n = normalize(wn);
#ifdef BAKED
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float f = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0) * gl;
	float s = pow(max(dot(reflect(-v, n), sun_dir), 0.0), 18.0) * f * lm.r;
	ALBEDO = to_out(c * (sun_col * max(dot(n, sun_dir), 0.0) * lm.r + hemi(n) * lm.g) + (horizon_col * f * 0.13 * lm.g + sun_col * s * 0.30) * (0.5 + c * 9.0));
#else
	vec3 t = texture(nor, wp.xz * NSCALE).xyz * 2.0 - 1.0;
	n = normalize(n + vec3(t.x, 0.0, -t.y) * m);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = c; ROUGHNESS = r; SPECULAR = 0.0; gloss = gl; // Himmelsspiegelung kommt aus EMISSION
	sun_vis = lm.r;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0) * gl;
	EMISSION = c * hemi(n) * lm.g + horizon_col * f * 0.13 * lm.g * (0.5 + c * 9.0);
#endif
}

#ifndef BAKED
void light() {
	float a = min(ATTENUATION, sun_vis);
	float nl = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * nl * a;
	vec3 h = normalize(LIGHT + VIEW);
	float al = ROUGHNESS * ROUGHNESS; float nh = max(dot(NORMAL, h), 0.0);
	float d = al * al / (PI * pow(nh * nh * (al * al - 1.0) + 1.0, 2.0));
	float fr = 0.04 + 0.96 * pow(1.0 - max(dot(h, VIEW), 0.0), 5.0);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * min(d * fr * 0.25 / max(max(dot(NORMAL, VIEW), 0.12), nl), 6.0) * nl * a * gloss;
}
#endif
