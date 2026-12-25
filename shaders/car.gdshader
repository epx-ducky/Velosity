shader_type spatial;
// Alle Oberflächen des Autos. COLOR = Farbton, alpha = Umgebungsverdeckung.
#include "light.gdshaderinc"
const int PAINT = 0; const int CARBON = 1; const int RUBBER = 2; const int FABRIC = 3; const int METAL = 4; const int TYRE = 5; const int HELMET = 6; const int VISOR = 7; const int MIRROR = 8; const int HUB = 9; const int MATT = 10;
uniform int kind = 0;
uniform sampler2D livery : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D livery_n : repeat_disable, filter_linear_mipmap_anisotropic; // RG Normale, B Schmutz, A Fugen
uniform sampler2D tyre_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform sampler2D rear : source_color, repeat_disable, filter_linear; // Rückspiegelbild, nur eigenes Auto
uniform float has_rear = 0.0;
uniform vec3 base = vec3(0.004, 0.016, 0.075);
uniform vec3 accent = vec3(0.80, 0.045, 0.012);
uniform sampler2D logos : repeat_disable, filter_linear_mipmap_anisotropic; // R Sponsoren, G die 07
uniform vec3 trim = vec3(0.74); // Schrift und Linien
uniform float own = 0.0; // 1 = Lack aus der Garage
uniform int finish = 1; // 0 Glanz, 1 Metallic, 2 Matt, 3 Chrom
uniform int design = 0; // 0 Streifen, 1 Blitz, 2 Verlauf, 3 Karo, 4 Einfarbig
uniform vec3 tint = vec3(0.014); // Halo
uniform float tinted = 0.0;
uniform float night = 0.0;
uniform float sunlit = 0.0;
uniform float dusk = 0.0; // 1 = heller Dämmerungshimmel
uniform vec3 sky_top = vec3(0.35, 0.48, 0.7);
uniform vec3 sky_hor = vec3(1.0, 0.8, 0.6);
uniform float plain = 0.0; // Gegner: ohne die 07 der Lackierung, sie tragen eigene Startnummern
uniform vec3 band = vec3(0.75, 0.42, 0.01); // Farbe der Reifensorte
uniform float tread = 0.0; // Rillen: 0 Slick, 1 Intermediate, 2 Regenreifen
uniform float blur = 0.0; // Drehunschärfe der Räder
uniform vec4 along = vec4(0.0); // Streckenmeter, Querabstand, Mastabstand, Lampenhöhe
varying vec3 lp;
varying vec3 ln;
varying vec3 wn;
varying vec3 wpos;

uniform vec3 broken = vec3(0.0); // Frontflügel links, rechts, Heckflügel: ab 0.6 abgerissen

uniform float flap = 0.0; // Klappe im Heckflügel, 1 = offen
varying float turned; // Drehung der Klappe für die Normale

