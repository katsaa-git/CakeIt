shader_type spatial;
// Marks where a chosen piece is on the screen, without drawing anything, so
// the glow after it (piece_glow.gdshader) only shows around the piece.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
stencil_mode write, 7;

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
