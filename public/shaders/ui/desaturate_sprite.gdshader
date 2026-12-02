shader_type canvas_item;

// 目标卡拖到敌人身上时，只降低该敌人的饱和度。
uniform float amount : hint_range(0.0, 1.0) = 0.25;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float gray = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(tex.rgb, vec3(gray), amount), tex.a);
}
