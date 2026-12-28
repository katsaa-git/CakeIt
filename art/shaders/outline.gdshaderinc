// The outline of a tier seen from above: the shaders' twin of TierOutline.
// Every shape is a round cake with its edge drawn in or out. "Round space"
// is that round cake: `round_radius` goes there, `real_radius` comes back.

// Per angle: distance to the edge (for a radius of 1) and its slope.
uniform sampler2D outline_map : filter_linear, repeat_enable, hint_default_white;
// The furthest the edge gets from the middle; 0 for a round tier.
uniform float outline_reach = 0.0;

vec2 outline_at(vec2 xz) {
	return textureLod(outline_map, vec2(atan(xz.y, xz.x) / 6.2831853 + 0.5, 0.5), 0.0).rg;
}

float round_radius_of(vec2 e, float r, float radius) {
	float slant = length(e) / e.x;
	float inside = e.x - r / radius;
	float x = inside / slant;
	if (inside > 0.0) {
		x = 2.0 * inside / (slant + sqrt(max(slant * slant + 4.0 * (e.x - slant) * inside, 0.0)));
	}
	return radius * (1.0 - min(x, 1.0));
}

float round_radius(vec2 xz, float radius) {
	float r = length(xz);
	if (outline_reach < 0.5 || r < 0.0001) {
		return r;
	}
	return round_radius_of(outline_at(xz), r, radius);
}

float real_radius(vec2 e, float r, float radius) {
	float slant = length(e) / e.x;
	float x = 1.0 - r / radius;
	return radius * max(e.x - slant * x - (x > 0.0 ? (e.x - slant) * x * x : 0.0), 0.0);
}

// Straight out of the side, near a point.
vec2 outline_outward(vec2 xz) {
	vec2 d = xz / max(length(xz), 0.0001);
	if (outline_reach < 0.5) {
		return d;
	}
	vec2 e = outline_at(xz);
	return normalize(e.x * d + e.y * vec2(d.y, -d.x));
}

// Half the width of what the pictures of the top cover.
float top_extent(float radius) {
	return radius * max(outline_reach, 1.0);
}
