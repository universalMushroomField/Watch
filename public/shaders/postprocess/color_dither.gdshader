shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D composed_view : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D palette_mask : hint_default_black, repeat_disable, filter_nearest;
uniform int color_levels : hint_range(2, 64) = 12;
uniform int cell_pixels : hint_range(1, 8) = 1;
uniform float strength : hint_range(0.0, 1.0, 0.01) = 0.75;

// The two bit planes compose a repeating 4 x 4 Bayer threshold tile.
int bayer_digit(ivec2 bits) {
	return 2 * (bits.x ^ bits.y) + bits.y;
}

void fragment() {
	vec4 source = textureLod(composed_view, SCREEN_UV, 0.0);
	ivec2 cell = ivec2(FRAGCOORD.xy) / cell_pixels;
	int rank = 4 * bayer_digit(cell & ivec2(1)) + bayer_digit((cell >> ivec2(1)) & ivec2(1));
	float threshold = (float(rank) + 0.5) / 16.0;
	float steps = float(color_levels - 1);
	vec3 scaled = clamp(source.rgb, vec3(0.0), vec3(1.0)) * steps;
	vec3 quantized = (floor(scaled) + step(vec3(threshold), fract(scaled))) / steps;
	ivec3 bucket = ivec3(round(clamp(source.rgb, vec3(0.0), vec3(1.0)) * 255.0)) >> ivec3(3);
	vec2 mask_uv = (vec2(ivec2(bucket.z * 32 + bucket.x, bucket.y)) + 0.5) / vec2(1024.0, 32.0);
	float protected_color = texture(palette_mask, mask_uv).r;
	COLOR = vec4(mix(source.rgb, quantized, strength * (1.0 - protected_color)), source.a);
}
