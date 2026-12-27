shader_type spatial;
// Fresh fruit. The texture coordinates say what to draw (FruitSkin.chart):
// x = skin * 8 + the place on it, y = the other way. Cut faces are worked out
// per pixel so they stay crisp close up. No clear coat (it mirrored the room as
// a pale film round every edge) and no subsurface blur (it smeared the edges). Colour data as in decoration.gdshader.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://art/shaders/shimmer.gdshaderinc"
#include "res://art/shaders/frosting.gdshaderinc"

uniform float roughness : hint_range(0.0, 1.0) = 0.35;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.5;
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
const int LEMON_CUT = 9;
const int KIWI_SKIN = 10;
const int DRUPELET = 11;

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

// The irregular cells of a fruit's flesh. xy = from the nearest cell's middle,
// z = how far inside the cell (0 at its wall), w = a number of its own.
vec4 flesh_cells(vec2 q, int salt) {
	vec2 cell = floor(q);
	float near = 9.0;
	float next = 9.0;
	vec4 found = vec4(0.0);
	for (int k = 0; k < 9; k++) {
		vec2 c = cell + vec2(float(k % 3 - 1), float(k / 3 - 1));
		ivec3 id = ivec3(ivec2(c), salt);
		vec2 d = q - c - 0.5 - 0.8 * (vec2(frost_hash(id), frost_hash(id + ivec3(0, 0, 77))) - 0.5);
		float l = length(d);
		if (l < near) {
			next = near;
			near = l;
			found.xy = d;
			found.w = frost_hash(id + ivec3(0, 0, 131));
		} else {
			next = min(next, l);
		}
	}
	found.z = next - near;
	return found;
}

// Half a fig's width at t (FruitBuilder.fig_outline is its GDScript twin).
float fig_width(float t) {
	float body = pow(max(sin(3.14159265 * pow(clamp(t, 0.0, 1.0), 0.72)), 0.0), 0.62) * 0.42;
	return body * mix(1.0, 0.62, smoothstep(0.45, 0.95, t)) + 0.05 * smoothstep(0.7, 0.9, t) * (1.0 - smoothstep(0.985, 1.0, t));
}

// The smaller of two distances, with the corner between them rounded off.
float soft_min(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.0) / k;
	return min(a, b) - h * h * k * 0.25;
}

