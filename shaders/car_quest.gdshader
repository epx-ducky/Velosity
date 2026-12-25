shader_type spatial;
render_mode unshaded;
// Auto auf der Quest: alle Oberflächen in einem Material, UV.x = Art (siehe CarSkin.CODES). Licht aus der Flutlichtkarte oder der Sonne, Lampen spiegeln sich gerechnet im Lack.
#define BAKED
#include "light.gdshaderinc"
uniform sampler2D livery : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D livery_n : repeat_disable, filter_linear_mipmap; // RG Normale, B Schmutz, A Fugen
uniform sampler2D tyre_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform sampler2D digits : repeat_disable, filter_linear_mipmap; // Ziffern 0 bis 9 nebeneinander
uniform sampler2D logos : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D light_map : repeat_disable, filter_linear;
uniform vec3 base = vec3(0.004, 0.016, 0.075);
uniform vec3 accent = vec3(0.80, 0.045, 0.012);
uniform vec3 trim = vec3(0.74);
uniform float own = 0.0;
uniform int finish = 1; // 0 Glanz, 1 Metallic, 2 Matt, 3 Chrom
uniform int design = 0;
uniform vec3 tint = vec3(0.014);
uniform float tinted = 0.0;
uniform float sunlit = 0.0;
uniform float dusk = 0.0;
uniform float hall = 0.0; // 1 = Garage mit Deckenlicht
uniform vec3 sky_top = vec3(0.35, 0.48, 0.7);
uniform vec3 sky_hor = vec3(1.0, 0.8, 0.6);
uniform float plain = 0.0;
uniform vec3 band = vec3(0.75, 0.42, 0.01);
uniform float tread = 0.0; // Rillen: 0 Slick, 1 Intermediate, 2 Regenreifen
uniform float blur = 0.0;
uniform float brake = 0.0;
uniform float number = 0.0;
uniform vec4 along = vec4(0.0);
uniform vec3 broken = vec3(0.0);
uniform mat3 frame = mat3(1.0);
varying vec3 lp;
varying vec3 ln;
varying vec3 wn;
varying vec3 wpos;
varying vec4 fl;
varying float sun_vis;
varying flat int kind;

uniform float strut = 1.0; // Breite der Halo-Mittelstrebe, 0 = weg
uniform float flap = 0.0; // Klappe im Heckflügel, 1 = offen

void vertex() {
	lp = VERTEX; ln = NORMAL;
	if (flap > 0.0 && int(UV.x + 0.5) == 0 && COLOR.r > 0.4 && VERTEX.z > 2.4 && VERTEX.y > 0.85) { // Klappe dreht um ihre Hinterkante, der Spalt wird 85 mm groß
		float w = 0.44 * flap; mat2 m = mat2(vec2(cos(w), sin(w)), vec2(-sin(w), cos(w))); // (y, z)
		VERTEX.yz = vec2(0.984, 2.588) + m * (VERTEX.yz - vec2(0.984, 2.588)); NORMAL.yz = m * NORMAL.yz;
	}
	if (VERTEX.z < -2.4 && VERTEX.y < 0.34 && abs(VERTEX.x) > 0.19 && (VERTEX.x < 0.0 ? broken.x : broken.y) >= 0.6) VERTEX = vec3(sign(VERTEX.x) * 0.18, 0.2, -2.45);
	if (VERTEX.z > 2.12 && VERTEX.y > 0.5 && broken.z >= 0.6) VERTEX = vec3(0.0, 0.55, 2.2);
	if (strut < 1.0 && int(UV.x + 0.5) == 13 && abs(VERTEX.x) < 0.03 && VERTEX.z < -0.55 && VERTEX.y < 0.884) VERTEX = strut > 0.0 ? vec3(VERTEX.x * strut, VERTEX.yz) : vec3(0.0, 0.915, -0.59); // Strebe schmaler oder im Halo versteckt
	wn = mat3(MODEL_MATRIX) * NORMAL; wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; kind = int(UV.x + 0.5);
	fl = hall > 0.5 ? vec4(0.15, 0.80, -0.25, 1.5) : flood_at(wpos.xz); sun_vis = sunlit > 0.5 ? textureLod(light_map, (wpos.xz - flood_rect.xy) / flood_rect.zw, 0.0).r : 0.0;
}

