shader_type spatial;
// Wood that has been used and washed for years. The grain runs along `along`
// (0, 1, 2 for x, y, z). For cork, set `rings` to 0 and `pores` to 1.
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://art/shaders/frosting.gdshaderinc"

uniform vec3 light_wood : source_color = vec3(0.8, 0.63, 0.45);
uniform vec3 dark_wood : source_color = vec3(0.6, 0.42, 0.28);
uniform int along = 1;
uniform float rings = 26.0;
uniform float pores = 0.35;
uniform float rough = 0.62;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 p = along == 0 ? at.xyz : (along == 1 ? at.yzx : at.zxy);
	float pixel = length(fwidth(at));
	float bend = frost_value(p * vec3(0.9, 2.6, 2.6));
	float ring = 0.5 + 0.5 * sin((length(p.yz * vec2(1.0, 0.55) + vec2(0.31, 0.2)) + bend * 0.1) * rings);
	float grain = frost_value(p * vec3(2.2, 34.0, 34.0)) * frost_visible(20.0, pixel);
	float pore = smoothstep(0.35, 0.7, frost_value(p * vec3(rings > 0.0 ? 7.0 : 26.0, 30.0, 30.0) + 4.0)) * frost_visible(20.0, pixel);
	float dark = (rings > 0.0 ? 0.5 * ring * ring : 0.2 + 0.2 * bend) + 0.2 * grain;
	vec3 albedo = mix(light_wood, dark_wood, clamp(dark, 0.0, 1.0));
	albedo = mix(albedo, dark_wood * 0.6, pore * pores);
	albedo *= 1.0 + 0.09 * bend;
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough + 0.12 * grain, 0.2, 1.0);
	SPECULAR = 0.35;
}
