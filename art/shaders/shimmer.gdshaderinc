// Shared by the tier frosting, piping and decoration shaders:
//  - the metallic finish (gold paint, pearl), stored per item as `shine`;
//  - edible glitter, brushed into each tier's shimmer mask.
//
// The mask is wrapped round the tier like a label: u goes round (the angle),
// v goes up the side (0 to 0.5) and then in across the top to the middle
// (0.5 to 1). Anything near the tier (coat, piping, decorations) looks up
// the dust at its own position, so one brush stroke dusts everything under
// it. The GDScript twin of `shimmer_uv` is ShimmerMask.uv_of.

#include "res://art/shaders/outline.gdshaderinc"

// World to cake frame (the turntable's spin undone), set once per frame.
global uniform mat4 cake_from_world;
// Premultiplied dust colour (linear rgb * amount) and amount.
uniform sampler2D shimmer_mask : filter_linear, repeat_enable;
// What the glitter is made of: share of chunky flakes, of stars, of rainbow.
uniform sampler2D shimmer_kinds : filter_linear, repeat_enable;
// x radius, y height, z height of the tier's bottom in the cake frame,
// w 1 when this tier has any dust at all.
uniform vec4 shimmer_tier = vec4(1.0, 1.0, 0.0, 0.0);

// Shiny things mirror the whole bright room at their very edges, even where
// the cake itself is in the way, which draws a pale outline round them. This
// is how much reflection to keep: all of it facing us, little at the edge.
float edge_calm(vec3 normal, vec3 view) {
	return mix(0.22, 1.0, smoothstep(0.05, 0.6, abs(dot(normal, view))));
}

// Position in the tier's own frame (origin at the middle of its bottom).
vec3 shimmer_local(vec3 world_position) {
	return (cake_from_world * vec4(world_position, 1.0)).xyz - vec3(0.0, shimmer_tier.z, 0.0);
}

vec2 shimmer_uv(vec3 p) {
	float r = round_radius(p.xz, shimmer_tier.x);
	float u = atan(p.z, p.x) / 6.2831853 + 0.5;
	float side_gap = shimmer_tier.x - r;
	float top_gap = shimmer_tier.y - p.y;
	float v;
	if (top_gap < side_gap) {
		v = 0.5 + 0.5 * clamp(side_gap / shimmer_tier.x, 0.0, 1.0);
	} else {
		v = 0.5 * clamp(p.y / shimmer_tier.y, 0.0, 1.0);
	}
	// Keep clear of the wrap between the very middle of the top and the bottom.
	return vec2(u, clamp(v, 0.004, 0.996));
}

vec4 shimmer_hash(vec3 p) {
	vec4 q = fract(vec4(p.xyzx) * vec4(0.1031, 0.1030, 0.0973, 0.1099));
	q += dot(q, q.wzxy + 33.33);
	return fract((q.xxyz + q.yzzw) * q.zywx);
}

// The metallic finish: 1 is gold leaf or silver paint, about 0.5 pearl.
void apply_finish(float shine, vec3 normal, vec3 view, inout vec3 albedo, inout float rough, inout float metal, inout float spec) {
	if (shine <= 0.004) {
		return;
	}
	float metal_amount = smoothstep(0.55, 0.95, shine);
	float pearl_amount = shine * (1.0 - metal_amount);
	metal = mix(metal, 1.0, metal_amount);
	rough = mix(rough, 0.26, max(metal_amount, pearl_amount * 0.7));
	spec = mix(spec, 0.75, shine);
	float f = pow(1.0 - clamp(dot(normal, view), 0.0, 1.0), 2.0);
	vec3 rainbow = 0.5 + 0.5 * cos(6.2832 * (f * 0.7 + vec3(0.0, 0.33, 0.67)));
	albedo = mix(albedo, albedo * 0.72 + rainbow * 0.32, f * pearl_amount);
}

// One layer of flakes on a grid of `cell` units. `q` runs along the surface in
// x and y and into it in z; `fill` is the share of cells with a flake. Gives
// how much of this pixel the flake covers; `h` and `k` are its own numbers.
float glitter_flake(vec3 q, float cell, float fill, float seed, float pixel, bool star, out vec4 h, out vec4 k) {
	// Each layer's grid is turned its own way, so no rows show.
	float way = 0.5 + seed * 0.37;
	vec2 g = mat2(vec2(cos(way), sin(way)), vec2(-sin(way), cos(way))) * q.xy / cell;
	vec2 id = floor(g);
	float layer = floor(q.z / max(cell, 0.03) + 0.5);
	h = shimmer_hash(vec3(id, layer * 7.0 + seed));
	k = vec4(0.0);
	if (h.x > fill) {
		return 0.0;
	}
	k = shimmer_hash(vec3(id.yx + 31.0, layer * 5.0 + seed + 11.0));
	vec2 d = g - id - 0.5 - (k.xy - 0.5) * (star ? 0.16 : 0.6);
	float turn = h.y * 6.2831853;
	d = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * d;
	float soft = clamp(pixel / cell, 0.02, 0.5) * 0.7;
	float away;
	if (star) {
		// Five points: the distance to the edge between a point and a notch.
		float a = abs(mod(atan(d.y, d.x) + 0.6283185, 1.2566371) - 0.6283185);
		vec2 p = length(d) * vec2(cos(a), sin(a));
		vec2 tip = vec2(0.42, 0.0);
		vec2 notch = 0.2 * vec2(0.809017, 0.5877853);
		vec2 edge = normalize(notch - tip);
		away = dot(p - tip, vec2(edge.y, -edge.x));
	} else {
		// A cut hexagon.
		vec2 b = abs(d);
		away = max(dot(b, vec2(0.8660254, 0.5)), b.y) - mix(0.17, 0.3, h.w);
	}
	return 1.0 - smoothstep(-soft, soft, away);
}

