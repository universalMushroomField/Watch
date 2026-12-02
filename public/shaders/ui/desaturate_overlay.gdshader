shader_type canvas_item;

// 拖动卡牌时覆盖可出牌区域；只做轻微降饱和与冷色蒙版，不显示文字。
uniform float amount : hint_range(0.0, 1.0) = 0.14;
uniform vec4 tint : source_color = vec4(0.45, 0.5, 0.56, 0.04);
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	vec4 screen = texture(screen_texture, SCREEN_UV);
	float gray = dot(screen.rgb, vec3(0.299, 0.587, 0.114));
	vec3 desaturated = mix(screen.rgb, vec3(gray), amount);
	COLOR = vec4(mix(desaturated, tint.rgb, tint.a), screen.a);
}