// Himmel, Horizont, Boden und Lampenreihen in Blickrichtung r
vec3 surround(vec3 r, float soft, bool lamps, float spread) { // spread: wie weit die Richtung von Bildpunkt zu Bildpunkt springt
	vec3 q = frame * r; float up = smoothstep(-0.03 - soft, 0.03 + soft, q.y);
	if (sunlit > 0.5) return mix(vec3(0.075, 0.074, 0.072) * (0.5 + length(sky_hor)), mix(sky_hor, sky_top, 1.0 - exp(-max(q.y, 0.0) * 3.0)), up);
	vec3 low = vec3(0.060, 0.058, 0.055) * (0.35 + 0.65 * smoothstep(0.0, -0.5, q.y)); vec3 high = sky_top * dusk + vec3(0.006, 0.008, 0.013) + vec3(0.16, 0.115, 0.07) * exp(-abs(q.y) * 13.0);
	vec3 c = mix(low, high, up);
	if (lamps && q.y > 0.04) {
		float t = along.w / q.y; float x = q.x * t + along.y; float s = q.z * t + along.x; float skip = t * spread / q.y; float w = 0.02 * t * (soft * 28.0 + 0.35) + skip; float dim = 4.5 / (4.5 + skip) * 3.6 / (3.6 + skip); // viele ferne Lampen in einem Bildpunkt werden ein weicher Schein statt Funkeln
		for (int k = 0; k < 2; k++) {
			float sg = k == 0 ? -1.0 : 1.0; float a = fract((s + float(k) * along.z * 0.5) / along.z + 0.5) - 0.5; vec2 d = vec2((a * along.z) / (4.5 + w), (x - sg * 16.5) / (3.6 + w));
			c += LAMP_COL * (1.0 - smoothstep(0.6, 1.5, max(abs(d.x), abs(d.y)))) * (22.0 / (1.0 + soft * 150.0)) * smoothstep(0.04, 0.16, q.y) * dim;
		}
	}
	return c;
}

// Muster der Garage, wie in car.gdshader
vec2 pattern(vec3 p, float w) {
	if (design == 1) {
		float t = p.z + p.y * 0.9 + (abs(fract(p.y * 3.3 + abs(p.x) * 1.7) - 0.5) - 0.25) * 0.62; vec2 o = vec2(0.0);
		for (int i = 0; i < 4; i++) { vec2 b = i == 0 ? vec2(-2.35, 0.24) : i == 1 ? vec2(-0.62, 0.15) : i == 2 ? vec2(0.62, 0.34) : vec2(2.55, 0.42); float d = abs(t - b.x) - b.y; o = max(o, vec2(1.0 - smoothstep(-w, w, d), 1.0 - smoothstep(-w, w, abs(d - 0.028) - 0.010))); }
		return o;
	}
	if (design == 2) return vec2(smoothstep(0.9, -2.3, p.z + 0.15 * sin(p.y * 3.0)), 0.0);
	if (design == 3) { vec2 q = vec2(p.z, p.y + abs(p.x) * 0.9) / 0.11; vec2 k = clamp((abs(fract(q * 0.5) - 0.5) - 0.25) * 2.0 / max(w / 0.11, 0.001), -0.5, 0.5); float c = 0.5 - 2.0 * k.x * k.y; float r = step(0.35, p.z) + step(p.z, -2.15); return vec2(c * min(r, 1.0), (1.0 - smoothstep(-w, w, abs(p.z - 0.335) - 0.014)) + (1.0 - smoothstep(-w, w, abs(p.z + 2.135) - 0.014))); }
	return vec2(0.0);
}


vec3 bump(vec3 n, vec3 g) { return normalize(n - (g - n * dot(g, n))); }

float grooves(float x, float an, float kind_, float smear) { // Profil: Längsrillen und schräge Rillen, in Fahrt verwischt
	float ax = abs(x); float rib = kind_ > 1.5 ? smoothstep(0.007, 0.004, abs(ax - 0.045)) + smoothstep(0.007, 0.004, abs(ax - 0.110)) : smoothstep(0.005, 0.003, abs(ax - 0.07)); float q = fract(an * (kind_ > 1.5 ? 34.0 : 46.0) + ax * 5.0) - 0.5; float cut = smoothstep(0.17, 0.12, abs(q)) * smoothstep(0.012, 0.03, ax) * smoothstep(0.186, 0.17, ax) * (kind_ > 1.5 ? 1.0 : 0.8);
	return clamp(rib + mix(cut, 0.28, smear), 0.0, 1.0);
}

