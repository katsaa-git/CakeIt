shader_type spatial;
// The frosted surface of a cake tier.
//  - Coated: hand-smoothed buttercream. Long drags and soft ridges left by the
//    scraper run round the sides, the palette knife leaves a slow spiral on
//    top. `smoothness` fades the marks (a few tiny ones always stay).
//  - Naked (semi-naked cake): sponge and filling layers show through a thin,
//    scraped coat on the sides; the top stays frosted.
//  - A new coat spreads from the top centre down the sides (`sweep` 0 -> 1),
//    pushing a little ridge of frosting ahead of it.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://art/shaders/shimmer.gdshaderinc"
#include "res://art/shaders/frosting.gdshaderinc"

// Plain picked colours (sRGB, made linear below; see TierView._plain).
uniform vec3 coat_color = vec3(1.0, 0.96, 0.89);
uniform vec3 prev_color = vec3(1.0, 0.96, 0.89);
uniform float coated : hint_range(0.0, 1.0) = 1.0;
uniform float prev_coated : hint_range(0.0, 1.0) = 1.0;
uniform float smoothness : hint_range(0.0, 1.0) = 0.45;
uniform float prev_smoothness : hint_range(0.0, 1.0) = 0.45;
uniform float sweep : hint_range(0.0, 1.0) = 1.0;
// Metallic finish of the new and the previous coat (0 plain, 1 metallic).
uniform float coat_shine : hint_range(0.0, 1.0) = 0.0;
uniform float prev_shine : hint_range(0.0, 1.0) = 0.0;
// Which coat (see CoatStyle): 0 buttercream, 1 fondant, 2 mirror glaze,
// 3 velvet, 4 marble, 5 ombre.
uniform int coat_look = 0;
uniform int prev_look = 0;
uniform float tier_radius = 1.4;
uniform float tier_height = 1.1;
uniform float highlight : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sponge_color = vec3(0.93, 0.77, 0.53);
uniform vec3 filling_color = vec3(0.99, 0.94, 0.85);
uniform float layers = 3.0;
uniform float seed = 0.0;
uniform sampler3D noise3d : repeat_enable, filter_linear_mipmap;

// What the spatula did (see PaintCanvas): colour and surface, side and top.
// paint_shown: on the coat that is there (x) and on the one spreading (y).
uniform vec2 paint_shown = vec2(0.0);
uniform sampler2D paint_color_side : hint_default_transparent, filter_linear_mipmap, repeat_enable;
uniform sampler2D paint_color_top : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform sampler2D paint_surface_side : hint_default_transparent, filter_linear_mipmap, repeat_enable;
uniform sampler2D paint_surface_top : hint_default_transparent, filter_linear_mipmap, repeat_disable;

// The dense mesh: vertices say where on the profile they are (FineTierMesh).
uniform bool fine_mesh = false;
uniform float tier_edge = 0.085;
// What stands close by and keeps light off: the tier on top (radius, height;
// 0 = none) and how far the surface below reaches (the plate or a wider tier).
uniform vec2 above = vec2(0.0);
uniform float ground_radius = 2.0;
// The outline of the tier on top (see outline.gdshaderinc).
uniform sampler2D above_map : filter_linear, repeat_enable, hint_default_white;
uniform bool above_shaped = false;

varying vec3 obj_pos;
varying vec3 obj_nrm;

