shader_type canvas_item;

uniform vec4 top_color : source_color = vec4(0.06, 0.42, 0.96, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.04, 0.25, 0.78, 1.0);
uniform vec4 stripe_color : source_color = vec4(0.22, 0.62, 1.0, 0.16);
uniform float speed = 0.08;

void fragment() {
	vec3 grad = mix(top_color.rgb, bottom_color.rgb, UV.y);
	// Radial highlight in center behind hero
	float dist = length((UV - vec2(0.5, 0.48)) * vec2(1.4, 1.0));
	grad += vec3(0.08, 0.22, 0.35) * (1.0 - smoothstep(0.0, 0.65, dist));

	// Scrolling subtle diagonal kitchen-tile pattern
	vec2 p = UV * vec2(14.0, 8.0) + vec2(TIME * speed, -TIME * speed);
	vec2 f = fract(p) - vec2(0.5);
	float dot_mask = 1.0 - smoothstep(0.14, 0.18, length(f));
	float stripe = step(0.5, fract((UV.x + UV.y) * 10.0 - TIME * speed * 0.5)) * 0.05;

	vec3 final_col = mix(grad, stripe_color.rgb + grad, dot_mask * 0.35 + stripe);
	COLOR = vec4(final_col, 1.0);
}
