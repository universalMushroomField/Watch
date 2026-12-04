shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform int block_texels : hint_range(1, 32, 1) = 8;
varying vec4 sprite_tint;

void vertex() {
	sprite_tint = COLOR;
}

void fragment() {
	vec2 size = vec2(textureSize(TEXTURE, 0));
	vec2 start = floor(UV * size / float(block_texels)) * float(block_texels);
	vec2 end = min(start + float(block_texels), size);
	ivec2 center = ivec2(min(floor((start + end) * 0.5), size - 1.0));
	vec4 sample_color = texelFetch(TEXTURE, center, 0);
	COLOR = vec4(sample_color.rgb * sprite_tint.rgb, sample_color.a) * sprite_tint.a;
}