vec3 srgb_to_linear(vec3 c) {
	// Clamp first: with MSAA, colours can be extrapolated slightly below zero at
	// triangle edges, and pow() of a negative number is NaN (black specks).
	c = clamp(c, vec3(0.0), vec3(1.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

float n3(vec3 p) {
	return texture(noise3d, p).r;
}

// How far the frosting stands out at p.
float paint_height(vec3 p) {
	float r = round_radius(p.xz, tier_radius);
	float to_top = smoothstep(-0.012, 0.012, (p.y - tier_height + tier_edge) - (r - tier_radius + tier_edge));
	float side = 0.0;
	float top = 0.0;
	if (to_top < 1.0) {
		vec2 uv = vec2(atan(p.z, p.x) / 6.2831853 + 0.5, clamp(p.y / tier_height, 0.004, 0.996));
		side = textureLod(paint_surface_side, uv, 1.3).r;
	}
	if (to_top > 0.0) {
		top = textureLod(paint_surface_top, p.xz / (2.0 * top_extent(tier_radius)) + 0.5, 2.3).r;
	}
	return mix(side, top, to_top);
}

void place_fine(inout vec3 position, inout vec3 normal) {
	float angle = (position.x - 0.5) * 6.2831853;
	float along = position.y;
	const float FOOT = 0.03;
	vec2 at;
	vec2 out_way;
	if (along < 1.0) {
		float a = (along - 1.0) * 1.5707963;
		out_way = vec2(cos(a), sin(a));
		at = vec2(tier_radius - FOOT, FOOT) + out_way * FOOT;
	} else if (along < 2.0) {
		out_way = vec2(1.0, 0.0);
		at = vec2(tier_radius, mix(FOOT, tier_height - tier_edge, along - 1.0));
	} else if (along < 3.0) {
		float a = (along - 2.0) * 1.5707963;
		out_way = vec2(cos(a), sin(a));
		at = vec2(tier_radius - tier_edge, tier_height - tier_edge) + out_way * tier_edge;
	} else {
		out_way = vec2(0.0, 1.0);
		at = vec2((tier_radius - tier_edge) * (4.0 - along), tier_height);
	}
	vec3 outward = vec3(cos(angle), 0.0, sin(angle));
	float real = at.x;
	vec3 ray = outward;
	if (outline_reach > 0.5) {
		real = real_radius(outline_at(outward.xz), at.x, tier_radius);
		outward.xz = outline_outward(ray.xz);
	}
	position = ray * real + vec3(0.0, at.y, 0.0);
	normal = outward * out_way.x + vec3(0.0, out_way.y, 0.0);
}

// 0 at the top centre, about 0.35 at the top edge, 1 at the bottom of the side.
float spread_coord(vec3 p, float top_w) {
	float r = round_radius(p.xz, tier_radius);
	float top = r / tier_radius * 0.35;
	float side = 0.35 + clamp((tier_height - p.y) / tier_height, 0.0, 1.0) * 0.65;
	return mix(side, top, top_w);
}

void vertex() {
	if (fine_mesh) {
		place_fine(VERTEX, NORMAL);
	}
	obj_pos = VERTEX;
	obj_nrm = NORMAL;
	if (fine_mesh) {
		float is_new = 1.0 - smoothstep(-0.03, 0.03, spread_coord(VERTEX, smoothstep(0.35, 0.85, NORMAL.y)) - sweep * 1.12 + 0.04);
		VERTEX += NORMAL * paint_height(VERTEX) * mix(paint_shown.x, paint_shown.y, is_new);
	}
}

// Slope of smoothstep(0, 1, t), scaled to peak at a quarter.
float side_bump(float t) {
	t = clamp(t, 0.0, 1.0);
	return t * (1.0 - t);
}

// The scraper's drag marks on the side: xyz slope, w height (game units).
vec4 side_marks(vec3 p, float pixel) {
	vec3 s = vec3(seed * 31.0);
	// Broad, slow waves where the hand pressed more or less.
	const vec3 F1 = vec3(0.9, 5.0, 0.9);
	vec4 a = frost_noise(p * F1 + s);
	// Soft creases: the edge of one pass of the scraper over the last.
	const vec3 F2 = vec3(0.55, 6.5, 0.55);
	vec4 b = frost_noise(p * F2 + s + 17.0);
	float crease = 1.0 - smoothstep(0.0, 0.2, abs(b.x));
	float side = smoothstep(0.0, 0.2, abs(b.x));
	float crease_slope = -6.0 * side_bump(abs(b.x) / 0.2) / 0.2 * sign(b.x);
	// Fine drag lines.
	const vec3 F3 = vec3(1.7, 34.0, 1.7);
	vec4 c = frost_noise(p * F3 + s + 41.0) * frost_visible(34.0, pixel);
	const float A1 = 0.0125;
	const float A2 = 0.0065;
	const float A3 = 0.0017;
	float patchy = 0.5 + 0.5 * a.x;
	vec3 slope = a.yzw * F1 * A1 + b.yzw * F2 * crease_slope * A2 * patchy + c.yzw * F3 * A3;
	return vec4(slope, a.x * A1 + crease * A2 * patchy + c.x * A3);
}

// The palette knife's spiral on top, winding out from the middle.
vec4 top_marks(vec3 p, float r, float pixel) {
	vec3 s = vec3(seed * 31.0);
	float safe_r = max(r, 0.02);
	vec3 out_dir = vec3(p.x, 0.0, p.z) / max(length(p.xz), 0.02);
	if (outline_reach > 0.5) {
		out_dir.xz = normalize(mix(out_dir.xz, outline_outward(p.xz), smoothstep(0.2, 0.9, r / tier_radius)));
	}
	vec3 round_dir = vec3(-out_dir.z, 0.0, out_dir.x);
	const vec3 FW = vec3(1.15, 1.0, 1.15);
	vec4 warp = frost_noise(p * FW + s + 5.0);
	float turns = r * 3.1 - atan(p.z, p.x) / 6.2831853 + warp.x * 0.62;
	float phase = turns * 6.2831853;
	// One edge of each groove is steeper, as the knife leaves it.
	float wave = sin(phase + 0.55 * sin(phase));
	float wave_slope = cos(phase + 0.55 * sin(phase)) * (1.0 + 0.55 * cos(phase)) * 6.2831853;
	float middle = smoothstep(0.02, 0.3, r) * (1.0 - smoothstep(tier_radius - 0.32, tier_radius - 0.1, r));
	float lively = 0.12 + 0.88 * smoothstep(-0.45, 0.55, frost_noise(p * vec3(1.7, 1.0, 1.7) + s + 63.0).x);
	const float A1 = 0.0085;
	float amount = A1 * middle * lively;
	vec3 slope = (out_dir * 3.1 - round_dir / (6.2831853 * max(r, 0.06)) + warp.yzw * FW * 0.62) * wave_slope * amount;
	// Fine drag lines following the knife round.
	const float F3 = 30.0;
	vec4 c = frost_noise(vec3(r * F3, p.x * 1.4, p.z * 1.4) + s + 29.0) * frost_visible(F3, pixel);
	const float A3 = 0.0016;
	slope += (out_dir * c.y * F3 + vec3(c.z, 0.0, c.w) * 1.4) * A3;
	return vec4(slope, wave * amount + c.x * A3);
}

vec3 linear_to_srgb(vec3 c) {
	c = clamp(c, vec3(0.0), vec3(1.0));
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, vec3(lessThan(c, vec3(0.0031308))));
}

// The spatula's work at p: colour, surface (height, shine, -, worked), the
// height's slope in the tier's space, and how deep a hollow this is.
void read_side(vec3 p, float pixel, out vec4 color, out vec4 surface, out vec3 slope, out float hollow) {
	vec2 size = vec2(textureSize(paint_surface_side, 0));
	float round_length = 6.2831853 * tier_radius * (outline_reach > 0.5 ? length(outline_at(p.xz)) : 1.0);
	float texel = round_length / size.x;
	float level = clamp(log2(max(pixel * 0.7 / texel, 1.0)), 0.0, 3.0);
	float stretch = exp2(level);
	vec2 uv = vec2(atan(p.z, p.x) / 6.2831853 + 0.5, clamp(p.y / tier_height, stretch / size.y, 1.0 - stretch / size.y));
	vec2 d = stretch / size;
	color = textureLod(paint_color_side, uv, level);
	surface = textureLod(paint_surface_side, uv, level);
	float round_slope = (textureLod(paint_surface_side, uv + vec2(d.x, 0.0), level).r - textureLod(paint_surface_side, uv - vec2(d.x, 0.0), level).r) / (2.0 * d.x * round_length);
	float up_slope = (textureLod(paint_surface_side, uv + vec2(0.0, d.y), level).r - textureLod(paint_surface_side, uv - vec2(0.0, d.y), level).r) / (2.0 * d.y * tier_height);
	vec2 outward = outline_outward(p.xz);
	slope = vec3(-outward.y, 0.0, outward.x) * round_slope + vec3(0.0, up_slope, 0.0);
	hollow = (textureLod(paint_surface_side, uv, 3.0).r - surface.r) * 0.55 + (textureLod(paint_surface_side, uv, 4.6).r - surface.r) * 0.45;
}

void read_top(vec3 p, float pixel, out vec4 color, out vec4 surface, out vec3 slope, out float hollow) {
	vec2 size = vec2(textureSize(paint_surface_top, 0));
	float across = 2.0 * top_extent(tier_radius);
	float level = clamp(log2(max(pixel * 0.7 / (across / size.x), 1.0)), 0.0, 3.0);
	vec2 uv = p.xz / across + 0.5;
	vec2 d = exp2(level) / size;
	color = textureLod(paint_color_top, uv, level);
	surface = textureLod(paint_surface_top, uv, level);
	float x_slope = textureLod(paint_surface_top, uv + vec2(d.x, 0.0), level).r - textureLod(paint_surface_top, uv - vec2(d.x, 0.0), level).r;
	float z_slope = textureLod(paint_surface_top, uv + vec2(0.0, d.y), level).r - textureLod(paint_surface_top, uv - vec2(0.0, d.y), level).r;
	slope = vec3(x_slope, 0.0, z_slope) / (2.0 * d.x * across);
	hollow = (textureLod(paint_surface_top, uv, 3.0).r - surface.r) * 0.55 + (textureLod(paint_surface_top, uv, 4.6).r - surface.r) * 0.45;
}

void read_paint(vec3 p, float r, float pixel, out vec4 color, out vec4 surface, out vec3 slope, out float hollow) {
	// Side and top pictures meet halfway round the soft edge.
	float edge = tier_edge;
	float to_top = smoothstep(-0.012, 0.012, (p.y - tier_height + edge) - (r - tier_radius + edge));
	if (to_top <= 0.0) {
		read_side(p, pixel, color, surface, slope, hollow);
	} else if (to_top >= 1.0) {
		read_top(p, pixel, color, surface, slope, hollow);
	} else {
		vec4 c2, s2;
		vec3 g2;
		float h2;
		read_side(p, pixel, color, surface, slope, hollow);
		read_top(p, pixel, c2, s2, g2, h2);
		color = mix(color, c2, to_top);
		surface = mix(surface, s2, to_top);
		slope = mix(slope, g2, to_top);
		hollow = mix(hollow, h2, to_top);
	}
}

// How much of the open sky the neighbours hide from p, worked out exactly
// (screen effects are too short-sighted for this): 0 open, 1 closed.
float closed_in(vec3 p, float r, float top_w) {
	float reach = max(ground_radius - tier_radius, 0.0);
	float side = reach > 0.001 ? 0.5 * (1.0 - p.y / sqrt(p.y * p.y + reach * reach * 0.6)) : 0.0;
	float top = 0.0;
	if (above.x > 0.0) {
		float from_middle = length(p.xz);
		if (above_shaped && from_middle > 0.001) {
			vec2 e = textureLod(above_map, vec2(atan(p.z, p.x) / 6.2831853 + 0.5, 0.5), 0.0).rg;
			from_middle = round_radius_of(e, from_middle, above.x);
		}
		float away = max(from_middle - above.x, 0.0);
		top = 0.5 * (1.0 - away / sqrt(away * away + above.y * above.y * 0.45));
	}
	return mix(side, top, top_w);
}

// Colour of a coat at p that is more than one plain colour. `gold` is how
// much of a gold thread runs here.
vec3 coat_pattern(int look, vec3 color, vec3 p, out float gold) {
	gold = 0.0;
	vec3 s = vec3(seed * 17.0);
	if (look == 2) {
		// Poured glaze: ribbons of paler and deeper shades folded into each
		// other, running round on top and down the sides.
		vec3 q = p * vec3(0.85, 0.34, 0.85) + s;
		vec4 w = frost_noise(q);
		q += w.yzw * 0.16 + w.x * vec3(0.35, 0.1, -0.3);
		w = frost_noise(q * 1.9 + 7.0);
		q += w.yzw * 0.07 + w.x * vec3(-0.12, 0.05, 0.16);
		float fold = frost_noise(q * 1.25 + 19.0).x;
		float ribbon = 0.5 + 0.5 * sin(fold * 10.0 + w.x * 1.6);
		float where_pale = smoothstep(-0.25, 0.45, frost_noise(q * 0.9 + 31.0).x);
		vec3 pale = mix(color, vec3(0.8, 0.78, 0.75), 0.8);
		vec3 deep = color * mix(vec3(0.62), color, 0.35);
		vec3 out_color = mix(color, deep, (1.0 - ribbon) * (1.0 - where_pale) * 0.8);
		return mix(out_color, pale, smoothstep(0.1, 1.0, ribbon) * (0.12 + 0.68 * where_pale));
	}
	if (look == 4) {
		// Kneaded fondant: soft clouds, and veins that thin out and come back.
		vec4 w = frost_noise(p * 0.8 + s);
		vec3 q = p * vec3(1.0, 0.8, 1.0) + w.yzw * 0.16 + p.yzx * vec3(0.5, 0.0, 0.3);
		float a = frost_noise(q * 0.95 + s + 3.0).x;
		float b = frost_noise(q * 2.1 + s + 13.0).x;
		float come = smoothstep(-0.5, 0.4, frost_noise(p * 1.3 + s + 21.0).x);
		float vein = exp(-abs(a) * 20.0) * (0.45 + 0.55 * come);
		float halo = exp(-abs(a) * 5.5) * come;
		float thin = exp(-abs(b) * 30.0) * smoothstep(0.0, 0.5, frost_noise(p * 0.9 + s + 33.0).x);
		vec3 white = vec3(0.84, 0.795, 0.735);
		vec3 out_color = mix(white, mix(white, color, 0.8), clamp(halo * 0.55, 0.0, 1.0));
		out_color = mix(out_color, color * mix(vec3(0.6), color, 0.4), clamp(vein * 0.85 + thin * 0.55, 0.0, 1.0));
		float g = frost_noise(q * 0.95 + s + 3.0 + vec3(0.06, 0.03, 0.0)).x;
		gold = smoothstep(0.045, 0.02, abs(g - 0.09)) * smoothstep(0.0, 0.25, frost_noise(p * 1.1 + s + 47.0).x);
		return out_color;
	}
	if (look == 5) {
		float up = clamp(p.y / tier_height + 0.05 * frost_noise(p * vec3(1.4, 2.2, 1.4) + s).x, 0.0, 1.0);
		vec3 cream = vec3(0.985, 0.935, 0.86);
		// Mixed the way colours look, so the middle stays clean.
		return srgb_to_linear(mix(linear_to_srgb(color * mix(vec3(0.82), color, 0.25)), linear_to_srgb(cream), smoothstep(0.06, 0.9, up)));
	}
	return color;
}

void fragment() {
	// With MSAA a pixel can be shaded just outside a thin triangle, where the
	// blended normal can collapse to zero (NaN, black specks). Fall back to
	// the true face direction there.
	if (!(dot(NORMAL, NORMAL) > 0.25)) {
		NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	}
	vec3 p = obj_pos;
	float r = round_radius(p.xz, tier_radius);
	float top_w = smoothstep(0.35, 0.85, obj_nrm.y);

	// Which coat is showing here, and the ridge at the spreading front.
	float coord = spread_coord(p, top_w);
	float wobble = (n3(vec3(p.x * 0.2, p.y * 0.4, p.z * 0.2) + vec3(seed + 0.17)) - 0.5) * 0.06;
	float front = sweep * 1.12 - 0.04;
	float is_new = 1.0 - smoothstep(front - 0.015, front + 0.015, coord + wobble);
	float ridge = exp(-((coord + wobble - front) / 0.025) * ((coord + wobble - front) / 0.025)) * step(0.001, sweep) * (1.0 - step(0.999, sweep));

	vec3 color_now = mix(srgb_to_linear(prev_color), srgb_to_linear(coat_color), is_new);
	// Even the whitest frosting swallows some light; without this a sunny patch
	// on a pale cake would bleach to nothing.
	// The light it keeps is warm: butter, never plaster.
	color_now *= mix(vec3(1.0), vec3(0.95, 0.895, 0.84), smoothstep(0.62, 0.96, dot(color_now, vec3(0.3, 0.5, 0.2))));
	float coated_now = mix(prev_coated, coated, is_new);
	int look = is_new > 0.5 ? coat_look : prev_look;
	float gold = 0.0;
	if (look == 2 || look >= 4) {
		color_now = coat_pattern(look, color_now, p, gold);
	}
	// Rolled, poured or sprayed: no spatula ever touched it.
	bool untouched = look >= 1 && look <= 4;
	float smooth_now = mix(prev_smoothness, smoothness, is_new);

	// Surface detail as a height and its slope in the tier's own space.
	float pixel = length(fwidth(p));
	vec4 marks = mix(side_marks(p, pixel), top_marks(p, r, pixel), top_w);
	float hand = untouched ? (look == 2 ? 0.0 : 0.1) : mix(mix(3.6, 2.0, top_w), 0.16, smooth_now);
	vec4 paint_color = vec4(0.0);
	vec4 paint_surface = vec4(0.0);
	vec3 paint_slope = vec3(0.0);
	float paint_hollow = 0.0;
	float paint_seen = mix(paint_shown.x, paint_shown.y, is_new);
	if (paint_seen > 0.001) {
		read_paint(p, r, pixel, paint_color, paint_surface, paint_slope, paint_hollow);
		paint_color *= paint_seen;
		paint_surface *= paint_seen;
		paint_slope *= paint_seen;
		paint_hollow *= paint_seen;
		// Where the spatula worked, the coat's own marks are gone.
		hand *= 1.0 - paint_surface.a * 0.92;
	}
	vec3 slope = marks.xyz * hand;
	float height = marks.w * hand;
	// Whipped texture and the odd air bubble, on any coat.
	const float FINE = 62.0;
	vec4 fine = frost_noise(p * FINE + seed) * frost_visible(FINE, pixel);
	slope += fine.yzw * FINE * (look == 3 ? 0.0022 : (look == 2 ? 0.0 : (untouched ? 0.00007 : 0.00016)));
	vec4 bubble = frost_bubbles(p + seed, 13.0, 0.3, 0.0075) * frost_visible(60.0, pixel) * (1.0 - 0.6 * smooth_now);
	if (untouched) {
		bubble = vec4(0.0);
	}
	slope += bubble.xyz * 0.55;

	// Semi-naked sides: baked sponge layers with creamy filling between them,
	// seen through a thin scraped veil of frosting. The scraper presses it into
	// the seams and edges and wipes it nearly off the middle of each layer.
	float y01 = clamp(p.y / tier_height, 0.0, 1.0);
	vec3 sponge = srgb_to_linear(sponge_color);
	float frost_mask = 1.0;
	vec3 inside = color_now;
	vec3 pores = vec3(0.0);
	if (coated_now < 0.999) {
		vec4 wander = frost_noise(p * vec3(2.2, 0.6, 2.2) + seed * 3.0);
		float at_layer = y01 * layers + wander.x * 0.05;
		float band = fract(at_layer);
		float to_seam = min(band, 1.0 - band) * tier_height / layers;
		float inner = step(0.35, at_layer) * step(at_layer, layers - 0.35);
		float filling = (1.0 - smoothstep(0.016, 0.03, to_seam)) * inner;
		// Open crumb: small holes and golden mottling, browner at the crust.
		vec4 crumb = frost_noise(p * 34.0 + seed) * frost_visible(34.0, pixel);
		vec4 hole = frost_noise(p * 70.0 + seed + 5.0) * frost_visible(70.0, pixel);
		float pit = smoothstep(0.25, 0.75, hole.x) + 0.6 * smoothstep(0.35, 0.8, crumb.x);
		float crust = smoothstep(0.1, 0.03, to_seam);
		sponge *= 1.0 + 0.08 * frost_noise(p * 6.0 + seed).x + 0.07 * crumb.x;
		sponge = mix(sponge, sponge * vec3(0.84, 0.68, 0.5), crust * 0.6);
		sponge = mix(sponge, sponge * vec3(0.74, 0.62, 0.5), clamp(pit, 0.0, 1.0) * 0.6);
		inside = mix(sponge, srgb_to_linear(filling_color), filling);
		float swipe = frost_noise(p * vec3(1.3, 3.6, 1.3) + seed * 7.0).x + 0.45 * frost_noise(p * vec3(3.4, 13.0, 3.4) + seed * 5.0).x;
		float veil = mix(0.16, 0.8, smoothstep(-0.55, 0.85, swipe));
		// Through a scrape as thick as on pale sponge, a dark cake would look grey.
		veil *= mix(0.5, 1.0, smoothstep(0.08, 0.32, dot(srgb_to_linear(sponge_color), vec3(0.3333))));
		// Holes stay open under a thin scrape.
		veil *= 1.0 - 0.45 * clamp(pit, 0.0, 1.0);
		float edge_y = min(p.y, tier_height - p.y) + 0.03 * wander.x;
		veil = max(veil, 1.0 - smoothstep(0.03, 0.11, edge_y));
		veil = max(veil, filling * 0.85);
		frost_mask = max(veil, top_w);
		pores = (hole.yzw * 70.0 * 0.0006 + crumb.yzw * 34.0 * 0.0009) * (1.0 - frost_mask) * (1.0 - coated_now);
	}
	vec3 naked = mix(inside, color_now, frost_mask);
	float naked_rough = mix(0.85, 0.52, frost_mask);

	vec3 albedo = mix(naked, color_now, coated_now);
	if (paint_color.a > 0.002) {
		// Colours mix the way they look, not as light: that is how frosting blends.
		albedo = srgb_to_linear(linear_to_srgb(albedo) * (1.0 - paint_color.a) + paint_color.rgb);
	}
	// Light bounces about in the frosting's own hollows, so they turn deeper
	// and warmer in colour, never grey.
	float nook = clamp(paint_hollow * 17.0, -0.12, 0.62);
	albedo = mix(albedo, albedo * mix(vec3(0.5), albedo, 0.75), max(nook, 0.0)) * (1.0 - min(nook, 0.0) * 0.4);
	// Buttercream glows a little warmer and deeper in its hollows and is paler
	// on its ridges.
	float hollow = clamp(0.5 - height * 26.0, 0.0, 1.0) * 0.6 + bubble.w * 0.8;
	if (!untouched) {
		albedo = mix(albedo, albedo * albedo * 0.35 + albedo * 0.6, hollow * 0.6);
	}
	albedo *= 0.985 + 0.03 * frost_noise(p * 1.8 + seed * 9.0).x;
	// The spreading ridge uses its height as it comes.
	float rough_height = ridge * 1.2;
	if (rough_height > 0.0001) {
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dFdx(rough_height) * r1 + dFdy(rough_height) * r2);
		float facing = smoothstep(0.08, 0.45, abs(dot(NORMAL, VIEW)));
		vec3 bumped = abs(det) * NORMAL - grad * 0.012 * facing;
		// Guard against zero-length normals (they turn into NaN and black squares).
		if (length(bumped) > 1e-20 && abs(det) > 1e-24) {
			NORMAL = normalize(bumped);
		}
	}
	slope *= mix(frost_mask, 1.0, coated_now);
	slope += pores;
	// Steep sides are the mesh's job as well; do not let the light overshoot.
	slope += paint_slope * min(1.0, 2.2 / max(length(paint_slope), 0.001));
	slope = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * slope;
	NORMAL = normalize(NORMAL - (slope - NORMAL * dot(slope, NORMAL)));

	float rough = mix(naked_rough, 0.48 - 0.1 * smooth_now, coated_now) + 0.05 * fine.x;
	float metal = 0.0;
	float spec = 0.4;
	float bare = 1.0 - paint_surface.a;
	float gloss = 0.0;
	vec3 fuzz = vec3(0.0);
	if (look == 1 || look == 4) {
		rough = mix(rough, 0.5 + 0.03 * fine.x, bare);
		spec = 0.36;
		if (gold > 0.001) {
			gold *= bare * (1.0 - paint_color.a);
			albedo = mix(albedo, vec3(0.83, 0.56, 0.22), gold);
			metal = gold * 0.9;
			rough = mix(rough, 0.3, gold);
		}
	} else if (look == 2) {
		gloss = bare;
		rough = mix(rough, 0.07, bare);
		spec = 0.62;
	} else if (look == 3) {
		// Fine powder catches the light at a slant and swallows it head on.
		rough = mix(rough, 0.95, bare);
		spec = 0.12;
		float slant = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.7);
		float powder = frost_noise(p * 24.0 + seed).x * frost_visible(24.0, pixel);
		albedo *= mix(1.0, 0.8 + 0.1 * fine.x + 0.05 * powder, bare);
		fuzz = mix(albedo, vec3(0.9, 0.86, 0.82), 0.35) * slant * 0.55 * bare;
		albedo += fuzz * 0.6;
	}
	float shine = mix(prev_shine, coat_shine, is_new) * coated_now * (1.0 - paint_color.a) + paint_surface.g;
	apply_finish(shine, NORMAL, VIEW, albedo, rough, metal, spec);
	vec3 normal = NORMAL;
	vec3 sparkle = vec3(0.0);
	apply_shimmer(obj_pos, mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX), albedo, rough, metal, spec, normal, VIEW, sparkle);
	NORMAL = normal;
	// Shade in the corners between tiers and plate, and in the frosting's own
	// folds. Pale frosting passes light on, so its shade stays warm and clear.
	float shade = clamp(closed_in(p, r, top_w) * 1.25 + max(nook, 0.0) * 0.7, 0.0, 0.92);
	AO = 1.0 - shade;
	AO_LIGHT_AFFECT = 0.42;
	albedo *= mix(vec3(1.0), 0.7 + 0.3 * albedo, shade * 0.5);
	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec * mix(edge_calm(NORMAL, VIEW), 1.0, max(metal, gloss));
	SSS_STRENGTH = mix(0.08, 0.26, max(coated_now, frost_mask)) * (1.0 - metal);
	EMISSION = albedo * highlight * 0.32;
	// Butter is never grey: pale frosting keeps a little warmth in the shade.
	EMISSION += albedo * min(albedo.r, min(albedo.g, albedo.b)) * vec3(0.075, 0.052, 0.04) * (1.0 - metal);
	EMISSION += sparkle + fuzz * 0.12;
}
