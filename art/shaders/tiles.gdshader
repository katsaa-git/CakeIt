shader_type spatial;
// Glazed subway tiles with soft grout lines, for the backsplash.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 tile_color : source_color = vec3(0.985, 0.965, 0.93);
uniform vec3 grout_color : source_color = vec3(0.93, 0.9, 0.86);
uniform vec2 tile_size = vec2(1.5, 0.75);
uniform float grout = 0.035;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying vec3 world_pos;

vec3 srgb_to_linear(vec3 c) {
	c = clamp(c, vec3(0.0), vec3(1.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(world_pos.x, world_pos.y) / tile_size;
	float row = floor(p.y);
	p.x += mod(row, 2.0) * 0.5;
	vec2 cell = floor(p);
	vec2 f = fract(p) * tile_size;
	vec2 edge = min(f, tile_size - f);
	float d = min(edge.x, edge.y);
	float tile = smoothstep(grout * 0.5, grout, d);
	// Each tile slightly different, with a soft pillowy bevel.
	float variation = texture(noise_tex, cell * 0.137).r;
	float bevel = smoothstep(grout, grout * 3.0, d);
	// Hand-made tiles: a few lean toward blush, sage or cream, and the glaze
	// pools paler in the middle.
	float pick = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 glaze = srgb_to_linear(tile_color);
	glaze = mix(glaze, srgb_to_linear(vec3(0.96, 0.9, 0.87)), smoothstep(0.72, 0.8, pick) * (1.0 - smoothstep(0.86, 0.88, pick)) * 0.8);
	glaze = mix(glaze, srgb_to_linear(vec3(0.91, 0.94, 0.89)), smoothstep(0.88, 0.92, pick) * 0.8);
	float pool = texture(noise_tex, world_pos.xy * 0.11 + cell * 0.37).r;
	ALBEDO = mix(srgb_to_linear(grout_color), glaze * (0.95 + 0.07 * variation + 0.04 * (pool - 0.5)), tile);
	ROUGHNESS = mix(0.8, 0.12 + 0.06 * variation, tile);
	SPECULAR = 0.5;
	NORMAL_MAP = vec3(0.5, 0.5, 1.0);
	// Pillow bevel: tilt normals near the tile edges.
	vec2 to_center = (tile_size * 0.5 - f) / tile_size;
	vec2 e = vec2(0.03, 0.0);
	vec2 q = world_pos.xy * 0.06 + cell * 0.21;
	vec2 wobble = vec2(texture(noise_tex, q + e.xy).r - texture(noise_tex, q - e.xy).r, texture(noise_tex, q + e.yx).r - texture(noise_tex, q - e.yx).r) * 0.35;
	vec3 n = normalize(vec3(-to_center.x * (1.0 - bevel) * 0.8 + wobble.x, to_center.y * (1.0 - bevel) * 0.8 + wobble.y, 1.0));
	NORMAL_MAP = n * 0.5 + 0.5;
}
