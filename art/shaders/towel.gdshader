shader_type spatial;
// A linen tea towel with woven stripes near its ends (UV.y runs along it).
render_mode cull_disabled, diffuse_lambert_wrap;

uniform vec3 linen : source_color = vec3(0.89, 0.85, 0.76);
uniform vec3 stripe : source_color = vec3(0.32, 0.42, 0.5);
uniform float stripes_at = 0.12;
uniform vec2 size = vec2(2.0, 5.0);

varying vec2 spot;

void vertex() {
	spot = UV;
}

float bar(float x, float middle, float half_width, float soft) {
	return 1.0 - smoothstep(half_width - soft, half_width + soft, abs(x - middle));
}

void fragment() {
	vec2 p = spot * size;
	float soft = max(fwidth(p.y), 0.004);
	float y = min(p.y, size.y - p.y) - stripes_at * size.y;
	float lines = max(bar(y, 0.0, 0.1, soft), max(bar(y, 0.2, 0.025, soft), bar(y, -0.2, 0.025, soft)));
	vec2 thread = p * 26.0;
	float see = 1.0 - smoothstep(0.2, 0.7, length(fwidth(thread)));
	float weave = sin(thread.x * TAU) * sin(thread.y * TAU) * see;
	float slub = sin(p.x * 61.0 + sin(p.y * 3.0) * 2.0) * 0.5 + sin(p.y * 83.0) * 0.5;
	ALBEDO = mix(linen, stripe, lines * 0.8) * (1.0 + 0.07 * weave + 0.025 * slub * see);
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
}
