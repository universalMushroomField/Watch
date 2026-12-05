#include "res://public/shaders/include/viewport_edge_noise.gdshaderinc"

bool model_cell_missing(vec2 position, float time) {
    float span = 2.0 * min(breakup_bounds.z, breakup_bounds.w);
    if (span <= 0.0) { return false; }
    vec2 cell = floor((position - breakup_bounds.xy) / fragment_size);
    vec2 center = (cell + 0.5) * fragment_size;
    float radius = corner_radius * span;
    vec2 q = abs(center) - breakup_bounds.zw + radius;
    float inset = radius - length(max(q, vec2(0.0))) - min(max(q.x, q.y), 0.0);
    float width = breakup_width * span;
    float chance = 0.0;
    if (width > 0.0 && breakup_strength > 0.0 && inset < width) {
        chance = breakup_strength * (1.0 - smoothstep(0.0, width, inset));
    // Fade out the tips beyond the arc, keeping the transition pixelated.
        chance += (1.0 - chance) * breakup_strength * smoothstep(0.0, width * 0.4, -inset);
    }
    chance = mix(chance, 1.0, entrance_breakup);
    return entrance_breakup >= 1.0 || value_noise(cell + vec2(time * flow_speed, 0.0)) < chance;
}
