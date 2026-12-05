shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
// Five light bands. Rows run from explored (0) through neutral (2) to biological (5).
uniform sampler2D region_palette : source_color, filter_linear, repeat_disable;
uniform float region_radius : hint_range(0.1, 8.0, 0.1) = 1.8;
uniform float root_reach : hint_range(0.0, 24.0, 0.25) = 12.0;
uniform float root_spacing : hint_range(1.0, 8.0, 0.1) = 3.8;
// Row 0 stores world XZ endpoints; row 1 stores the team. Isolated nodes have coincident endpoints.
uniform sampler2D region_spans : filter_nearest, repeat_disable;
uniform int region_span_count = 0;
varying vec2 world_xz;
varying float palette_row;
varying vec2 model_xz;
group_uniforms ModelBreakup;
// Local XZ center and half extents of the terrain source mesh.
uniform vec4 breakup_bounds = vec4(0.0);
// Band width and corner radius as fractions of the shorter model dimension.
uniform float breakup_width : hint_range(0.0, 0.5, 0.01) = 0.02;
uniform float corner_radius : hint_range(0.0, 0.5, 0.01) = 0.17;
uniform float breakup_strength : hint_range(0.0, 1.0, 0.01) = 0.85;
uniform float fragment_size : hint_range(0.05, 2.0, 0.05) = 0.15;
uniform float flow_speed : hint_range(0.0, 3.0, 0.05) = 0.8;
uniform float entrance_breakup : hint_range(0.0, 1.0) = 0.0;
group_uniforms;
#include "res://public/shaders/terrain/terrain_surface.gdshaderinc"

vec3 region_color(int band, float row) {
    // Sample the center of each light band, but blend neighboring territory colors.
    vec2 uv = (vec2(float(band), row) + 0.5) / vec2(textureSize(region_palette, 0));
    return textureLod(region_palette, uv, 0.0).rgb;
}

// 在边带内比较覆盖率与流动噪声，保留的白模片元接受光照和补光。
// Bent cell boundaries form continuous filaments with three-way junctions.
float root_edge_distance(vec2 position) {
    vec2 p = position / root_spacing;
    p += 0.27 * sin(p.yx * 2.3) + 0.11 * sin(p.yx * 4.7 + 1.3);
    vec2 closest = vec2(8.0);
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 offset = vec2(float(x), float(y));
            vec2 id = floor(p) + offset;
            vec2 jitter = fract(sin(vec2(dot(id, vec2(127.1, 311.7)),
                    dot(id, vec2(269.5, 183.3)))) * 4375.5);
            vec2 delta = offset + 0.25 + 0.5 * jitter - fract(p);
            float d = dot(delta, delta);
            closest = vec2(min(closest.x, d), min(closest.y, max(closest.x, d)));
        }
    }
    return closest.y - closest.x;
}

group_uniforms Wave;
/** 三角网格边长（米）：每格方形按对角线切成两个三角形。 */
uniform float wave_cell_size : hint_range(0.08, 1.2, 0.01) = 0.8;
/** 扩散速度（米/秒）。 */
uniform float wave_speed : hint_range(0.5, 6.0, 0.1) = 2.2;
/** 波的角频率。 */
uniform float wave_frequency : hint_range(0.5, 6.0, 0.1) = 2.4;
/** 波峰锐度。 */
uniform float wave_sharpness : hint_range(1.0, 8.0, 0.1) = 3.0;
/** 扩散半径（米）。 */
uniform float wave_radius : hint_range(2.0, 16.0, 0.1) = 8.0;
/** 波峰顶点抬升高度。 */
uniform float wave_height : hint_range(0.0, 1.0, 0.01) = 0.4;
/** 百人斩过渡色在色板里的行号。 */
uniform float wave_palette_row : hint_range(0.0, 5.0, 0.1) = 2.0;
group_uniforms;
group_uniforms Echo;
/** 地表 XZ 平面上每个方形像素的边长。 */
uniform float pulse_pixel_size : hint_range(0.1, 0.8, 0.01) = 0.32;
group_uniforms;
uniform bool echo_region = false;
uniform int source_count = 0;
uniform vec2 effect_sources[6];
uniform float batch_age = 0.0;
uniform float batch_duration = 8.0;

