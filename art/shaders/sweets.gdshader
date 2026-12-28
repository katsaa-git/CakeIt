shader_type spatial;
// Chocolates and baked treats. The texture coordinates say what to draw
// (SweetSkin.chart): x = kind * 8 + across, y = level * 2 + along. Fine
// texture is worked out per pixel so it stays crisp close up, and fades out
// before it could shimmer. Colour data as in decoration.gdshader.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://art/shaders/shimmer.gdshaderinc"
#include "res://art/shaders/frosting.gdshaderinc"

uniform float roughness : hint_range(0.0, 1.0) = 0.5;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.5;
uniform float pearl : hint_range(0.0, 1.0) = 0.0;
uniform float sheen : hint_range(0.0, 1.0) = 0.0;
instance uniform float piece_shine = 0.0;

const int CURL = 1;
const int CHOCOLATE = 2;
const int SHELL = 3;
const int FOOT = 4;
const int CREAM = 5;
const int DOUGH = 6;
const int GLAZE = 7;
const int WAFER = 8;
const int WAFER_END = 9;
const int MERINGUE = 10;
const int CRUMB = 11;
const int SNAPPED = 12;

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

// A bump of slope `slope` (in the piece's own frame) added to the normal.
vec3 bump(vec3 normal, vec3 slope, mat3 to_view) {
	vec3 s = to_view * slope;
	return normalize(normal - (s - normal * dot(s, normal)));
}

