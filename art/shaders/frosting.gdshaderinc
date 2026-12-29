// Shared by the cake's coat and the piping, so both look like the same bowl
// of buttercream: smooth noise with exact slopes (no stair-steps up close, no
// sparkle at the edges), fine whipped texture and tiny air bubbles.

float frost_hash(ivec3 q) {
	uvec3 u = uvec3(q) * uvec3(1597334673u, 3812015801u, 2798796415u);
	uint n = (u.x ^ u.y ^ u.z) * 1597334673u;
	n ^= n >> 15u;
	n *= 2246822519u;
	n ^= n >> 13u;
	return float(n) * (1.0 / 4294967295.0);
}

// Smooth noise: x = value (-1..1), yzw = its slope in x, y and z.
vec4 frost_noise(vec3 x) {
	vec3 cell = floor(x);
	ivec3 p = ivec3(cell);
	vec3 w = x - cell;
	vec3 u = w * w * w * (w * (w * 6.0 - 15.0) + 10.0);
	vec3 du = 30.0 * w * w * (w * (w - 2.0) + 1.0);
	float a = frost_hash(p);
	float b = frost_hash(p + ivec3(1, 0, 0));
	float c = frost_hash(p + ivec3(0, 1, 0));
	float d = frost_hash(p + ivec3(1, 1, 0));
	float e = frost_hash(p + ivec3(0, 0, 1));
	float f = frost_hash(p + ivec3(1, 0, 1));
	float g = frost_hash(p + ivec3(0, 1, 1));
	float h = frost_hash(p + ivec3(1, 1, 1));
	float k0 = a;
	float k1 = b - a;
	float k2 = c - a;
	float k3 = e - a;
	float k4 = a - b - c + d;
	float k5 = a - c - e + g;
	float k6 = a - b - e + f;
	float k7 = -a + b + c - d + e - f - g + h;
	float value = k0 + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z;
	vec3 slope = du * vec3(
		k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z,
		k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x,
		k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y);
	return vec4(value * 2.0 - 1.0, slope * 2.0);
}

// The same kind of noise without its slope, for things that only need a
// colour: about half the work.
float frost_value(vec3 x) {
	vec3 fv_cell = floor(x);
	ivec3 p = ivec3(fv_cell);
	vec3 w = x - fv_cell;
	vec3 u = w * w * (3.0 - 2.0 * w);
	vec4 fv_low = vec4(frost_hash(p), frost_hash(p + ivec3(1, 0, 0)), frost_hash(p + ivec3(0, 1, 0)), frost_hash(p + ivec3(1, 1, 0)));
	vec4 fv_high = vec4(frost_hash(p + ivec3(0, 0, 1)), frost_hash(p + ivec3(1, 0, 1)), frost_hash(p + ivec3(0, 1, 1)), frost_hash(p + ivec3(1, 1, 1)));
	// (Odd names: a uniform of the same name in a material breaks the shader.)
	vec4 fv_deep = mix(fv_low, fv_high, u.z);
	vec2 fv_wide = mix(fv_deep.xz, fv_deep.yw, u.x);
	return mix(fv_wide.x, fv_wide.y, u.y) * 2.0 - 1.0;
}

// How much of a detail of `frequency` (per unit) to show when one pixel
// covers `pixel` units: it fades out before it could shimmer.
float frost_visible(float frequency, float pixel) {
	return 1.0 - smoothstep(0.18, 0.55, frequency * pixel);
}

// Tiny air bubbles, about a millimetre across and far apart. Returns the
// height's slope in xyz and how deep the bubble is here in w (0..1).
vec4 frost_bubbles(vec3 p, float cells, float chance, float radius) {
	vec3 q = p * cells;
	vec3 cell = floor(q);
	ivec3 id = ivec3(cell);
	if (frost_hash(id + 91) > chance) {
		return vec4(0.0);
	}
	vec3 centre = 0.3 + 0.4 * vec3(frost_hash(id + 7), frost_hash(id + 23), frost_hash(id + 41));
	vec3 d = (q - cell - centre) / (radius * cells * (0.6 + 0.4 * frost_hash(id + 57)));
	float l2 = dot(d, d);
	if (l2 >= 1.0) {
		return vec4(0.0);
	}
	float k = 1.0 - l2;
	return vec4(d * k * 1.6, k * k);
}
