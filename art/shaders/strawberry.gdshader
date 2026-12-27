shader_type spatial;
// A fresh strawberry. The skin swells like a cushion between its seeds; seeds
// and swells are worked out per pixel from the texture coordinates (u round
// the berry, v from the leafy end to the tip), so they stay crisp close up
// while the mesh stays light. Leaves have v from -2.5 to -1.5 across and u
// along; the cut face of a halved berry has v + 4 and u from -1 to 1 across
// it. No clear coat: that is a smooth film which ignores the bumps, and it made
// the berries look like jelly. Colour data as in decoration.gdshader.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://art/shaders/shimmer.gdshaderinc"
#include "res://art/shaders/frosting.gdshaderinc"

uniform float roughness : hint_range(0.0, 1.0) = 0.3;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.5;
uniform float pearl : hint_range(0.0, 1.0) = 0.0;
uniform float sheen : hint_range(0.0, 1.0) = 0.0;
instance uniform float piece_shine = 0.0;

const float ROWS = 12.0;
const float FIRST = 0.05;
const float LAST = 0.985;
const float ROUND = 27.0;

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
	return pow(max(sin(3.14159265 * pow(clamp(t, 0.0, 1.0), 0.54)), 0.0), 0.62);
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
	float spec = 0.3;
	float open = 1.0;
	vec3 glow = vec3(0.0);
	if (UV.y > 2.0) {
		// The cut face.
		float t = UV.y - 4.0;
		float width = outline(t) * 0.42;
		vec2 at = vec2(UV.x * width, t);
		vec4 wobble = frost_noise(vec3(at * 8.0, random_value * 20.0));
		vec4 grain = frost_noise(vec3(at * 70.0, random_value * 9.0));
		float side = step(0.0, at.x);
		float across = abs(at.x + wobble.x * 0.006);
		// How deep under the skin we are, in berry lengths.
		float depth = min((1.0 - abs(UV.x)) * width, min(t * 0.8, (1.0 - t) * 0.55)) + wobble.x * 0.008;
		vec3 red = srgb_to_linear(vec3(0.74, 0.035, 0.06));
		vec3 flesh = srgb_to_linear(vec3(0.87, 0.2, 0.18));
		vec3 inner = srgb_to_linear(vec3(0.94, 0.47, 0.41));
		vec3 pale = srgb_to_linear(vec3(0.98, 0.86, 0.79));
		albedo = mix(red, flesh, smoothstep(0.004, 0.06, depth));
		// The core: a soft white cone, fluffy at its edge, hollow in the middle.
		float reach = clamp((t - 0.05) / 0.68, 0.0, 1.0);
		float core_width = 0.088 * pow(max(sin(3.14159265 * pow(reach, 0.72)), 0.0), 0.85);
		float away = across - core_width;
		albedo = mix(albedo, inner, (1.0 - smoothstep(0.0, 0.14, away)) * smoothstep(0.02, 0.08, depth) * 0.85);
		// Fine white threads run from the core out to the seeds, bending to the tip.
		float way = atan(across + 0.015, t - 0.16 - across * 0.35) + wobble.x * 0.05;
		float far = length(vec2(across, t - 0.16));
		float place = way * 8.5 + side * 3.7 + random_value * 5.0;
		float id = floor(place);
		float h = frost_hash(ivec3(int(id), int(side), 4));
		float off = abs(fract(place) - 0.5 - (h - 0.5) * 0.5) / 8.5 * far;
		float thread = 1.0 - smoothstep(0.0, 0.004 + 0.007 * h, off);
		thread *= smoothstep(0.012, 0.05, depth) * (1.0 - smoothstep(0.1, 0.34, away) * 0.55) * (0.12 + 0.88 * h * h);
		albedo = mix(albedo, pale, thread * 0.6);
		float core = 1.0 - smoothstep(-0.022, 0.016, away + grain.x * 0.004);
		core *= smoothstep(0.004, 0.03, core_width);
		albedo = mix(albedo, pale, core * 0.88);
		float hollow = (1.0 - smoothstep(0.1, 0.62, across / max(core_width, 0.001))) * smoothstep(0.03, 0.07, core_width);
		albedo = mix(albedo, srgb_to_linear(vec3(0.88, 0.5, 0.43)), hollow * 0.55);
		open = 1.0 - 0.35 * hollow;
		// Wet, slightly grainy flesh.
		albedo *= 1.0 + 0.09 * grain.x + 0.07 * wobble.x;
		vec3 slope = vec3(grain.y, 0.0, grain.z) * 0.055 + vec3(wobble.y, 0.0, wobble.z) * 0.05;
		slope.x += sign(at.x) * hollow * 0.4;
		NORMAL = normalize(NORMAL - mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * slope / length(MODEL_MATRIX[0].xyz));
		rough = mix(0.38, 0.6, core);
		spec = 0.42;
		glow = albedo * 0.15;
	} else if (UV.y >= 0.0) {
		float t = UV.y;
		vec3 x_dir = normalize(round_dir);
		vec3 y_dir = normalize(along_dir);
		vec3 ring = vec3(cos(UV.x * 6.2831853), t * 2.4, sin(UV.x * 6.2831853));
		vec4 blotch = frost_noise(ring * 1.7 + random_value * 19.0);
		vec4 fine = frost_noise(ring * 21.0 + random_value * 7.0);
		// Deep ripe red, darker on one cheek, pale only right under the leaves.
		vec3 ripe = albedo * vec3(0.62, 0.42, 0.42);
		vec3 deep = albedo * vec3(0.38, 0.16, 0.26);
		vec3 skin = mix(ripe, deep, clamp(0.34 + 0.42 * blotch.x + 0.5 * (random_value - 0.5) + 0.16 * smoothstep(0.4, 1.0, t), 0.0, 1.0));
		float pale = 1.0 - smoothstep(0.02, 0.1 + 0.05 * random_value, t + blotch.x * 0.03);
		skin = mix(skin, srgb_to_linear(vec3(0.93, 0.66, 0.5)), pale * 0.65);
		// The seeds sit in staggered rows, a little out of line. Every seed
		// pulls the skin down round it; what is left between them swells.
		float row_place = (t - FIRST) / (LAST - FIRST) * ROWS - 0.5;
		float base_row = floor(row_place + 0.5);
		vec2 slope = vec2(0.0);
		float pit = 0.0;
		float seed_here = 0.0;
		float seed_kind = 0.0;
		vec2 seed_slope = vec2(0.0);
		for (int k = -1; k <= 1; k++) {
			float row = base_row + float(k);
			if (row < 0.0 || row >= ROWS) {
				continue;
			}
			float row_t = FIRST + (row + 0.5) / ROWS * (LAST - FIRST);
			float girth = outline(row_t);
			float count = max(floor(girth * ROUND + 0.5), 3.0);
			float place = UV.x * count - row * 0.61;
			float first = floor(place - 0.5);
			for (int c = 0; c <= 1; c++) {
				float id = first + float(c);
				int wrapped = int(mod(id, count));
				float h1 = frost_hash(ivec3(int(row), wrapped, 3));
				float h2 = frost_hash(ivec3(int(row), wrapped, 8));
				// In fractions of the berry's length.
				vec2 d = vec2((place - id - 0.5 - (h1 - 0.5) * 0.24) / count * 6.2831853 * 0.42 * outline(t), t - row_t - (h2 - 0.5) * 0.017);
				float g = exp(-dot(d, d) / (2.0 * 0.0275 * 0.0275));
				pit += g;
				slope += d * g;
				vec2 e = d / vec2(0.0092 - 0.12 * d.y, 0.0165 + 0.004 * h2);
				float inside = length(e);
				float soft = clamp(fwidth(t) * 60.0, 0.12, 0.6);
				float mask = 1.0 - smoothstep(1.0 - soft, 1.0 + soft * 0.4, inside);
				if (mask > seed_here) {
					seed_here = mask;
					seed_kind = h1;
					seed_slope = -e;
				}
			}
		}
		// Too small to see: calm the surface down instead of letting it fizz.
		float near = 1.0 - smoothstep(0.012, 0.045, fwidth(t));
		slope *= 25.0;
		vec2 tilt = mix(slope, seed_slope * 0.8, seed_here);
		tilt += vec2(fine.y, fine.z) * 0.035;
		NORMAL = normalize(NORMAL - (x_dir * tilt.x + y_dir * tilt.y) * mix(0.3, 1.0, near));
		// Darker down in the pits, a little lighter where the skin is stretched.
		pit = clamp(pit, 0.0, 1.0);
		skin *= mix(vec3(1.16, 1.25, 1.25), vec3(0.62, 0.42, 0.45), smoothstep(0.15, 1.0, pit));
		vec3 seed_color = mix(srgb_to_linear(vec3(0.8, 0.6, 0.2)), srgb_to_linear(vec3(0.7, 0.62, 0.26)), step(0.45, seed_kind));
		seed_color = mix(seed_color, srgb_to_linear(vec3(0.66, 0.3, 0.12)), step(0.8, seed_kind));
		seed_color *= 0.62 + 0.4 * (1.0 - length(seed_slope));
		albedo = mix(skin, seed_color, seed_here * 0.95);
		rough = mix(roughness + 0.07 * fine.x + 0.06 * blotch.x, 0.4, seed_here);
		rough = mix(rough + 0.14, rough, near);
		spec = specular_amount;
		open = 1.0 - 0.3 * pit * (1.0 - seed_here);
		glow = skin * vec3(0.3, 0.05, 0.05) * (1.0 - seed_here);
	} else {
		// The leaves: a pale rib, faint side veins and a downy edge.
		float s = (UV.y + 2.0) * 2.0;
		float away = abs(s);
		float vein = abs(fract((UV.x * 7.0 - away * 1.6)) - 0.5) * 2.0;
		float seen = 1.0 - smoothstep(0.04, 0.12, fwidth(UV.x));
		albedo *= 1.0 + 0.16 * frost_noise(world_pos * 40.0).x;
		albedo = mix(albedo, albedo * 1.5 + vec3(0.012, 0.016, 0.004), (1.0 - smoothstep(0.03, 0.14, away)) * 0.6);
		albedo *= 1.0 - 0.24 * smoothstep(0.72, 1.0, vein) * seen * smoothstep(0.05, 0.2, away);
		albedo = mix(albedo, srgb_to_linear(vec3(0.7, 0.76, 0.5)), smoothstep(0.82, 1.0, away) * 0.35);
		rough = 0.6;
		glow = albedo * 0.6;
	}
	float metal = metallic;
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
	AO = open;
	AO_LIGHT_AFFECT = 0.4;
	BACKLIGHT = glow * (1.0 - metal);
}
