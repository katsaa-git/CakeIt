shader_type spatial;
// Piped buttercream. The colour comes from the mesh's vertex colours (sRGB),
// already darkened in the grooves of star tips. On top of that: a satin
// sheen, soft subsurface glow, and a faint "just piped" surface texture so
// the frosting never looks like smooth plastic.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://art/shaders/shimmer.gdshaderinc"
#include "res://art/shaders/frosting.gdshaderinc"

uniform float roughness : hint_range(0.0, 1.0) = 0.46;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.42;
uniform float sss : hint_range(0.0, 1.0) = 0.26;
uniform float sheen : hint_range(0.0, 1.0) = 0.0;
// Tiny surface ripples.
uniform float bump_strength : hint_range(0.0, 4.0) = 1.0;
// Multiplies the final colour.
uniform vec4 tint : source_color = vec4(1.0);

varying vec3 obj_pos;

vec3 srgb_to_linear(vec3 c) {
	// Clamp first: with MSAA, colours can be extrapolated slightly below zero at
	// triangle edges, and pow() of a negative number is NaN (black specks).
	c = clamp(c, vec3(0.0), vec3(1.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	obj_pos = VERTEX;
}

void fragment() {
	// With MSAA a pixel can be shaded just outside a thin triangle, where the
	// blended normal can collapse to zero (NaN, black specks). Fall back to
	// the true face direction there.
	if (!(dot(NORMAL, NORMAL) > 0.25)) {
		NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	}
	vec3 base = srgb_to_linear(COLOR.rgb) * tint.rgb;
	// Soft ripples from the squeeze, a fine whipped texture and air bubbles.
	float pixel = length(fwidth(obj_pos));
	const float SOFT = 15.0;
	const float FINE = 62.0;
	vec4 soft = frost_noise(obj_pos * SOFT) * frost_visible(SOFT, pixel);
	vec4 fine = frost_noise(obj_pos * FINE + 3.7) * frost_visible(FINE, pixel);
	vec4 bubble = frost_bubbles(obj_pos, 13.0, 0.22, 0.007) * frost_visible(60.0, pixel);
	vec3 slope = (soft.yzw * SOFT * 0.0013 + fine.yzw * FINE * 0.00034) * bump_strength + bubble.xyz * 0.5;
	slope = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * slope;
	NORMAL = normalize(NORMAL - (slope - NORMAL * dot(slope, NORMAL)));

	vec3 albedo = base * (1.0 + 0.025 * soft.x);
	albedo = mix(albedo, albedo * albedo * 0.35 + albedo * 0.6, bubble.w * 0.35);
	float rough = roughness + 0.05 * fine.x;
	float metal = 0.0;
	float spec = specular_amount;
	// Vertex alpha carries the finish: 1 plain, lower for metallic paint.
	float shine = 1.0 - clamp(COLOR.a, 0.0, 1.0);
	apply_finish(shine, NORMAL, VIEW, albedo, rough, metal, spec);
	// Strokes live in their tier's frame, so the object position is the
	// tier-local position the dust mask needs.
	vec3 normal = NORMAL;
	apply_shimmer(obj_pos, mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX), albedo, rough, metal, spec, normal);
	NORMAL = normal;
	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec * mix(edge_calm(NORMAL, VIEW), 1.0, metal);
	SSS_STRENGTH = sss * (1.0 - metal);
	// Butter is never grey: pale frosting keeps a little warmth in the shade.
	EMISSION = albedo * min(albedo.r, min(albedo.g, albedo.b)) * vec3(0.075, 0.048, 0.018) * (1.0 - metal);
	RIM = sheen;
	RIM_TINT = 0.7;
}
