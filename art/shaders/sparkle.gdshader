shader_type spatial;
// A four-point glint that flares up, turns a little and fades, facing the
// camera (see SparkleField). Custom data: x = when, y = how big and how
// often, zw = which way the surface faces (x and z).
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

varying float power;
varying vec3 tint;

void vertex() {
	float period = mix(3.2, 7.5, INSTANCE_CUSTOM.y);
	float t = fract(TIME / period + INSTANCE_CUSTOM.x);
	// Lit for about half a second out of every few.
	float life = t * period / 0.62;
	float flare = life < 1.0 ? pow(sin(3.14159265 * life), 1.5) : 0.0;
	vec3 out_way = vec3(INSTANCE_CUSTOM.z * 2.0 - 1.0, 0.0, INSTANCE_CUSTOM.w * 2.0 - 1.0);
	out_way.y = sqrt(max(1.0 - dot(out_way, out_way), 0.0));
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 toward = normalize(-centre);
	flare *= smoothstep(0.05, 0.35, dot(normalize(mat3(MODELVIEW_MATRIX) * out_way), toward));
	flare *= step(0.5, COLOR.a);
	power = flare;
	tint = COLOR.rgb;
	// Never smaller than a few pixels, so far cakes glint too.
	float size = max(mix(0.055, 0.12, INSTANCE_CUSTOM.y * INSTANCE_CUSTOM.y), -centre.z * 0.012) * (0.35 + 0.65 * flare) * step(0.001, flare);
	float turn = 0.5 * life + INSTANCE_CUSTOM.x * 0.6;
	vec2 corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * 2.0;
	// A little toward the camera, clear of the flakes it sits on.
	POSITION = PROJECTION_MATRIX * vec4(centre + toward * 0.05 + vec3(corner * size, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float core = pow(max(1.0 - r * 2.6, 0.0), 2.0);
	vec2 a = abs(p);
	float rays = pow(max(1.0 - a.x * 11.0 / (1.2 - a.y), 0.0), 1.5) * pow(max(1.0 - a.y, 0.0), 1.6);
	rays += pow(max(1.0 - a.y * 11.0 / (1.2 - a.x), 0.0), 1.5) * pow(max(1.0 - a.x, 0.0), 1.6);
	float halo = pow(max(1.0 - r, 0.0), 3.0) * 0.12;
	ALBEDO = mix(tint, vec3(1.0), clamp(core + rays * 0.65, 0.0, 1.0)) * (core * 2.6 + rays * 1.7 + halo) * power;
}
