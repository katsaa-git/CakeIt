shader_type spatial;
// Batter in the mixing bowl. At first it is lumps of flour, sugar and egg;
// stirring winds them into streaks and at last into one silky colour
// (`smoothed` 0 to 1). `swirl` is how far the batter has gone round. The path
// of the spoon stays in it as a furrow (`trail`) that closes again: quickly
// while it is lumpy, slowly and softly once it is silk.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://art/shaders/frosting.gdshaderinc"
#include "res://art/shaders/cake_bits.gdshaderinc"

const int TRAIL = 26;

uniform vec3 batter : source_color = vec3(0.98, 0.89, 0.7);
uniform vec3 dry : source_color = vec3(1.0, 0.97, 0.92);
uniform vec3 rich : source_color = vec3(0.96, 0.77, 0.35);
uniform float smoothed : hint_range(0.0, 1.0) = 0.0;
uniform float swirl = 0.0;
// x, y in the bowl (1 = the rim) and how deep the furrow still is.
uniform vec3 trail[26];
uniform float furrow_width = 0.1;

// What lies on it and has not been taken in yet: cocoa, drops of vanilla. The
// map is as wide as the bowl; `topping_grain` 1 is powder, 0 something wet.
uniform sampler2D topping : hint_default_black, filter_linear, repeat_disable;
uniform vec3 topping_color : source_color = vec3(0.3, 0.17, 0.1);
uniform float topping_grain : hint_range(0.0, 1.0) = 1.0;

varying vec2 at;

vec2 turned(vec2 p, float a) {
	return vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a));
}

float surface(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x);
	float rough = (1.0 - smoothed) * (1.0 - smoothed);
	float edge = smoothstep(1.0, 0.82, r);
	float h = 0.04 * r * r;
	h += 0.012 * smoothstep(0.2, 0.7, smoothed) * sin(a * 2.0 + r * 10.0 - swirl) * smoothstep(0.05, 0.35, r) * edge;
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
	if (bits > 0.0) {
		vec4 piece = cake_bits(vec3(turned(at, -swirl * 0.8), 0.31).xzy * 1.2, 6.5, bits);
		albedo = mix(albedo, piece.rgb, piece.a * 0.94);
	}
	if (ribbons > 0.0) {
		albedo = mix(albedo, juice * 1.3, cake_ribbons(vec3(turned(at, -swirl * 0.8 + 0.8 * r), 0.2).xzy * 1.3) * ribbons * 0.85);
	}
	if (berries > 0.0) {
		vec3 lean;
		vec4 berry = cake_berries(vec3(turned(at, -swirl * 0.8), 0.17).xzy * 1.06, berries * 0.65, 0.2, lean);
		// Round blue tops standing out of the batter.
		float top = 1.0 - smoothstep(0.75, 1.1, length(lean.xz));
		albedo = mix(albedo, mix(berry.rgb, juice * vec3(0.45, 1.0, 0.95), top), berry.a);
		vec2 way = turned(lean.xz, swirl * 0.8);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(way.x, 0.0, way.y, 0.0)).xyz * berry.a * 0.75);
	}
	float lies = texture(topping, turned(at, -swirl * 0.8) * 0.5 + 0.5).r;
	float over = 0.0;
	if (lies > 0.004) {
		float speck = frost_hash(ivec3(floor(vec3(at * 150.0, 3.0))));
		float grains = smoothstep(-0.12, 0.12, lies * 1.35 - 0.12 - speck * 0.75 + 0.12 * a);
		float wet = smoothstep(0.08, 0.75, lies + 0.25 * b * lies);
		over = mix(wet * 0.85, grains, topping_grain);
		albedo = mix(albedo, topping_color * (0.88 + 0.24 * speck * topping_grain), over);
	}
	ALBEDO = albedo;
	ROUGHNESS = mix(mix(0.8, 0.2, smoothed), 0.95, over * topping_grain);
	// (On dark batter the same sheen would look like a grey film.)
	SPECULAR = mix(0.3, 0.55, smoothed) * mix(0.35, 1.0, smoothstep(0.04, 0.4, dot(albedo, vec3(0.3333))));
	SSS_STRENGTH = 0.25;
}
