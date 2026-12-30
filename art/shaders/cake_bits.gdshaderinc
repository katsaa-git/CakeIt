// Little pieces baked into a cake (sprinkles): short rods lying every which
// way all through it, so that any cut goes through some of them. rgb = their
// colour, a = how much of one is here. Names start with cb_ because a uniform
// of the same name in a material would break the shader.
// (Needs frosting.gdshaderinc before it, for the hash.)

uniform float bits : hint_range(0.0, 1.0) = 0.0;
uniform vec3 bit_colors[6] : source_color;

vec4 cb_layer(vec3 p, int salt, float chance) {
	vec3 cb_cell = floor(p);
	ivec3 cb_id = ivec3(cb_cell) + salt;
	if (frost_hash(cb_id + 5) > chance) {
		return vec4(0.0);
	}
	vec3 cb_way = normalize(vec3(frost_hash(cb_id + 11), frost_hash(cb_id + 29), frost_hash(cb_id + 47)) - 0.4999);
	vec3 cb_mid = 0.5 + 0.2 * (vec3(frost_hash(cb_id + 61), frost_hash(cb_id + 83), frost_hash(cb_id + 101)) - 0.5);
	vec3 d = p - cb_cell - cb_mid;
	float cb_off = length(d - cb_way * clamp(dot(d, cb_way), -0.24, 0.24));
	// (A little of the colour has run into the crumb around it.)
	float a = 1.0 - smoothstep(0.1, 0.165, cb_off);
	return vec4(bit_colors[int(frost_hash(cb_id + 131) * 5.99)], a);
}

vec4 cake_bits(vec3 p, float cells, float chance) {
	vec4 cb_one = cb_layer(p * cells, 0, chance);
	vec4 cb_two = cb_layer(p * cells + vec3(0.5, 0.37, 0.61), 211, chance);
	return cb_one.a > cb_two.a ? cb_one : cb_two;
}

// Blueberries, whole (`berries`: how many) or folded until they burst and ran
// into ribbons (`ribbons`), in the colour of their `juice`.
uniform float berries : hint_range(0.0, 1.0) = 0.0;
uniform float ribbons : hint_range(0.0, 1.0) = 0.0;
uniform vec3 juice : source_color = vec3(0.43, 0.27, 0.51);

// `flatly`: 1 on a cut, less on wet batter, where they float at the top and show
// all of their width.
// `lean`: how the skin of the berry here leans away from its middle.
vec4 cake_berries(vec3 p, float chance, float flatly, out vec3 lean) {
	lean = vec3(0.0);
	// (Turned and slanted, so that no rows show on a flat top or a cut.)
	p = vec3(p.x * 0.8 - p.z * 0.6, p.y + 0.37 * p.x + 0.23 * p.z, p.x * 0.6 + p.z * 0.8) * 3.0;
	// On a cut the skins are torn and the juice has run a little.
	float cb_torn = frost_noise(p * 2.1 + 9.0).x * flatly;
	vec3 cb_cell = floor(p);
	ivec3 cb_id = ivec3(cb_cell);
	if (frost_hash(cb_id + 17) > chance) {
		return vec4(0.0);
	}
	vec3 cb_mid = 0.5 + 0.46 * (vec3(frost_hash(cb_id + 61), frost_hash(cb_id + 83), frost_hash(cb_id + 101)) - 0.5);
	float cb_size = mix(0.5, 0.95, frost_hash(cb_id + 149));
	vec3 cb_from = (p - cb_cell - cb_mid) / cb_size * vec3(1.0, flatly, 1.0);
	float cb_off = length(cb_from * (1.0 + 0.55 * cb_torn));
	lean = cb_from / 0.28;
	// Dark skin, softer inside, and a little juice in the crumb around it.
	vec3 cb_skin = mix(juice * 0.62, juice * vec3(0.3, 0.3, 0.55), smoothstep(0.12, 0.27, cb_off));
	float cb_in = 1.0 - smoothstep(0.27, 0.3, cb_off);
	return vec4(mix(juice * 1.25, cb_skin, cb_in), max(cb_in, (0.42 + 0.5 * cb_torn) * (1.0 - smoothstep(0.26, 0.46, cb_off))));
}

float cake_ribbons(vec3 p) {
	vec3 cb_bent = p * vec3(1.0, 1.5, 1.0) + 0.9 * vec3(frost_noise(p * 1.1 + 3.0).x, 0.0, frost_noise(p * 1.1 + 11.0).x);
	float cb_line = abs(frost_noise(cb_bent * 1.7 + 5.0).x + 0.12 * frost_noise(cb_bent * 6.0).x);
	return 1.0 - smoothstep(0.03, 0.17 + 0.12 * frost_noise(p * 1.4 + 8.0).x, cb_line);
}
