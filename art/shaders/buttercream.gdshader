shader_type spatial;
// Piped buttercream. The colour comes from the mesh's vertex colours (sRGB),
// already darkened in the grooves of star tips. On top of that: a satin
// sheen, soft subsurface glow, and a faint "just piped" surface texture so
// the frosting never looks like smooth plastic.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://art/shaders/shimmer.gdshaderinc"
#include "res://art/shaders/frosting.gdshaderinc"

uniform float roughness : hint_range(0.0, 1.0) = 0.56;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.34;
uniform float sss : hint_range(0.0, 1.0) = 0.26;
uniform float sheen : hint_range(0.0, 1.0) = 0.0;
// Tiny surface ripples.
uniform float bump_strength : hint_range(0.0, 4.0) = 1.0;
// How clearly the marks of the tip show along the frosting.
uniform float drag_amount : hint_range(0.0, 2.0) = 1.0;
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
	vec3 slope = (soft.yzw * SOFT * 0.0017 + fine.yzw * FINE * 0.00052) * bump_strength + bubble.xyz * 0.5;
	// Drag marks: fine lines the tip leaves along the frosting, and here and
	// there a ridge that tore a little on its way out.
	vec3 across_x = dFdx(VERTEX);
	vec3 across_y = dFdy(VERTEX);
	vec2 along_x = dFdx(UV);
	vec2 along_y = dFdy(UV);
	const vec2 DRAG = vec2(0.7, 17.0);
	const vec2 TEAR = vec2(3.4, 9.0);
	float drag_size = max(length(vec2(along_x.y, along_y.y)) * DRAG.y, length(vec2(along_x.x, along_y.x)) * TEAR.x);
	float drag_seen = drag_amount * (1.0 - smoothstep(0.16, 0.5, drag_size));
	vec4 drag = vec4(0.0);
	vec4 tear = vec4(0.0);
	// (From further away they are too small to see, and cost nothing.)
	if (drag_seen > 0.0) {
		drag = frost_noise(vec3(UV * DRAG, 2.3));
		tear = frost_noise(vec3(UV * TEAR, 7.9));
	}
	float torn = smoothstep(0.32, 0.75, tear.x);
	vec2 drag_slope = (drag.yz * DRAG * 0.00075 + tear.yz * TEAR * 0.0016 * torn) * drag_seen;
	vec3 facing = cross(across_x, across_y);
	float area = dot(facing, facing);
	if (area > 1e-16) {
		vec3 lean = (cross(across_y, facing) * dot(drag_slope, along_x) + cross(facing, across_x) * dot(drag_slope, along_y)) / area;
		NORMAL = normalize(NORMAL - lean * min(1.0, 0.45 / max(length(lean), 1e-5)));
	}
	slope = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * slope;
	NORMAL = normalize(NORMAL - (slope - NORMAL * dot(slope, NORMAL)));

	vec3 albedo = base * (1.0 + 0.025 * soft.x + drag_seen * (0.02 * drag.x - 0.05 * torn));
	albedo = mix(albedo, albedo * albedo * 0.35 + albedo * 0.6, bubble.w * 0.35);
	// Whipped butter and sugar: ever so slightly mottled, never one flat tone.
	albedo *= 1.0 + 0.03 * frost_noise(obj_pos * 5.0 + 11.0).x + 0.02 * fine.x;
	float rough = roughness + 0.05 * fine.x;
	float metal = 0.0;
	float spec = specular_amount;
	// Vertex alpha carries the finish: 1 plain, lower for metallic paint.
	float shine = 1.0 - clamp(COLOR.a, 0.0, 1.0);
	apply_finish(shine, NORMAL, VIEW, albedo, rough, metal, spec);
	// Strokes live in their tier's frame, so the object position is the
	// tier-local position the dust mask needs.
	vec3 normal = NORMAL;
	vec3 sparkle = vec3(0.0);
	apply_shimmer(obj_pos, mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX), albedo, rough, metal, spec, normal, VIEW, sparkle);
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
	EMISSION += sparkle;
}
