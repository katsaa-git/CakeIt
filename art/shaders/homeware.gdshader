shader_type spatial;
// Things a kitchen has had for years: enamel with chipped edges, speckled
// stoneware with a glaze that stops short of the foot, painted tins worn down
// to the metal, eggshell. From the mesh: COLOR.r is 1 outside and 0 inside,
// COLOR.g how easily the paint wears off here (rims, corners, dents).
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://art/shaders/frosting.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.93, 0.9, 0.82);
uniform vec3 trim : source_color = vec3(0.2, 0.27, 0.36);
uniform vec3 inner : source_color = vec3(0.94, 0.92, 0.86);
// What shows where the paint is gone, and where the glaze ends.
uniform vec3 under : source_color = vec3(0.23, 0.21, 0.2);
uniform vec3 speck : source_color = vec3(0.36, 0.26, 0.19);
// Painted lines: height, half their width.
uniform vec2 bands[4];
uniform float speckle : hint_range(0.0, 1.0) = 0.0;
uniform float speck_size = 46.0;
uniform float wear : hint_range(0.0, 1.0) = 0.0;
uniform float bare_below = -10.0;
uniform float mottle = 0.05;
uniform float rough = 0.24;
uniform float glazed = 0.5;
uniform float metal_under = 0.0;

varying vec3 at;
varying vec2 kind;

void vertex() {
	at = VERTEX;
	kind = COLOR.rg;
}

void fragment() {
	float pixel = length(fwidth(at));
	float broad = frost_value(at * 2.3 + 3.0);
	float mid = frost_value(at * 8.0);
	float outside = smoothstep(0.35, 0.65, kind.x);
	float line = 0.0;
	for (int i = 0; i < 4; i++) {
		// (Painted by hand: never quite the same width.)
		float away = abs(at.y - bands[i].x + 0.006 * mid) - bands[i].y;
		line = max(line, (1.0 - smoothstep(-0.004 - pixel, 0.004 + pixel, away)) * step(0.0001, bands[i].y));
	}
	vec3 albedo = mix(inner, mix(paint, trim, line * 0.94), outside);
	albedo *= 1.0 + mottle * broad + mottle * 0.5 * mid;
	if (speckle > 0.0) {
		float dots = smoothstep(0.52, 0.66, frost_value(at * speck_size)) * frost_visible(speck_size * 0.4, pixel);
		dots = max(dots, 0.7 * smoothstep(0.56, 0.7, frost_value(at * speck_size * 2.1 + 9.0)) * frost_visible(speck_size * 0.8, pixel));
		albedo = mix(albedo, speck, dots * speckle);
	}
	float r = rough;
	float coat = glazed;
	// The glaze ran down and stopped in a wavy line, thick and darker there.
	float stop = bare_below + 0.05 * broad + 0.025 * mid;
	float bare = (1.0 - smoothstep(stop - 0.008, stop + 0.008, at.y)) * outside;
	albedo *= 1.0 - 0.22 * (1.0 - smoothstep(0.0, 0.07, abs(at.y - stop - 0.03))) * outside;
	albedo = mix(albedo, under * (1.0 + 0.12 * mid), bare);
	r = mix(r, 0.9, bare);
	coat *= 1.0 - bare;
	float chip = 0.0;
	if (wear > 0.0 && kind.y > 0.02) {
		float gone = kind.y + 0.42 * mid + 0.2 * frost_value(at * 21.0);
		chip = smoothstep(0.66, 0.7, gone) * wear;
		float ring = smoothstep(0.5, 0.68, gone) * wear * (1.0 - chip);
		albedo = mix(albedo, albedo * vec3(0.78, 0.6, 0.45), ring * 0.55);
		albedo = mix(albedo, under * (1.0 + 0.25 * mid), chip);
	}
	ALBEDO = albedo;
	METALLIC = metal_under * chip * 0.6;
	ROUGHNESS = mix(clamp(r + 0.05 * broad, 0.05, 1.0), 0.6, chip);
	SPECULAR = 0.5;
	CLEARCOAT = coat * (1.0 - chip);
	CLEARCOAT_ROUGHNESS = 0.16;
}