// Where wall number `i` of a citrus slice stands, in segments.
float citrus_wall(float i, float segments, int salt) {
	return i + (frost_hash(ivec3(int(mod(i, segments)), salt, 17)) - 0.5) * 0.46;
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
	vec3 glow = albedo * 0.12;
	float open = 1.0;
	float spec = specular_amount;

	if (skin == FIG_CUT) {
		// at.x across (-1..1 at the skin), at.y along.
		float along = at.y;
		vec2 real = vec2(at.x * fig_width(along), along);
		vec4 wobble = frost_noise(vec3(real * 9.0, 3.0 + random_value * 9.0));
		vec4 grain = frost_noise(vec3(real * 60.0, random_value * 5.0));
		float ends = min(along * 1.1, max(0.9 - along, 0.0) * 0.4);
		float depth = soft_min((1.0 - abs(at.x)) * fig_width(along) - 0.03 * smoothstep(0.5, 0.8, along), ends, 0.09) + wobble.x * 0.016;
		vec3 pith = srgb_to_linear(vec3(0.87, 0.8, 0.6));
		vec3 pink = srgb_to_linear(vec3(0.78, 0.27, 0.27));
		vec3 heart = srgb_to_linear(vec3(0.5, 0.07, 0.11));
		// The skin's own colour shows as a thin line round the cut.
		albedo = mix(srgb_to_linear(vec3(0.3, 0.13, 0.22)), pith, smoothstep(0.006, 0.016, (1.0 - abs(at.x)) * fig_width(along)));
		albedo = mix(albedo, pink, smoothstep(0.035, 0.075, depth));
		// Jammy threads run in toward a small hollow, each with its seed.
		vec2 centre = real - vec2(0.0, 0.4);
		float far = length(centre);
		vec2 dir = centre / max(far, 0.001);
		vec4 thread = frost_noise(vec3(dir * 9.0, far * 6.0 + random_value * 9.0));
		float jam = smoothstep(0.05, 0.1, depth);
		albedo = mix(albedo, heart, jam * clamp(0.5 + 0.65 * thread.x + 0.35 * smoothstep(0.2, 0.05, far), 0.0, 1.0));
		albedo = mix(albedo, pith, smoothstep(0.35, 0.8, -thread.x) * smoothstep(0.035, 0.06, depth) * (1.0 - smoothstep(0.08, 0.15, depth)) * 0.6);
		float hollow = 1.0 - smoothstep(0.015, 0.05, length(centre * vec2(1.5, 0.6)) + wobble.x * 0.012);
		albedo *= 1.0 - 0.6 * hollow;
		vec3 bend = vec3(thread.y, 0.0, thread.z) * 0.09 * jam + vec3(grain.y, 0.0, grain.z) * 0.05;
		vec4 seed_cell = flesh_cells(real * 27.0, 5);
		float seed = 1.0 - smoothstep(0.17, 0.27, length(seed_cell.xy * mix(0.8, 1.2, seed_cell.w)));
		seed *= smoothstep(0.05, 0.075, depth) * step(seed_cell.w, 0.84) * (1.0 - hollow);
		float shade = 1.0 - smoothstep(0.2, 0.42, length(seed_cell.xy));
		albedo *= 1.0 - 0.35 * shade * jam * (1.0 - seed);
		albedo = mix(albedo, srgb_to_linear(mix(vec3(0.82, 0.55, 0.28), vec3(0.95, 0.8, 0.52), fract(seed_cell.w * 7.0))), seed * 0.9);
		bend = mix(bend, vec3(-seed_cell.x, 0.0, -seed_cell.y) * 2.6, seed);
		NORMAL = bump(NORMAL, bend, to_view);
		rough = mix(0.6, 0.27, jam);
		glow = albedo * 0.1;
	} else if (skin == CITRUS_CUT || skin == LEMON_CUT) {
		bool lemon = skin == LEMON_CUT;
		int salt = int(random_value * 997.0);
		float r = length(at);
		// The segments meet a little beside the middle, and no two are alike.
		vec2 c = at - 0.05 * vec2(cos(random_value * 40.0), sin(random_value * 40.0));
		float rc = max(length(c), 0.001);
		vec2 radial = c / rc;
		vec2 sideways = vec2(-radial.y, radial.x);
		vec4 wobble = frost_noise(vec3(at * 5.0, random_value * 30.0));
		vec4 grain = frost_noise(vec3(at * 38.0, random_value * 11.0));
		float segments = (lemon ? 8.0 : 9.0) + floor(fract(random_value * 13.0) * 3.0);
		float place = (atan(c.y, c.x) / 6.2831853 + random_value * 7.0) * segments + wobble.x * 0.05;
		float id = floor(place);
		if (place < citrus_wall(id, segments, salt)) {
			id -= 1.0;
		} else if (place > citrus_wall(id + 1.0, segments, salt)) {
			id += 1.0;
		}
		float arc = 6.2831853 / segments * rc;
		float to_low = (place - citrus_wall(id, segments, salt)) * arc;
		float to_high = (citrus_wall(id + 1.0, segments, salt) - place) * arc;
		float own = frost_hash(ivec3(int(mod(id, segments)), salt, 3));
		// Thin skins between the segments, thicker toward the core and the peel.
		float skin_width = 0.007 + 0.005 * wobble.x + 0.012 * smoothstep(0.3, 0.1, rc);
		float wall = min(to_low, to_high) - skin_width;
		float outer = (lemon ? 0.845 : 0.895) - 0.025 * own + 0.008 * wobble.x - r;
		float inside = soft_min(soft_min(wall, outer, 0.09), rc - 0.085 - 0.03 * own, 0.04);
		float in_flesh = smoothstep(-0.003, 0.01, inside);
		// Juice sacs: long drops packed side by side, pointing to the core.
		float lateral = (to_low - to_high) * 0.5;
		vec2 q = vec2(lateral * 17.0 + 0.6 * wobble.y * 0.1, r * 4.6 + 0.35 * wobble.x);
		vec4 sac = flesh_cells(q, salt + int(mod(id, segments)) * 13);
		float fine = 1.0 - smoothstep(0.012, 0.04, fwidth(r));
		float sac_wall = 1.0 - smoothstep(0.0, 0.17, sac.z);
		// Clear juice: deep where it is thick, bright where a sac ends.
		vec3 bright = albedo * (lemon ? vec3(0.8, 0.84, 0.3) : vec3(0.86, 0.74, 0.02));
		vec3 deep = albedo * (lemon ? vec3(0.62, 0.58, 0.06) : vec3(0.72, 0.37, 0.0));
		float light = 0.45 + fine * (0.55 * (sac.w - 0.5) + 0.32 * sac.y) + 0.14 * grain.x + 0.24 * (own - 0.5);
		vec3 juicy = mix(deep, bright, clamp(light, 0.0, 1.0));
		juicy = mix(juicy, bright * 1.12 + (lemon ? vec3(0.07, 0.075, 0.03) : vec3(0.04, 0.06, 0.005)), sac_wall * mix(0.25, 0.6, fine));
		// Pith: dry, white, a little stringy; warmer where it meets the peel.
		vec3 pith = srgb_to_linear(lemon ? vec3(0.95, 0.92, 0.77) : vec3(0.96, 0.88, 0.72));
		pith *= 1.0 + 0.07 * grain.x + 0.05 * wobble.x;
		vec3 zest = albedo * (lemon ? vec3(0.82, 0.78, 0.1) : vec3(0.82, 0.6, 0.02));
		// The thin skins are see-through: they take on the juice's colour.
		float between = smoothstep(0.0, 0.05, outer) * smoothstep(0.1, 0.2, rc);
		vec3 membrane = mix(pith, bright, 0.42 * between);
		albedo = mix(membrane, juicy, in_flesh);
		float peel = smoothstep(lemon ? 0.915 : 0.93, lemon ? 0.955 : 0.96, r + 0.012 * grain.x);
		albedo = mix(albedo, zest, peel);
		// Oil glands, cut open, dot the peel.
		vec4 gland = flesh_cells(vec2(atan(at.y, at.x) * 15.0, r * 22.0), 9);
		albedo *= 1.0 - 0.3 * (1.0 - smoothstep(0.12, 0.34, length(gland.xy))) * peel * fine;
		// Sacs bulge, segments sink a little toward their skins.
		vec2 slope2 = -(sideways * sac.x * 0.6 + radial * sac.y * 0.22) * smoothstep(0.5, 0.05, sac.z) * fine;
		slope2 += (grain.yz * 0.03 + wobble.yz * 0.03);
		vec2 to_wall = wall < outer ? sideways * sign(to_high - to_low) : -radial;
		slope2 += to_wall * (1.0 - smoothstep(0.0, 0.045, inside)) * 0.55;
		vec2 dry = grain.yz * 0.07;
		if (lemon) {
			// A pip here and there, tucked against the core.
			vec2 e = vec2(lateral, rc - 0.31 - 0.07 * own) / vec2(0.038 + 0.12 * clamp(rc - 0.34, -0.12, 0.12), 0.085);
			float pip_at = length(e);
			float pip = (1.0 - smoothstep(0.9, 1.05, pip_at)) * step(0.62, own);
			in_flesh *= 1.0 - pip;
			albedo = mix(albedo, albedo * 0.7, (1.0 - smoothstep(1.0, 1.35, pip_at)) * step(0.62, own));
			albedo = mix(albedo, srgb_to_linear(vec3(0.88, 0.78, 0.55)) * (1.0 - 0.25 * pip_at), pip);
			dry = mix(dry, -(sideways * e.x + radial * e.y) * 0.7, pip);
		}
		slope2 = mix(dry, slope2, in_flesh);
		NORMAL = bump(NORMAL, vec3(slope2.x, 0.0, slope2.y), to_view);
		rough = mix(mix(0.75, 0.45, peel), mix(0.36, 0.22, fine), in_flesh);
		spec = 0.34;
		open = mix(1.0, 0.86, sac_wall * in_flesh * fine);
		glow = albedo * 0.35 * in_flesh;
	} else if (skin == KIWI_CUT) {
		float r = length(at * vec2(1.0, 1.05));
		float a = atan(at.y, at.x);
		vec2 dir = at / max(length(at), 0.001);
		vec4 soft = frost_noise(vec3(dir * 2.2, random_value * 20.0));
		vec4 rays = frost_noise(vec3(dir * 13.0, r * 1.5 + random_value * 20.0));
		vec4 fine_rays = frost_noise(vec3(dir * 30.0, r * 2.0));
		float core_edge = 0.2 + soft.x * 0.035 + rays.x * 0.05;
		vec3 core = srgb_to_linear(vec3(0.9, 0.9, 0.68));
		vec3 inner = srgb_to_linear(vec3(0.24, 0.44, 0.04));
		vec3 outer = srgb_to_linear(vec3(0.42, 0.6, 0.12));
		vec3 flesh = mix(inner, outer, smoothstep(0.35, 0.85, r));
		// Pale spokes from the core out toward the skin.
		float spoke = smoothstep(0.05, 0.7, rays.x) * smoothstep(0.9, 0.45, r);
		flesh = mix(flesh, srgb_to_linear(vec3(0.8, 0.87, 0.5)), clamp(spoke * 0.5 + 0.1 * fine_rays.x, 0.0, 1.0));
		vec4 pulp = flesh_cells(vec2(a * 9.0, r * 9.0), 3);
		vec4 grain = frost_noise(vec3(at * 30.0, random_value * 11.0));
		flesh *= 1.0 + 0.22 * (pulp.w - 0.5) + 0.12 * grain.x;
		albedo = mix(core, flesh, smoothstep(core_edge - 0.03, core_edge + 0.1, r));
		albedo = mix(albedo, srgb_to_linear(vec3(0.33, 0.47, 0.08)), smoothstep(0.86, 0.95, r) * 0.8);
		albedo = mix(albedo, srgb_to_linear(vec3(0.36, 0.25, 0.12)), smoothstep(0.972, 0.99, r + 0.006 * grain.x));
		vec3 bend = vec3(rays.y, 0.0, rays.z) * 0.03 + vec3(grain.y, 0.0, grain.z) * 0.07;
		rough = 0.33;
		spec = 0.3;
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
		glow = albedo * 0.25;
	} else if (skin == KIWI_SKIN) {
		// Brown felt: short hairs that catch the light at the edge.
		vec4 felt = frost_noise(local_pos * vec3(150.0, 60.0, 150.0));
		vec4 patch_ = frost_noise(local_pos * 16.0 + random_value * 9.0);
		float seen = frost_visible(120.0, pixel);
		albedo *= 1.0 + 0.4 * felt.x * seen + 0.25 * patch_.x;
		albedo = mix(albedo, albedo * 1.6 + 0.03, pow(1.0 - facing, 2.0));
		NORMAL = bump(NORMAL, felt.yzw * 0.4 * seen, to_view);
		rough = 0.95;
		glow = vec3(0.0);
	} else if (skin == DRUPELET) {
		// at.y: 1 on a bead's top, 0 down where it meets its neighbours. `sheen`
		// is the dull down of a raspberry; blackberries have none and shine.
		float out_ = at.y;
		vec4 blotch = frost_noise(local_pos * 30.0 + random_value * 20.0);
		vec3 deep = albedo * mix(vec3(0.55, 0.45, 0.6), vec3(0.42, 0.16, 0.24), sheen);
		albedo = mix(deep, albedo * mix(vec3(1.0), vec3(0.82, 0.62, 0.68), sheen), smoothstep(0.1, 0.95, out_) * (0.8 + 0.3 * blotch.x));
		float down = pow(1.0 - facing, 2.0) * sheen * smoothstep(0.2, 0.7, out_);
		albedo = mix(albedo, albedo + vec3(0.1, 0.05, 0.055), down);
		rough = mix(roughness, roughness + 0.14, down) + 0.08 * blotch.x;
		open = mix(0.12, 1.0, smoothstep(0.0, 0.6, out_));
		glow = albedo * vec3(0.4, 0.1, 0.1) * sheen;
	} else if (skin == BLOOM) {
		// The powdery bloom on blueberries and grapes, rubbed off in places.
		vec3 p = local_pos * 34.0 + random_value * 40.0;
		vec4 patches = frost_noise(p);
		vec4 fine_patches = frost_noise(p * 3.1);
		vec4 specks = frost_noise(p * 9.0);
		float powder = smoothstep(-0.75, 0.55, patches.x + 0.5 * fine_patches.x + 0.25 * specks.x * frost_visible(306.0, pixel));
		float fall = 0.35 + 0.65 * pow(1.0 - facing, 1.5);
		float grey = dot(albedo, vec3(0.3, 0.5, 0.2));
		vec3 bloom = mix(albedo, vec3(grey), 0.35) * 1.3 + vec3(0.075, 0.085, 0.115);
		// Under the powder: clear juice, lit from inside where you look through it.
		vec3 under = mix(albedo * vec3(0.46, 0.44, 0.4), albedo * vec3(0.8, 0.8, 0.62), smoothstep(0.35, 0.95, facing));
		albedo = mix(under, bloom, powder * fall * sheen);
		NORMAL = bump(NORMAL, fine_patches.yzw * 0.02, to_view);
		rough = mix(roughness * 0.75, 0.75, powder * sheen);
		// A blueberry's crown is dry (its colour is darkened by BerryBuilder).
		float dry = smoothstep(0.8, 0.86, at.y) * step(0.8, sheen);
		rough = mix(rough, 0.9, dry);
		spec *= 1.0 - 0.8 * dry;
		albedo = mix(albedo, albedo * vec3(0.95, 0.78, 0.6), dry);
		glow = albedo * 0.3;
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
		albedo *= vec3(0.72, 0.5, 0.55);
		vec3 deep = albedo * vec3(0.36, 0.12, 0.2);
		float ends = smoothstep(0.12, 0.45, at.y) * (1.0 - smoothstep(0.72, 0.95, at.y));
		float kernel = smoothstep(0.62, 0.97, facing) * ends;
		vec3 pale = srgb_to_linear(vec3(0.96, 0.5, 0.46));
		albedo = mix(mix(albedo * vec3(0.85, 0.6, 0.7), deep, smoothstep(0.08, 0.5, juice)), pale, kernel * 0.34);
		// Light that came through gathers along the far rim.
		albedo += albedo * vec3(1.6, 0.4, 0.5) * smoothstep(0.6, 0.95, juice) * 0.35;
		glow = srgb_to_linear(vec3(0.9, 0.08, 0.16)) * 0.3;
	} else if (skin == PEEL) {
		// Pores in the zest.
		vec4 pores = frost_noise(local_pos * 95.0);
		float seen = frost_visible(95.0, pixel);
		NORMAL = bump(NORMAL, pores.yzw * smoothstep(0.2, -0.4, pores.x) * 0.3 * seen, to_view);
		albedo *= mix(vec3(0.84, 0.72, 0.3), vec3(0.86, 0.84, 0.35), smoothstep(0.3, 0.6, albedo.g)) * (1.0 + 0.2 * pores.x * seen);
		rough = 0.42;
	} else if (skin == CHERRY) {
		vec4 blotch = frost_noise(local_pos * 20.0 + random_value * 30.0);
		float freckle = smoothstep(0.62, 0.85, frost_noise(local_pos * 210.0).x) * frost_visible(210.0, pixel);
		vec3 deep = albedo * vec3(0.16, 0.08, 0.14);
		albedo *= vec3(0.46, 0.3, 0.36);
		albedo = mix(albedo, deep, clamp(0.35 + 0.4 * blotch.x + 0.5 * (random_value - 0.5), 0.0, 1.0));
		albedo = mix(albedo, albedo * 1.5 + 0.004, freckle * 0.2);
		glow = albedo * vec3(0.3, 0.05, 0.05);
	}

	float metal = metallic;
	apply_finish(shine, NORMAL, VIEW, albedo, rough, metal, spec);
	vec3 normal = NORMAL;
	mat3 view_from_cake = mat3(VIEW_MATRIX) * transpose(mat3(cake_from_world));
	apply_shimmer(shimmer_local(world_pos), view_from_cake, albedo, rough, metal, spec, normal);
	NORMAL = normal;
	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = metal;
	float calm = edge_calm(NORMAL, VIEW);
	SPECULAR = spec * calm * open;
	AO = open;
	AO_LIGHT_AFFECT = 0.45;
	BACKLIGHT = glow * (1.0 - metal);
}
