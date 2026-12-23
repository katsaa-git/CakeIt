shader_type spatial;
// Fresh fruit. The texture coordinates say what to draw (FruitSkin.chart):
// x = skin * 8 + the place on it, y = the other way. Cut faces are worked out
// per pixel so they stay crisp close up. Colour data as in decoration.gdshader.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://art/shaders/shimmer.gdshaderinc"
#include "res://art/shaders/frosting.gdshaderinc"

uniform float roughness : hint_range(0.0, 1.0) = 0.35;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.5;
uniform float clearcoat : hint_range(0.0, 1.0) = 0.3;
uniform float sss : hint_range(0.0, 1.0) = 0.3;
uniform float pearl : hint_range(0.0, 1.0) = 0.0;
uniform float sheen : hint_range(0.0, 1.0) = 0.0;
instance uniform float piece_shine = 0.0;

const int PLAIN = 0;
const int FIG_CUT = 1;
const int CITRUS_CUT = 2;
const int KIWI_CUT = 3;
const int BLOOM = 4;
const int FIG_SKIN = 5;
const int ARIL = 6;
const int PEEL = 7;
const int CHERRY = 8;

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

// A bump of slope `slope` (in the fruit's own frame) added to the normal.
vec3 bump(vec3 normal, vec3 slope, mat3 to_view) {
	vec3 s = to_view * slope;
	return normalize(normal - (s - normal * dot(s, normal)));
}

