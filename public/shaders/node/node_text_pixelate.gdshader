shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled;

uniform sampler2D glyph : source_color, filter_linear, repeat_disable;
uniform int pixel_size : hint_range(1, 8) = 3;

void vertex() {
	mat4 facing = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * facing * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0., 0., 0.),
		vec4(0., length(MODEL_MATRIX[1].xyz), 0., 0.),
		vec4(0., 0., length(MODEL_MATRIX[2].xyz), 0.), vec4(0., 0., 0., 1.));
}

void fragment() {
	float block = float(pixel_size);
	vec2 delta = floor(FRAGCOORD.xy / block) * block + floor(block * 0.5) + 0.5 - FRAGCOORD.xy;
	vec2 uv = UV + dFdx(UV) * delta.x + dFdy(UV) * delta.y;
	vec4 ink = texture(glyph, uv);
	ALBEDO = ink.rgb;
	ALPHA = ink.a;
}
