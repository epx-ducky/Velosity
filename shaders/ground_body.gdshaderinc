// Erwartet surface(): c Farbe, r Rauheit, gl Glanz, m Stärke der Normalmap; na Zusatz zur Weltnormale
void fragment() {
	vec2 luv = (wp.xz - light_rect.xy) / light_rect.zw;
	vec2 e = smoothstep(vec2(0.0), vec2(0.03), luv) * smoothstep(vec2(1.0), vec2(0.97), luv);
	vec3 lm = mix(vec3(1.0, 1.0, 0.5), texture(light_map, luv).rgb, e.x * e.y);
	vec3 c; float r; float gl; float m;
	vec3 na = vec3(0.0);
	surface(lm, UV, UV2, COLOR, c, r, gl, m, na);
	vec4 wa = soak(lm, UV, UV2.x, length(wp - CAMERA_POSITION_WORLD), c, r, gl, m);
	vec3 n = normalize(wn);
#ifdef BAKED
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	if (night > 0.5) {
		n = normalize(n + na * 0.6); vec4 fl = flood_at(wp.xz); float sun_ = max(dot(n, sun_dir), 0.0) * lm.r * sunlit;
		vec3 o = c * (flood_lit(n, fl) + sun_col * sun_ + hemi(n)) * mix(0.35, 1.0, lm.g) + c * vec3(0.012, 0.014, 0.020);
		#ifdef LAMPS
		o += LAMP_COL * lamps(UV, v, r, fl.w) * gl * lm.g; // Spiegelung der Masten
		#endif
		float gz = pow(1.0 - clamp(v.y, 0.0, 1.0), 5.0) * gl * (1.0 - r * 0.6) * (1.0 - wa.x); o += (horizon_col * 0.35 + sun_col * sunlit * 0.25 * lm.r * pow(max(dot(reflect(-v, n), sun_dir), 0.0), 24.0)) * gz;
		#ifdef PAVED
		if (wa.x > 0.0) { // nasser Film spiegelt den Himmel, flach gesehen fast wie ein Spiegel
			vec3 wv = normalize(vec3(-v.x, max(v.y, 0.02), -v.z) + vec3(wa.z, 0.0, wa.w)); float fr = 0.03 + 0.97 * pow(1.0 - clamp(v.y, 0.0, 1.0), 5.0); vec3 hi = mix(horizon_col, sky_col * 0.75, clamp(wv.y * 2.6, 0.0, 1.0)) * mix(0.35, 1.0, lm.g);
			o = mix(o, hi, fr * mix(0.70, 0.95, wa.y) * wa.x); o += (hi * 0.8 + LAMP_COL * fl.w * 0.05) * length(wa.zw);
		}
		#else
		o += horizon_col * 0.5 * pow(1.0 - clamp(v.y, 0.0, 1.0), 6.0) * smoothstep(0.0, 0.6, wet_level) * mix(0.35, 1.0, lm.g); // nasser Sand und nasses Gras glänzen flach gesehen
		#endif
		if (soil == 2) { float st = smoothstep(12.0, 60.0, length(wp - CAMERA_POSITION_WORLD)); vec2 g = abs(fract(wp.xz / vec2(62.0, 74.0) + 0.5) - 0.5); o += max(c, vec3(0.02)) * vec3(1.0, 0.62, 0.32) * (0.12 + 0.5 * exp(-min(g.x, g.y) * 16.0)) * st; }
		ALBEDO = to_out(o);
	} else {
	float f = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0) * gl;
	float s = pow(max(dot(reflect(-v, n), sun_dir), 0.0), 18.0) * f * lm.r;
	ALBEDO = to_out(c * (sun_col * max(dot(n, sun_dir), 0.0) * lm.r + hemi(n) * lm.g) + (horizon_col * f * 0.13 * lm.g + sun_col * s * 0.30) * (0.5 + c * 9.0)); }
#else
	vec3 t = texture(nor, wp.xz * NSCALE).xyz * 2.0 - 1.0;
	n = normalize(n + vec3(t.x, 0.0, -t.y) * m + na + vec3(wa.z, 0.0, wa.w));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = max(c, vec3(0.0)); ROUGHNESS = clamp(r, 0.05, 1.0); SPECULAR = 0.5 * gl; gloss = gl; AO = lm.g;
	sun_vis = lm.r;
	#ifdef PAVED
	if (wa.x > 0.0) { vec3 v = normalize(CAMERA_POSITION_WORLD - wp); float hi = 1.0 - clamp(v.y, 0.0, 1.0); EMISSION += wet_sky * mix(0.35, 1.0, lm.g) * wa.x * (0.02 + 0.45 * pow(hi, 5.0)) * mix(0.8, 1.4, wa.y); } // heller Himmel im Wasserfilm, die Autos und Lampen spiegelt SSR
	#endif
	if (soil == 2) { vec2 g = abs(fract(wp.xz / vec2(62.0, 74.0) + 0.5) - 0.5); float st = exp(-min(g.x, g.y) * 16.0); vec2 k = fract(wp.xz / 24.0) - 0.5; EMISSION += max(c, vec3(0.02)) * vec3(1.0, 0.62, 0.32) * (0.12 + st * (0.30 + 0.9 * exp(-dot(k, k) * 22.0))) * smoothstep(12.0, 60.0, length(wp - CAMERA_POSITION_WORLD)); } // Schein der Straßen in der Ferne
#endif
}

#ifndef BAKED
void light() {
	// Nachts tragen die Richtungslichter nur die Schatten der Autos: Sie ziehen das Licht ihres Mastes wieder ab.
	float a = !LIGHT_IS_DIRECTIONAL ? ATTENUATION : night > 0.5 && sunlit < 0.5 ? ATTENUATION - 1.0 : min(ATTENUATION, sun_vis);
	float nl = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * nl * a;
	vec3 h = normalize(LIGHT + VIEW);
	float al = ROUGHNESS * ROUGHNESS; float nh = max(dot(NORMAL, h), 0.0);
	float d = al * al / (PI * pow(nh * nh * (al * al - 1.0) + 1.0, 2.0));
	float fr = 0.04 + 0.96 * pow(1.0 - max(dot(h, VIEW), 0.0), 5.0);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * min(d * fr * 0.25 / max(max(dot(NORMAL, VIEW), 0.12), nl), 6.0) * nl * a * gloss;
}
#endif
