shader_type spatial;
// Batter in the mixing bowl. At first it is lumps of flour, sugar and egg;
// stirring winds them into streaks and at last into one silky colour
// (`smoothed` 0 to 1). `swirl` is how far the batter has gone round. The path
// of the spoon stays in it as a furrow (`trail`) that closes again: quickly
// while it is lumpy, slowly and softly once it is silk.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://art/shaders/frosting.gdshaderinc"

const int TRAIL = 26;

uniform vec3 batter : source_color = vec3(0.98, 0.89, 0.7);
uniform vec3 dry : source_color = vec3(1.0, 0.97, 0.92);
uniform vec3 rich : source_color = vec3(0.96, 0.77, 0.35);
uniform float smoothed : hint_range(0.0, 1.0) = 0.0;
uniform float swirl = 0.0;
// x, y in the bowl (1 = the rim) and how deep the furrow still is.
uniform vec3 trail[26];
uniform float furrow_width = 0.1;
// At the very end a heart comes up in the middle.
uniform float heart : hint_range(0.0, 1.0) = 0.0;

varying vec2 at;

vec2 turned(vec2 p, float a) {
	return vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a));
}

float heart_distance(vec2 p) {
	p.x = abs(p.x);
	p.y += 0.55;
	if (p.y + p.x > 1.0) {
		return length(p - vec2(0.25, 0.75)) - sqrt(2.0) / 4.0;
	}
	vec2 a = p - vec2(0.0, 1.0);
	vec2 b = p - 0.5 * max(p.x + p.y, 0.0);
	return sqrt(min(dot(a, a), dot(b, b))) * sign(p.x - p.y);
}

float surface(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x);
	float rough = (1.0 - smoothed) * (1.0 - smoothed);
	float edge = smoothstep(1.0, 0.82, r);
	float h = 0.04 * r * r;
	h += 0.012 * smoothstep(0.2, 0.7, smoothed) * (1.0 - heart) * sin(a * 2.0 + r * 10.0 - swirl) * smoothstep(0.05, 0.35, r) * edge;
	vec2 q = turned(p, -swirl * 0.8);
	h += frost_noise(vec3(q * 3.4, 1.0)).x * 0.13 * rough * edge;
	h += abs(frost_noise(vec3(q * 7.5, 4.0)).x) * 0.09 * rough * edge;
	float deep = 0.0;
	float bank = 0.0;
	for (int i = 0; i < TRAIL; i++) {
		float s = trail[i].z;
		if (s > 0.01) {
			float d = length(p - trail[i].xy) / furrow_width;
			deep = max(deep, s * exp(-d * d * 1.3));
			bank = max(bank, s * exp(-(d - 1.7) * (d - 1.7) * 2.2));
		}
	}
	h += (0.035 * bank * (1.0 - deep) - 0.085 * deep) * edge;
	if (heart > 0.0) {
		float d = heart_distance(vec2(p.x, -p.y) * 1.45);
		h += heart * 0.05 * (1.0 - smoothstep(-0.12, 0.06, d));
	}
	return h;
}

void vertex() {
	at = VERTEX.xz;
	VERTEX.y += surface(at);
}

void fragment() {
	const float STEP = 0.014;
	float here = surface(at);
	vec3 n = normalize(vec3(here - surface(at + vec2(STEP, 0.0)), STEP, here - surface(at + vec2(0.0, STEP))));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	float r = length(at);
	vec2 q = turned(at, -swirl * 0.8 + r * 1.6 * min(swirl * 0.2, 1.6));
	float a = frost_noise(vec3(q * 2.6, 2.0)).x;
	float b = frost_noise(vec3(q * 3.4 + 7.0, 9.0)).x;
	vec3 lumpy = mix(batter * vec3(0.97, 0.93, 0.86), dry, smoothstep(-0.15, 0.35, a));
	lumpy = mix(lumpy, rich, smoothstep(0.2, 0.55, b) * 0.9);
	vec3 albedo = mix(lumpy, batter, smoothstep(0.05, 0.9, smoothed));
	albedo *= 0.94 + 1.1 * clamp(here, -0.07, 0.06);
	if (heart > 0.0) {
		float d = heart_distance(vec2(at.x, -at.y) * 1.45);
		albedo = mix(albedo, vec3(0.98, 0.72, 0.68), heart * 0.35 * (1.0 - smoothstep(-0.1, 0.05, d)));
	}
	ALBEDO = albedo;
	ROUGHNESS = mix(0.8, 0.2, smoothed);
	SPECULAR = mix(0.3, 0.55, smoothed);
	SSS_STRENGTH = 0.25;
}
