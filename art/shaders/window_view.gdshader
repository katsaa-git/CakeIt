shader_type spatial;
// The view through the bakery window: a soft pastel sky that warms to peach
// at a hazy horizon, big lazy clouds, a calm sea with a sailboat, and a
// lighthouse and cottage on a green headland. It glows,
// so the window lights the room and blooms gently; depth of field softens it.
render_mode unshaded, cull_disabled;

uniform vec3 sky_top : source_color = vec3(0.72, 0.8, 0.92);
uniform vec3 sky_low : source_color = vec3(1.0, 0.92, 0.85);
uniform vec3 sea_far : source_color = vec3(0.7, 0.79, 0.87);
uniform vec3 sea_near : source_color = vec3(0.6, 0.71, 0.81);
uniform vec3 land_color : source_color = vec3(0.66, 0.75, 0.58);
uniform vec3 land_far_color : source_color = vec3(0.74, 0.8, 0.82);
uniform float brightness = 1.45;
uniform float horizon = 0.3;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

vec3 srgb_to_linear(vec3 c) {
	c = clamp(c, vec3(0.0), vec3(1.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

float n(vec2 p) {
	return texture(noise_tex, p).r;
}

void fragment() {
	vec2 uv = UV;
	uv.y = 1.0 - uv.y;
	float t = TIME * 0.003;
	vec3 color;
	if (uv.y > horizon) {
		float h = (uv.y - horizon) / (1.0 - horizon);
		color = mix(srgb_to_linear(sky_low), srgb_to_linear(sky_top), smoothstep(0.0, 0.85, h));
		// Big soft clouds: low-frequency noise, flattened, with a brighter top
		// edge and a slightly warm-grey underside.
		vec2 cp = vec2(uv.x * 0.18 + t, uv.y * 0.42);
		float shape = n(cp) * 0.75 + n(cp * 2.3 + 0.31) * 0.25;
		float cloud = smoothstep(0.52, 0.72, shape) * smoothstep(0.05, 0.3, h) * (1.0 - smoothstep(0.8, 1.0, h) * 0.5);
		float lit = smoothstep(0.0, 0.08, shape - n(cp + vec2(0.0, -0.025)));
		vec3 cloud_color = mix(vec3(0.9, 0.88, 0.9), vec3(1.0, 0.98, 0.95), 0.6 + 0.4 * lit);
		color = mix(color, cloud_color, cloud * 0.8);
	} else {
		float d = (horizon - uv.y) / horizon;
		color = mix(srgb_to_linear(sea_far), srgb_to_linear(sea_near), pow(d, 0.7));
		// Gentle swell: bands that widen toward us, with paler crests, and a
		// path of light under the brightest sky.
		float near = pow(d, 0.6);
		float swell = n(vec2(uv.x * mix(1.2, 0.5, near) + t * 1.5, pow(d, 0.55) * 3.2 - t));
		color *= 0.92 + 0.16 * swell;
		color = mix(color, vec3(0.93, 0.97, 1.0), smoothstep(0.66, 0.78, swell) * 0.35 * near);
		color += vec3(0.16, 0.13, 0.08) * exp(-pow((uv.x - 0.2) / 0.16, 2.0)) * (0.5 + swell) * (1.0 - 0.5 * d);
		// A few sparkles, stretched sideways, mostly near the horizon.
		float glint = n(vec2(uv.x * 1.6 + t * 4.0, uv.y * 40.0));
		color += vec3(smoothstep(0.8, 0.9, glint) * 0.3 * pow(1.0 - d, 2.0));
	}
	// Haze where sea meets sky.
	float haze = exp(-abs(uv.y - horizon) * 22.0);
	color = mix(color, srgb_to_linear(sky_low), haze * 0.55);

	// A faint far coast on the left.
	float far_top = horizon + 0.022 * smoothstep(0.0, 0.2, uv.x) * (1.0 - smoothstep(0.25, 0.45, uv.x)) + 0.008 * n(vec2(uv.x * 2.0, 0.5));
	if (uv.x < 0.45 && uv.y < far_top && uv.y > horizon - 0.004) {
		color = mix(color, srgb_to_linear(land_far_color), 0.7);
	}
	// A little white-sailed boat, rocking as it drifts.
	vec2 boat = (uv - vec2(0.36 + 0.03 * sin(TIME * 0.02), horizon - 0.035)) * vec2(0.85, 1.0);
	boat.x += boat.y * 0.06 * sin(TIME * 0.6);
	float hull = step(abs(boat.x), 0.016 + boat.y * 0.6) * step(-0.005, boat.y) * step(boat.y, 0.003);
	float sail = step(0.006, boat.y) * step(boat.y, 0.052) * step(-0.014 * (1.0 - boat.y / 0.052), boat.x) * step(boat.x, 0.02 * (1.0 - boat.y / 0.052));
	color = mix(color, vec3(0.78, 0.36, 0.33), hull);
	color = mix(color, vec3(1.0, 0.97, 0.92) * (boat.x < 0.001 ? 0.86 : 1.0), sail);
	color = mix(color, vec3(1.0), 0.25 * step(boat.y, -0.006) * step(-0.045, boat.y) * step(abs(boat.x), 0.012) * step(0.45, n(vec2(uv.x * 2.0, uv.y * 30.0 + t * 9.0))));

	// The green headland: a pale cliff, two rolling hills with bushes, a
	// cottage, and the lighthouse.
	float back_top = horizon + 0.085 * smoothstep(0.66, 0.95, uv.x) + 0.006 * n(vec2(uv.x * 4.0, 0.7));
	float front_top = horizon + 0.05 * smoothstep(0.58, 0.76, uv.x) - 0.012 * smoothstep(0.8, 1.0, uv.x) + 0.01 * n(vec2(uv.x * 3.0, 0.2));
	float shore = horizon - 0.035 - 0.02 * smoothstep(0.6, 1.0, uv.x) + 0.006 * n(vec2(uv.x * 5.0, 0.9));
	vec3 grass = srgb_to_linear(land_color);
	if (uv.x > 0.64 && uv.y < back_top && uv.y > shore) {
		color = mix(grass, srgb_to_linear(land_far_color), 0.38) * (0.92 + 0.16 * n(uv * 5.0));
	}
	vec2 house = (uv - vec2(0.9, back_top - 0.006)) * vec2(0.85, 1.0);
	house.y = uv.y - (horizon + 0.075);
	if (abs(house.x) < 0.024 && house.y > 0.0 && house.y < 0.026) {
		color = vec3(0.97, 0.93, 0.87) * (house.x > 0.008 ? 0.84 : 1.0);
		if (abs(house.x + 0.01) < 0.004 && house.y > 0.008 && house.y < 0.017) {
			color = vec3(0.55, 0.66, 0.74);
		}
	}
	if (house.y >= 0.026 && house.y < 0.044 && abs(house.x) < 0.03 - (house.y - 0.026) * 0.9) {
		color = vec3(0.72, 0.4, 0.34);
	}
	if (uv.x > 0.575 && uv.y < front_top && uv.y > shore) {
		float down = clamp((front_top - uv.y) / max(front_top - shore, 0.001), 0.0, 1.0);
		float tuft = n(vec2(uv.x * 7.0, uv.y * 9.0));
		color = grass * mix(1.12, 0.82, down) * (0.88 + 0.26 * tuft);
		float cliff = smoothstep(0.6, 0.7, down + (n(vec2(uv.x * 9.0, 0.4)) - 0.5) * 0.4);
		color = mix(color, vec3(0.84, 0.75, 0.62) * (0.88 + 0.22 * n(vec2(uv.x * 22.0, uv.y * 4.0))), cliff);
	}
	if (uv.x > 0.575 && uv.y <= shore && uv.y > shore - 0.006 - 0.003 * sin(TIME * 0.5 + uv.x * 30.0)) {
		color = mix(color, vec3(1.0), 0.7);
	}
	// The lighthouse: tapering, banded, with a lamp room under a red cap.
	vec2 tower = (uv - vec2(0.745, horizon + 0.042)) * vec2(0.85, 1.0);
	float wide = 0.0135 - tower.y * 0.045;
	if (tower.y > 0.0 && tower.y < 0.125 && abs(tower.x) < wide) {
		float band = step(0.5, fract(tower.y * 20.0));
		color = mix(vec3(0.98, 0.96, 0.92), vec3(0.85, 0.42, 0.38), band) * mix(1.03, 0.82, smoothstep(-wide, wide, tower.x));
	}
	if (tower.y >= 0.125 && tower.y < 0.129 && abs(tower.x) < 0.0125) {
		color = vec3(0.5, 0.42, 0.4);
	}
	if (tower.y >= 0.129 && tower.y < 0.144 && abs(tower.x) < 0.007) {
		color = vec3(1.0, 0.93, 0.66) * 1.1;
	}
	if (tower.y >= 0.144 && tower.y < 0.157 && abs(tower.x) < 0.0095 * (1.0 - (tower.y - 0.144) / 0.013)) {
		color = vec3(0.8, 0.36, 0.33);
	}
	// Two gulls.
	for (int k = 0; k < 2; k++) {
		vec2 g = (uv - vec2(0.24 + 0.09 * float(k) + 0.02 * sin(TIME * 0.05 + float(k)), 0.62 + 0.05 * float(k))) * vec2(0.85, 1.0);
		float flap = 0.35 + 0.25 * sin(TIME * 2.0 + float(k) * 2.0);
		float wing = abs(g.y - (abs(g.x) * flap - g.x * g.x * 14.0));
		if (abs(g.x) < 0.016) {
			color = mix(color, vec3(0.55, 0.56, 0.62), 0.8 * (1.0 - smoothstep(0.0012, 0.0026, wing)));
		}
	}
	// Unshaded: ALBEDO is the final colour. Above 1.0 it blooms softly.
	ALBEDO = color * brightness;
}