void fragment() {
	if (!(dot(NORMAL, NORMAL) > 0.25)) {
		NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	}
	float own = fract(custom.a);
	float shine = max(floor(custom.a + 0.0005) / 15.0, piece_shine);
	vec3 base = srgb_to_linear(COLOR.rgb);
	vec3 albedo = mix(base, base * srgb_to_linear(custom.rgb), clamp(COLOR.a, 0.0, 1.0));
	int skin = int(floor(UV.x / 8.0 + 0.5));
	vec2 at = vec2(UV.x - float(skin) * 8.0, UV.y);
	float level = floor(at.y / 2.0 + 0.25);
	at.y -= level * 2.0;
	mat3 to_view = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) / piece_scale;
	float pixel = length(fwidth(local_pos));
	vec3 here = local_pos + own * 7.0;
	float rough = roughness;
	float spec = specular_amount;
	float open = 1.0;
	float through = 0.02;
	vec3 glow = vec3(0.0);

	if (skin == CURL || skin == CHOCOLATE || skin == SNAPPED) {
		vec4 cloud = frost_noise(here * 9.0);
		vec4 grain = frost_noise(here * 260.0);
		float seen = frost_visible(260.0, pixel);
		// Dark and milk chocolate glow red-brown where light grazes them.
		float pale = clamp(albedo.g * 3.0, 0.0, 1.0);
		glow = albedo * mix(vec3(0.5, 0.22, 0.1), vec3(0.3), pale);
		if (skin == CURL) {
			// Fine scrape lines run round the curl, the way the blade went.
			float a = frost_noise(vec3(at.x * 46.0, at.y * 2.0, own * 40.0)).x;
			float b = frost_noise(vec3(at.x * 15.0, at.y * 1.2, own * 40.0 + 9.0)).x;
			vec3 across = normalize(dFdx(local_pos) * dFdx(at.x) + dFdy(local_pos) * dFdy(at.x) + vec3(1e-9));
			NORMAL = bump(NORMAL, across * (a * 0.12 + b * 0.1), to_view);
			albedo *= 1.0 + 0.13 * a + 0.12 * b;
			rough = 0.4 + 0.1 * a;
			spec = 0.42;
		} else if (skin == CHOCOLATE) {
			// Tempered: a satin shine with a barely wavy surface.
			if (level > 0.5) {
				// White chocolate feathered through, thicker here and there.
				vec2 q = local_pos.xy * 7.0 + own * 9.0;
				vec4 warp = frost_noise(vec3(q * 0.9, 1.0));
				vec4 fine = frost_noise(vec3(q * 2.6, 4.0));
				float band = sin(q.x * 3.2 + q.y * 1.5 + warp.x * 3.6 + fine.x * 0.9);
				float vein = smoothstep(0.42, 0.62, band + 0.25 * fine.y * 0.3);
				vec3 other = pale > 0.6 ? vec3(0.2, 0.075, 0.03) : vec3(0.9, 0.74, 0.5);
				albedo = mix(albedo, other, vein * 0.94);
				glow = mix(glow, other * 0.25, vein);
			}
			NORMAL = bump(NORMAL, cloud.yzw * 0.03 + grain.yzw * 0.012 * seen, to_view);
			albedo *= 1.0 + 0.05 * cloud.x;
			rough = 0.3 + 0.05 * cloud.x;
			spec = 0.5;
		} else {
			// Snapped edges are dull, crumbly and paler.
			NORMAL = bump(NORMAL, grain.yzw * 0.3 * seen + frost_noise(here * 80.0).yzw * 0.16, to_view);
			albedo = mix(albedo, albedo * 1.35 + 0.012, 0.6 + 0.4 * grain.x * seen);
			rough = 0.75;
			spec = 0.2;
		}
	} else if (skin == SHELL) {
		// Baked almond meringue: an eggshell skin with specks of almond.
		vec4 skin_noise = frost_noise(here * 130.0);
		vec4 soft = frost_noise(here * 26.0);
		float speck = smoothstep(0.6, 0.78, frost_noise(here * 190.0 + 5.0).x) * frost_visible(190.0, pixel);
		NORMAL = bump(NORMAL, skin_noise.yzw * 0.07 * frost_visible(130.0, pixel) + soft.yzw * 0.035, to_view);
		albedo *= 1.0 + 0.035 * soft.x;
		albedo = mix(albedo, albedo * vec3(0.84, 0.74, 0.62), speck * 0.6);
		// A little more colour where the oven caught the rim.
		albedo *= mix(vec3(0.93, 0.86, 0.8), vec3(1.0), smoothstep(0.0, 0.3, at.y));
		rough = 0.56;
		spec = 0.3;
		through = 0.05;
	} else if (skin == FOOT) {
		// The frilly foot: airy bubbles, dark in the holes.
		vec4 big = frost_noise(here * vec3(105.0, 140.0, 105.0));
		vec4 small = frost_noise(here * 170.0);
		float seen = frost_visible(170.0, pixel);
		float hole = 0.7 * smoothstep(0.1, -0.7, big.x) + 0.5 * smoothstep(0.1, -0.6, small.x) * seen;
		NORMAL = bump(NORMAL, big.yzw * 0.32 + small.yzw * 0.2 * seen, to_view);
		albedo *= mix(vec3(1.04, 1.02, 1.0), vec3(0.72, 0.62, 0.56), clamp(hole, 0.0, 1.0));
		open = 1.0 - 0.4 * clamp(hole, 0.0, 1.0);
		rough = 0.8;
		spec = 0.15;
		through = 0.05;
	} else if (skin == CREAM) {
		if (level > 0.5 && custom.g > 0.6) {
			albedo = vec3(0.075, 0.026, 0.011);
		}
		vec4 soft = frost_noise(here * 40.0);
		NORMAL = bump(NORMAL, soft.yzw * 0.06, to_view);
		rough = 0.42;
		spec = 0.35;
		through = 0.05;
	} else if (skin == DOUGH) {
		// Fried dough: golden brown, a pale band round the middle, fine
		// wrinkles and pores.
		vec4 patch_noise = frost_noise(here * 14.0);
		vec4 wrinkle = frost_noise(here * vec3(75.0, 120.0, 75.0));
		vec4 pore = frost_noise(here * 210.0);
		float seen = frost_visible(120.0, pixel);
		albedo *= 1.0 + 0.16 * patch_noise.x + 0.12 * wrinkle.x * seen;
		albedo = mix(albedo, albedo * vec3(0.7, 0.52, 0.36), smoothstep(0.35, 0.8, pore.x) * 0.5 * frost_visible(210.0, pixel));
		NORMAL = bump(NORMAL, wrinkle.yzw * 0.13 * seen + pore.yzw * 0.06 * frost_visible(210.0, pixel) + patch_noise.yzw * 0.05, to_view);
		rough = 0.6;
		spec = 0.3;
		through = 0.05;
	} else if (skin == GLAZE) {
		// Poured sugar glaze: smooth and glossy, thin places show the dough.
		// (Broad and barely there: tighter waves drew lines like wood grain in
		// whatever a flat top mirrors.)
		vec4 flow = frost_noise(here * 3.2);
		NORMAL = bump(NORMAL, flow.yzw * 0.02, to_view);
		albedo *= 1.0 + 0.04 * flow.x;
		rough = 0.2;
		spec = 0.52;
		through = 0.04;
	} else if (skin == WAFER) {
		// Thin baked sheet: chocolate stripes winding round, toasted blisters.
		float turn = fract(at.x + at.y * 4.2 + 0.02 * frost_noise(vec3(at.y * 40.0, cos(at.x * 6.2832) * 2.0, own * 9.0)).x);
		float soft_edge = max(fwidth(at.y) * 4.2, 0.012);
		float stripe = smoothstep(0.0, soft_edge, turn) * (1.0 - smoothstep(0.3, 0.3 + soft_edge, turn));
		vec4 blister = frost_noise(here * vec3(75.0, 60.0, 75.0));
		vec4 fine = frost_noise(here * 190.0);
		float seen = frost_visible(75.0, pixel);
		float toast = smoothstep(0.1, 0.8, blister.x) * seen;
		albedo *= 1.0 + 0.1 * frost_noise(here * 16.0).x;
		albedo = mix(albedo, albedo * vec3(0.72, 0.52, 0.34), toast * 0.55);
		// Browner along the edges of the stripe, where the batters meet.
		float seam = smoothstep(0.1, 0.0, min(turn, 1.0 - turn)) + smoothstep(0.08, 0.0, abs(turn - 0.3));
		albedo *= 1.0 - 0.2 * clamp(seam, 0.0, 1.0);
		vec3 cocoa = vec3(0.105, 0.036, 0.014) * (1.0 + 0.3 * blister.x + 0.2 * fine.x);
		albedo = mix(albedo, cocoa, stripe);
		NORMAL = bump(NORMAL, blister.yzw * 0.13 * seen + fine.yzw * 0.07 * frost_visible(190.0, pixel), to_view);
		rough = 0.58;
		spec = 0.28;
		through = 0.05;
	} else if (skin == WAFER_END) {
		vec4 crumb = frost_noise(here * 230.0);
		NORMAL = bump(NORMAL, crumb.yzw * 0.25 * frost_visible(230.0, pixel), to_view);
		albedo *= 1.0 + 0.2 * crumb.x;
		rough = 0.8;
		spec = 0.15;
	} else if (skin == MERINGUE) {
		// Dry and powdery, with hairline cracks and toasted ridges.
		vec4 powder = frost_noise(here * 180.0);
		vec4 warp = frost_noise(here * 22.0);
		vec4 net = frost_noise(here * 30.0 + warp.yzw * 0.25);
		float crack = (1.0 - smoothstep(0.0, 0.035 + pixel * 6.0, abs(net.x))) * smoothstep(0.1, 0.5, frost_noise(here * 10.0 + 3.0).x);
		NORMAL = bump(NORMAL, powder.yzw * 0.09 * frost_visible(180.0, pixel) + warp.yzw * 0.05, to_view);
		albedo *= 1.0 + 0.03 * powder.x;
		albedo *= mix(vec3(1.0), vec3(0.78, 0.68, 0.58), crack * 0.55);
		rough = 0.85;
		spec = 0.14;
		through = 0.06;
	} else if (skin == CRUMB) {
		// Nuts, dried berries, nibs: dry, broken lumps.
		vec4 lump = frost_noise(here * 85.0);
		vec4 fine = frost_noise(here * 240.0);
		albedo *= 1.0 + 0.3 * lump.x + 0.15 * fine.x * frost_visible(240.0, pixel);
		NORMAL = bump(NORMAL, lump.yzw * 0.24 + fine.yzw * 0.12 * frost_visible(240.0, pixel), to_view);
		rough = 0.72;
		spec = 0.22;
		through = 0.05;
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
	AO_LIGHT_AFFECT = 0.45;
	BACKLIGHT = glow * (1.0 - metal);
	EMISSION = albedo * through * (1.0 - metal);
	EMISSION += sparkle;
}
