shader_type spatial;
// A fresh strawberry. The skin's seeds and the dimples they sit in are worked
// out per pixel from the texture coordinates (u round the berry, v from the
// leafy end to the tip), so they stay crisp close up while the mesh stays
// light. Leaves have v below zero; the cut face of a halved berry has v + 4
// and u from -1 to 1 across it. Colour data as in decoration.gdshader.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://art/shaders/shimmer.gdshaderinc"
#include "res://art/shaders/frosting.gdshaderinc"

uniform float roughness : hint_range(0.0, 1.0) = 0.3;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.5;
uniform float clearcoat : hint_range(0.0, 1.0) = 0.4;
uniform float sss : hint_range(0.0, 1.0) = 0.3;
uniform float pearl : hint_range(0.0, 1.0) = 0.0;
uniform float sheen : hint_range(0.0, 1.0) = 0.0;
instance uniform float piece_shine = 0.0;

const float ROWS = 9.0;
const float FIRST = 0.1;
const float LAST = 0.97;
const float ROUND = 16.0;

varying vec4 custom;
varying vec3 world_pos;
varying vec3 round_dir;
varying vec3 along_dir;

vec3 srgb_to_linear(vec3 c) {
	c = clamp(c, vec3(0.0), vec3(1.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// The berry's outline (StrawberryBuilder.outline is its GDScript twin).
float outline(float t) {
	return pow(max(sin(3.14159265 * pow(clamp(t, 0.0, 1.0), 0.6)), 0.0), 0.6);
}

void vertex() {
	custom = INSTANCE_CUSTOM;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float a = UV.x * 6.2831853;
	vec3 around = vec3(-sin(a), 0.0, cos(a));
	around = normalize(around - NORMAL * dot(around, NORMAL));
	mat3 to_view = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX);
	round_dir = to_view * around;
	along_dir = to_view * cross(around, NORMAL);
}

void fragment() {
	if (!(dot(NORMAL, NORMAL) > 0.25)) {
		NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	}
	float random_value = fract(custom.a);
	float shine = max(floor(custom.a + 0.0005) / 15.0, piece_shine);
	vec3 base = srgb_to_linear(COLOR.rgb);
	vec3 albedo = mix(base, base * srgb_to_linear(custom.rgb), clamp(COLOR.a, 0.0, 1.0));
	float rough = 0.62;
	float coat = 0.0;
	vec3 glow = albedo * 0.25;
	bool cut = UV.y > 2.0;
	if (cut) {
		float t = UV.y - 4.0;
		float width = outline(t) * 0.42;
		vec2 at = vec2(UV.x * width, t);
		float wobble = frost_noise(vec3(at * 9.0, random_value * 20.0)).x;
		// How deep under the skin we are, in berry lengths.
		float depth = min((1.0 - abs(UV.x)) * width, min(t * 0.9, (1.0 - t) * 0.6)) + wobble * 0.006;
		vec3 red = srgb_to_linear(vec3(0.86, 0.1, 0.13));
		vec3 flesh = srgb_to_linear(vec3(0.97, 0.45, 0.42));
		vec3 pale = srgb_to_linear(vec3(1.0, 0.88, 0.82));
		albedo = mix(red, flesh, smoothstep(0.012, 0.1, depth));
		// The core: a pale, pointed heart with a hollow down its middle.
		float core_width = 0.105 * smoothstep(0.02, 0.2, t) * (1.0 - smoothstep(0.42, 0.82, t));
		float across = abs(at.x + wobble * 0.008);
		float core = 1.0 - smoothstep(core_width * 0.75, core_width * 1.25 + 0.004, across);
		// Pale threads fan out from the core to the seeds.
		vec2 from = vec2(at.x, (t - 0.32) * 0.62);
		float way = atan(from.x, from.y);
		vec4 thread = frost_noise(vec3(way * 9.0, length(from) * 2.0, random_value * 9.0));
		float threads = smoothstep(0.15, 0.65, thread.x) * smoothstep(0.02, 0.07, depth);
		albedo = mix(albedo, pale, threads * 0.42);
		float ring = smoothstep(0.02, 0.0, abs(across - core_width)) * step(0.03, core_width);
		albedo = mix(albedo, pale, core * 0.72);
		albedo = mix(albedo, flesh, ring * 0.55);
		float hollow = (1.0 - smoothstep(0.0, 0.017, across)) * smoothstep(0.1, 0.2, t) * (1.0 - smoothstep(0.36, 0.5, t));
		albedo = mix(albedo, srgb_to_linear(vec3(0.9, 0.5, 0.45)), hollow * 0.6);
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(thread.y, 0.0, thread.z) * 0.03);
		rough = 0.27;
		coat = clearcoat * 0.8;
		glow = albedo * 0.5;
	} else if (UV.y >= 0.0) {
		float t = UV.y;
		vec3 x_dir = normalize(round_dir);
		vec3 y_dir = normalize(along_dir);
		// Ripeness: paler toward the leaves, deepest near the tip, softly blotchy.
		vec4 blotch = frost_noise(vec3(cos(UV.x * 6.2831853) * 1.6, t * 3.2, sin(UV.x * 6.2831853) * 1.6) + random_value * 19.0);
		float pale = 1.0 - smoothstep(0.02, 0.2 + 0.07 * random_value, t + blotch.x * 0.05);
		vec3 deep = albedo * vec3(0.6, 0.3, 0.42);
		vec3 skin = mix(albedo, deep, smoothstep(0.35, 1.0, t) * 0.55 + 0.18 * blotch.x + 0.2 * (random_value - 0.5));
		skin = mix(skin, vec3(0.9, 0.42, 0.24), pale * 0.7);
		// The nearest seeds: staggered rows, a little out of line.
		float row_place = (t - FIRST) / (LAST - FIRST) * ROWS;
		float base_row = floor(row_place - 0.5);
		vec3 bend = vec3(0.0);
		float hollow = 0.0;
		float seed_here = 0.0;
		float seed_light = 0.0;
		for (int k = 0; k <= 1; k++) {
			float row = base_row + float(k);
			if (row < 0.0 || row >= ROWS) {
				continue;
			}
			float row_t = FIRST + (row + 0.5) / ROWS * (LAST - FIRST);
			float count = max(floor(outline(row_t) * ROUND + 0.5), 3.0);
			float place = UV.x * count - mod(row, 2.0) * 0.5;
			float id = floor(place);
			float wrapped = mod(id, count);
			float h1 = frost_hash(ivec3(int(row), int(wrapped), 3));
			float h2 = frost_hash(ivec3(int(row), int(wrapped), 8));
			// In fractions of the berry's length.
			vec2 d = vec2((place - id - 0.5 - (h1 - 0.5) * 0.3) / count * 6.2831853 * 0.42 * outline(t), t - row_t - (h2 - 0.5) * 0.022);
			float dimple = length(d * vec2(1.12, 0.92)) / 0.05;
			if (dimple < 1.0) {
				float k1 = 1.0 - dimple * dimple;
				hollow = max(hollow, k1 * k1);
				vec2 out_way = d / max(length(d), 1e-5);
				bend += (x_dir * out_way.x + y_dir * out_way.y) * dimple * k1 * 1.35;
			}
			vec2 e = d / vec2(0.0125 - 0.09 * d.y, 0.0235);
			float inside = length(e);
			float soft = clamp(fwidth(t) * 45.0, 0.12, 0.6);
			float mask = 1.0 - smoothstep(1.0 - soft, 1.0 + soft * 0.4, inside);
			if (mask > seed_here) {
				seed_here = mask;
				seed_light = 1.0 - clamp(inside, 0.0, 1.0) * 0.35;
				bend = mix(bend, -(x_dir * e.x + y_dir * e.y) * 0.9, mask);
			}
		}
		// Too small to see: calm the surface down instead of letting it fizz.
		float near = 1.0 - smoothstep(0.012, 0.04, fwidth(t));
		NORMAL = normalize(NORMAL - bend * mix(0.35, 1.0, near));
		skin *= mix(vec3(1.0), vec3(0.62, 0.42, 0.42), hollow * 0.75);
		vec3 seed_color = mix(vec3(0.8, 0.5, 0.13), vec3(0.72, 0.6, 0.2), random_value) * seed_light;
		albedo = mix(skin, seed_color, seed_here * 0.92);
		rough = mix(roughness + 0.05 * blotch.x, 0.42, seed_here);
		coat = clearcoat * (1.0 - 0.7 * seed_here);
		// Light glows through the flesh, most near the thin tip and shoulders.
		glow = skin * vec3(0.55, 0.16, 0.12) * (1.0 - seed_here);
	}
	float metal = metallic;
	float spec = UV.y >= 0.0 ? specular_amount : 0.3;
	apply_finish(shine, NORMAL, VIEW, albedo, rough, metal, spec);
	vec3 normal = NORMAL;
	mat3 view_from_cake = mat3(VIEW_MATRIX) * transpose(mat3(cake_from_world));
	apply_shimmer(shimmer_local(world_pos), view_from_cake, albedo, rough, metal, spec, normal);
	NORMAL = normal;
	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = metal;
	float calm = edge_calm(NORMAL, VIEW);
	SPECULAR = spec * calm;
	CLEARCOAT = coat * calm;
	CLEARCOAT_ROUGHNESS = 0.16;
	SSS_STRENGTH = sss * (1.0 - metal);
	BACKLIGHT = glow * (1.0 - metal);
}
