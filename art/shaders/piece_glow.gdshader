shader_type spatial;
// A soft line of even width round a hovered or chosen piece.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;
stencil_mode read, compare_not_equal, 7;

uniform vec4 glow_color : source_color = vec4(1.0, 0.98, 0.94, 1.0);
// Width in pixels on a 1080-line screen.
uniform float width = 4.0;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec2 out_dir = (MODELVIEW_NORMAL_MATRIX * NORMAL).xy;
	float len = length(out_dir);
	if (len > 0.0001) {
		float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
		clip.xy += out_dir / len * vec2(1.0 / aspect, 1.0) * (width / 540.0) * clip.w;
	}
	// Judged a little nearer than it is, so the line is not lost in the
	// frosting the piece sits on.
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz -= normalize(view.xyz) * 0.09;
	vec4 nearer = PROJECTION_MATRIX * view;
	clip.z = nearer.z / nearer.w * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = glow_color.rgb;
	ALPHA = glow_color.a;
}