void vertex() {
	lp = VERTEX; ln = NORMAL; turned = 0.0; // Lackbild bleibt an der Klappe haften
	if (flap > 0.0 && kind == PAINT && COLOR.r > 0.4 && VERTEX.z > 2.4 && VERTEX.y > 0.85) { // Klappe dreht um ihre Hinterkante, der Spalt wird 85 mm groß
		float w = 0.44 * flap; mat2 m = mat2(vec2(cos(w), sin(w)), vec2(-sin(w), cos(w))); // (y, z)
		VERTEX.yz = vec2(0.984, 2.588) + m * (VERTEX.yz - vec2(0.984, 2.588)); NORMAL.yz = m * NORMAL.yz; turned = w;
	}
	if (VERTEX.z < -2.4 && VERTEX.y < 0.34 && abs(VERTEX.x) > 0.19 && (VERTEX.x < 0.0 ? broken.x : broken.y) >= 0.6) VERTEX = vec3(sign(VERTEX.x) * 0.18, 0.2, -2.45); // Stumpf an der Nase
	if (VERTEX.z > 2.12 && VERTEX.y > 0.5 && broken.z >= 0.6) VERTEX = vec3(0.0, 0.55, 2.2);
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float h31(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }

uniform mat3 frame = mat3(1.0); // Welt -> (rechts, hoch, vorn) der Strecke

// Umgebung, wie sie sich in Lack und Visier spiegelt: Lampenreihen, Stadtlicht, Himmel, heller Asphalt.
vec3 surround(vec3 r, float soft) {
	vec3 q = frame * r;
	if (night < 0.5) return mix(vec3(0.10, 0.09, 0.08), mix(vec3(1.0, 0.8, 0.6), vec3(0.35, 0.48, 0.7), clamp(q.y * 2.0, 0.0, 1.0)), smoothstep(-0.05, 0.05, q.y)) * 0.6;
	if (sunlit > 0.5) return mix(vec3(0.075, 0.074, 0.072) * (0.5 + length(sky_hor)), mix(sky_hor, sky_top, 1.0 - exp(-max(q.y, 0.0) * 3.0)), smoothstep(-0.04 - soft, 0.04 + soft, q.y));
	float up = smoothstep(-0.03 - soft, 0.03 + soft, q.y);
	vec3 low = vec3(0.060, 0.058, 0.055) * (0.35 + 0.65 * smoothstep(0.0, -0.5, q.y));
	vec3 high = sky_top * dusk + vec3(0.006, 0.008, 0.013) + vec3(0.16, 0.115, 0.07) * exp(-abs(q.y) * 13.0) + vec3(0.05, 0.05, 0.055) * exp(-pow((q.y - 0.16) * 11.0, 2.0)) * smoothstep(0.25, 0.7, abs(q.x));
	vec3 c = mix(low, high, up);
	if (q.y > 0.04) {
		float t = along.w / q.y; float x = q.x * t + along.y; float s = q.z * t + along.x;
		for (int k = 0; k < 2; k++) {
			float sg = k == 0 ? -1.0 : 1.0; float a = fract((s + float(k) * along.z * 0.5) / along.z + 0.5) - 0.5; float w = 0.02 * t * (soft * 28.0 + 0.35);
			vec2 d = vec2((a * along.z) / (3.0 + w), (x - sg * 16.5) / (2.1 + w));
			float e = max(abs(d.x), abs(d.y)); float lamp = 1.0 - smoothstep(0.75 - min(soft * 2.0, 0.5), 1.0 + soft * 3.0, mix(e, length(d), clamp(soft * 8.0, 0.0, 1.0)));
			c += vec3(1.0, 0.95, 0.86) * lamp * (34.0 / (1.0 + soft * 150.0)) * smoothstep(0.04, 0.16, q.y);
		}
	}
	return c;
}

// Muster der Garage im Raum des Autos, dadurch passt es über alle Kanten. x = Akzent, y = Linie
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
	vec3 n = normalize(ln); vec3 c = COLOR.rgb; float ao = COLOR.a; float rough = 0.5; float metal = 0.0; float coat = 0.0; float spec = 0.5; float px = length(fwidth(lp)); vec3 emi = vec3(0.0);
	vec3 a = abs(n); vec2 uv = a.y > max(a.x, a.z) ? lp.xz : (a.x > a.z ? lp.zy : lp.xy);
	if (kind == PAINT) {
		bool side = a.x > 0.52; float f = (-lp.z + 3.1) / 6.2;
		vec2 t = side ? vec2(f, 1.0 - ((ln.x > 0.0 ? 0.8 : 0.6) + lp.y / 6.2)) : vec2(f, 1.0 - (0.2 + (1.2 - lp.x * (ln.y < 0.0 ? -1.0 : 1.0)) / 6.2));
		vec3 l = to_lin(texture(livery, t).rgb); vec4 q = texture(livery_n, t);
		float white = smoothstep(0.25, 0.6, min(l.r, min(l.g, l.b))); float red = smoothstep(0.12, 0.45, l.r - l.b); 
		if (COLOR.r > 0.4 || plain > 0.5 && side && abs(lp.z - 1.72) < 0.17 && abs(lp.y - 0.785) < 0.085) { red = 1.0; white = 0.0; }
		if (own > 0.5) {
			vec2 lg = texture(logos, t).rg; if (design == 0) { red = max(red, smoothstep(0.2, 0.6, lg.g)); white = max(white * (1.0 - smoothstep(0.2, 0.6, lg.g)), lg.r); }
			else { vec2 k = pattern(lp, px * 0.7 + 0.0005); red = max(k.x, design == 4 ? 0.0 : step(0.4, COLOR.r)); white = max(k.y * step(COLOR.r, 0.4), lg.r); }
		}
		c = mix(mix(base, accent, red), trim, white);
		vec2 g = (q.rg * 2.0 - 1.0) * 0.9; n = side ? bump(n, vec3(0.0, -g.y, g.x)) : bump(n, vec3(g.y, 0.0, g.x));
		float gap = smoothstep(0.1, 0.9, q.a); float dirt = q.b * smoothstep(0.75, 0.1, lp.y) * 0.55 + 0.05 * q.b; if (own > 0.5 && finish == 3) dirt *= 0.15;
		metal = 0.9 * (1.0 - white) * (1.0 - red * 0.55); rough = 0.30; coat = 1.0 - gap * 0.9 - dirt * 0.5; float flake = 1.0;
		if (own > 0.5 && finish != 1) { flake = 0.0; if (finish == 0) metal = 0.0; else if (finish == 2) { metal = 0.15 * (1.0 - white); rough = 0.62; coat = 0.0; spec = 0.35; } else { metal = 0.72 * (1.0 - white); rough = 0.10; coat *= 0.4; c = mix(sqrt(c) * 0.85 + 0.04, c, white); } }
		float fl = flake * clamp(1.0 - px * 900.0, 0.0, 1.0); vec3 id = floor(lp * 1400.0); vec3 fk = vec3(h31(id), h31(id + 7.0), h31(id + 13.0)) - 0.5;
		n = normalize(n + fk * 0.35 * fl * (1.0 - white)); c *= 1.0 - 0.75 * gap;
		c = mix(c, vec3(0.05, 0.046, 0.042), clamp(dirt, 0.0, 1.0) * 0.5); rough = mix(rough, 0.8, dirt * 0.6); metal *= 1.0 - dirt; ao *= 1.0 - gap * 0.6;
	} else if (kind == CARBON) {
		vec2 w = uv * 420.0; vec2 id = floor(w); float tw = mod(id.x + id.y, 4.0) < 2.0 ? 1.0 : 0.0; float f = clamp(1.0 - px * 480.0, 0.0, 1.0);
		vec2 fr = fract(w) - 0.5; vec3 g = a.y > max(a.x, a.z) ? (tw > 0.5 ? vec3(fr.x, 0.0, 0.0) : vec3(0.0, 0.0, fr.y)) : (a.x > a.z ? (tw > 0.5 ? vec3(0.0, 0.0, fr.x) : vec3(0.0, fr.y, 0.0)) : (tw > 0.5 ? vec3(fr.x, 0.0, 0.0) : vec3(0.0, fr.y, 0.0)));
		n = bump(n, g * 0.35 * f); c = mix(vec3(0.014), mix(vec3(0.008), vec3(0.024), tw), f); if (COLOR.r > 0.2 && COLOR.b > COLOR.r + 0.05) c = c * 7.0 + 0.06; // silbergraues Carbon am Lenkrad
		float d = texture(detail, uv * 0.6).b; rough = 0.30 + 0.25 * d; metal = 0.35; coat = 0.55 * (1.0 - d * 0.5); c = mix(c, vec3(0.035, 0.032, 0.029), smoothstep(0.35, 1.0, d) * smoothstep(0.5, 0.0, lp.y) * 0.45);
	} else if (kind == TYRE) {
		float r = length(lp.yz); float an = atan(lp.z, lp.y) / TAU; float sg = sign(lp.x); vec4 dt = texture(detail, vec2(an * 3.0, lp.x * 1.4));
		if (a.x > 0.55) {
			vec2 q = vec2(an * -sg * 2.0, 1.0 - (r - 0.245) / 0.082); vec2 dx = vec2(fwidth(lp.y) + fwidth(lp.z), 0.0) * 0.6; vec3 k = vec3(0.0);
			for (int i = -4; i <= 4; i++) k += textureGrad(tyre_tex, q + vec2(float(i) * 0.02 * blur, 0.0), dx, dx.yx * 6.0).rgb / 9.0;
			k *= step(0.245, r) * step(r, 0.327);
			c = vec3(0.020) * (0.8 + dt.b * 0.6); c = mix(c, vec3(0.62), k.r); c = mix(c, band, k.g); rough = 0.62; n = bump(n, vec3(0.0, sin(r * 900.0) * lp.y, sin(r * 900.0) * lp.z) * 0.5 * clamp(1.0 - px * 500.0, 0.0, 1.0));
		} else {
			/* im Stand körnig, in Fahrt längs verwischt */ float gr = mix(texture(detail, vec2(lp.x * 9.0, an * 20.0)).a * 0.5 + texture(detail, vec2(lp.x * 11.0, an * 25.0)).b, texture(detail, vec2(lp.x * 9.0, an * 6.0)).a * 0.5 + texture(detail, vec2(lp.x * 11.0, an * 1.5)).b, blur); float ed = smoothstep(0.55, 1.0, abs(lp.x) / 0.19);
			c = vec3(0.030) * (0.55 + 0.7 * gr) * mix(1.0, 1.5, ed); rough = mix(0.58, 0.85, ed) + gr * 0.08; n = bump(n, vec3(gr - 0.5, 0.0, 0.0) * 0.25);
			if (tread > 0.5) c *= 1.0 - 0.85 * grooves(lp.x, an, tread, blur);
		}
		spec = 0.35;
	} else if (kind == HELMET) {
		vec3 q = (lp - vec3(0.0, 0.795, 0.15)) / vec3(0.122, 0.142, 0.15); float u = atan(abs(q.x), -q.z) / PI; float e = fwidth(u) + 0.004; float v = q.y;
		c = vec3(0.70, 0.71, 0.73); metal = 0.1; float w1 = v - 0.55 + 1.15 * u - 0.55 * u * u;
		#define EDGE(x) smoothstep(-e, e, x)
		float r1 = EDGE(w1 - 0.10) * EDGE(0.62 - w1); c = mix(c, accent, r1); float r2 = EDGE(w1 - 0.02) * EDGE(0.06 - w1) + EDGE(w1 - 0.66) * EDGE(0.71 - w1); c = mix(c, vec3(0.55, 0.42, 0.22), r2); metal = mix(metal, 1.0, r2);
		float b1 = EDGE(-0.30 - v + 0.28 * sin(u * 5.0)); c = mix(c, base * 1.3, b1); metal = mix(metal, 0.75, b1); float top = EDGE(0.10 - abs(q.x)) * EDGE(v - 0.1); c = mix(c, base * 1.3, top); metal = mix(metal, 0.7, top); 
		vec3 id = floor(lp * 1900.0); n = normalize(n + (vec3(h31(id), h31(id + 5.0), h31(id + 9.0)) - 0.5) * 0.25 * metal * clamp(1.0 - px * 1100.0, 0.0, 1.0));
		if (COLOR.r > 0.8 && COLOR.g < 0.2) c = accent;
		rough = 0.30; coat = 1.0;
	} else if (kind == VISOR) { c = vec3(0.012); rough = 0.05; metal = 0.0; coat = 1.0; emi = vec3(0.0);
	} else if (kind == FABRIC) {
		vec2 w = uv * 900.0; float f = clamp(1.0 - px * 900.0, 0.0, 1.0); c *= mix(1.0, 0.7 + 0.6 * abs(sin(w.x) * sin(w.y)), f); float fold = texture(detail, uv * 1.7).b - 0.5; n = bump(n, (vec3(fold, fold * 0.7, -fold) + vec3(sin(w.x), sin(w.y), sin(w.x + w.y)) * 0.25 * f) * 0.4); c *= 0.95 + fold * 0.1; rough = 0.92; spec = 0.25; c = max(c, vec3(0.012));
	} else if (kind == METAL) { float d = texture(detail, uv * 1.3).a; rough = 0.28 + d * 0.25; metal = 1.0; c = max(c, vec3(0.16)) * 1.4;
	} else if (kind == MIRROR) { c = vec3(0.7); metal = 1.0; rough = 0.04;
	} else if (kind == HUB) { c = mix(base, vec3(0.02), 0.5); metal = 0.7; rough = 0.35; coat = 0.8; float r = length(lp.yz); c = mix(c, accent, smoothstep(0.002, 0.0, abs(r - 0.19) - 0.006));
	} else if (kind == RUBBER) { rough = 0.75; spec = 0.35; n = bump(n, vec3(h21(floor(uv * 1500.0)) - 0.5) * 0.2 * clamp(1.0 - px * 900.0, 0.0, 1.0));
	} else { rough = 0.34; coat = 0.5; c = max(c, vec3(0.014)); if (tinted > 0.5) { c = tint; coat = 1.0; } emi = c * 0.05 * smoothstep(0.25, 0.5, max(c.r, max(c.g, c.b))); /* Knöpfe leuchten schwach */ n = normalize(n + (vec3(h31(floor(lp * 700.0)), h31(floor(lp * 700.0) + 3.0), h31(floor(lp * 700.0) + 9.0)) - 0.5) * 0.03 * clamp(1.0 - px * 500.0, 0.0, 1.0)); }
	vec3 pearl = vec3(0.0);
	if (wet_level > 0.01 && (kind == PAINT || kind == CARBON || kind == HELMET || kind == VISOR || kind == MATT)) { // Regen auf dem Auto
		float f = clamp(1.0 - px * 170.0, 0.0, 1.0); if (f > 0.0) { pearl = beads(uv * 95.0) * f; vec3 g = a.y > max(a.x, a.z) ? vec3(pearl.x, 0.0, pearl.y) : (a.x > a.z ? vec3(0.0, pearl.y, pearl.x) : vec3(pearl.xy, 0.0)); n = normalize(n + g * 0.9); }
		coat = max(coat, 0.55 * wet_level); rough = mix(rough, 0.16, pearl.z); c *= 1.0 - 0.18 * wet_level;
	}
	if (kind == TYRE && wet_level > 0.01) { rough = mix(rough, 0.30, wet_level); c *= 0.8; spec = 0.5; }
	if (turned > 0.0) n.yz = mat2(vec2(cos(turned), sin(turned)), vec2(-sin(turned), cos(turned))) * n.yz;
	vec3 nw = normalize(mat3(MODEL_MATRIX) * n); vec3 v = normalize(CAMERA_POSITION_WORLD - wpos); 
	vec3 smooth_n = normalize(mix(nw, normalize(wn), (kind == PAINT || kind == HELMET ? 0.93 : 0.4) * (1.0 - pearl.z))); if (!FRONT_FACING) { nw = -nw; smooth_n = -smooth_n; }
	float occ = clamp(ao * 1.6, 0.0, 1.0); float nv = clamp(dot(smooth_n, v), 0.0, 1.0); float fr = 0.04 + 0.96 * pow(1.0 - nv, 5.0);
	vec3 rc = surround(reflect(-v, smooth_n), 0.004); vec3 f0 = mix(vec3(0.04 * spec * 2.0), c, metal); vec3 f = f0 + (max(vec3(1.0 - rough), f0) - f0) * pow(1.0 - clamp(dot(nw, v), 0.0, 1.0), 5.0) * (1.0 - 0.85 * coat * sunlit); // am Tag spiegelt flach gesehen nur der Klarlack
	vec3 rb = surround(reflect(-v, nw), rough * rough);
	emi += (rc * fr * coat + rb * f * (1.0 - fr * coat)) * occ * occ;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz); ROUGHNESS = rough; METALLIC = metal; SPECULAR = spec; AO = ao; AO_LIGHT_AFFECT = 0.35;
	if (kind == MIRROR && has_rear > 0.5) { vec2 q = vec2((abs(lp.x) - 0.585) / 0.172, (lp.y - 0.722) / 0.066) + 0.5; vec2 t = vec2(lp.x < 0.0 ? 0.5 - q.x * 0.42 : 0.5 + q.x * 0.42, 1.0 - q.y); c = vec3(0.02); emi = texture(rear, t).rgb * 0.9 + rc * 0.02; rough = 0.3; ROUGHNESS = rough; METALLIC = 0.0; }
	ALBEDO = to_out(c); EMISSION = to_out(emi);
#ifndef BAKED
	if (coat > 0.0 && sunlit < 0.5) { CLEARCOAT = coat; CLEARCOAT_ROUGHNESS = 0.06; }
	if (sunlit > 0.5) RADIANCE = vec4(0.0, 0.0, 0.0, 1.0); // Der Himmel steckt schon in surround. Mit RADIANCE oder CLEARCOAT spiegelt er sich doppelt und der Lack wird silbern
#endif
}
