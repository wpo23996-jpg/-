shader_type spatial;
render_mode cull_back;

// r = height (m), g = freshly moved soil, b = track marks
uniform sampler2D hmap : filter_linear, repeat_disable;
uniform float size = 64.0;
uniform float cells = 160.0;

uniform sampler2D alb_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rgh_a : filter_linear_mipmap, repeat_enable;
uniform sampler2D alb_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rgh_b : filter_linear_mipmap, repeat_enable;
uniform sampler2D alb_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_c : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rgh_c : filter_linear_mipmap, repeat_enable;
uniform float has_c = 0.0;
uniform float has_rc = 0.0;
uniform float tile_c = 0.22;
uniform float has_a = 0.0;
uniform float has_b = 0.0;
uniform float has_ra = 0.0;
uniform float has_rb = 0.0;
uniform float tile_a = 0.3;
uniform float tile_b = 0.36;

varying vec3 wp;
varying vec2 huv;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	huv = w.xz / size + 0.5;
	float hc = textureLod(hmap, huv, 0.0).r;
	VERTEX.y = hc;
	wp = vec3(w.x, hc, w.z);
}

void fragment() {
	float e = 1.0 / cells;
	float c = size / cells;
	vec4 hm = texture(hmap, huv);
	float hl = texture(hmap, huv - vec2(e, 0.0)).r;
	float hr = texture(hmap, huv + vec2(e, 0.0)).r;
	float hd = texture(hmap, huv - vec2(0.0, e)).r;
	float hu = texture(hmap, huv + vec2(0.0, e)).r;
	vec3 n = normalize(vec3(hl - hr, 2.0 * c, hd - hu));
	vec3 t = normalize(vec3(2.0 * c, hr - hl, 0.0));
	vec3 b = normalize(cross(n, t));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	TANGENT = normalize((VIEW_MATRIX * vec4(t, 0.0)).xyz);
	BINORMAL = normalize((VIEW_MATRIX * vec4(b, 0.0)).xyz);

	vec2 ua = wp.xz * tile_a;
	vec2 ub = wp.xz * tile_b;
	vec3 ca = mix(vec3(0.43, 0.36, 0.27), texture(alb_a, ua).rgb * vec3(0.72, 0.63, 0.52), has_a);
	float macro = mix(1.0, 0.55 + 1.0 * texture(alb_a, wp.xz * 0.013).g, has_a);
	vec3 cb = mix(vec3(0.24, 0.17, 0.11), texture(alb_b, ub).rgb * 0.8, has_b);
	float f = smoothstep(0.05, 0.7, hm.g);
	float slope = 1.0 - n.y;
	vec3 col = mix(ca * macro, cb, f);
	col *= 1.0 - 0.28 * hm.b * f;
	col *= 1.0 - 0.25 * smoothstep(0.05, 0.4, slope) * f;
	// grass field around the cleared site, with a ragged edge
	vec2 uc = wp.xz * tile_c;
	float edge = max(abs(wp.x), abs(wp.z)) - size * 0.5 + 2.5;
	float rag = texture(alb_a, wp.xz * 0.031).r + 0.5 * texture(alb_a, wp.xz * 0.11).g;
	float g = smoothstep(-2.0, 3.5, edge + (rag - 0.75) * 9.0) * has_c * (1.0 - f);
	vec3 cc = texture(alb_c, uc).rgb * (0.7 + 0.6 * texture(alb_c, wp.xz * 0.017).g);
	col = mix(col, cc, g);
	ALBEDO = col;
	float ra = mix(0.95, texture(rgh_a, ua).r, has_ra);
	float rb = mix(0.82, texture(rgh_b, ub).r, has_rb);
	float rc = mix(0.9, texture(rgh_c, uc).r, has_rc);
	ROUGHNESS = mix(mix(ra, rb * 0.92, f), rc, g);
	vec3 na = mix(vec3(0.5, 0.5, 1.0), texture(nor_a, ua).rgb, has_a);
	vec3 nb = mix(vec3(0.5, 0.5, 1.0), texture(nor_b, ub).rgb, has_b);
	vec3 nc = mix(vec3(0.5, 0.5, 1.0), texture(nor_c, uc).rgb, has_c);
	NORMAL_MAP = mix(mix(na, nb, f), nc, g);
	NORMAL_MAP_DEPTH = 1.3;
	SPECULAR = 0.35;
}
