shader_type spatial;
// The soft shade a cake lays on its plate: how much of the light from above
// and around the cake hides from each spot, darkest right where they touch.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

#include "res://art/shaders/outline.gdshaderinc"

uniform float cake_radius = 1.4;
uniform float cake_height = 1.1;
uniform float plate_radius = 2.0;
uniform vec3 shade_color : source_color = vec3(0.36, 0.22, 0.17);

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float r = length(at.xz);
	float away = max(round_radius(at.xz, cake_radius) - cake_radius, 0.0);
	float wide = 0.5 * (1.0 - away / sqrt(away * away + cake_height * cake_height * 0.3));
	float close = exp(-away / 0.07);
	ALBEDO = shade_color;
	ALPHA = (wide * 0.5 + close * 0.3) * (1.0 - smoothstep(plate_radius - 0.25, plate_radius, r));
}
