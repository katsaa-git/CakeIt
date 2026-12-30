shader_type spatial;
// The skin of a carrot or a lemon while it comes off. Zesting (`zested`) wears
// it away in patches down to the pale pith; peeling takes it off in strips
// along x: `peeled` says for each strip from where to where (0 to 1).
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://art/shaders/frosting.gdshaderinc"

uniform vec3 skin : source_color = vec3(0.95, 0.8, 0.25);
uniform vec3 flesh : source_color = vec3(0.97, 0.94, 0.8);
uniform float zested : hint_range(0.0, 1.0) = 0.0;
// 0: a dimpled lemon, 1: a carrot with rings round it.
uniform float root = 0.0;
uniform float span = 1.0;
uniform int strips = 5;
uniform vec2 peeled[6];
// Grated away: nothing of it is left before this x.
uniform float gone = -10.0;

varying vec3 at;

void vertex() {
	if (VERTEX.x < gone) {
		VERTEX = vec3(gone, VERTEX.yz * 0.02);
	}
	at = VERTEX;
}

void fragment() {
	float pixel = length(fwidth(at));
	vec4 soft = frost_noise(at * 4.0);
	vec4 fine = frost_noise(at * mix(vec3(26.0), vec3(34.0, 5.0, 5.0), root)) * frost_visible(30.0, pixel);
	float bare = smoothstep(-0.02, 0.05, zested * 1.5 - 0.62 + 0.45 * soft.x + 0.1 * fine.x - 0.12);
	if (root > 0.5) {
		float turn = fract(atan(at.z, at.y) / 6.28318 + 0.5 / float(strips)) * float(strips);
		int k = int(turn);
		float along = at.x / span + 0.5;
		// A thread of skin stays where two strips meet.
		float seam = abs(fract(turn) - 0.5) * 2.0;
		float inside = step(peeled[k].x, along) * step(along, peeled[k].y) * step(0.001, peeled[k].y - peeled[k].x);
		bare = inside * (1.0 - smoothstep(0.9, 0.96, seam + 0.12 * soft.x));
	}
	vec3 rind = skin * (1.0 + 0.16 * soft.x) * mix(1.0, 0.8 + 0.2 * smoothstep(-0.5, -0.2, fine.x), root);
	ALBEDO = mix(rind, flesh * (1.0 + 0.05 * soft.x), bare);
	vec3 slope = fine.yzw * mix(26.0, 16.0, root) * mix(0.0035, 0.0022, root) * (1.0 - 0.75 * bare);
	slope = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * slope;
	NORMAL = normalize(NORMAL - (slope - NORMAL * dot(slope, NORMAL)));
	ROUGHNESS = mix(mix(0.42, 0.75, root), mix(0.85, 0.38, root), bare);
	SPECULAR = 0.4;
	SSS_STRENGTH = 0.2;
}