void fragment() {
	if (!(dot(NORMAL, NORMAL) > 0.25)) {
		NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	}
	float random_value = fract(custom.a);
	float shine = max(floor(custom.a + 0.0005) / 15.0, piece_shine);
	vec3 base = srgb_to_linear(COLOR.rgb);
	vec3 albedo = mix(base, base * srgb_to_linear(custom.rgb), clamp(COLOR.a, 0.0, 1.0));
	int skin = int(floor(UV.x / 8.0 + 0.5));
	vec2 at = vec2(UV.x - float(skin) * 8.0, UV.y);
	mat3 to_view = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) / piece_scale;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float pixel = length(fwidth(local_pos));
	float rough = roughness;
	float coat = clearcoat;
	vec3 glow = albedo * 0.3;

	if (skin == FIG_CUT) {
		// at.x across (-1..1 at the skin), at.y along.
		float along = at.y;
		float ends = min(smoothstep(0.0, 0.16, along), 1.0 - smoothstep(0.62, 0.95, along) * 0.9);
		float wobble = frost_noise(vec3(at * vec2(4.0, 7.0), 3.0 + random_value * 9.0)).x;
		float depth = (1.0 - abs(at.x)) * ends + wobble * 0.05;
		vec3 rim = srgb_to_linear(vec3(0.95, 0.88, 0.72));
		vec3 pink = srgb_to_linear(vec3(0.88, 0.36, 0.38));
		vec3 heart = srgb_to_linear(vec3(0.62, 0.14, 0.2));
		albedo = mix(albedo, rim, smoothstep(0.015, 0.05, depth));
		albedo = mix(albedo, pink, smoothstep(0.13, 0.24, depth));
		// Threads of flesh running in toward a small hollow.
		vec2 centre = at - vec2(0.0, 0.42);
		float way = atan(centre.x * 0.42, centre.y);
		vec4 thread = frost_noise(vec3(way * 11.0, length(centre) * 5.0, 1.0));
		albedo = mix(albedo, heart, clamp(smoothstep(0.3, 0.95, depth) * 0.75 + thread.x * 0.3 * smoothstep(0.2, 0.4, depth), 0.0, 1.0));
		vec3 bend = vec3(0.0);
		if (depth > 0.2) {
			// Little golden seeds, crowding the middle.
			vec2 q = vec2(at.x * 0.42, along) * 19.0;
			vec2 cell = floor(q);
			for (int k = 0; k < 4; k++) {
				vec2 c = cell + vec2(float(k & 1), float(k >> 1)) - step(fract(q), vec2(0.5));
				float h = frost_hash(ivec3(ivec2(c), 5));
				vec2 d = q - c - 0.5 - 0.5 * (vec2(frost_hash(ivec3(ivec2(c), 6)), frost_hash(ivec3(ivec2(c), 7))) - 0.5);
				float seed = 1.0 - smoothstep(0.17, 0.27, length(d * vec2(1.0, 0.78)));
				if (h < 0.72 && seed > 0.0) {
					albedo = mix(albedo, srgb_to_linear(mix(vec3(0.95, 0.72, 0.42), vec3(0.99, 0.86, 0.58), h)), seed * 0.85);
					bend += vec3(-d.x, 0.0, -d.y) * seed * -2.2;
				}
			}
		}
		NORMAL = bump(NORMAL, bend + vec3(thread.y, 0.0, thread.z) * 0.05, to_view);
		rough = 0.3;
		glow = albedo * 0.35;
	} else if (skin == CITRUS_CUT) {
		float r = length(at);
		float a = atan(at.y, at.x) / 6.2831853;
		const float SEGMENTS = 10.0;
		float turn = random_value * 1.0;
		float place = (a + turn) * SEGMENTS + 0.13 * frost_noise(vec3(cos(a * 6.2832), sin(a * 6.2832), 0.4) * 1.4 + random_value * 30.0).x;
		float id = mod(floor(place), SEGMENTS);
		float f = fract(place) - 0.5;
		// Distance to the edge of this segment, in slice radii.
		float wall = (0.5 - abs(f)) / SEGMENTS * 6.2831853 * r;
		float outer = 0.875 - r - 0.03 * pow(abs(f) * 2.0, 4.0);
		float inside = min(wall - 0.011, min(outer, r - 0.085));
		float corner = 0.035;
		float in_flesh = smoothstep(-0.004, 0.012, inside);
		vec3 pith = srgb_to_linear(vec3(1.0, 0.955, 0.85));
		vec3 zest = albedo;
		vec3 juicy = albedo;
		// Juice sacs: long cells fanning out from the middle.
		float spread = f * r * 26.0;
		vec2 sac = vec2(spread, r * 6.5 + 0.7 * sin(floor(spread + 0.5) * 2.4 + id));
		vec2 cell = vec2(floor(sac.x + 0.5), floor(sac.y));
		vec2 g = vec2(sac.x - cell.x, fract(sac.y) - 0.5);
		float sac_light = frost_hash(ivec3(int(cell.x) + 40, int(cell.y), int(id)));
		float edge = max(abs(g.x) * 2.0, abs(g.y) * 2.0);
		float sac_line = smoothstep(0.7, 1.0, edge);
		float fine = 1.0 - smoothstep(0.01, 0.035, fwidth(r));
		juicy *= mix(vec3(1.0), mix(vec3(0.94, 0.8, 0.6), vec3(1.06, 1.16, 1.35), sac_light), 0.65 * fine + 0.15);
		juicy = mix(juicy, juicy * 1.12 + 0.05, sac_line * 0.45 * fine);
		juicy = mix(juicy * vec3(0.96, 0.82, 0.62), juicy, smoothstep(0.0, corner * 2.0, inside));
		albedo = mix(pith, juicy, in_flesh);
		albedo = mix(albedo, zest * vec3(1.0, 0.9, 0.85), smoothstep(0.945, 0.965, r));
		vec2 radial = at / max(r, 0.001);
		vec2 sideways = vec2(-radial.y, radial.x);
		vec2 slope2 = (sideways * g.x * 1.1 + radial * g.y * 0.7) * smoothstep(0.35, 1.0, edge) * fine * 0.8;
		// The segments swell a little out of their skins.
		float swell = 1.0 - smoothstep(0.0, corner, inside);
		vec2 to_wall = abs(wall - 0.011) < outer ? sideways * sign(f) : radial;
		slope2 += to_wall * swell * 0.5;
		NORMAL = bump(NORMAL, -vec3(slope2.x, 0.0, slope2.y) * in_flesh, to_view);
		rough = mix(0.62, 0.2, in_flesh);
		coat = mix(0.0, clearcoat, in_flesh);
		glow = albedo * 0.7;
	} else if (skin == KIWI_CUT) {
		float r = length(at * vec2(1.0, 1.05));
		float a = atan(at.y, at.x);
		vec2 dir = at / max(length(at), 0.001);
		vec4 soft = frost_noise(vec3(dir * 2.2, random_value * 20.0));
		vec4 rays = frost_noise(vec3(dir * 13.0, r * 1.5 + random_value * 20.0));
		vec4 fine_rays = frost_noise(vec3(dir * 30.0, r * 2.0));
		float core_edge = 0.24 + soft.x * 0.03 + rays.x * 0.03;
		vec3 core = srgb_to_linear(vec3(0.95, 0.94, 0.76));
		vec3 inner = srgb_to_linear(vec3(0.4, 0.62, 0.12));
		vec3 outer = srgb_to_linear(vec3(0.56, 0.75, 0.22));
		vec3 flesh = mix(inner, outer, smoothstep(0.35, 0.85, r));
		// Pale spokes from the core out toward the skin.
		float spoke = smoothstep(0.05, 0.7, rays.x) * smoothstep(0.9, 0.45, r);
		flesh = mix(flesh, srgb_to_linear(vec3(0.8, 0.87, 0.5)), spoke * 0.6 + 0.12 * fine_rays.x);
		albedo = mix(core, flesh, smoothstep(core_edge - 0.03, core_edge + 0.1, r));
		albedo = mix(albedo, srgb_to_linear(vec3(0.5, 0.62, 0.16)), smoothstep(0.88, 0.95, r));
		albedo = mix(albedo, srgb_to_linear(vec3(0.46, 0.35, 0.2)), smoothstep(0.965, 0.985, r));
		vec3 bend = vec3(rays.y, 0.0, rays.z) * 0.02;
		rough = 0.3;
		// Seeds: pointed drops in two loose rings, tips toward the core.
		for (int ring = 0; ring < 2; ring++) {
			float count = 21.0 + float(ring) * 6.0;
			float place = (a / 6.2831853 + 0.5) * count + float(ring) * 0.5;
			float id = mod(floor(place), count);
			float h1 = frost_hash(ivec3(int(id), ring, 2));
			float h2 = frost_hash(ivec3(int(id), ring, 9));
			float seed_r = 0.38 + float(ring) * 0.12 + (h1 - 0.5) * 0.09;
			vec2 d = vec2((fract(place) - 0.5 - (h2 - 0.5) * 0.4) / count * 6.2831853 * r, r - seed_r);
			float wide = 0.019 + 0.16 * clamp(d.y, -0.05, 0.05);
			float shape = length(d / vec2(max(wide, 0.006), 0.05));
			float blur = clamp(fwidth(r) * 22.0, 0.1, 0.5);
			float seed = (1.0 - smoothstep(1.0 - blur, 1.0 + blur, shape)) * step(h2, 0.86);
			albedo = mix(albedo, srgb_to_linear(vec3(0.1, 0.07, 0.06)), seed);
			vec2 side = vec2(-dir.y, dir.x);
			vec2 lift = (side * d.x / 0.019 + dir * d.y / 0.05) * seed;
			bend += vec3(lift.x, 0.0, lift.y) * 0.8;
			rough = mix(rough, 0.16, seed);
		}
		NORMAL = bump(NORMAL, -bend, to_view);
		glow = albedo * 0.5;
	} else if (skin == BLOOM) {
		// The powdery bloom on blueberries and grapes, rubbed off in places.
		vec3 p = local_pos * 34.0 + random_value * 40.0;
		vec4 patches = frost_noise(p);
		vec4 fine_patches = frost_noise(p * 3.1);
		float powder = smoothstep(-1.1, 0.5, patches.x + 0.45 * fine_patches.x);
		float fall = 0.35 + 0.65 * pow(1.0 - facing, 1.5);
		float grey = dot(albedo, vec3(0.3, 0.5, 0.2));
		vec3 bloom = mix(albedo, vec3(grey), 0.35) * 1.3 + vec3(0.075, 0.085, 0.115);
		albedo = mix(albedo * vec3(0.72, 0.7, 0.78), bloom, powder * fall * sheen);
		rough = mix(roughness * 0.75, 0.75, powder * sheen);
		coat = clearcoat * (1.0 - powder * sheen);
		glow = albedo * 0.5;
	} else if (skin == FIG_SKIN) {
		vec4 streak = frost_noise(vec3(cos(at.x * 3.1416) * 7.0, sin(at.x * 3.1416) * 7.0, at.y * 2.2));
		vec4 blotch = frost_noise(local_pos * 14.0 + random_value * 20.0);
		vec3 green = srgb_to_linear(vec3(0.6, 0.6, 0.34));
		albedo *= 1.0 + 0.55 * streak.x + 0.3 * blotch.x;
		albedo = mix(albedo, green, smoothstep(0.62, 1.05, at.y + 0.12 * streak.x) * 0.8);
		albedo = mix(albedo, vec3(dot(albedo, vec3(0.33))) + 0.05, 0.35 * smoothstep(-0.2, 0.7, blotch.x));
		rough = 0.5;
	} else if (skin == ARIL) {
		// Clear juice round a pale kernel. Look straight in and you see the
		// kernel; toward the edges only deep red juice.
		float juice = 1.0 - facing;
		vec3 deep = albedo * vec3(0.5, 0.22, 0.3);
		float ends = smoothstep(0.12, 0.45, at.y) * (1.0 - smoothstep(0.72, 0.95, at.y));
		float kernel = smoothstep(0.62, 0.97, facing) * ends;
		vec3 pale = srgb_to_linear(vec3(0.96, 0.5, 0.46));
		albedo = mix(mix(albedo * vec3(0.85, 0.6, 0.7), deep, smoothstep(0.08, 0.5, juice)), pale, kernel * 0.3);
		// Light that came through gathers along the far rim.
		albedo += albedo * vec3(1.6, 0.4, 0.5) * smoothstep(0.55, 0.95, juice) * 0.7;
		glow = srgb_to_linear(vec3(0.9, 0.08, 0.16)) * 0.5;
	} else if (skin == PEEL) {
		// Pores in the zest.
		vec4 pores = frost_noise(local_pos * 95.0);
		float seen = frost_visible(95.0, pixel);
		NORMAL = bump(NORMAL, pores.yzw * smoothstep(0.1, -0.5, pores.x) * 0.35 * seen, to_view);
		albedo *= 1.0 + 0.1 * pores.x * seen;
		rough = 0.42;
		coat = clearcoat * 0.5;
	} else if (skin == CHERRY) {
		vec4 blotch = frost_noise(local_pos * 20.0 + random_value * 30.0);
		float freckle = smoothstep(0.62, 0.85, frost_noise(local_pos * 210.0).x) * frost_visible(210.0, pixel);
		vec3 deep = albedo * vec3(0.42, 0.2, 0.3);
		albedo = mix(albedo, deep, clamp(0.35 + 0.4 * blotch.x + 0.5 * (random_value - 0.5), 0.0, 1.0));
		albedo = mix(albedo, albedo * 1.7 + 0.01, freckle * 0.35);
		glow = albedo * vec3(0.8, 0.2, 0.2);
	}

	float metal = metallic;
	float spec = specular_amount;
	apply_finish(shine, NORMAL, VIEW, albedo, rough, metal, spec);
	vec3 normal = NORMAL;
	mat3 view_from_cake = mat3(VIEW_MATRIX) * transpose(mat3(cake_from_world));
	apply_shimmer(shimmer_local(world_pos), view_from_cake, albedo, rough, metal, spec, normal);
	NORMAL = normal;
	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = metal;
	float calm = edge_calm(NORMAL, VIEW);
	SPECULAR = spec * calm;
	CLEARCOAT = coat * calm;
	CLEARCOAT_ROUGHNESS = 0.1;
	SSS_STRENGTH = sss * (1.0 - metal);
	BACKLIGHT = glow * (1.0 - metal);
}