vec2 territory_distances(vec2 p, out vec2 node_distance) {
    vec2 nearest = vec2(1e20);
    node_distance = vec2(1e20);
    bool inside = false;
    for (int i = 0; i < region_span_count; i++) {
        vec4 span = texelFetch(region_spans, ivec2(i, 0), 0);
        vec2 axis = span.zw - span.xy;
        vec2 offset = p - span.xy;
        float along = clamp(dot(offset, axis) / max(dot(axis, axis), 0.00001), 0.0, 1.0);
        offset -= along * axis;
        vec3 metadata = texelFetch(region_spans, ivec2(i, 1), 0).rgb;
        int team = int(metadata.r);
        float d2 = dot(offset, offset);
        nearest[team] = min(nearest[team], d2);
        if (metadata.g < 0.5) {
            node_distance[team] = min(node_distance[team], d2);
        } else {
            if ((span.y > p.y) != (span.w > p.y)) {
                float crossing = span.x + (p.y - span.y) * axis.x / axis.y;
                if (p.x < crossing) { inside = !inside; }
            }
            if (metadata.b > 0.5) {
                if (inside) { nearest[team] = 0.0; }
                inside = false;
            }
        }
    }
    return nearest;
}

// 方形网格按对角线切成两个三角形，返回当前三角形中心：整块三角形同高同色。
vec2 triangle_cell_center(vec2 p, float size) {
    float cell_size = max(size, 0.05);
    vec2 grid = p / cell_size;
    vec2 cell = floor(grid);
    vec2 local = fract(grid);
    vec2 centroid = (local.x + local.y >= 1.0)
            ? vec2(2.0 / 3.0, 2.0 / 3.0)
            : vec2(1.0 / 3.0, 1.0 / 3.0);
    return (cell + centroid) * cell_size;
}

// 百人斩扩散波：和喉舌一样从批次地点向外扩，但采样点落在三角形中心。
float wave_relief(vec2 p) {
    if (batch_duration <= 0.001) {
        return 0.0;
    }
    float life = smoothstep(0.0, 0.65, batch_age)
            * smoothstep(0.0, 1.2, batch_duration - batch_age);
    if (life <= 0.0) {
        return 0.0;
    }
    vec2 sample_point = triangle_cell_center(p, wave_cell_size);
    float height = 0.0;
    for (int i = 0; i < source_count; i++) {
        float radius = length(sample_point - effect_sources[i]);
        float travel = batch_age * wave_speed - radius;
        float ridge = pow(max(0.0, cos(travel * wave_frequency)), wave_sharpness);
        height = max(height, ridge * smoothstep(-0.3, 0.4, travel)
                * (1.0 - smoothstep(wave_radius * 0.35, wave_radius, radius)) * life);
    }
    return height;
}

// 脉冲环：保留原有小方形像素逻辑，不做改动。
float echo_relief(vec2 p) {
    p = (floor(p / pulse_pixel_size) + 0.5) * pulse_pixel_size;
    float height = 0.0;
    for (int i = 0; i < source_count; i++) {
        vec2 d = p - effect_sources[i];
        float radius = length(d);
        float travel = batch_age * 2.5 - radius;
        float ridge = pow(max(0.0, cos(travel * 2.4)), 3.0);
        float life = smoothstep(0.0, 0.65, batch_age) * smoothstep(0.0, 1.2, batch_duration - batch_age);
        height = max(height, ridge * smoothstep(-0.3, 0.4, travel)
                * (1.0 - smoothstep(3.0, 9.0, radius)) * life);
    }
    return height;
}

float relief(vec2 p) {
    return echo_region ? echo_relief(p) : wave_relief(p);
}

