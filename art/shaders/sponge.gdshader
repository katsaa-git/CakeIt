shader_type spatial;
// Cake while it is being made: wet batter in the tin (`baked` 0) that turns
// into golden sponge (1). COLOR.r says how much of the surface is crust: 1 on
// the outside, 0 on a freshly cut face, which shows the open, pale crumb.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://art/shaders/frosting.gdshaderinc"
#include "res://art/shaders/cake_bits.gdshaderinc"

uniform vec3 batter : source_color = vec3(0.98, 0.89, 0.7);
uniform vec3 sponge : source_color = vec3(0.93, 0.77, 0.53);
// Heaped flour: a closer, slightly deeper crumb.
uniform float dense : hint_range(0.0, 1.0) = 0.0;
uniform float baked : hint_range(0.0, 1.0) = 1.0;
// Where the knife is: height of the cut, and how far across it has come.
uniform float cut_y = -10.0;
uniform vec2 cut_span = vec2(0.0);

// Two batters: where the second one is (MarblePattern), seen from above.
uniform float marbled : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D marble_map : hint_default_black, filter_linear, repeat_disable;
uniform float marble_span = 1.3;
uniform vec3 batter_two : source_color = vec3(0.2, 0.15, 0.13);
uniform vec3 sponge_two : source_color = vec3(0.26, 0.18, 0.15);

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float pixel = length(fwidth(at));
	float crust = COLOR.r;
	vec4 soft = frost_noise(at * 5.0);
	vec4 crumb = frost_noise(at * 30.0) * frost_visible(30.0, pixel);
	vec4 hole = frost_noise(at * 64.0 + 5.0) * frost_visible(64.0, pixel);
	float pit = clamp(smoothstep(0.2, 0.7, hole.x) + 0.7 * smoothstep(0.3, 0.8, crumb.x), 0.0, 1.0) * (1.0 - 0.55 * dense);
	vec3 raw = batter;
	vec3 cake_color = sponge;
	if (marbled > 0.0) {
		// It winds on its way down, so a cut is as lively as the top.
		vec2 wind = vec2(sin(at.y * 5.0 + at.z * 1.7), cos(at.y * 4.3 + at.x * 1.9)) * 0.11 + 0.07 * soft.x;
		float dark = smoothstep(0.36, 0.64, texture(marble_map, (at.xz + wind) / marble_span * 0.5 + 0.5).r);
		raw = mix(batter, batter_two, dark);
		cake_color = mix(sponge, sponge_two, dark);
	}
	// Pale sponge browns to gold; a dark one only gets a little darker.
	float pale = smoothstep(0.08, 0.32, dot(cake_color, vec3(0.3333)));
	vec3 inside = mix(cake_color, vec3(1.0, 0.9, 0.68), 0.22 * pale) * (1.0 + 0.07 * soft.x + 0.06 * crumb.x) * (1.0 - 0.05 * dense);
	inside = mix(inside, inside * vec3(0.76, 0.64, 0.5), pit * 0.6);
	vec3 outside = cake_color * mix(vec3(0.72, 0.7, 0.68), vec3(0.88, 0.68, 0.48), pale) * (1.0 + 0.16 * soft.x + 0.05 * crumb.x);
	vec3 cake = mix(inside, outside, crust);
	vec3 wet = raw * (1.0 + 0.03 * soft.x);
	// It browns from the rim inward and in soft patches.
	float done = smoothstep(0.0, 1.0, clamp(baked * 1.35 + soft.x * 0.12 - 0.12, 0.0, 1.0));
	vec3 albedo = mix(wet, cake, done);
	if (bits > 0.0) {
		vec4 piece = cake_bits(at, 6.5, bits);
		// Under a brown crust only a few still show.
		albedo = mix(albedo, piece.rgb * mix(1.0, 0.9, done), piece.a * mix(1.0, 0.45, crust * done));
	}
	if (ribbons > 0.0) {
		albedo = mix(albedo, juice * mix(1.25, 1.0, done), cake_ribbons(at) * ribbons * mix(0.8, 0.5, crust * done));
	}
	vec3 bulge = vec3(0.0);
	if (berries > 0.0) {
		vec3 lean;
		vec4 berry = cake_berries(at, berries, mix(0.25, 1.0, done), lean);
		albedo = mix(albedo, berry.rgb, berry.a * mix(1.0, clamp(0.62 + 1.1 * soft.x, 0.12, 0.92), crust * done));
		// They stand a little proud of wet batter.
		bulge = -lean * berry.a * 0.6 * (1.0 - done);
	}
	float slit = 0.0;
	if (at.x > cut_span.x && at.x < cut_span.y) {
		slit = 1.0 - smoothstep(0.006, 0.02, abs(at.y - cut_y + 0.004 * crumb.x));
	}
	albedo = mix(albedo, inside * vec3(0.6, 0.45, 0.33), slit * 0.85);
	// (Kept faint: the holes are mostly colour.)
	vec3 slope = (crumb.yzw * 30.0 * 0.0007 + hole.yzw * 64.0 * 0.0004) * done + bulge;
	slope = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * slope;
	NORMAL = normalize(NORMAL - (slope - NORMAL * dot(slope, NORMAL)));
	ALBEDO = albedo;
	ROUGHNESS = mix(0.24, 0.88, done);
	// (On dark batter the same sheen would look like a grey film.)
	SPECULAR = mix(0.5, 0.2, done) * mix(0.3, 1.0, smoothstep(0.04, 0.4, dot(albedo, vec3(0.3333))));
	SSS_STRENGTH = 0.18;
}
