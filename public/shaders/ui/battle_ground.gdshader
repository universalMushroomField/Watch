shader_type canvas_item;

uniform vec4 center_color : source_color = vec4(0.443137, 0.384314, 0.415686, 1.0);
uniform vec4 middle_color : source_color = vec4(0.286275, 0.258824, 0.290196, 1.0);
uniform vec4 edge_color : source_color = vec4(0.169, 0.125, 0.180, 1.0);
uniform float center_y = 0.6;
uniform vec2 radius = vec2(0.46, 0.14);
uniform float pixel_size = 6.0;

void fragment() {
	vec2 screen_size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 pixel = (floor(FRAGCOORD.xy / pixel_size) + vec2(0.5)) * pixel_size;
	vec2 delta = (pixel / screen_size - vec2(0.5, center_y)) / radius;
	float distance_from_center = length(delta);
	if (distance_from_center >= 1.0) { discard; }
	vec4 ground = distance_from_center < 0.45 ? center_color : (distance_from_center < 0.75 ? middle_color : edge_color);
	ground.a = distance_from_center > 0.94 ? 0.35 : (distance_from_center > 0.86 ? 0.55 : 0.78);
	COLOR = ground;
}
