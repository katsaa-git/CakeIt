#[compute]
#version 450
// Paints a tier's frosting with the spatula, on the graphics card.
//
// Each tier has two pictures of its surface: the side (u round, v up) and the
// top (seen from above). A pixel knows which point of the cake it covers, so a
// brush is simply "how far is this point from the knife's path", and strokes
// run over the edge from top to side without a seam.
//
//   colour   rgb premultiplied by coverage (sRGB values, mixed like pigment), a coverage
//   surface  r height, g shine (premultiplied), b spare,
//            a how far the coat's own scraper marks have been worked away
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D base_color_side;
layout(set = 0, binding = 1) uniform sampler2D base_color_top;
layout(set = 0, binding = 2) uniform sampler2D base_surface_side;
layout(set = 0, binding = 3) uniform sampler2D base_surface_top;
layout(set = 0, binding = 4, rgba16f) uniform restrict image2D out_color;
layout(set = 0, binding = 5, rgba16f) uniform restrict image2D out_surface;
layout(set = 0, binding = 6, rgba16f) uniform restrict image2D stroke_mask;
layout(set = 0, binding = 7, std430) restrict buffer Packed { uint data[]; } packed_pixels;

// The tier's outline, per angle: distance to the edge, its slope, the way
// round, and the reach (0 for round; see TierOutline and outline.gdshaderinc).
layout(set = 0, binding = 8) uniform sampler2D outline_map;

layout(push_constant, std430) uniform Params {
	vec4 a;      // where the knife came from; w brush radius
	vec4 b;      // where it is now; w length of the stroke so far
	vec4 dir;    // the way it moves; w stroke length at a
	vec4 color;  // sRGB; a shine
	vec4 tier;   // radius, height, edge radius, part (0 side, 1 top)
	vec4 misc;   // strength (a dab: how far it is pressed), seed, mode, spacing
	ivec4 rect;  // first pixel, size
	vec4 extra;  // height, pattern, 1 = a single oval dab, repeats round
} pc;

const float TAU = 6.2831853;
const float HEIGHT_RANGE = 0.08;

float hash(vec3 p) {
	uvec3 u = uvec3(ivec3(floor(p))) * uvec3(1597334673u, 3812015801u, 2798796415u);
	uint n = (u.x ^ u.y ^ u.z) * 1597334673u;
	n ^= n >> 15u;
	n *= 2246822519u;
	n ^= n >> 13u;
	return float(n) * (1.0 / 4294967295.0);
}

float noise(vec3 x) {
	vec3 p = floor(x);
	vec3 f = x - p;
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(p), hash(p + vec3(1, 0, 0)), f.x), mix(hash(p + vec3(0, 1, 0)), hash(p + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(p + vec3(0, 0, 1)), hash(p + vec3(1, 0, 1)), f.x), mix(hash(p + vec3(0, 1, 1)), hash(p + vec3(1, 1, 1)), f.x), f.y), f.z);
}

vec4 outline_at(vec2 xz) {
	return textureLod(outline_map, vec2(atan(xz.y, xz.x) / TAU + 0.5, 0.5), 0.0);
}

float to_round(vec4 e, float r) {
	if (e.w < 0.5) {
		return r;
	}
	float slant = length(e.xy) / e.x;
	float inside = e.x - r / pc.tier.x;
	float x = inside / slant;
	if (inside > 0.0) {
		x = 2.0 * inside / (slant + sqrt(max(slant * slant + 4.0 * (e.x - slant) * inside, 0.0)));
	}
	return pc.tier.x * (1.0 - min(x, 1.0));
}

float to_real(vec4 e, float r) {
	if (e.w < 0.5) {
		return r;
	}
	float slant = length(e.xy) / e.x;
	float x = 1.0 - r / pc.tier.x;
	return pc.tier.x * max(e.x - slant * x - (x > 0.0 ? (e.x - slant) * x * x : 0.0), 0.0);
}

// Half the width the picture of the top covers.
float extent() {
	return pc.tier.x * max(textureLod(outline_map, vec2(0.5), 0.0).w, 1.0);
}