// Edible glitter at `local` (tier frame): flat, shiny flakes lying at all
// angles, each flashing in its own time as the cake turns, the camera moves
// or the light plays over it. Fine flakes grow with distance so that they
// are never smaller than a few pixels: glitter is seen from anywhere, and it
// never turns into noise. `sparkle` is the light the flashes give off.
void apply_shimmer(vec3 local, mat3 view_from_cake, inout vec3 albedo, inout float rough, inout float metal, inout float spec, inout vec3 normal, vec3 view, inout vec3 sparkle) {
	if (shimmer_tier.w < 0.5) {
		return;
	}
	vec2 where = shimmer_uv(local);
	vec4 dust = texture(shimmer_mask, where);
	float amount = dust.a;
	if (amount < 0.012) {
		return;
	}
	vec3 dust_color = dust.rgb / amount;
	vec3 kinds = texture(shimmer_kinds, where).rgb;
	// Lay the flakes flat on whatever is here. Round the side the first axis
	// is the way round the tier, so flakes are not cut by its curve.
	vec3 dx = dFdx(local);
	vec3 dy = dFdy(local);
	vec3 face = cross(dx, dy);
	float ring = round_radius(local.xz, shimmer_tier.x);
	vec2 outward = outline_outward(local.xz);
	vec3 round_way = vec3(-outward.y, 0.0, outward.x);
	vec3 out_way = vec3(outward.x, 0.0, outward.y);
	float side_gap = shimmer_tier.x - ring;
	float top_gap = shimmer_tier.y - local.y;
	bool on_top = top_gap < side_gap;
	vec3 q = on_top ? vec3(local.x, local.z, top_gap) : vec3(atan(local.z, local.x) * shimmer_tier.x, local.y, side_gap);
	if (outline_reach > 0.5 && !on_top) {
		// Measured along the edge, so flakes keep their shape.
		q.x = textureLod(outline_map, vec2(atan(local.z, local.x) / 6.2831853 + 0.5, 0.5), 0.0).b * shimmer_tier.x;
	}
	vec3 tilt = on_top ? abs(face.xzy) : abs(vec3(dot(face, round_way), face.y, dot(face, out_way)));
	if (tilt.x > tilt.y && tilt.x > tilt.z) {
		q = q.yzx;
	} else if (tilt.y > tilt.z) {
		q = q.xzy;
	}
	float pixel = max(length(dx), length(dy));
	vec3 toward = transpose(view_from_cake) * view;

	// A breath of the colour between the flakes.
	albedo = mix(albedo, dust_color, 0.14 * amount);
	float fine_share = clamp(1.0 - kinds.r - kinds.g, 0.0, 1.0);
	float level = max(log2(pixel * 3.4 / 0.0095), 0.0);
	float step_up = fract(level);
	float cell = 0.0095 * exp2(floor(level));
	for (int i = 0; i < 6; i++) {
		float fill;
		float size;
		float light;
		bool star = false;
		if (i < 3) {
			// Fine glitter, one size melting into the next with distance.
			if (fine_share < 0.03) {
				continue;
			}
			fill = fine_share * pow(amount, 1.25) * (i == 0 ? 0.62 * (1.0 - step_up) : (i == 1 ? 0.62 * step_up : 0.45));
			size = i == 0 ? cell : cell * 2.0;
			light = 1.9;
		} else if (i < 5) {
			fill = kinds.r * pow(amount, 1.2) * (i == 3 ? 0.5 : 0.4);
			size = max(i == 3 ? 0.03 : 0.024, pixel * 4.0);
			light = 2.6;
		} else {
			fill = kinds.g * pow(amount, 1.2) * 0.62;
			size = max(0.062, pixel * 7.0);
			light = 1.7;
			star = true;
		}
		if (fill < 0.004) {
			continue;
		}
		vec4 h;
		vec4 k;
		float cover = glitter_flake(q + float(i) * 0.137, size, fill, float(i) * 13.0, pixel, star, h, k);
		if (cover < 0.01) {
			continue;
		}
		vec3 mirror = normalize(k.xyz * 2.0 - 1.0);
		vec3 rainbow = 0.55 + 0.45 * cos(6.2831853 * (h.w + dot(toward, mirror) * 0.5 + vec3(0.0, 0.33, 0.67)));
		vec3 flake = mix(dust_color, rainbow * rainbow, kinds.b * 0.85) * mix(0.5, 1.15, h.z);
		float flash = sin(dot(toward, mirror) * 34.0 + h.w * 6.2831853 + TIME * mix(0.7, 2.2, k.w));
		flash = smoothstep(0.8, 1.0, flash);
		albedo = mix(albedo, flake, cover);
		metal = mix(metal, 0.72, cover);
		rough = mix(rough, 0.24, cover);
		spec = mix(spec, 0.7, cover);
		normal = normalize(normal + view_from_cake * mirror * 0.45 * cover);
		sparkle = mix(sparkle, mix(vec3(1.0, 0.98, 0.94), flake / max(max(flake.r, max(flake.g, flake.b)), 0.05), 0.45) * flash * light, cover);
	}
}
