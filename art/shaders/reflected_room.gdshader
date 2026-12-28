shader_type spatial;
// The room as glossy things see it: soft walls, a bright window behind the
// cake, a paler sky-lit card in front and the counter below. Only the
// reflection probe sees this (its own layer). The real room, with its tiles
// and grout, drew stripes in ganache and on gold.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

varying vec3 way;

void vertex() {
	way = VERTEX;
}

// 1 inside a soft-edged rectangle seen in direction d (x and y are slopes).
float card(vec3 d, vec2 centre, vec2 reach, float soft) {
	vec2 at = abs(d.xy / max(d.z, 0.001) - centre) - reach;
	return d.z > 0.0 ? smoothstep(soft, -soft, max(at.x, at.y)) : 0.0;
}

void fragment() {
	vec3 d = normalize(way);
	vec3 room = mix(vec3(0.3, 0.24, 0.2), vec3(0.46, 0.4, 0.36), smoothstep(-0.1, 0.75, d.y));
	room = mix(room, vec3(0.7, 0.64, 0.58), smoothstep(-0.12, -0.4, d.y));
	// Kept small and high: a bigger window fills everything a flat glossy top can
	// see from the usual camera, and dark ganache turns into a grey sheet.
	vec3 back = vec3(d.x, d.y, -d.z);
	float bars = smoothstep(0.02, 0.07, abs(back.x / max(back.z, 0.001)));
	room = mix(room, vec3(1.9, 1.9, 1.88), card(back, vec2(-0.12, 1.0), vec2(0.42, 0.42), 0.3) * mix(0.45, 1.0, bars));
	room = mix(room, vec3(1.75, 1.65, 1.5), card(normalize(vec3(d.x + 0.55 * d.z, d.y, d.z)), vec2(0.0, 0.8), vec2(0.42, 0.5), 0.22));
	ALBEDO = room;
}
