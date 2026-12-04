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
uniform float breakup_width : hint_range(0.0, 0.5, 0.01) = 0.12;
uniform float corner_radius : hint_range(0.0, 0.5, 0.01) = 0.22;
uniform float breakup_strength : hint_range(0.0, 1.0, 0.01) = 0.85;
uniform float fragment_size : hint_range(0.05, 2.0, 0.05) = 0.32;
uniform float flow_speed : hint_range(0.0, 3.0, 0.05) = 0.25;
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

group_uniforms Ferrofluid;
/** 尖度指数。越大，刺尖越窄、越尖。 */
uniform float spike_sharpness : hint_range(1.0, 10.0, 0.1) = 4.0;
/** 刺簇密度。越大，刺的间距越小、数量越多。 */
uniform float cluster_density : hint_range(0.5, 4.0, 0.05) = 2.0;
/** 刺簇外半径；越小，刺簇越集中。 */
uniform float cluster_radius : hint_range(0.5, 8.0, 0.1) = 4.0;
/** 刺簇核心半径；从该半径开始向外衰减。 */
uniform float cluster_inner_radius : hint_range(0.0, 4.0, 0.05) = 0.8;
/** 刺峰最大隆起高度。 */
uniform float spike_height : hint_range(0.2, 4.0, 0.05) = 3.6;
/** 磁体在刺簇内的移动速度（弧度/秒）。 */
uniform float magnet_speed : hint_range(0.0, 4.0, 0.05) = 0.9;
/** 每根刺伸缩的角速度，越大刺出/收回越快。 */
uniform float spike_growth_speed : hint_range(0.1, 8.0, 0.1) = 3.2;
/** 刺高度均值占 spike_height 的比例。 */
uniform float spike_height_average : hint_range(0.0, 1.2, 0.01) = 0.68;
/** 每根刺围绕均值上下浮动的幅度。 */
uniform float spike_height_swing : hint_range(0.0, 0.6, 0.01) = 0.28;
/** 刺尖位置的横向抖动，打破规则网格。 */
uniform float spike_jitter : hint_range(0.0, 0.5, 0.01) = 0.24;
/** 单根刺的高度差异。 */
uniform float spike_variation : hint_range(0.0, 0.8, 0.01) = 0.45;
/** 刺簇底部液体层的高度比例。 */
uniform float base_height : hint_range(0.0, 0.6, 0.01) = 0.22;
/** 磁场扰动造成的刺簇形变幅度。 */
uniform float spike_warp : hint_range(0.0, 0.6, 0.01) = 0.16;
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

// 磁流体刺簇：抖动的近邻格点 + 指数尖端 + 平滑液体底层。
float ferrofluid_relief(vec2 p) {
    float height = 0.0;
    float spacing = 2.6 / max(cluster_density, 0.1);
    float sharp_falloff = exp(-spike_sharpness);
    float profile_norm = max(1.0 - sharp_falloff, 0.0001);

    for (int i = 0; i < source_count; i++) {
        // 磁体在节点附近缓慢游走；速度越高，刺簇整体移动越明显。
        float magnet_phase = batch_age * magnet_speed + float(i) * 2.39996;
        vec2 magnet = effect_sources[i] + vec2(
                sin(magnet_phase) * cluster_radius * 0.18,
                cos(magnet_phase * 0.83 + 1.7) * cluster_radius * 0.16);
        vec2 d = p - magnet;
        float phase = float(i) * 2.39996;
        float source_distance = length(d);
        float envelope = 1.0 - smoothstep(cluster_inner_radius, cluster_radius, source_distance);
        if (envelope <= 0.0001) {
            continue;
        }

        // 轻微的磁场扰动让整簇缓慢呼吸，但不破坏尖峰。
        vec2 q = d;
        q += spike_warp * vec2(
                sin(q.y * 1.35 + batch_age * 0.75 + phase),
                cos(q.x * 1.17 - batch_age * 0.62 + phase));

        float base = base_height * envelope
                * (0.78 + 0.22 * value_noise(q * 0.45 + vec2(batch_age * 0.15, -batch_age * 0.11)));
        base += 0.035 * sin(source_distance * 2.1 - batch_age * 1.7 + phase) * envelope;
        base = max(base, 0.0);

        vec2 grid = q / spacing;
        vec2 cell = floor(grid);
        float spike = 0.0;

        // 3×3 邻域足以覆盖单根刺的半径；中心抖动后不会留下规则网格感。
        for (int y = -1; y <= 1; y++) {
            for (int x = -1; x <= 1; x++) {
                vec2 id = cell + vec2(float(x), float(y));
                vec2 jitter = vec2(hash12(id + vec2(17.3, 5.1)),
                        hash12(id + vec2(41.7, 29.4))) - 0.5;
                vec2 center = id + 0.5 + jitter * spike_jitter;
                float distance_to_tip = length(grid - center) / 0.68;
                if (distance_to_tip >= 1.0) {
                    continue;
                }

                // 指数尖端：中心最高，半径外归零，指数越大越尖。
                float profile = (exp(-spike_sharpness * distance_to_tip) - sharp_falloff) / profile_norm;
                profile = max(profile, 0.0);
                float variation = mix(1.0 - spike_variation * 0.45, 1.0 + spike_variation * 0.45,
                        hash12(id + vec2(73.9, 11.2)));
                float cell_phase = hash12(id + vec2(29.1, 87.4)) * 6.2831853;
                float growth = sin(batch_age * spike_growth_speed + cell_phase + phase);
                float target_height = spike_height_average * variation + spike_height_swing * growth;
                target_height = clamp(target_height, 0.0, 1.2);
                spike = max(spike, profile * target_height);
            }
        }

        // 底层液体填满刺间空隙，尖峰叠加在液体层上。
        height = max(height, envelope * (base + (1.0 - base) * spike));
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
    return echo_region ? echo_relief(p) : ferrofluid_relief(p);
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
        VERTEX.y += h * occupied * (echo_region ? 0.48 : spike_height);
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
    float ridge = relief(world_xz) * biological * (1.0 - human);
    palette_row = mix(palette_row, echo_region ? 3.0 : 3.8, ridge);
    float tip_glow = echo_region ? 0.0 : smoothstep(0.55, 0.95, ridge);
    palette_row = mix(palette_row, 4.3, tip_glow * 0.28);
    // Small peaks between mesh vertices still catch light on the rising flank.
    vec3 tangent_x = dFdx(VERTEX);
    vec3 tangent_y = dFdy(VERTEX);
    vec3 u = cross(tangent_y, NORMAL);
    vec3 v = cross(NORMAL, tangent_x);
    float det = dot(tangent_x, u);
    NORMAL = normalize(NORMAL - sign(det) * (dFdx(ridge) * u + dFdy(ridge) * v)
            * (echo_region ? 0.38 : 1.1) / max(abs(det), 0.000001));
    ALBEDO = vec3(1.0);
    EMISSION = region_color(0, palette_row);
}

void light() {
    float illumination = clamp(dot(NORMAL, LIGHT) * ATTENUATION, 0.0, 1.0);
    // Reserve the brightest palette entries for markers over the terrain.
    int band = min(int(illumination * 4.5), 4);
    DIFFUSE_LIGHT += region_color(band, palette_row) - region_color(0, palette_row);
}