// The nearest point of the tier's surface.
vec3 snap(vec3 p) {
	float R = pc.tier.x, H = pc.tier.y, e = pc.tier.z;
	float r = length(p.xz);
	vec2 d = r > 1e-5 ? p.xz / r : vec2(1.0, 0.0);
	vec4 e4 = outline_at(d);
	r = to_round(e4, r);
	vec2 q = vec2(r, p.y);
	vec2 core = min(q, vec2(R - e, H - e));
	vec2 away = q - core;
	vec2 s;
	if (away.x > 0.0 && away.y > 0.0) {
		s = core + normalize(away) * e;
	} else if (away.x > 0.0) {
		s = vec2(R, p.y);
	} else if (away.y > 0.0) {
		s = vec2(r, H);
	} else {
		s = R - r < H - p.y ? vec2(R, p.y) : vec2(r, H);
	}
	float real = to_real(e4, s.x);
	return vec3(d.x * real, max(s.y, 0.0), d.y * real);
}

vec3 normal_at(vec3 p) {
	float R = pc.tier.x, H = pc.tier.y, e = pc.tier.z;
	float r = length(p.xz);
	vec2 d = r > 1e-5 ? p.xz / r : vec2(1.0, 0.0);
	vec4 e4 = outline_at(d);
	r = to_round(e4, r);
	d = normalize(e4.x * d + e4.y * vec2(d.y, -d.x));
	vec2 n = max(vec2(r - (R - e), p.y - (H - e)), vec2(0.0));
	n = dot(n, n) > 1e-10 ? normalize(n) : vec2(0.0, 1.0);
	return vec3(d.x * n.x, n.y, d.y * n.x);
}

// The point of the cake a pixel covers.
vec3 surface_point(ivec2 px, ivec2 size, bool top) {
	float R = pc.tier.x, H = pc.tier.y, e = pc.tier.z;
	vec2 uv = (vec2(px) + 0.5) / vec2(size);
	if (top) {
		vec2 xz = (uv * 2.0 - 1.0) * extent();
		float real = length(xz);
		vec4 e4 = outline_at(xz);
		float r = to_round(e4, real);
		if (r > R) {
			xz *= to_real(e4, R) / real;
			r = R;
		}
		float over = max(r - (R - e), 0.0);
		return vec3(xz.x, H - e + sqrt(max(e * e - over * over, 0.0)), xz.y);
	}
	float angle = (uv.x - 0.5) * TAU;
	float y = uv.y * H;
	float over = max(y - (H - e), 0.0);
	float r = R - e + sqrt(max(e * e - over * over, 0.0));
	vec2 way = vec2(cos(angle), sin(angle));
	way *= to_real(outline_at(way), r);
	return vec3(way.x, y, way.y);
}

bool on_top(vec3 p) {
	return p.y - (pc.tier.y - pc.tier.z) > to_round(outline_at(p.xz), length(p.xz)) - (pc.tier.x - pc.tier.z);
}

void sample_base(vec3 where, out vec4 color, out vec4 surface) {
	vec3 p = snap(where);
	if (on_top(p)) {
		vec2 uv = p.xz / extent() * 0.5 + 0.5;
		color = textureLod(base_color_top, uv, 0.0);
		surface = textureLod(base_surface_top, uv, 0.0);
	} else {
		float rows = float(textureSize(base_color_side, 0).y);
		vec2 uv = vec2(atan(p.z, p.x) / TAU + 0.5, clamp(p.y / pc.tier.y, 0.5 / rows, 1.0 - 0.5 / rows));
		color = textureLod(base_color_side, uv, 0.0);
		surface = textureLod(base_surface_side, uv, 0.0);
	}
}

// One groove per unit of x: broad round ridges with narrow valleys.
float ridge(float x) {
	float c = cos(3.14159265 * x);
	c *= c;
	return 0.5 - c * c * c;
}

