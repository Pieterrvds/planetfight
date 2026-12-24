shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// A jagged tear in space: bright edges, swirling light inside.
uniform vec3 tint : source_color = vec3(1.0, 0.55, 0.95);
uniform float open = 1.0;

float zigzag(float y) {
	return abs(fract(y * 2.3) - 0.5) * 0.34 + abs(fract(y * 5.1 + 0.3) - 0.5) * 0.14 - 0.12;
}

void fragment() {
	float y = UV.y * 2.0 - 1.0;
	float x = UV.x * 2.0 - 1.0 - zigzag(UV.y);
	float width = 0.42 * open * pow(max(0.0, 1.0 - y * y), 0.8);
	float d = abs(x) - width;
	float inside = 1.0 - smoothstep(-0.02, 0.02, d);
	float edge = exp(-abs(d) * 16.0) * smoothstep(1.0, 0.8, abs(y)) * open;
	float swirl = 0.5 + 0.5 * sin(x * 9.0 + sin(y * 7.0 + TIME * 2.0) * 2.0 - TIME * 3.0);
	ALBEDO = mix(tint * (0.25 + 0.55 * swirl), vec3(1.0, 0.96, 1.0), clamp(edge, 0.0, 1.0));
	ALPHA = clamp(inside * 0.85 + edge, 0.0, 1.0);
}
