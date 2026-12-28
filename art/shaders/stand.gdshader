shader_type spatial;
// Every cake stand: glazed ceramic or milk glass, marble, wood, or brushed
// metal. The vertex colour is the colour, its alpha how much of a metal it is
// (gilded rims and brass feet).
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://art/shaders/frosting.gdshaderinc"

uniform int surface = 0;
// The rim lights up a little under the pointer.
uniform float glow = 0.0;

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

vec3 to_linear(vec3 c) {
	c = clamp(c, vec3(0.0), vec3(1.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void fragment() {
	vec3 color = to_linear(COLOR.rgb);
	float metal = smoothstep(0.3, 0.7, COLOR.a);
	float rough = 0.2;
	float spec = 0.55;
	float coat = 0.4;
	float pixel = length(fwidth(at));
	if (surface == 1) {
		// Soft clouds and a few long veins.
		vec4 warp = frost_noise(at * vec3(0.9, 1.4, 0.9) + 3.0);
		vec3 q = at * vec3(0.75, 1.1, 0.75) + warp.yzw * 0.09;
		float a = frost_noise(q + vec3(at.z * 0.6, 0.0, 0.0)).x;
		float b = frost_noise(q * 2.3 + 11.0).x;
		float vein = pow(1.0 - clamp(abs(a) * 3.2, 0.0, 1.0), 5.0) + 0.45 * pow(1.0 - clamp(abs(b) * 4.0, 0.0, 1.0), 5.0);
		vec3 stone = color * (0.96 + 0.05 * frost_noise(at * 1.7 + 31.0).x);
		color = mix(mix(stone, color * vec3(0.52, 0.53, 0.57), clamp(vein, 0.0, 1.0) * 0.6), color, metal);
		rough = 0.16;
	} else if (surface == 2) {
		// A board sawn along the trunk: long lines that close in arches where
		// the saw came near the heart. The foot is turned from one upright piece.
		bool board = at.y < 0.05;
		vec3 q = board ? vec3(at.x * 0.13, at.y + 0.34 + at.x * 0.05, at.z - 0.25) : vec3(at.y * 0.2, at.x + 0.9, at.z + 0.3);
		vec4 bend = frost_noise(vec3(q.x * 5.0, q.y * 1.3, q.z * 1.3));
		float rings = length(q.yz + bend.x * 0.13) * 8.5;
		float year = fract(rings);
		float grain = smoothstep(0.0, 0.7, year) * (1.0 - smoothstep(0.8, 1.0, year));
		grain *= 0.55 + 0.45 * frost_hash(ivec3(int(floor(rings)), 3, 7));
		// Pores: short dark strokes along the grain.
		float pores = smoothstep(0.35, 0.8, frost_noise(vec3(q.x * 30.0, q.y * 50.0, q.z * 50.0)).x) * frost_visible(50.0, pixel);
		vec3 wood = mix(color * vec3(1.16, 1.12, 1.05), color * vec3(0.5, 0.42, 0.36), grain * 0.8 * frost_visible(9.0, pixel) + 0.1);
		wood *= 1.0 - 0.28 * pores;
		wood *= 1.0 + 0.09 * frost_noise(q * vec3(4.0, 0.9, 0.9) + 7.0).x;
		color = mix(wood, color, metal);
		rough = 0.46;
		spec = 0.4;
		coat = 0.12;
	} else if (surface == 3) {
		// Turned on a lathe: fine rings that draw the light out into the two
		// bright wedges every brushed disc has.
		float ring = frost_noise(vec3(length(at.xz) * 70.0, at.y * 40.0, 0.0)).x * frost_visible(70.0, pixel);
		vec2 spoke = normalize((MODEL_MATRIX * vec4(at.x, 0.0, at.z, 0.0)).xz + 0.0001);
		vec2 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xz + 0.0001);
		float turn = dot(spoke, normalize(look + vec2(0.25, 0.1)));
		float wedge = pow(abs(turn), 5.0) * smoothstep(0.7, 0.95, facing.y);
		color *= mix(1.0, 0.6 + 0.62 * wedge, metal) * (0.96 + 0.09 * ring);
		rough = 0.3 + 0.08 * ring;
		coat = 0.4 * (1.0 - metal);
	}
	ALBEDO = color;
	METALLIC = metal;
	ROUGHNESS = mix(rough, surface == 3 ? rough : 0.22, metal);
	SPECULAR = spec;
	CLEARCOAT = coat * (1.0 - metal);
	CLEARCOAT_ROUGHNESS = 0.15;
	EMISSION = vec3(1.0, 0.65, 0.32) * glow;
}