void fragment() {
	vec3 n = normalize(ln); vec3 c = COLOR.rgb; float ao = COLOR.a; float rough = 0.5; float metal = 0.0; float coat = 0.0; float px = length(fwidth(lp)); vec3 emi = vec3(0.0); vec3 a = abs(n); vec2 uv = a.y > max(a.x, a.z) ? lp.xz : (a.x > a.z ? lp.zy : lp.xy);
	if (kind == 0) { // Lack
		bool side = a.x > 0.52; float f = (-lp.z + 3.1) / 6.2; vec2 t = side ? vec2(f, 1.0 - ((ln.x > 0.0 ? 0.8 : 0.6) + lp.y / 6.2)) : vec2(f, 1.0 - (0.2 + (1.2 - lp.x * (ln.y < 0.0 ? -1.0 : 1.0)) / 6.2));
		vec3 ex = dFdx(lp) / 6.2; vec3 ey = dFdy(lp) / 6.2; float flip = ln.y < 0.0 ? -1.0 : 1.0; vec2 gx = side ? -ex.zy : vec2(-ex.z, ex.x * flip); vec2 gy = side ? -ey.zy : vec2(-ey.z, ey.x * flip); // eigene Ableitungen: an der Naht zwischen Seite und Oberseite blitzen sonst weiße Punkte auf
		vec4 q = textureGrad(livery_n, t, gx, gy); float white; float red;
		if (own > 0.5) { // Lack aus der Garage
			vec2 lg = textureGrad(logos, t, gx, gy).rg;
			if (design == 0) { vec3 l = to_lin(textureGrad(livery, t, gx, gy).rgb); white = smoothstep(0.25, 0.6, min(l.r, min(l.g, l.b))); red = COLOR.r > 0.4 ? 1.0 : smoothstep(0.12, 0.45, l.r - l.b); if (COLOR.r > 0.4) white = 0.0; float no = smoothstep(0.2, 0.6, lg.g); red = max(red, no); white = max(white * (1.0 - no), lg.r); }
			else { vec2 k = pattern(lp, px * 0.7 + 0.0005); red = max(k.x, design == 4 ? 0.0 : step(0.4, COLOR.r)); white = max(k.y * step(COLOR.r, 0.4), lg.r); }
		} else { vec3 l = to_lin(textureGrad(livery, t, gx, gy).rgb); white = smoothstep(0.25, 0.6, min(l.r, min(l.g, l.b))); red = smoothstep(0.12, 0.45, l.r - l.b); if (COLOR.r > 0.4 || side && abs(lp.z - 1.72) < 0.17 && abs(lp.y - 0.785) < 0.085) { red = 1.0; white = 0.0; } }
		c = mix(mix(base, accent, red), trim, white); vec2 g = (q.rg * 2.0 - 1.0) * 0.9; n = side ? bump(n, vec3(0.0, -g.y, g.x)) : bump(n, vec3(g.y, 0.0, g.x));
		float gap = smoothstep(0.1, 0.9, q.a); float dirt = q.b * smoothstep(0.75, 0.1, lp.y) * 0.55 + 0.05 * q.b; metal = 0.55 * (1.0 - white) * (1.0 - red * 0.55); rough = 0.30; coat = 1.0 - gap * 0.9 - dirt * 0.5;
		if (own > 0.5) { if (finish == 0) metal = 0.0; else if (finish == 2) { metal = 0.1; rough = 0.62; coat = 0.0; } else if (finish == 3) { metal = 0.85 * (1.0 - white); rough = 0.10; coat *= 0.4; c = mix(sqrt(c) * 0.85 + 0.04, c, white); } }
		c *= 1.0 - 0.75 * gap; c = mix(c, vec3(0.05, 0.046, 0.042), clamp(dirt, 0.0, 1.0) * 0.5); ao *= 1.0 - gap * 0.6;
	} else if (kind == 1) { // Carbon
		vec2 w = uv * 420.0; vec2 id = floor(w); float tw = mod(id.x + id.y, 4.0) < 2.0 ? 1.0 : 0.0; float f = clamp(1.0 - px * 480.0, 0.0, 1.0); c = mix(vec3(0.024), mix(vec3(0.010), vec3(0.042), tw), f); if (COLOR.r > 0.2 && COLOR.b > COLOR.r + 0.05) c = c * 7.0 + 0.06;
		rough = 0.35; metal = 0.3; coat = 0.45;
	} else if (kind == 5) { // Reifen
		float r = length(lp.yz); float an = atan(lp.z, lp.y) / TAU; float sg = sign(lp.x);
		if (a.x > 0.55) {
			vec2 q = vec2(an * -sg * 2.0, 1.0 - (r - 0.245) / 0.082); vec3 k = textureLod(tyre_tex, q, clamp(log2(px * 1400.0), blur * 4.5, 8.0)).rgb * step(0.245, r) * step(r, 0.327); c = mix(mix(vec3(0.020), vec3(0.62), k.r), band, k.g); rough = 0.62;
		} else { float gr = mix(texture(detail, vec2(lp.x * 9.0, an * 20.0)).a * 0.5, texture(detail, vec2(lp.x * 9.0, an * 3.0)).a * 0.5, blur) + 0.45; float ed = smoothstep(0.55, 1.0, abs(lp.x) / 0.19); c = vec3(0.030) * (0.55 + 0.7 * gr) * mix(1.0, 1.5, ed); rough = mix(0.55, 0.85, ed); if (tread > 0.5) c *= 1.0 - 0.85 * grooves(lp.x, an, tread, blur); }
	} else if (kind == 6) { // Helm
		vec3 q = (lp - vec3(0.0, 0.795, 0.15)) / vec3(0.122, 0.142, 0.15); float u = atan(abs(q.x), -q.z) / PI; float v = q.y; float w1 = v - 0.55 + 1.15 * u - 0.55 * u * u; c = vec3(0.70, 0.71, 0.73); c = mix(c, accent, step(0.10, w1) * step(w1, 0.62)); c = mix(c, base * 1.3, max(step(0.30, -v + 0.28 * sin(u * 5.0)), step(abs(q.x), 0.10) * step(0.1, v))); if (COLOR.r > 0.8 && COLOR.g < 0.2) c = accent; rough = 0.30; coat = 1.0;
	} else if (kind == 7) { c = vec3(0.012); rough = 0.05; coat = 1.0; // Visier, Glas
	} else if (kind == 3) { // Stoff
		vec2 w = uv * 900.0; float f = clamp(1.0 - px * 900.0, 0.0, 1.0); c *= mix(1.0, 0.7 + 0.6 * abs(sin(w.x) * sin(w.y)), f); float fold = texture(detail, uv * 1.7).b - 0.5; n = bump(n, vec3(fold, fold * 0.7, -fold) * 0.5); rough = 0.92; c = max(c, vec3(0.012));
	} else if (kind == 4) { rough = 0.4; metal = 0.9; c = max(c, vec3(0.16)) * 1.4; // Metall
	} else if (kind == 8) { c = vec3(0.7); metal = 1.0; rough = 0.04; // Spiegel
	} else if (kind == 9) { c = mix(base, vec3(0.02), 0.5); metal = 0.6; rough = 0.35; coat = 0.8; float r = length(lp.yz); c = mix(c, accent, smoothstep(0.002, 0.0, abs(r - 0.19) - 0.006)); // Felge
	} else if (kind == 11) { // Startnummer: UV2 über die Fläche, zwei Stellen
		c = accent; rough = 0.35; coat = 0.6; vec2 q = UV2; float two = step(9.5, number); vec2 p = vec2((q.x - 0.5) * 2.0, (q.y - 0.5) * 1.12 + 0.5); float x = two > 0.5 ? p.x * 1.25 + 1.0 : p.x * 1.25 + 0.5; float n_ = floor(x); float dg = two > 0.5 ? (n_ < 0.5 ? floor(number / 10.0) : mod(number, 10.0)) : number;
		float on = x > 0.0 && x < 1.0 + two && p.y > 0.0 && p.y < 1.0 ? textureLod(digits, vec2((dg + clamp(fract(x), 0.03, 0.97)) / 10.0, p.y), clamp(log2(px * 420.0), 0.0, 5.0)).r : 0.0; c = mix(c, dot(accent, vec3(0.3, 0.6, 0.1)) > 0.3 ? vec3(0.004) : vec3(0.85), on);
	} else if (kind == 12) { c = vec3(0.05, 0.0, 0.0); emi = vec3(1.0, 0.035, 0.02) * mix(0.12, 3.4, brake); // Rücklicht
	} else if (kind == 14) { c = vec3(0.004, 0.005, 0.008); rough = 0.15; coat = 0.4; // Bildschirmrand
	} else if (kind == 2) { rough = 0.75; // Gummi
	} else { rough = 0.34; coat = 0.5; c = max(c, vec3(0.014)); if (kind == 13 && tinted > 0.5) { c = tint; coat = 1.0; } emi = c * 0.05 * smoothstep(0.25, 0.5, max(c.r, max(c.g, c.b))); } // Knöpfe, Halo
	float pearl = 0.0;
	if (wet_level > 0.01 && hall < 0.5) { // Regen auf dem Auto
		if (kind == 0 || kind == 1 || kind == 6 || kind == 7 || kind == 13) { float f = clamp(1.0 - px * 170.0, 0.0, 1.0); if (f > 0.0) { vec3 b = beads(uv * 95.0) * f; pearl = b.z; n = normalize(n + (a.y > max(a.x, a.z) ? vec3(b.x, 0.0, b.y) : (a.x > a.z ? vec3(0.0, b.y, b.x) : vec3(b.xy, 0.0))) * 0.9); } coat = max(coat, 0.55 * wet_level); c *= 1.0 - 0.18 * wet_level; }
		else if (kind == 5) { rough = mix(rough, 0.32, wet_level); c *= 0.8; }
	}
	vec3 nw = normalize(mat3(MODEL_MATRIX) * n); vec3 v = normalize(CAMERA_POSITION_WORLD - wpos); vec3 sn = normalize(mix(nw, normalize(wn), (kind == 0 || kind == 6 ? 0.93 : 0.4) * (1.0 - pearl)));
	float occ = clamp(ao * 1.6, 0.0, 1.0); float nv = clamp(dot(sn, v), 0.0, 1.0); float turn = length(fwidth(sn)); float rim = smoothstep(0.02, 0.14 + turn * 1.5, nv); float fr = 0.04 + 0.96 * pow(1.0 - nv, 5.0) * rim; // ganz am Rand stimmt die Normale nicht mehr: ohne die Blende flimmert dort eine helle Linie
	bool lamps = px < 0.05 && (kind == 0 || kind == 6 || kind == 7 || kind == 13); // Lampen spiegeln sich nur in Lack, Helm und Halo, und nur von nahem
	vec3 am = hall > 0.5 ? vec3(0.16, 0.17, 0.19) : mix(vec3(0.035, 0.034, 0.033), sky_top * max(dusk, sunlit) * 0.9 + vec3(0.03, 0.032, 0.040), nw.y * 0.5 + 0.5) + LAMP_COL * fl.w * 0.07 * (1.0 - nw.y * 0.5); // Boden wirft Licht zurück
	vec3 key = LAMP_COL * fl.w * max(dot(nw, fl.xyz), 0.0) + sun_col * sun_vis * max(dot(nw, sun_dir), 0.0);
	vec3 rv = reflect(-v, nw); float sh = mix(90.0, 4.0, sqrt(rough)); vec3 ld = normalize(fl.xyz + vec3(0.0, 1e-3, 0.0)); vec3 f0 = mix(vec3(0.04), c, metal); vec3 f = f0 + (max(vec3(1.0 - rough), f0) - f0) * pow(1.0 - clamp(dot(nw, v), 0.0, 1.0), 5.0) * rim;
	vec3 o = c * (1.0 - metal) * (key + am) * mix(0.35, 1.0, ao);
	if (occ > 0.08) { // im dunklen Fußraum und in Ritzen gibt es nichts zu spiegeln, das spart ein Drittel der Rechnung im Cockpit
		float gl = (sh + 2.0) * 0.06; vec3 spec = surround(rv, rough * rough, lamps, turn * 2.0) * 1.4 + LAMP_COL * fl.w * 0.25 * pow(max(dot(rv, ld), 0.0), 4.0) + sun_col * sun_vis * gl * pow(max(dot(rv, sun_dir), 0.0), sh); o += spec * f * occ * occ * (1.0 - fr * coat);
		if (coat > 0.02) { vec3 rc = reflect(-v, sn); o += (surround(rc, 0.004, lamps, turn * 2.0) + sun_col * sun_vis * 12.0 * pow(max(dot(rc, sun_dir), 0.0), 900.0)) * fr * coat * occ * occ; }
	}
	ALBEDO = to_out(o + emi);
}
