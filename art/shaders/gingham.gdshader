shader_type spatial;
// A checked cotton cloth: two sets of see-through stripes that are darker
// where they cross, with a fine weave.
uniform vec3 stripe : source_color = vec3(0.93, 0.58, 0.62);
uniform vec3 cotton : source_color = vec3(1.0, 0.97, 0.92);
uniform float checks = 5.0;

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

float bars(float x, float soft) {
	float f = abs(fract(x) - 0.5) * 2.0;
	return smoothstep(0.5 - soft, 0.5 + soft, f);
}

void fragment() {
	vec2 p = at * checks * 0.5;
	float soft = clamp(length(fwidth(p)) * 1.5, 0.02, 0.5);
	float amount = 0.5 * (bars(p.x, soft) + bars(p.y, soft));
	vec2 thread = at * 70.0;
	float see = 1.0 - smoothstep(0.15, 0.6, length(fwidth(thread)));
	float weave = sin(thread.x * TAU) * sin(thread.y * TAU) * see;
	ALBEDO = mix(cotton, stripe, amount * 0.85) * (1.0 + 0.05 * weave);
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
}
