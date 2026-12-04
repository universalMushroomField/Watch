// 活性晶珀的宝石材质。
//
// 结构参考 Giancarlo Niccolai 的 Refractive_Transparent（MIT）：
// 保留其“透明度 + Fresnel 边缘 + 内部深度色 + 折射感”的组织方式，
// 但去掉了本图标用不到的 triplanar/贴图依赖，改为世界空间噪声与
// 低多边形法线驱动的琥珀色折射，避免在透明 SubViewport 中读取屏幕纹理。
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_lambert, specular_schlick_ggx;

#include "res://public/shaders/include/noise_3d.gdshaderinc"

group_uniforms Amber;
uniform vec4 amber_color : source_color = vec4(0.72, 0.24, 0.055, 1.0);
uniform vec4 amber_light : source_color = vec4(1.0, 0.64, 0.21, 1.0);
uniform vec4 amber_deep : source_color = vec4(0.20, 0.025, 0.008, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.66;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float smoothness : hint_range(0.0, 1.0) = 0.94;

group_uniforms Internal;
uniform vec4 vein_color : source_color = vec4(1.0, 0.73, 0.28, 1.0);
uniform float vein_scale = 3.2;
uniform float vein_strength : hint_range(0.0, 1.0) = 0.42;
uniform float inner_glow : hint_range(0.0, 4.0) = 0.62;
uniform float shimmer_speed = 0.08;

group_uniforms Fresnel;
uniform vec4 fresnel_color : source_color = vec4(1.0, 0.73, 0.30, 1.0);
uniform float fresnel_border = 3.0;
uniform float fresnel_power = 0.55;

void fragment() {
	vec3 smooth_normal = normalize(NORMAL);
	vec3 face_normal = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(face_normal, smooth_normal) < 0.0) {
		face_normal = -face_normal;
	}
	vec3 n = face_normal;
	vec3 view = normalize(VIEW);
	vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;

	float facing = clamp(dot(n, view), 0.0, 1.0);
	float rim = pow(1.0 - facing, fresnel_border);
	float facet = 0.5 + 0.5 * dot(world_normal, normalize(vec3(-0.28, 0.86, 0.43)));

	// 从正面到侧面渐变：薄处偏亮，厚处偏深。
	vec3 color = mix(amber_light.rgb, amber_color.rgb, smoothstep(0.0, 0.55, rim));
	color = mix(color, amber_deep.rgb, smoothstep(0.18, 0.95, 1.0 - facing) * 0.72);
	color = mix(color, amber_light.rgb, facet * 0.12);

	// 内部缓慢流动的琥珀纹路；只用世界空间噪声，不依赖 UV。
	vec3 noise_pos = world_pos * vein_scale + vec3(0.0, TIME * shimmer_speed, 0.0);
	float vein = smoothstep(0.48, 0.76, noise_fbm_3d(noise_pos));
	float vein_core = smoothstep(0.62, 0.92, noise_fbm_3d(noise_pos * 2.1 + 3.0));
	color += vein_color.rgb * vein * vein_strength;
	color += vein_color.rgb * vein_core * vein_strength * 0.45;

	// 低多边形切面上的锐利反光与零星闪点，避免整体只是一团橙色透明体。
	vec3 key_dir = normalize(vec3(-0.42, 0.82, 0.48));
	float facet_light = pow(max(dot(world_normal, key_dir), 0.0), 22.0);
	float sparkle = smoothstep(0.86, 0.98, noise_fbm_3d(world_pos * 9.0 + 11.0));
	color += vec3(1.0, 0.82, 0.48) * (facet_light * 0.58 + sparkle * 0.55);

	// 宝石边缘的 Fresnel 高光，中心保持深琥珀色。
	float edge = pow(rim, fresnel_power);
	color = mix(color, fresnel_color.rgb, edge * 0.72);
	float glow = inner_glow * (0.35 + 0.65 * vein);
	vec3 emission = color * glow + fresnel_color.rgb * edge * 0.55
			+ vein_color.rgb * vein_core * inner_glow * 0.55
			+ vec3(1.0, 0.82, 0.48) * facet_light * 0.5;

	ALBEDO = color;
	ALPHA = clamp(opacity + edge * 0.24 + vein * 0.04, 0.0, 0.97);
	EMISSION = emission;
	METALLIC = metallic;
	ROUGHNESS = 1.0 - smoothness;
	NORMAL = n;
	SPECULAR = 0.82;
	AO = 1.0;
}
