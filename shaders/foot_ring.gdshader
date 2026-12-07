shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec4 ring_color : source_color = vec4(0.15, 0.92, 1.0, 0.92);
uniform float inner_radius = 0.36;
uniform float outer_radius = 0.46;

void fragment() {
	float dist = length(UV - vec2(0.5));
	float ring = (1.0 - smoothstep(outer_radius - 0.02, outer_radius, dist))
		* smoothstep(inner_radius, inner_radius + 0.02, dist);
	float soft_fill = (1.0 - smoothstep(0.0, inner_radius, dist)) * 0.18;
	ALBEDO = ring_color.rgb;
	ALPHA = clamp(ring * ring_color.a + soft_fill, 0.0, 1.0);
}
