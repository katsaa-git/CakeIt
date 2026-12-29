shader_type spatial;
// Clear kitchen glass: nearly nothing where you look straight through it,
// and a soft pale edge where it curves away.
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.86, 0.95, 0.96);

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = tint;
	ALPHA = mix(0.07, 0.72, edge);
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
}
