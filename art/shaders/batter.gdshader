shader_type spatial;
// Batter in the mixing bowl. At first it is lumps of flour, sugar and egg;
// stirring winds them into streaks and at last into one silky colour
// (`smoothed` 0 to 1). `swirl` is how far the spoon has gone round.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://art/shaders/frosting.gdshaderinc"

uniform vec3 batter : source_color = vec3(0.98, 0.89, 0.7);
uniform vec3 dry : source_color = vec3(1.0, 0.97, 0.92);
uniform vec3 rich : source_color = vec3(0.96, 0.77, 0.35);
uniform float smoothed : hint_range(0.0, 1.0) = 0.0;
uniform float swirl = 0.0;
uniform float reach = 1.0;
// The spoon, in the bowl, and how much it moves.
uniform vec2 spoon = vec2(9.0);
uniform float wake = 0.0;

varying vec2 at;

vec2 turned(vec2 p, float a) {
	return vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a));
}

float surface(vec2 p) {
	float r = length(p) / reach;
	float a = atan(p.y, p.x);
	float rough = 1.0 - smoothed;
	float edge = smoothstep(1.0, 0.8, r);
	float h = 0.05 * r * r;
	h += (0.022 + 0.012 * smoothed) * sin(a * 2.0 + r * 9.0 - swirl) * smoothstep(0.03, 0.3, r) * edge;
	vec2 q = turned(p, -swirl * 0.8);
	h += frost_noise(vec3(q * 3.6, 1.0)).x * 0.1 * rough * edge;
	h += frost_noise(vec3(q * 9.0, 4.0)).x * 0.03 * rough * edge;
	float d = length(p - spoon);
	h += wake * (0.05 * exp(-pow((d - 0.3) / 0.12, 2.0)) - 0.09 * exp(-d * d * 18.0)) * edge;
	return h;
}

void vertex() {
	at = VERTEX.xz;
	VERTEX.y += surface(at);
}

void fragment() {
	const float STEP = 0.012;
	float here = surface(at);
	vec3 n = normalize(vec3(here - surface(at + vec2(STEP, 0.0)), STEP, here - surface(at + vec2(0.0, STEP))));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	float r = length(at) / reach;
	vec2 q = turned(at, -swirl * 0.8 + r * 1.6 * min(swirl * 0.2, 1.6));
	float a = frost_noise(vec3(q * 2.6, 2.0)).x;
	float b = frost_noise(vec3(q * 3.4 + 7.0, 9.0)).x;
	vec3 lumpy = mix(batter, dry, smoothstep(-0.15, 0.35, a));
	lumpy = mix(lumpy, rich, smoothstep(0.25, 0.6, b) * 0.85);
	vec3 albedo = mix(lumpy, batter, smoothstep(0.05, 0.95, smoothed));
	albedo *= 0.96 + 0.9 * clamp(here, -0.04, 0.06);
	ALBEDO = albedo;
	ROUGHNESS = mix(0.75, 0.3, smoothed);
	SPECULAR = 0.45;
	SSS_STRENGTH = 0.25;
}
