shader_type spatial;
// The butcher block everything stands on: glued staves of oak, knife marks,
// a ring where something wet stood, and flour that was never quite wiped up.
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://art/shaders/frosting.gdshaderinc"

uniform vec3 pale : source_color = vec3(0.64, 0.47, 0.32);
uniform vec3 deep : source_color = vec3(0.43, 0.29, 0.19);
uniform vec3 flour : source_color = vec3(0.97, 0.94, 0.89);
// x, z, how far it reaches, how thick.
uniform vec4 dust[7];
uniform vec3 wet_ring = vec3(2.4, 0.2, 0.42);

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

void fragment() {
	float pixel = length(fwidth(at));
	const float WIDE = 0.44;
	float row = floor(at.z / WIDE);
	float shift = frost_hash(ivec3(int(row), 5, 1)) * 3.1;
	float column = floor((at.x + shift) / 3.1);
	ivec3 id = ivec3(int(row), int(column), 9);
	float mood = frost_hash(id);
	vec3 p = at + vec3(float(id.x) * 7.1, 0.0, float(id.y) * 3.3 + mood * 9.0);
	float bend = frost_value(p * vec3(0.55, 1.0, 1.7));
	float ring = 0.5 + 0.5 * sin((p.z * (1.1 + mood) + bend * 0.32 + p.x * 0.03) * 30.0);
	float fine = frost_value(p * vec3(2.0, 30.0, 34.0)) * frost_visible(18.0, pixel);
	float pore = smoothstep(0.4, 0.75, frost_value(p * vec3(5.0, 30.0, 38.0) + 2.0)) * frost_visible(20.0, pixel);
	vec3 albedo = mix(pale, deep, clamp(0.3 * ring * ring + 0.14 * fine + 0.42 * (mood - 0.35), 0.0, 1.0));
	albedo = mix(albedo, deep * 0.62, pore * 0.34);
	float gap = min(abs(fract(at.z / WIDE + 0.5) - 0.5) * WIDE, abs(fract((at.x + shift) / 3.1 + 0.5) - 0.5) * 3.1);
	albedo *= mix(0.76, 1.0, smoothstep(0.002, 0.012 + pixel, gap));
	// Knife marks, close together where bread is cut.
	vec2 q = mat2(vec2(0.93, 0.37), vec2(-0.37, 0.93)) * at.xz;
	float cut = frost_value(vec3(q.x * 0.9, q.y * 26.0, 6.0));
	float marks = (1.0 - smoothstep(0.0, 0.05, abs(cut))) * smoothstep(0.1, 0.5, frost_value(vec3(q * vec2(0.8, 1.3), 2.0))) * frost_visible(14.0, pixel);
	albedo *= 1.0 - 0.2 * marks;
	float away = abs(length(at.xz - wet_ring.xy) - wet_ring.z + 0.012 * bend);
	albedo *= 1.0 - 0.16 * (1.0 - smoothstep(0.012, 0.04, away)) * smoothstep(-0.5, 0.3, frost_value(at * 2.0));
	float powder = 0.0;
	if (facing.y > 0.6) {
		float patchy = frost_value(at * 2.6 + 7.0) * 0.5 + frost_value(at * 7.0) * 0.3;
		vec2 turned = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * at.xz;
		float grains = 0.6 * frost_value(vec3(turned * 13.0, 1.0)) + 0.5 * frost_value(vec3(at.xz * 23.0, 4.0)) * frost_visible(12.0, pixel);
		// A hand swept through it once.
		float swept = smoothstep(-0.25, 0.3, sin(at.x * 5.0 + at.z * 13.0 + patchy * 3.0) + 0.55);
		for (int i = 0; i < 7; i++) {
			float d = length((at.xz - dust[i].xy) * vec2(0.8, 1.0)) / max(dust[i].z, 0.001);
			float amount = (1.0 - smoothstep(0.1, 1.0, d - patchy * 0.6)) * dust[i].w;
			powder = max(powder, amount * mix(1.0, swept, 0.4));
		}
		powder = clamp(powder * (1.0 + 0.75 * grains) , 0.0, 0.92);
	}
	albedo = mix(albedo, flour, powder);
	ALBEDO = albedo;
	ROUGHNESS = mix(0.56 + 0.1 * fine, 0.95, powder);
	SPECULAR = 0.35;
}