void vertex() {
    model_xz = VERTEX.xz;
    world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
    float h = relief(world_xz);
    if (h > 0.0) {
        vec2 nodes;
        vec2 dist = sqrt(territory_distances(world_xz, nodes));
        float occupied = (1.0 - smoothstep(0.0, region_radius, dist.x))
                * smoothstep(0.0, region_radius, sqrt(nodes.y) - sqrt(nodes.x));
        VERTEX.y += h * occupied * (echo_region ? 0.48 : wave_height);
    }
}

void fragment() {
    if (model_cell_missing(model_xz, TIME)) {
        discard;
    }

    vec2 node_distance;
    vec2 nearest = territory_distances(world_xz, node_distance);
    vec2 dist = sqrt(nearest);
    float human = 1.0 - smoothstep(region_radius * 0.35, region_radius, dist.y);
    float biological = 1.0 - smoothstep(0.0, region_radius, dist.x);
    if (dist.x > 0.0 && dist.x < region_radius + root_reach && root_reach > 0.0) {
        float clearance = smoothstep(0.0, region_radius * 2.0, dist.y - dist.x);
        float reach = region_radius + root_reach * clearance;
        float taper = 1.0 - smoothstep(0.0, reach, dist.x);
        float edge = root_edge_distance(world_xz);
        float trunk = 1.0 - smoothstep(0.016, 0.21, edge);
        float fine_edge = root_edge_distance(world_xz * 2.1 + vec2(7.3, 2.9));
        float branch = 1.0 - smoothstep(0.012, 0.18, fine_edge);
        branch *= 0.85 * (1.0 - smoothstep(0.22, 0.78, edge));
        biological = max(biological, max(trunk, branch) * taper * clearance);
    }
    float overlap = 1.0 - smoothstep(0.0, region_radius, max(dist.x, dist.y));
    if (overlap > 0.0) {
        float front = sqrt(node_distance.y) - sqrt(node_distance.x);
        biological *= mix(1.0, smoothstep(0.0, region_radius, front), overlap);
        human *= mix(1.0, smoothstep(0.0, region_radius, -front), overlap);
    }
    // Stable patches of thinner growth reveal the darker moss beneath the core.
    float growth = value_noise(world_xz * 0.26);
    biological -= 0.30 * smoothstep(0.55, 1.0, biological) * smoothstep(0.20, 0.80, growth);
    palette_row = 2.0 + 3.0 * biological - 2.0 * human;
    vec3 base_color = region_color(0, palette_row);
    float ridge = relief(world_xz) * biological * (1.0 - human);
    vec3 surface_color;
    if (echo_region) {
        palette_row = mix(palette_row, 3.0, ridge);
        float tip_glow = smoothstep(0.55, 0.95, ridge);
        palette_row = mix(palette_row, 4.3, tip_glow * 0.28);
        surface_color = region_color(0, palette_row);
    } else {
        // 百人斩：波峰取过渡色的中间受光档，在红色核心上也能看清。
        float wave_mask = clamp(ridge * 2.5, 0.0, 1.0);
        vec3 wave_color = region_color(2, wave_palette_row);
        surface_color = mix(base_color, wave_color, wave_mask);
        palette_row = mix(palette_row, wave_palette_row, wave_mask);
    }
    // 两种波都按 relief 的坡度做明暗。
    vec3 tangent_x = dFdx(VERTEX);
    vec3 tangent_y = dFdy(VERTEX);
    vec3 u = cross(tangent_y, NORMAL);
    vec3 v = cross(NORMAL, tangent_x);
    float det = dot(tangent_x, u);
    NORMAL = normalize(NORMAL - sign(det) * (dFdx(ridge) * u + dFdy(ridge) * v)
            * 0.38 / max(abs(det), 0.000001));
    ALBEDO = vec3(1.0);
    EMISSION = surface_color;
}

void light() {
    float illumination = clamp(dot(NORMAL, LIGHT) * ATTENUATION, 0.0, 1.0);
    // Reserve the brightest palette entries for markers over the terrain.
    int band = min(int(illumination * 4.5), 4);
    DIFFUSE_LIGHT += region_color(band, palette_row) - region_color(0, palette_row);
}
