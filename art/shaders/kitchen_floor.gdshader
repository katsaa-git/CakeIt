shader_type spatial;
// Worn, waxed floor tiles in two warm colours, laid in a checker.
uniform vec3 light : source_color = vec3(0.96, 0.91, 0.84);
uniform vec3 dark : source_color = vec3(0.79, 0.64, 0.58);
uniform float tile = 2.4;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz / tile;
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float soft = max(max(fwidth(p.x), fwidth(p.y)), 0.004);
	float grout = smoothstep(0.012, 0.012 + soft, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
	float odd = mod(cell.x + cell.y, 2.0);
	float tone = fract(sin(dot(cell, vec2(12.99, 78.23))) * 437.58);
	ALBEDO = mix(light * 0.8, mix(light, dark, odd) * (0.96 + 0.06 * tone), grout);
	ROUGHNESS = 0.45;
	SPECULAR = 0.35;
}