float texture_height(vec3 p, vec4 mask, bool top) {
	int pattern = int(pc.extra.y + 0.5);
	float spacing = pc.misc.w;
	float turns = pc.extra.w;
	float R = pc.tier.x, H = pc.tier.y;
	float r = to_round(outline_at(p.xz), length(p.xz));
	float angle = atan(p.z, p.x);
	// A hand is never perfectly steady.
	float wobble = (noise(p * vec3(2.2, 5.0, 2.2) + pc.misc.y) - 0.5) * 0.22;
	float lively = 0.8 + 0.4 * noise(p * 3.1 + pc.misc.y + 9.0);
	float h;
	if (pattern == 0) {            // comb: level lines round the side, rings on top
		h = ridge((top ? R - r : p.y) / spacing + wobble);
	} else if (pattern == 1) {     // waves
		float calm = top ? smoothstep(0.15, 0.7, r) : 1.0;
		h = ridge((top ? R - r : p.y) / spacing + sin(angle * turns) * 0.62 * calm + wobble);
	} else if (pattern == 2) {     // swirl: one spiral on top, slanting folds round the side
		if (top) {
			float phase = r / spacing - angle / TAU + wobble * 1.3;
			h = 0.5 * sin(TAU * phase + 0.7 * sin(TAU * phase)) * smoothstep(0.0, 0.12, r);
		} else {
			float phase = p.y / (spacing * 1.5) + angle / TAU * turns + wobble;
			h = 0.72 * sin(TAU * phase + 0.7 * sin(TAU * phase));
		}
	} else {                       // free hand: teeth follow the comb's path
		h = ridge(mask.y / spacing + 0.5 + wobble * 0.3);
	}
	// Fine drag lines left by the steel.
	h += (noise(vec3((top ? r : p.y) * 70.0, angle * 3.0, 4.0)) - 0.5) * 0.035;
	return h * lively * pc.extra.x;
}

// The level of the frosting around p: what a stiff blade would rest on.
float level_around(vec3 p, vec3 u, vec3 v, float reach) {
	float sum = 0.0;
	for (int i = 0; i < 10; i++) {
		float angle = float(i) * 2.399963;
		vec4 c, s;
		sample_base(p + (u * cos(angle) + v * sin(angle)) * reach * sqrt((float(i) + 0.5) / 10.0), c, s);
		sum += s.r;
	}
	return sum * 0.1;
}

// A rounded bead: 1 in the middle, 0 from `width` away.
float bead(float x, float width) {
	float k = clamp(1.0 - (x * x) / (width * width), 0.0, 1.0);
	return k * sqrt(k);
}

// Lines the blade draws through the frosting: long along the stroke, fine
// across it. About -1..1.
float drawn_lines(float across, float along, float seed) {
	return (noise(vec3(across * 21.0, along * 1.2, seed)) - 0.5) * 1.1
		+ (noise(vec3(across * 55.0, along * 2.0, seed + 3.0)) - 0.5) * 0.7
		+ (noise(vec3(across * 120.0, along * 3.0, seed + 6.0)) - 0.5) * 0.3;
}

