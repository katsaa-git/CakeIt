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
