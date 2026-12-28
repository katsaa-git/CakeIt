shader_type spatial;
// Flowers piped from icing and set on the cake: the look of buttercream.gdshader
// (soft ripples, fine whipped texture, drag marks along the squeeze) with the
// per-piece colours of decoration.gdshader. The texture coordinates come from
// FlowerSkin.chart. Petals are piped side to side, so the marks run across.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://art/shaders/shimmer.gdshaderinc"
#include "res://art/shaders/frosting.gdshaderinc"

uniform float roughness : hint_range(0.0, 1.0) = 0.48;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.36;
instance uniform float piece_shine = 0.0;

varying vec4 custom;
varying vec3 world_pos;
varying vec3 local_pos;
varying flat float piece_scale;

vec3 srgb_to_linear(vec3 c) {
	c = clamp(c, vec3(0.0), vec3(1.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	custom = INSTANCE_CUSTOM;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_pos = VERTEX;
	piece_scale = length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	if (!(dot(NORMAL, NORMAL) > 0.25)) {
		NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	}
	float random_value = fract(custom.a);
	float shine = max(floor(custom.a + 0.0005) / 15.0, piece_shine);
	vec3 own = srgb_to_linear(COLOR.rgb);
	vec3 albedo = mix(own, own * srgb_to_linear(custom.rgb), clamp(COLOR.a, 0.0, 1.0));
	int skin = int(floor(UV.x / 8.0 + 0.5));
	float level = floor(UV.y * 0.5 + 0.25);
	vec2 at = vec2(UV.x - float(skin) * 8.0, UV.y - level * 2.0);
	float deep = level / 15.0;
	float pixel = length(fwidth(local_pos)) * 1.0;
	const float FINE = 75.0;
	vec4 soft = frost_noise(local_pos * 22.0 + random_value * 20.0) * frost_visible(22.0, pixel);
	vec4 fine = frost_noise(local_pos * FINE + random_value * 9.0) * frost_visible(FINE, pixel);
	vec3 slope = soft.yzw * 0.028 + fine.yzw * 0.035;
	slope = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * slope / piece_scale;
	NORMAL = normalize(NORMAL - (slope - NORMAL * dot(slope, NORMAL)));
	float open = 1.0;
	if (skin == 4) {
		// A leaf: darker down in its groove, paler along the ruffled edge.
		float away = abs(at.x * 2.0 - 1.0);
		float groove = 1.0 - smoothstep(0.0, 0.3, away);
		albedo *= 1.0 - 0.32 * groove;
		albedo = mix(albedo, albedo * 1.12 + 0.015, smoothstep(0.55, 1.0, away));
		open = 1.0 - 0.3 * groove;
	} else if (skin > 0) {
		// Drag marks across the petal, and a ragged little shade at its edge.
		vec4 drag = frost_noise(vec3(at.x * 2.0, at.y * 15.0, level * 3.1 + random_value * 11.0));
		float seen = 1.0 - smoothstep(0.02, 0.06, fwidth(at.y));
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec3 n = cross(px, py);
		float area = dot(n, n);
		if (area > 1e-16) {
			vec2 rise = vec2(drag.y * 2.0, drag.z * 15.0) * 0.00055 * seen;
			vec3 lean = (cross(py, n) * dot(rise, dFdx(at)) + cross(n, px) * dot(rise, dFdy(at))) / area;
			NORMAL = normalize(NORMAL - lean * min(1.0, 0.4 / max(length(lean), 1e-5)));
		}
		// Icing between petals glows with its own, richer colour.
		vec3 rich = albedo * mix(vec3(1.0), albedo / max(max(albedo.r, max(albedo.g, albedo.b)), 0.001), 0.8) * 0.94;
		float into = clamp(0.6 * deep + 0.65 * pow(1.0 - at.y, 1.5), 0.0, 1.0);
		albedo = mix(albedo, rich, into);
		albedo *= 1.0 + 0.03 * drag.x * seen;
		open = 1.0 - 0.45 * deep * (1.0 - smoothstep(0.2, 0.8, at.y)) - 0.25 * (1.0 - smoothstep(0.0, 0.35, at.y));
	}
	albedo *= 1.0 + 0.02 * soft.x;
	float rough = roughness + 0.05 * fine.x;
	float metal = metallic;
	float spec = specular_amount;
	apply_finish(shine, NORMAL, VIEW, albedo, rough, metal, spec);
	vec3 normal = NORMAL;
	mat3 view_from_cake = mat3(VIEW_MATRIX) * transpose(mat3(cake_from_world));
	vec3 sparkle = vec3(0.0);
	apply_shimmer(shimmer_local(world_pos), view_from_cake, albedo, rough, metal, spec, normal, VIEW, sparkle);
	NORMAL = normal;
	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec * mix(edge_calm(NORMAL, VIEW), 1.0, metal) * open;
	AO = open;
	AO_LIGHT_AFFECT = 0.4;
	BACKLIGHT = albedo * 0.2 * (1.0 - metal);
	// Butter is never grey: pale icing keeps a little warmth in the shade.
	EMISSION = (albedo * min(albedo.r, min(albedo.g, albedo.b)) * vec3(0.075, 0.048, 0.018) + albedo * 0.05) * (1.0 - metal);
	EMISSION += sparkle;
}
