shader_type spatial;

uniform vec3 base : source_color = vec3(0.86, 0.6, 0.06);
uniform float metal = 0.2;
uniform float rough = 0.5;
uniform sampler2D dirt : source_color, filter_linear_mipmap, repeat_enable;
uniform float has_dirt = 0.0;
uniform float dirt_amt = 1.0;
uniform mat4 inv_root = mat4(1.0);

varying vec3 lp;
varying vec3 ln;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lp = (inv_root * vec4(w, 1.0)).xyz;
	ln = normalize(mat3(inv_root) * (mat3(MODEL_MATRIX) * NORMAL));
}

void fragment() {
	vec3 bl = abs(ln);
	bl /= (bl.x + bl.y + bl.z);
	vec3 d = texture(dirt, lp.zy * 0.55).rgb * bl.x + texture(dirt, lp.xz * 0.55).rgb * bl.y + texture(dirt, lp.xy * 0.55).rgb * bl.z;
	d = mix(vec3(0.33, 0.27, 0.2), d, has_dirt);
	float nse = dot(d, vec3(0.333));
	float low = smoothstep(2.1, 0.1, lp.y);
	float k = clamp(dirt_amt * (low * 0.9 + 0.06) * smoothstep(0.08, 0.5, nse + low * 0.4), 0.0, 0.93);
	ALBEDO = mix(base, d * 0.85, k);
	METALLIC = metal * (1.0 - k);
	ROUGHNESS = mix(rough, 0.96, k);
}
