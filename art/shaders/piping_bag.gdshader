shader_type spatial;
// A soft, milky piping bag with the frosting showing through. Where frosting
// presses against the film its colour is strong; in air pockets, along the
// folds and above the filling the film itself shows. A hand squeezing it
// pinches the top and plumps the bottom.
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_disabled;

#include "res://art/shaders/frosting.gdshaderinc"

uniform vec3 frosting : source_color = vec3(1.0, 0.96, 0.9);
// Second colour of a two-tone bag (alpha 0 = plain).
uniform vec4 stripe : source_color = vec4(0.0);
uniform vec3 film : source_color = vec3(0.97, 0.955, 0.93);
uniform float squeeze = 0.0;
// Where the frosting stops, in the bag's own height.
uniform float fill_height = 1.1;

varying vec3 bag_pos;

void vertex() {
	bag_pos = VERTEX;
	float grip = exp(-pow((VERTEX.y - 1.0) / 0.17, 2.0));
	float belly = exp(-pow((VERTEX.y - 0.66) / 0.18, 2.0));
	VERTEX.xz *= 1.0 + squeeze * (0.07 * belly - 0.17 * grip);
}

void fragment() {
	vec3 p = bag_pos;
	vec4 folds = frost_noise(p * vec3(6.0, 3.2, 6.0));
	vec4 small = frost_noise(p * vec3(17.0, 9.0, 17.0) + 4.0);
	// Soft creases in the film.
	vec3 slope = folds.yzw * vec3(6.0, 3.2, 6.0) * 0.007 + small.yzw * vec3(17.0, 9.0, 17.0) * 0.0016;
	slope = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * slope;
	vec3 normal = normalize(NORMAL);
	if (!FRONT_FACING) {
		normal = -normal;
	}
	normal = normalize(normal - (slope - normal * dot(slope, normal)));
	NORMAL = normal;
	float facing = clamp(abs(dot(normal, VIEW)), 0.0, 1.0);

	float side = smoothstep(-0.02, 0.02, p.x + folds.x * 0.03);
	vec3 inside = mix(mix(frosting, stripe.rgb, stripe.a), frosting, side);
	float level = fill_height + folds.x * 0.05 + squeeze * 0.03;
	float filled = 1.0 - smoothstep(level - 0.05, level + 0.03, p.y);
	float pocket = smoothstep(0.35, 0.75, small.x * 0.6 + folds.x * 0.7) * 0.35;
	float shows = filled * (0.95 - pocket) * mix(0.8, 1.0, facing);
	// Seen through the film the colour reads a little deeper.
	vec3 color = mix(film, inside * mix(vec3(1.0), inside, 0.35), shows);
	ALBEDO = color;
	ROUGHNESS = 0.42 + 0.06 * small.x;
	float calm = mix(0.3, 1.0, smoothstep(0.05, 0.6, facing));
	SPECULAR = 0.42 * calm;
	CLEARCOAT = 0.3 * calm;
	CLEARCOAT_ROUGHNESS = 0.22;
	SSS_STRENGTH = 0.18;
	BACKLIGHT = color * 0.22 * (1.0 - filled * 0.5);
}
