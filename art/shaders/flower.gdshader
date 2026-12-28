shader_type spatial;
// Fresh flowers and leaves. Petals are single thin sheets seen from both
// sides: veins fan out from the foot, the colour deepens toward the flower's
// heart, and light shines through. The texture coordinates say what to draw
// (FlowerSkin.chart). Colour data as in decoration.gdshader. No clear coat and
// no subsurface blur, for the reasons given in fruit.gdshader.
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_disabled;

#include "res://art/shaders/shimmer.gdshaderinc"
#include "res://art/shaders/frosting.gdshaderinc"

uniform float roughness : hint_range(0.0, 1.0) = 0.55;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.25;
// How much light shines through the petals.
uniform float sheen : hint_range(0.0, 1.0) = 0.5;
instance uniform float piece_shine = 0.0;

const int PLAIN = 0;
const int PETAL = 1;
const int PANSY = 2;
const int NASTURTIUM = 3;
const int LEAF = 4;
const int POLLEN = 5;
const int VIOLA = 6;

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

// Leans the normal by a height that changes by `slope` per unit of `uv`.
vec3 uv_bump(vec3 normal, vec3 position, vec2 uv, vec2 slope) {
	vec3 px = dFdx(position);
	vec3 py = dFdy(position);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	vec3 n = cross(px, py);
	float area = dot(n, n);
	if (area < 1e-16) {
		return normal;
	}
	vec3 lean = (cross(py, n) * dot(slope, ux) + cross(n, px) * dot(slope, uy)) / area;
	return normalize(normal - lean * min(1.0, 0.6 / max(length(lean), 1e-5)));
}

