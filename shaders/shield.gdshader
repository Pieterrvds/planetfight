shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
// See-through dome with a bright rim.
uniform vec3 tint : source_color = vec3(0.45, 0.8, 1.0);
uniform float strength = 1.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(tint, vec3(1.0), rim * 0.6);
	ALPHA = (0.3 + 0.65 * rim) * strength;
}
