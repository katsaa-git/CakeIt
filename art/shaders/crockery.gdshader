shader_type spatial;
// Glazed kitchen pottery with a painted band of little hearts. COLOR.r is 1
// where the pot is painted and 0 where it shows the cream inside.
render_mode specular_schlick_ggx;

uniform vec3 paint : source_color = vec3(0.93, 0.62, 0.68);
uniform vec3 cream : source_color = vec3(0.99, 0.96, 0.9);
uniform float band_y = 0.6;
uniform float heart_size = 0.11;
uniform float hearts = 14.0;
uniform float line_gap = 0.17;

varying vec3 at;
varying float outside;

float heart(vec2 p) {
	p.x = abs(p.x);
	p.y += 0.55;
	if (p.y + p.x > 1.0) {
		return length(p - vec2(0.25, 0.75)) - sqrt(2.0) / 4.0;
	}
	vec2 a = p - vec2(0.0, 1.0);
	vec2 b = p - 0.5 * max(p.x + p.y, 0.0);
	return sqrt(min(dot(a, a), dot(b, b))) * sign(p.x - p.y);
}

void vertex() {
	at = VERTEX;
	outside = COLOR.r;
}

void fragment() {
	float r = length(at.xz);
	float turn = atan(at.x, at.z) / TAU * hearts;
	vec2 p = vec2((fract(turn + 0.5) - 0.5) * TAU * r / hearts, at.y - band_y) / heart_size * 0.62;
	float soft = max(fwidth(at.y) / heart_size, 0.02);
	float drawn = 1.0 - smoothstep(-soft, soft, heart(p));
	float lines = 1.0 - smoothstep(0.009, 0.016, abs(abs(at.y - band_y) - line_gap));
	vec3 skin = mix(paint, cream, max(drawn, lines) * 0.95);
	ALBEDO = mix(cream, skin, smoothstep(0.35, 0.65, outside));
	ROUGHNESS = 0.24;
	SPECULAR = 0.5;
	CLEARCOAT = 0.45;
	CLEARCOAT_ROUGHNESS = 0.14;
}
