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

layout(push_constant, std430) uniform Params {
	vec4 a;      // where the knife came from; w brush radius
	vec4 b;      // where it is now; w length of the stroke so far
	vec4 dir;    // the way it moves; w stroke length at a
	vec4 color;  // sRGB; a shine
	vec4 tier;   // radius, height, edge radius, part (0 side, 1 top)
	vec4 misc;   // strength, seed, mode, spacing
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

// The nearest point of the tier's surface.
vec3 snap(vec3 p) {
	float R = pc.tier.x, H = pc.tier.y, e = pc.tier.z;
	float r = length(p.xz);
	vec2 d = r > 1e-5 ? p.xz / r : vec2(1.0, 0.0);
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
	return vec3(d.x * s.x, max(s.y, 0.0), d.y * s.x);
}

vec3 normal_at(vec3 p) {
	float R = pc.tier.x, H = pc.tier.y, e = pc.tier.z;
	float r = length(p.xz);
	vec2 d = r > 1e-5 ? p.xz / r : vec2(1.0, 0.0);
	vec2 n = max(vec2(r - (R - e), p.y - (H - e)), vec2(0.0));
	n = dot(n, n) > 1e-10 ? normalize(n) : vec2(0.0, 1.0);
	return vec3(d.x * n.x, n.y, d.y * n.x);
}

// The point of the cake a pixel covers.
vec3 surface_point(ivec2 px, ivec2 size, bool top) {
	float R = pc.tier.x, H = pc.tier.y, e = pc.tier.z;
	vec2 uv = (vec2(px) + 0.5) / vec2(size);
	if (top) {
		vec2 xz = (uv * 2.0 - 1.0) * R;
		float r = length(xz);
		if (r > R) {
			xz *= R / r;
			r = R;
		}
		float over = max(r - (R - e), 0.0);
		return vec3(xz.x, H - e + sqrt(max(e * e - over * over, 0.0)), xz.y);
	}
	float angle = (uv.x - 0.5) * TAU;
	float y = uv.y * H;
	float over = max(y - (H - e), 0.0);
	float r = R - e + sqrt(max(e * e - over * over, 0.0));
	return vec3(cos(angle) * r, y, sin(angle) * r);
}

bool on_top(vec3 p) {
	return p.y - (pc.tier.y - pc.tier.z) > length(p.xz) - (pc.tier.x - pc.tier.z);
}

void sample_base(vec3 where, out vec4 color, out vec4 surface) {
	vec3 p = snap(where);
	if (on_top(p)) {
		vec2 uv = p.xz / pc.tier.x * 0.5 + 0.5;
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
	float r = length(p.xz);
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
	h += (noise(vec3((top ? r : p.y) * 70.0, angle * 3.0, 4.0)) - 0.5) * 0.07;
	return h * lively * pc.extra.x;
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
		uint height = uint(clamp(round(s.r / HEIGHT_RANGE * 2047.0) + 2048.0, 1.0, 4095.0)) * 16u;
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
		// Blend: the knife drags what is under it along, and rubs neighbours
		// together. The base pictures hold the cake as it was a moment ago.
		float weight = 1.0 - smoothstep(0.45, 1.0, dist / radius);
		if (weight <= 0.0) {
			return;
		}
		vec4 c0, s0, c, s;
		sample_base(p, c0, s0);
		sample_base(p - ab, c, s);
		float drag = weight * mix(0.35, 0.97, pc.misc.x);
		c0 = mix(c0, c, drag);
		s0 = mix(s0, s, drag * 0.8);
		vec4 sum_c = vec4(0.0), sum_s = vec4(0.0);
		vec3 n = normal_at(p);
		vec3 u = normalize(cross(n, abs(n.y) < 0.9 ? vec3(0, 1, 0) : vec3(1, 0, 0)));
		vec3 v = cross(n, u);
		for (int i = 0; i < 12; i++) {
			float angle = float(i) * 2.399963;
			float reach = radius * 0.42 * sqrt((float(i) + 0.5) / 12.0);
			sample_base(p + (u * cos(angle) + v * sin(angle)) * reach, c, s);
			sum_c += c;
			sum_s += s;
		}
		float rub = weight * (1.0 - exp(-length(ab) / radius * mix(0.6, 5.0, pc.misc.x)));
		vec4 color = mix(c0, sum_c / 12.0, rub);
		vec4 surface = mix(s0, sum_s / 12.0, rub);
		// It comes out nearly flat, with faint lines from the blade.
		float streak = noise(vec3(across * 42.0, along * 0.7, seed)) - 0.5;
		surface.r = mix(surface.r, streak * 0.0035, rub * 0.55);
		surface.a = mix(surface.a, 1.0, rub * 0.7);
		imageStore(out_color, px, color);
		imageStore(out_surface, px, surface);
		return;
	}

	vec4 mask = imageLoad(stroke_mask, px);
	vec4 base_c = top ? texelFetch(base_color_top, px, 0) : texelFetch(base_color_side, px, 0);
	vec4 base_s = top ? texelFetch(base_surface_top, px, 0) : texelFetch(base_surface_side, px, 0);

	if (mode == 0) {
		// A dab: flat in the middle, with a soft lip pushed up all round.
		float d;
		if (pc.extra.z > 0.5) {
			// One press of a rounded blade: an oval, fuller toward its far end.
			float lengthwise = along / (radius * 1.5);
			float wide = radius * (0.86 + 0.2 * lengthwise);
			d = length(vec2(lengthwise, across / wide)) + max(dist - length(vec2(along, across)), 0.0) / radius;
		} else {
			float full = 0.74 + 0.26 * smoothstep(0.0, radius * 1.6, mix(pc.dir.w, pc.b.w, t));
			d = dist / (radius * full);
		}
		d += (noise(p * 9.0 + seed) - 0.5) * 0.17 + (noise(p * 27.0 + seed) - 0.5) * 0.06;
		bool newer = d < 1.0 && along - mask.z > radius * 3.0;
		if (d < mask.x || newer) {
			mask = vec4(d, across, along, 1.0);
			imageStore(stroke_mask, px, mask);
		}
		d = mask.x;
		if (d >= 1.0) {
			return;
		}
		float cover = 1.0 - smoothstep(0.93, 1.0, d);
		float lip = exp(-pow((d - 0.83) / 0.095, 2.0));
		float lines = (noise(vec3(mask.y * 24.0, mask.z * 1.1, seed)) - 0.5) * 0.5 + (noise(vec3(mask.y * 64.0, mask.z * 1.6, seed + 3.0)) - 0.5) * 0.24;
		float h = pc.extra.x * (0.5 + 0.62 * lip * (0.75 + 0.5 * noise(p * 7.0 + seed + 5.0)) + lines * (1.0 - 0.6 * lip)) * (1.0 - smoothstep(0.86, 1.0, d));
		// Here and there the colour underneath is dragged into it.
		float through = smoothstep(0.66, 0.9, noise(vec3(mask.y * 19.0, mask.z * 1.3, seed + 11.0))) * 0.22 * (1.0 - lip);
		vec4 paint = mix(vec4(pc.color.rgb, 1.0), base_c, through);
		imageStore(out_color, px, mix(base_c, paint, cover));
		vec4 surface = vec4(base_s.r * 0.3 + h, pc.color.a, 0.0, 1.0);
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
	}
	vec4 surface = vec4(h, base_s.g, 0.0, 1.0);
	imageStore(out_color, px, base_c);
	imageStore(out_surface, px, mix(base_s, surface, shown));
}
