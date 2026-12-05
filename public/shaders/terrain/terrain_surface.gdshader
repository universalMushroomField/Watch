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

group_uniforms BoneSpikes;
/** 骨刺最大隆起高度（世界单位）。 */
uniform float spike_height : hint_range(0.2, 12.0, 0.05) = 6.0;
/** 骨刺间距（米）。 */
uniform float spike_spacing : hint_range(0.3, 3.0, 0.01) = 2.4;
/** 单根骨刺半径占间距的比例。 */
uniform float spike_radius : hint_range(0.2, 0.9, 0.01) = 0.62;
/** 硬边层数：骨刺高度按这个级数切台阶，越大台阶越细。 */
uniform int spike_bands : hint_range(1, 6, 1) = 3;
/** 刺心的随机偏移，打破规则网格。 */
uniform float spike_jitter : hint_range(0.0, 0.5, 0.01) = 0.26;
/** 单根骨刺的高度差异。 */
uniform float spike_variation : hint_range(0.0, 1.0, 0.01) = 0.45;
/** 骨刺群外半径；这批地点只在这个范围内长刺。 */
uniform float cluster_radius : hint_range(0.5, 6.0, 0.1) = 3.2;
/** 骨刺群完整强度半径，从这里向外快速收边。 */
uniform float cluster_inner_radius : hint_range(0.0, 3.0, 0.05) = 0.9;
/** 突起时间（秒）：骨刺从地表长到满高。 */
uniform float spike_rise_time : hint_range(0.05, 2.0, 0.01) = 0.35;
/** 收回时间（秒）：骨刺从满高退回地表。 */
uniform float spike_retract_time : hint_range(0.05, 2.0, 0.01) = 0.45;
/** 每批骨刺的随机种子；地图脚本换批时更新，刺心与高度会重新洗牌。 */
uniform float batch_seed = 0.0;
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

// 整批骨刺的时间包络：快速突起 → 停滞 → 快速收回。
float bone_batch_envelope() {
    if (batch_duration <= 0.001) {
        return 0.0;
    }
    // 起落时间只占整批的一小段，中间保持静止。
    float rise = clamp(spike_rise_time, 0.05, batch_duration * 0.3);
    float retract = clamp(spike_retract_time, 0.05, batch_duration * 0.3);
    float grow = smoothstep(0.0, rise, batch_age);
    float shrink = 1.0 - smoothstep(batch_duration - retract, batch_duration, batch_age);
    return grow * shrink;
}

// 单根骨刺的径向轮廓：硬边阶梯锥，中心最高，半径外直接归零。
float bone_spike_profile(vec2 delta, float variation) {
    float distance_to_tip = length(delta) / max(spike_radius, 0.05);
    if (distance_to_tip >= 1.0) {
        return 0.0;
    }
    float profile = 1.0 - distance_to_tip;
    // 量化成固定级数，台阶之间是硬折线，没有平滑过渡。
    float bands = max(float(spike_bands), 1.0);
    profile = floor(profile * bands) / bands;
    return profile * variation;
}

// 骨刺：每批在地图上挑几个地点，成簇的阶梯锥同时突起，停一会再收回。
float bone_relief(vec2 p) {
    float envelope = bone_batch_envelope();
    if (envelope <= 0.0) {
        return 0.0;
    }
    float spacing = max(spike_spacing, 0.15);
    vec2 grid = p / spacing;
    vec2 cell = floor(grid);
    float height = 0.0;
    for (int i = 0; i < source_count; i++) {
        float source_distance = length(p - effect_sources[i]);
        // 簇边缘快速收住，避免骨刺像一圈柔和的山包。
        float cluster = 1.0 - smoothstep(cluster_inner_radius, cluster_radius, source_distance);
        if (cluster <= 0.0001) {
            continue;
        }
        // 3×3 邻域足以覆盖单根刺的半径；刺心抖动后不会留下规则网格感。
        for (int y = -1; y <= 1; y++) {
            for (int x = -1; x <= 1; x++) {
                vec2 id = cell + vec2(float(x), float(y));
                // batch_seed 让每一批的刺心位置、粗细和高度都重新洗牌。
                vec2 jitter = vec2(
                        hash12(id + vec2(17.3, 5.1) + batch_seed * 3.1),
                        hash12(id + vec2(41.7, 29.4) + batch_seed * 1.7)) - 0.5;
                vec2 center = id + 0.5 + jitter * spike_jitter;
                float variation = mix(1.0 - spike_variation * 0.6, 1.0,
                        hash12(id + vec2(73.9, 11.2) + batch_seed * 2.3));
                height = max(height, bone_spike_profile(grid - center, variation) * cluster);
            }
        }
    }
    return height * envelope;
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
    return echo_region ? echo_relief(p) : bone_relief(p);
}

void vertex() {
    model_xz = VERTEX.xz;
    world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
    float h = relief(world_xz);
    if (h > 0.0) {
        if (echo_region) {
            // 脉冲环保留领地遮罩，避免沿地图边缘脉冲。
            vec2 nodes;
            vec2 dist = sqrt(territory_distances(world_xz, nodes));
            float occupied = (1.0 - smoothstep(0.0, region_radius, dist.x))
                    * smoothstep(0.0, region_radius, sqrt(nodes.y) - sqrt(nodes.x));
            VERTEX.y += h * occupied * 0.48;
        } else {
            // 骨刺只按批次地点长，不再叠领地遮罩。
            VERTEX.y += h * spike_height;
        }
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
    float ridge = relief(world_xz);
    if (echo_region) {
        ridge *= biological * (1.0 - human);
    }
    vec3 surface_color;
    if (echo_region) {
        palette_row = mix(palette_row, 3.0, ridge);
        float tip_glow = smoothstep(0.55, 0.95, ridge);
        palette_row = mix(palette_row, 4.3, tip_glow * 0.28);
        // 脉冲环仍按 relief 的坡度做明暗。
        vec3 tangent_x = dFdx(VERTEX);
        vec3 tangent_y = dFdy(VERTEX);
        vec3 u = cross(tangent_y, NORMAL);
        vec3 v = cross(NORMAL, tangent_x);
        float det = dot(tangent_x, u);
        NORMAL = normalize(NORMAL - sign(det) * (dFdx(ridge) * u + dFdy(ridge) * v)
                * 0.38 / max(abs(det), 0.000001));
        surface_color = region_color(0, palette_row);
    } else {
        // 骨刺只抬高几何、压平法线；颜色沿用原地表区域色，不额外染色。
        float bone = smoothstep(0.0, 0.06, ridge);
        vec3 up_normal = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
        NORMAL = normalize(mix(NORMAL, up_normal, bone));
        surface_color = region_color(0, palette_row);
    }
    ALBEDO = vec3(1.0);
    EMISSION = surface_color;
}

void light() {
    float illumination = clamp(dot(NORMAL, LIGHT) * ATTENUATION, 0.0, 1.0);
    // Reserve the brightest palette entries for markers over the terrain.
    int band = min(int(illumination * 4.5), 4);
    DIFFUSE_LIGHT += region_color(band, palette_row) - region_color(0, palette_row);
}