void fragment() {
	if (!(dot(NORMAL, NORMAL) > 0.25)) {
		NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	}
	float random_value = fract(custom.a);
	float shine = max(floor(custom.a + 0.0005) / 15.0, piece_shine);
	vec3 own = srgb_to_linear(COLOR.rgb);
	vec3 tint = srgb_to_linear(custom.rgb);
	float takes = clamp(COLOR.a, 0.0, 1.0);
	vec3 albedo = mix(own, own * tint, takes);
	int skin = int(floor(UV.x / 8.0 + 0.5));
	float level = floor(UV.y * 0.5 + 0.25);
	vec2 at = vec2(UV.x - float(skin) * 8.0, UV.y - level * 2.0);
	float deep = level / 15.0;
	float s = at.x * 2.0 - 1.0;
	float v = at.y;
	float rough = roughness;
	float spec = specular_amount;
	float through = sheen;
	float open = 1.0;
	vec2 pixel = fwidth(at);

	if (skin == PETAL || skin == PANSY || skin == NASTURTIUM || skin == VIOLA) {
		// Fine veins, fanning out because the petal widens as it goes.
		float seen = 1.0 - smoothstep(0.02, 0.07, pixel.x);
		vec4 vein = frost_noise(vec3(s * 17.0, v * 1.1, level * 3.7 + random_value * 9.0));
		vec4 soft = frost_noise(vec3(s * 2.2, v * 2.4, level * 5.1 + random_value * 17.0));
		float line = smoothstep(0.15, 0.75, vein.x) * seen;
		// The same colour, but richer: toward the heart and in the veins.
		vec3 rich = albedo * mix(vec3(1.0), albedo / max(max(albedo.r, max(albedo.g, albedo.b)), 0.001), 0.95) * 0.93;
		float into = clamp(0.85 * deep + (0.6 + 0.3 * deep) * pow(1.0 - v, 1.4) + 0.12 * soft.x, 0.0, 1.0);
		albedo = mix(albedo, rich, clamp(into + line * 0.1, 0.0, 1.0));
		// A breath of light along the very edge.
		albedo = mix(albedo, albedo * 1.08 + 0.02, smoothstep(0.8, 1.0, max(v, abs(s))) * 0.5);
		open = 1.0 - 0.6 * deep * (1.0 - smoothstep(0.15, 0.9, v)) - 0.22 * (1.0 - smoothstep(0.0, 0.3, v));
		NORMAL = uv_bump(NORMAL, VERTEX, at, vec2(vein.y * 26.0, vein.z * 1.6) * 0.00028 * seen);
		if (!FRONT_FACING) {
			albedo = mix(albedo, vec3(dot(albedo, vec3(0.3, 0.5, 0.2))) * 0.5 + 0.5, 0.12);
		}
		if (skin == PANSY || skin == VIOLA) {
			// The face: a velvety dark patch with a feathered edge, and whiskers.
			float reach = skin == PANSY ? 0.66 * sqrt(max(1.0 - 1.25 * s * s, 0.0)) : 0.2;
			float feather = frost_noise(vec3(s * 9.0, 0.7, level + random_value * 5.0)).x * 0.1;
			float fade = clamp(pixel.y * 2.0, 0.02, 0.2);
			float patch_ = 1.0 - smoothstep(reach - fade, reach + 0.03 + fade, v + feather);
			float place = s * (skin == PANSY ? 7.0 : 4.5);
			float whisker = (1.0 - smoothstep(0.1, 0.3, abs(fract(place) - 0.5))) * (1.0 - smoothstep(0.35, 0.72 - 0.25 * s * s, v)) * step(abs(s), 0.75);
			vec3 velvet = srgb_to_linear(vec3(0.2, 0.05, 0.2));
			albedo = mix(albedo, velvet, clamp(max(patch_ * 0.94, whisker * 0.85), 0.0, 1.0));
			float eye = 1.0 - smoothstep(0.1, 0.2, v + 0.22 * abs(s));
			albedo = mix(albedo, srgb_to_linear(vec3(0.99, 0.78, 0.12)), eye);
		} else if (skin == NASTURTIUM) {
			// Honey guides: dark red lines running down into the throat.
			float place = s * 5.0;
			float guide = (1.0 - smoothstep(0.1, 0.32, abs(fract(place) - 0.5))) * smoothstep(0.12, 0.24, v) * (1.0 - smoothstep(0.42, 0.62 - 0.2 * abs(s), v));
			albedo = mix(albedo, srgb_to_linear(vec3(0.55, 0.06, 0.04)), guide * 0.85 * step(abs(s), 0.8));
		}
	} else if (skin == LEAF) {
		float away = abs(s);
		float seen = 1.0 - smoothstep(0.03, 0.09, pixel.y);
		float place = v * 7.0 - away * 1.5;
		float side = abs(fract(place) - 0.5) * 2.0;
		float vein = smoothstep(0.84, 1.0, side) * (1.0 - away * 0.6) * seen;
		float rib = 1.0 - smoothstep(0.02, 0.09, away);
		vec4 soft = frost_noise(local_pos * 30.0 + random_value * 20.0);
		albedo *= 0.94 + 0.14 * soft.x + 0.12 * (random_value - 0.5);
		albedo = mix(albedo, albedo * 1.35 + vec3(0.02, 0.03, 0.005), max(rib * 0.8, vein * 0.5));
		albedo = mix(albedo, albedo * vec3(1.12, 0.92, 0.7), smoothstep(0.86, 1.0, away) * 0.4);
		// Between the veins the leaf puffs up a little.
		NORMAL = uv_bump(NORMAL, VERTEX, at, vec2(0.0, (fract(place) - 0.5) * -0.05) * seen * (1.0 - rib));
		rough = 0.42;
		spec = 0.32;
		if (!FRONT_FACING) {
			albedo = mix(albedo, vec3(0.45, 0.55, 0.38), 0.3);
			rough = 0.7;
		}
	} else if (skin == POLLEN) {
		vec4 grain = frost_noise(local_pos * 170.0);
		float seen = frost_visible(170.0, length(fwidth(local_pos)));
		albedo *= 1.0 + 0.25 * grain.x * seen;
		vec3 slope = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * grain.yzw / piece_scale * 0.35 * seen;
		NORMAL = normalize(NORMAL - (slope - NORMAL * dot(slope, NORMAL)));
		rough = 0.85;
		spec = 0.15;
		through *= 0.3;
		open = 1.0 - 0.45 * deep;
	}

	float metal = metallic;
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
	AO_LIGHT_AFFECT = 0.35;
	BACKLIGHT = albedo * through * (1.0 - metal);
	EMISSION = albedo * 0.09 * through * open * (1.0 - metal);
	EMISSION += sparkle;
}
