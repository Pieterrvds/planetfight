shader_type spatial;
// Smooth models such as rockets. Colour in the vertices, UV.x = glow, UV.y = metal.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 spot;

void vertex() {
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	spot = VERTEX;
}

void fragment() {
	float dirt = texture(noise, spot.xy * 1.3 + spot.z).g * 0.6 + texture(noise, spot.zy * 3.1).g * 0.4;
	ALBEDO = COLOR.rgb * mix(0.86, 1.1, dirt) * (1.0 - UV.x * 0.7);
	EMISSION = COLOR.rgb * UV.x * 1.5;
	SPECULAR = mix(0.25, 0.75, UV.y);
	ROUGHNESS = mix(0.9, 0.34, UV.y);
}
