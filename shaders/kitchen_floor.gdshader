shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform vec4 color_cream : source_color = vec4(0.98, 0.94, 0.84, 1.0);
uniform vec4 color_sky   : source_color = vec4(0.56, 0.84, 0.99, 1.0);
uniform vec4 color_grout : source_color = vec4(0.76, 0.82, 0.88, 1.0);
uniform float tile_size = 2.0;
uniform float grout_width = 0.045;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 tile_uv = world_pos.xz / tile_size;
	vec2 cell = floor(tile_uv);
	vec2 f = fract(tile_uv);

	bool is_center_zone = abs(world_pos.x) < 6.0 && abs(world_pos.z) < 4.0;
	float checker = mod(cell.x + cell.y, 2.0);

	vec3 base_col = color_cream.rgb;
	if (is_center_zone) {
		base_col = mix(color_sky.rgb, color_cream.rgb, checker * 0.25);
	} else {
		base_col = mix(color_cream.rgb, color_sky.rgb, checker * 0.15);
	}

	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float grout_mask = 1.0 - smoothstep(grout_width * 0.6, grout_width, edge);

	ALBEDO = mix(base_col, color_grout.rgb, grout_mask * 0.55);
	ROUGHNESS = 0.72;
	METALLIC = 0.0;
	SPECULAR = 0.25;
}