void main() {
	if (any(greaterThanEqual(ivec2(gl_GlobalInvocationID.xy), pc.rect.zw))) {
		return;
	}
	int mode = int(pc.misc.z + 0.5);
	bool top = pc.tier.w > 0.5;
	ivec2 size = imageSize(out_color);
	ivec2 px = pc.rect.xy + ivec2(gl_GlobalInvocationID.xy);
	if (!top) {
		px.x = (px.x % size.x + size.x) % size.x;
	}
	if (any(lessThan(px, ivec2(0))) || any(greaterThanEqual(px, size))) {
		return;
	}

	uint slot = gl_GlobalInvocationID.y * uint(pc.rect.z) + gl_GlobalInvocationID.x;
	uint second = uint(pc.rect.z * pc.rect.w);
	if (mode == 4) {
		// Pack for keeping: 8 bits a colour, 16 for the height (its last 4 are
		// dropped, so cakes save small). All zero where nothing was painted.
		vec4 c = clamp(imageLoad(out_color, px), 0.0, 1.0);
		vec4 s = imageLoad(out_surface, px);
		uint worked = uint(clamp(s.a, 0.0, 1.0) * 255.0 + 0.5);
		// The pictures hold half floats, which get coarser from 3 and from 6 mm
		// up, and graphics cards may cut them off instead of rounding. So higher
		// frosting is kept in steps wider than one half float: what is kept and
		// what is shown stay the same however often they are copied.
		float steps = s.r / HEIGHT_RANGE * 2047.0;
		float wide = abs(steps) > 1595.0 ? 4.0 : abs(steps) > 797.0 ? 2.0 : 1.0;
		steps = round(steps / wide) * wide;
		uint height = uint(clamp(steps + 2048.0, 2.0, 4094.0)) * 16u;
		height = (height ^ 0x8000u) & 0xffffu;
		uint shine = uint(clamp(s.g, 0.0, 1.0) * 255.0 + 0.5);
		packed_pixels.data[slot] = packUnorm4x8(c);
		packed_pixels.data[second + slot] = worked == 0u ? 0u : ((height >> 8u) | ((height & 0xffu) << 8u) | (shine << 16u) | (worked << 24u));
		return;
	}
	if (mode == 5) {
		uint s = packed_pixels.data[second + slot];
		uint height = (((s & 0xffu) << 8u) | ((s >> 8u) & 0xffu)) ^ 0x8000u;
		float h = (float(height / 16u) - 2048.0) / 2047.0 * HEIGHT_RANGE;
		imageStore(out_color, px, unpackUnorm4x8(packed_pixels.data[slot]));
		imageStore(out_surface, px, s == 0u ? vec4(0.0) : vec4(h, float((s >> 16u) & 0xffu) / 255.0, 0.0, float(s >> 24u) / 255.0));
		return;
	}

	vec3 p = surface_point(px, size, top);
	vec3 a = pc.a.xyz;
	vec3 b = pc.b.xyz;
	vec3 ab = b - a;
	float t = dot(ab, ab) > 1e-10 ? clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0) : 1.0;
	vec3 centre = mix(a, b, t);
	vec3 off = p - centre;
	float dist = length(off);
	float radius = pc.a.w;
	if (dist > radius * 1.9) {
		return;
	}
	vec3 dir = pc.dir.xyz;
	vec3 across_dir = normalize(cross(normal_at(snap(b)), dir));
	float along = mix(pc.dir.w, pc.b.w, t) + dot(off, dir);
	float across = dot(off, across_dir);
	float seed = pc.misc.y;

	if (mode == 1) {
		// Blending with a blade, the way frosting really does it. Every streak of
		// the blade grips differently: some carry their colour a long way, some
		// barely move, and some lay down what they took from a neighbour. Only a
		// little truly mixes in one pass; the rest is the work of going over it
		// again. The base pictures hold the cake as it was one step ago.
		float weight = 1.0 - smoothstep(0.74, 1.0, dist / radius);
		if (weight <= 0.0) {
			return;
		}
		weight *= smoothstep(0.0, radius * 0.9, pc.b.w);
		float gone = length(ab);
		float press = pc.misc.x;
		float broad = noise(vec3(across * 16.0, along * 0.9, seed));
		float fine = noise(vec3(across * 44.0, along * 1.5, seed + 7.0));
		float grip = smoothstep(0.36, 0.66, broad * 0.55 + fine * 0.45);
		// Some streaks hardly move at all, others carry their colour far.
		float carry = radius * mix(0.05, 3.4, grip) * mix(0.5, 1.2, press);
		vec4 c0, s0, c, s;
		sample_base(p, c0, s0);
		sample_base(p - ab, c, s);
		c0 = mix(c0, c, weight * exp(-gone / carry));
		// Here and there a streak picks up frosting from further along the blade
		// and lays it down here. That is what folds colours into each other,
		// while the edge between them stays where it is.
		float takes = smoothstep(0.5, 0.66, noise(vec3(across * 40.0, along * 1.4, seed + 31.0)) * 0.7 + noise(vec3(across * 95.0, along * 2.2, seed + 37.0)) * 0.3);
		float from = (noise(vec3(across * 19.0, along * 1.3, seed + 20.0)) - 0.5) * 2.0 * radius * mix(0.45, 0.95, press);
		sample_base(p + across_dir * from, c, s);
		c0 = mix(c0, c, takes * weight * (1.0 - exp(-gone / radius * mix(0.2, 0.75, press))));
		// What truly mixes: a little, between close neighbours.
		vec4 c1, c2;
		sample_base(p + across_dir * 0.011, c1, s);
		sample_base(p - across_dir * 0.011, c2, s);
		c0 = mix(c0, (c1 + c2) * 0.5, weight * min(gone / radius, 1.0) * mix(0.05, 0.2, press));
		imageStore(out_color, px, c0);

		// The blade planes the frosting level bit by bit, draws lines in it, and
		// leaves what it pushed aside as a thin bead along its edges.
		vec3 n = normal_at(p);
		vec3 v = normalize(cross(n, across_dir));
		float level = level_around(p, across_dir, v, radius * 0.5);
		float worked = 1.0 - exp(-gone / radius * mix(0.35, 1.1, press));
		float lines = (fine - 0.5) * 0.016 + (broad - 0.5) * 0.013 + (noise(vec3(across * 90.0, along * 2.2, seed + 12.0)) - 0.5) * 0.005;
		s0.r = mix(s0.r, level * 0.97 + lines, weight * worked);
		float side = abs(across) / radius;
		s0.r += bead(side - 0.86, 0.09) * worked * 0.016 * smoothstep(0.35, 0.75, noise(vec3(along * 5.0, sign(across) * 3.0, seed + 40.0))) * weight;
		s0.r = clamp(s0.r, -0.03, 0.074);
		s0.a = mix(s0.a, 1.0, weight * worked);
		imageStore(out_surface, px, s0);
		return;
	}

	vec4 mask = imageLoad(stroke_mask, px);
	vec4 base_c = top ? texelFetch(base_color_top, px, 0) : texelFetch(base_color_side, px, 0);
	vec4 base_s = top ? texelFetch(base_surface_top, px, 0) : texelFetch(base_surface_side, px, 0);

	if (mode == 0) {
		// Laying frosting on. The blade presses a thick bed of it flat, squeezes
		// some out along its sides, and leaves a bank where it stops or lifts.
		bool single = pc.extra.z > 0.5;
		float d;
		if (single) {
			// Pressed at the far end and drawn back: fat and round there, thin and
			// torn into streaks at the near end.
			float grown = mix(0.62, 1.0, pc.misc.x);
			float l = along / (radius * 1.5 * grown);
			float torn = noise(vec3(across / radius * 2.6, 1.0, seed)) * 0.65 + noise(vec3(across / radius * 7.0, 2.0, seed)) * 0.2;
			float back = l < 0.0 ? 1.0 + torn * smoothstep(0.1, 0.9, -l) * 0.42 : 1.0;
			float wide = radius * (0.94 + 0.1 * l) * grown;
			d = length(vec2(l * back, across / wide)) + max(dist - length(vec2(along, across)), 0.0) / radius;
			d += (noise(p * 6.0 + seed) - 0.5) * 0.2 + (noise(p * 21.0 + seed) - 0.5) * 0.08;
		} else {
			d = dist / (radius * 0.95);
			d += (noise(p * 5.0 + seed) - 0.5) * 0.17 + (noise(p * 19.0 + seed) - 0.5) * 0.09;
		}
		bool newer = d < 1.0 && along - mask.z > radius * 3.0;
		if (d < mask.x || newer) {
			mask = vec4(d, across, along, 1.0);
			imageStore(stroke_mask, px, mask);
		}
		d = mask.x;
		if (d >= 1.0) {
			return;
		}
		float side = abs(mask.y) / radius;
		float lines = drawn_lines(mask.y, mask.z, seed);
		// Round shoulders and steep sides, like something with a body.
		float shoulder = sqrt(clamp(1.0 - pow(clamp((d - 0.74) / 0.26, 0.0, 1.0), 2.0), 0.0, 1.0));
		float lumpy = noise(p * 8.0 + seed + 5.0);
		float bed, ridges, thin;
		if (single) {
			float l = mask.z / (radius * 1.5);
			float fat = smoothstep(-0.95, 0.6, l);
			thin = 1.0 - fat;
			// The blade's belly leaves the face a little hollow.
			bed = mix(0.2, 0.86, fat) - 0.1 * fat * (1.0 - smoothstep(0.0, 0.7, d));
			// More comes out on one side than on the other, never a neat rim.
			float lean = 0.5 + 0.5 * sin(seed * 7.7) * sign(mask.y) * smoothstep(0.0, 0.5, side);
			ridges = bead(d - 0.8, 0.24) * fat * (0.05 + 0.5 * lean * smoothstep(0.25, 0.8, lumpy));
			ridges += bead(d - 0.66, 0.5) * smoothstep(-0.1, 0.95, l) * (0.32 + 0.3 * lumpy);
		} else {
			thin = 0.0;
			bed = 0.5 + 0.24 * (noise(vec3(mask.y * 5.0, mask.z * 2.4, seed + 9.0)) - 0.5);
			float squeezed = noise(vec3(mask.z * 4.5, mask.y > 0.0 ? 2.0 : 7.0, seed + 15.0));
			ridges = bead(side - 0.8, 0.17) * (0.1 + 0.85 * smoothstep(0.25, 0.85, squeezed)) * (0.7 + 0.6 * lumpy);
			// The bank in front of the blade: it travels along and stays where
			// the stroke ends.
			vec3 ahead = p - b;
			float to_front = length(ahead) / (radius * 0.95);
			float front = dot(ahead, dir) / radius;
			ridges += bead(to_front - 0.8, 0.26) * smoothstep(0.1, 0.7, front) * (0.45 + 0.5 * lumpy);
		}
		float face = 1.0 - clamp(ridges * 1.6, 0.0, 0.75);
		float h = pc.extra.x * mix(0.45, 1.0, single ? pc.misc.x : 1.0) * (bed + ridges + lines * 0.2 * face) * shoulder;
		// Where it is thin, it tears open into streaks and shows what is below.
		float open = thin * smoothstep(0.7, 1.0, thin) * smoothstep(0.05, 0.6, -lines) * 0.8;
		float cover = (1.0 - smoothstep(0.95, 1.0, d)) * (1.0 - open);
		// Never one flat colour: folds of the bowl's lighter and deeper frosting,
		// and in the thin end a little of the colour underneath.
		vec3 tint = pc.color.rgb * (1.0 + 0.055 * lines + 0.04 * (lumpy - 0.5));
		vec4 paint = mix(vec4(clamp(tint, 0.0, 1.0), 1.0), base_c, thin * 0.4 * smoothstep(-0.2, 0.7, lines) * base_c.a);
		imageStore(out_color, px, mix(base_c, paint, cover));
		// On top of what is there; the blade presses the lower layer flatter.
		float under = max(base_s.r, 0.0) * 0.6;
		vec4 surface = vec4(min(under + max(h, 0.0), 0.078), pc.color.a, 0.0, 1.0);
		imageStore(out_surface, px, mix(base_s, surface, cover));
		return;
	}

	// Texture (2) and smoothing (3): the more of the comb has passed, the
	// more of its pattern shows. Colours stay as they are.
	float weight = 1.0 - smoothstep(0.7, 1.0, dist / radius);
	// A stiff comb lying on the top does not reach round the edge to the side.
	weight *= smoothstep(0.35, 0.75, dot(normal_at(p), normal_at(snap(centre))));
	bool newer = weight > 0.5 && along - mask.z > radius * 3.0;
	if (mask.x > 1.5) {
		mask = vec4(1.5, across, along, 0.0);
	}
	// The nearest stretch of the path decides which tooth passed here, so the
	// lines stay unbroken through bends.
	if (weight > 0.0 && (dist / radius < mask.x || newer)) {
		mask = vec4(dist / radius, across, along, max(weight, mask.w));
		imageStore(stroke_mask, px, mask);
	}
	float shown = mask.w;
	if (shown <= 0.0) {
		return;
	}
	float h = 0.0;
	if (mode == 2) {
		// Calm at the very edges, where the comb cannot reach.
		float room = top ? pc.tier.x - pc.tier.z * 0.6 - length(p.xz) : min(p.y, pc.tier.y - pc.tier.z * 0.6 - p.y);
		h = texture_height(p, mask, top) * smoothstep(-0.01, 0.07, room);
		// Crests are a little torn, as when the comb drags cold buttercream.
		h += (noise(p * vec3(13.0, 22.0, 13.0) + 3.0) - 0.5) * pc.extra.x * 0.09 * smoothstep(0.0, 0.5, h / pc.extra.x);
	} else {
		// The scraper leaves its own faint lines.
		h = (noise(vec3((top ? length(p.xz) : p.y) * 46.0, atan(p.z, p.x) * 1.5, seed)) - 0.5) * 0.0022;
	}
	// A thick layer stays a layer: the comb works its top, and the scraper
	// takes about half of it away each time.
	vec3 n = normal_at(p);
	h += max(level_around(p, across_dir, normalize(cross(n, across_dir)), 0.1), 0.0) * (mode == 2 ? 0.75 : 0.45);
	h = clamp(h, -0.05, 0.078);
	vec4 surface = vec4(h, base_s.g, 0.0, 1.0);
	imageStore(out_color, px, base_c);
	imageStore(out_surface, px, mix(base_s, surface, shown));
}
