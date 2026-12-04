// 旗帜布料：在顶点阶段把旗面推出世界 Z 轴，形成由旗杆向外逐渐增强的飘动。
// 颜色取自 public/color_base.tres：暗红 16 号、旗杆 10 号。
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

group_uniforms Cloth;
uniform vec4 cloth_color : source_color = vec4(0.396078, 0.156863, 0.219608, 1.0);
uniform float wave_amplitude = 0.16;
uniform float wave_speed = 1.65;
/** 旗面局部 X 的左右边界；左边界贴旗杆，位移从 0 渐增到 1。 */
uniform vec2 cloth_span = vec2(-0.011, 0.011);

void vertex() {
	float edge = smoothstep(cloth_span.x, cloth_span.y, VERTEX.x);
	float phase = VERTEX.z * 26.0 + TIME * wave_speed;
	float wave = sin(phase + VERTEX.x * 18.0) * wave_amplitude;
	float ripple = sin(phase * 1.7 + VERTEX.x * 52.0) * wave_amplitude * 0.28;
	vec4 world = MODEL_MATRIX * vec4(VERTEX, 1.0);
	world.z += (wave + ripple) * edge;
	VERTEX = (inverse(MODEL_MATRIX) * world).xyz;
}

void fragment() {
	ALBEDO = cloth_color.rgb;
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
	SPECULAR = 0.2;
	BACKLIGHT = cloth_color.rgb * 0.12;
}
