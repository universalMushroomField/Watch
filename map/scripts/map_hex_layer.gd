## 将六边形顶点网络投放到地形和交互平面。
class_name MapHexLayer
extends Node3D

const SQRT3 := 1.7320508075688772
const PATH_LIFT := 0.035
## 悬停路径比基础折线再抬高一点，避免两层线在斜视时穿插闪烁。
const HOVER_PATH_LIFT := 0.012
## 玩家所在节点标签上下浮动的幅度与速度。
const LABEL_BOB_HEIGHT := 0.07
const LABEL_BOB_SPEED := 3.2
const ATTACHMENT_PATH := preload("res://map/templates/path/attachment_path.tscn")
const INTERACTION_PATH := preload("res://map/templates/path/interaction_path.tscn")
const HOVER_PATH := preload("res://map/templates/path/hover_path.tscn")
const VERTICAL_TRIM := preload("res://map/templates/path/vertical_trim.tscn")
const HIGHLIGHT := preload("res://map/templates/node/highlight.tscn")

const LOCATION_SCENE := preload("res://map/templates/node/location.tscn")


## 地形网格，用来读取地表高度。
@export var terrain: MeshInstance3D
## 相机，用来计算可视范围。
@export var camera: Camera3D
## 六边形节点的父节点，留空时自动创建。
@export var tiles_root: Node3D
var run: MapRun
var layout: HexLayout

var _locations: Dictionary[int, MapLocation] = {}
var _hover_id := -1
## 选点模式下唯一能被拾取、被点亮的节点编号；为空表示普通的「只能走去相邻节点」模式。
var _pick_ids: Array[int] = []
var _surface := MapSurfaceSampler.new()
var _board_offset := Vector2.ZERO
var _board_angle := 0.0
var _zoom_height_blend := 0.0
var _path_view_depth := Vector3.BACK
var _interaction_plane := 0.0
var _attachment_paths: MapPath
var _interaction_paths: MapPath
var _hover_attached_path: MapPath
var _hover_plane_path: MapPath
var _vertical_trim: MapPath
var _paths: Array[PackedVector3Array] = []
## 悬停节点时额外画出的「走过去」路径。
var _hover_paths: Array[PackedVector3Array] = []
var _effect_rng := RandomNumberGenerator.new()
var _source_ids: Array[int] = []
var _batch_age := 0.0
var _batch_duration := 0.0
var _bob_time := 0.0
var entrance_active := false
var _entrance_time := 3.0
var _entrance_path_progress := 1.0
var _entrance_aux := {}
var _entrance_markers := {}
var _entrance_fog_visible := false

signal entrance_finished

## 地形碎裂完成后，节点弹出、路径连接和标签淡入按这个倍数加速。
const ENTRANCE_SPEED := 3.0
const ENTRANCE_TERRAIN_TIME := 1.38
const NODE_GROW_TIME := 0.27
const PATH_DRAW_TIME := 0.65
const AUX_FADE_TIME := 0.5
const ENTRANCE_GUIDE_DELAY := NODE_GROW_TIME + PATH_DRAW_TIME
const ENTRANCE_TOTAL := ENTRANCE_TERRAIN_TIME \
		+ (NODE_GROW_TIME + PATH_DRAW_TIME + AUX_FADE_TIME) / ENTRANCE_SPEED


## 入场动画统一的先快后慢曲线（cubic ease-out）：开头推进快，收尾逐渐变慢。
static func ease_out(value: float) -> float:
	var t := clampf(value, 0.0, 1.0)
	var inverse := 1.0 - t
	return 1.0 - inverse * inverse * inverse

func play_entrance() -> void:
	if terrain == null or run == null:
		return
	if entrance_active:
		_finish_entrance()
	entrance_active = true
	_entrance_time = 0.0
	_entrance_aux.clear()
	_entrance_markers.clear()
	for location in _locations.values():
		location.visible = false
		for parent in [location.attachment, location.interaction]:
			for child in parent.get_children():
				if child is Node3D and child.name == "Marker":
					_entrance_markers[child] = child.scale
				elif child is Sprite3D or child is Label3D:
					_entrance_aux[child] = child.modulate.a
				elif child is GeometryInstance3D:
					_entrance_aux[child] = child.transparency
	var fog := terrain.get_node_or_null("ParticleFog") as Node3D
	if fog != null:
		_entrance_fog_visible = fog.visible
		fog.hide()
	_tick_entrance(0.0)


func _tick_entrance(delta: float) -> void:
	_entrance_time = minf(_entrance_time + delta, ENTRANCE_TOTAL)
	var material := terrain.material_override as ShaderMaterial
	if material != null:
		material.set_shader_parameter("entrance_breakup", 1.0 - smoothstep(0.0, ENTRANCE_TERRAIN_TIME, _entrance_time))
	for location in _locations.values():
		location.visible = _entrance_time >= ENTRANCE_TERRAIN_TIME
	# 地形碎裂结束后，后续阶段按 3 倍速推进，并用先快后慢的曲线收尾。
	var reveal_time := maxf(_entrance_time - ENTRANCE_TERRAIN_TIME, 0.0) * ENTRANCE_SPEED
	var node_light := ease_out(reveal_time / NODE_GROW_TIME)
	for marker in _entrance_markers:
		if is_instance_valid(marker):
			marker.scale = _entrance_markers[marker] * node_light
	_entrance_path_progress = ease_out((reveal_time - NODE_GROW_TIME) / PATH_DRAW_TIME)
	_update_paths()
	if is_instance_valid(_vertical_trim):
		_vertical_trim.visible = reveal_time >= ENTRANCE_GUIDE_DELAY
	var auxiliary := ease_out((reveal_time - ENTRANCE_GUIDE_DELAY) / AUX_FADE_TIME)
	for child in _entrance_aux:
		if is_instance_valid(child):
			if child is Sprite3D or child is Label3D:
				child.modulate.a = _entrance_aux[child] * auxiliary
			else:
				child.transparency = lerpf(1.0, _entrance_aux[child], auxiliary)
	if reveal_time >= ENTRANCE_GUIDE_DELAY + AUX_FADE_TIME:
		_finish_entrance()
		entrance_finished.emit()


func _finish_entrance() -> void:
	entrance_active = false
	var material := terrain.material_override as ShaderMaterial
	if material != null:
		material.set_shader_parameter("entrance_breakup", 0.0)
	for marker in _entrance_markers:
		if is_instance_valid(marker):
			marker.scale = _entrance_markers[marker]
	for child in _entrance_aux:
		if is_instance_valid(child):
			if child is Sprite3D or child is Label3D:
				child.modulate.a = _entrance_aux[child]
			else:
				child.transparency = _entrance_aux[child]
	_entrance_aux.clear()
	_entrance_markers.clear()
	var fog := terrain.get_node_or_null("ParticleFog") as Node3D
	if fog != null:
		fog.visible = _entrance_fog_visible

func _ready() -> void:
	if terrain == null:
		terrain = get_node_or_null("MeshInstance3D") as MeshInstance3D
	_surface.build(terrain)
	if terrain is MapTerrainModel:
		(terrain as MapTerrainModel).terrain_rebuilt.connect(_on_terrain_rebuilt)
	if camera == null:
		camera = get_node_or_null("Camera3D") as Camera3D
	if tiles_root == null:
		tiles_root = Node3D.new()
		tiles_root.name = "Tiles"
		add_child(tiles_root)
	_apply_palette()


func _on_terrain_rebuilt() -> void:
	if run != null:
		_surface.build(terrain)
		show_run(run)


## 根据地形和相机可视范围计算棋盘布局，几何拟合见 [method HexLayout.fit]。
func make_layout(config: MapConfig) -> HexLayout:
	return HexLayout.fit(_board_rect(config), config)


## 棋盘可以占用的矩形（世界 XZ）。
##
## 只由配置（或退而求其次的地形外框）决定，**不看相机和视口**：列数、行数、半径
## 都从这里算，所以同一 seed 在任何窗口尺寸下都是同一张图。相机只影响
## [method _compute_board_offset] 把棋盘摆到屏幕哪一边。
func _board_rect(config: MapConfig) -> Rect2:
	var size := config.board_size
	if size.x > 0.0 and size.y > 0.0:
		return Rect2(-size * 0.5, size)
	return _terrain_rect()


## 地形网格的外框（世界 XZ），作为没配 [member MapConfig.board_size] 时的兵底。
func _terrain_rect() -> Rect2:
	var rect := Rect2(-12.0, -12.0, 24.0, 24.0)
	if terrain != null and terrain.mesh != null:
		var box: AABB = terrain.global_transform * terrain.mesh.get_aabb()
		rect = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	return rect


## 显示当前幕的顶点网络。
func show_run(map_run: MapRun) -> void:
	_clear_tiles()
	_source_ids.clear()
	_batch_duration = 0.0
	run = map_run
	if run == null or run.graph == null:
		_update_terrain_regions()
		return
	_effect_rng.seed = run.encounter_rng.seed ^ 0x4d23
	layout = run.layout
	_board_angle = _camera_board_angle()
	_compute_board_offset(_available_rect(run.config))
	_interaction_plane = _surface.bounds.end.y + run.config.hex_lift
	_create_tiles()
	_create_paths()
	_update_node_positions()
	refresh()

## 按当前进度刷新每个地点的状态，并让玩家所在节点的标签缓缓浮动。
func _process(delta: float) -> void:
	if entrance_active:
		_tick_entrance(delta)
	if run != null and run.graph != null:
		_tick_territory_effect(delta)
	_bob_time += delta
	_update_label_bob()
	if run == null or not camera is MapCamera:
		return
	var target: float = camera.get_zoom_progress()
	var view_depth := camera.global_basis.z.normalized()
	if not _path_view_depth.is_equal_approx(view_depth):
		_path_view_depth = view_depth
		_update_paths()
		_update_vertical_trim()
	if _zoom_height_blend != target:
		_zoom_height_blend = move_toward(_zoom_height_blend, target, delta * 5.0)
		_update_node_positions()


func _update_node_positions() -> void:
	for location in _locations.values():
		var attachment: Node3D = location.attachment
		var holder: Node3D = location.interaction
		var point := attachment.global_position
		point.y = lerpf(_interaction_plane, point.y, _zoom_height_blend)
		holder.global_position = point
		location.update_zoom_scale(_zoom_scale())
	_update_paths()
	_update_vertical_trim()

## 按当前进度刷新每个地点的状态：球体、标签与标记环一起换色。
func refresh() -> void:
	if run == null or run.graph == null:
		return
	_update_terrain_regions()
	var reachable := {}
	for node in run.get_reachable_nodes():
		reachable[node.id] = true

	for node in run.graph.nodes:
		var location := get_location(node.id)
		if location == null:
			continue
		location.set_icon(node.type)
		location.set_special_marker(node.special_marker)
		location.apply_state(_node_state(node, reachable), node.id == _hover_id, _pick_ids.has(node.id))


## 节点此刻的状态，优先级：玩家所在 > 可前往（已访问仍可回去）> 已访问 > 还没连过来。
func _node_state(node: MapNode, reachable: Dictionary) -> MapLocation.State:
	if node.id == run.current_id:
		return MapLocation.State.CURRENT
	if reachable.has(node.id):
		return MapLocation.State.VISITED_REACHABLE if node.visited else MapLocation.State.REACHABLE
	if node.visited:
		return MapLocation.State.VISITED
	return MapLocation.State.UNREACHED


## 玩家所在节点的标签上下浮动，配合旋转虚线环强调「你在这里」。
func _update_label_bob() -> void:
	if run == null:
		return
	var current := get_location(run.current_id)
	var offset := sin(_bob_time * LABEL_BOB_SPEED) * LABEL_BOB_HEIGHT
	for location in _locations.values():
		location.set_label_offset(offset if location == current else 0.0)

## 按地表附着点划分区域，避免节点悬浮高度影响配色。
## 喉舌的脉冲环只从还没走过的节点出发；百人斩的扩散波每批换地点，
## 已走过的节点也可以作为波源，避免后期地图上完全没有地形起伏。
func _tick_territory_effect(delta: float) -> void:
	var material := terrain.material_override as ShaderMaterial
	if material == null:
		return
	var echo := bool(material.get_shader_parameter("echo_region"))
	_batch_age += delta
	if _batch_duration == 0.0 or _batch_age >= _batch_duration:
		var candidates: Array[int] = []
		for node in run.graph.nodes:
			if not echo or not node.visited:
				candidates.append(node.id)
		_source_ids.clear()
		var positions := PackedVector2Array()
		positions.resize(6)
		var wanted := _effect_rng.randi_range(3, 5)
		var count := mini(candidates.size(), wanted)
		for index in count:
			var pick := _effect_rng.randi_range(0, candidates.size() - 1)
			var id := candidates[pick]
			candidates.remove_at(pick)
			_source_ids.append(id)
			var point := get_location(id).attachment.global_position
			if not echo:
				# 波源不钉死在节点正中心：每批围绕地点随机错开一点。
				point.x += _effect_rng.randf_range(-1.0, 1.0)
				point.z += _effect_rng.randf_range(-1.0, 1.0)
			positions[index] = Vector2(point.x, point.z)
		material.set_shader_parameter("effect_sources", positions)
		material.set_shader_parameter("source_count", count)
		_batch_age = 0.0
		_batch_duration = _effect_rng.randf_range(6.0, 11.0) if echo else _effect_rng.randf_range(5.5, 8.0)
	material.set_shader_parameter("batch_age", _batch_age)
	material.set_shader_parameter("batch_duration", _batch_duration)


func _update_terrain_regions() -> void:
	var material := terrain.material_override as ShaderMaterial if terrain != null else null
	if material == null:
		return
	if run == null or run.graph == null or run.graph.nodes.is_empty():
		material.set_shader_parameter("region_span_count", 0)
		return
	for id in _source_ids:
		if run.graph.get_node_by_id(id).visited:
			_batch_duration = 0.0
			break
	_tick_territory_effect(0.0)
	var nodes := run.graph.nodes
	var spans: Array[Color] = []
	var metadata: Array[Color] = []
	var seen := {}
	for seed: MapNode in nodes:
		if seen.has(seed.id):
			continue
		var pending: Array[MapNode] = [seed]
		var points := PackedVector2Array()
		seen[seed.id] = true
		while not pending.is_empty():
			var node: MapNode = pending.pop_back()
			var point: Vector3 = _locations[node.id].attachment.global_position
			points.append(Vector2(point.x, point.z))
			spans.append(Color(point.x, point.z, point.x, point.z))
			metadata.append(Color(float(seed.visited), 0, 0, 1))
			for neighbor_id in node.neighbor_ids:
				if seen.has(neighbor_id):
					continue
				var neighbor := run.graph.get_node_by_id(neighbor_id)
				if neighbor.visited == seed.visited:
					seen[neighbor_id] = true
					pending.append(neighbor)
		if points.size() >= 2:
			var hull := Geometry2D.convex_hull(points)
			for i in range(hull.size() - 1):
				var a := hull[i]
				var b := hull[i + 1]
				spans.append(Color(a.x, a.y, b.x, b.y))
				metadata.append(Color(float(seed.visited), 1, float(i == hull.size() - 2), 1))
	var image := Image.create_empty(spans.size(), 2, false, Image.FORMAT_RGBAF)
	for i in range(spans.size()):
		image.set_pixel(i, 0, spans[i])
		image.set_pixel(i, 1, metadata[i])
	material.set_shader_parameter("region_spans", ImageTexture.create_from_image(image))
	material.set_shader_parameter("region_span_count", spans.size())


## 将地图材质与灯光接入美术色板。
func _apply_palette() -> void:
	var light := get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if light != null:
		light.light_color = ArtPalette.color(ArtPalette.LIGHT)

	var background := get_node_or_null("MeshInstance3D2") as MeshInstance3D
	if background != null:
		var background_material := StandardMaterial3D.new()
		background_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

		background_material.albedo_color = ArtPalette.color(ArtPalette.BACKGROUND)
		background.material_override = background_material


## 设置鼠标悬停的节点编号，-1 表示没有。悬停已探索节点时会亮出从玩家位置走过去的路径。
func set_hover_id(node_id: int) -> void:
	if _hover_id == node_id:
		return
	_hover_id = node_id
	_rebuild_hover_path()
	refresh()


## 悬停节点时高亮「从玩家脚下走过去」的整条路径：沿已探索节点走，最后一步进目标。
func _rebuild_hover_path() -> void:
	_hover_paths.clear()
	if run != null and run.graph != null and _hover_id >= 0 and _hover_id != run.current_id:
		var ids := run.find_path_to(_hover_id)
		for index in range(ids.size() - 1):
			var from := get_location(ids[index])
			var to := get_location(ids[index + 1])
			if from == null or to == null:
				_hover_paths.clear()
				break
			_hover_paths.append(_surface.trace(from.attachment.global_position, to.attachment.global_position))
	_update_paths()


## 当前悬停的节点编号。
func get_hover_id() -> int:
	return _hover_id


## 进入/退出选点模式。[param ids] 是本次可选的地点，传空数组回到普通模式。
func set_pick_ids(ids: Array[int]) -> void:
	_pick_ids = ids.duplicate()
	_hover_id = -1
	_rebuild_hover_path()
	refresh()


## 选点模式下的候选地点，没有在选点时为空。
func get_pick_ids() -> Array[int]:
	return _pick_ids.duplicate()


## 底图在相机参考平面上的中心。
func get_map_center() -> Vector3:
	if terrain == null or terrain.mesh == null:
		return global_position
	var center := terrain.mesh.get_aabb().get_center()
	return terrain.to_global(Vector3(center.x, 0.0, center.z))


## 已经生成的六边形数量。
func get_tile_count() -> int:
	return _locations.size()


func get_path_count() -> int:
	return _paths.size()


## 返回光标命中的可前往地点。命中范围取图标自身的屏幕矩形，不再用固定像素圆。
func node_at_screen(screen_position: Vector2) -> MapNode:
	if run == null or run.graph == null or camera == null:
		return null

	var best: MapNode = null
	var best_distance := INF
	for node in run.graph.nodes:
		var location := get_location(node.id)
		if location == null:
			continue
		# 普通模式只让当前实际可前往的节点参与拾取，避免不可前往的图标抢走点击；
		# 选点模式则反过来，只认本次的候选，其余节点一律点不到。
		if _pick_ids.is_empty():
			if node.id != run.current_id and not run.can_travel_to(node.id):
				continue
		elif not _pick_ids.has(node.id):
			continue
		var icon_rect := location.get_icon_screen_rect(camera)
		if icon_rect.has_area():
			var hit_rect := icon_rect.grow(4.0)
			if not hit_rect.has_point(screen_position):
				continue
			var distance := screen_position.distance_to(icon_rect.get_center())
			if distance < best_distance:
				best_distance = distance
				best = node
			continue
		# 图标尚未建立（极早期刷新）时退回地面顶点的小圆。
		var holder: Node3D = location.interaction
		var position := holder.global_position
		if camera.is_position_behind(position):
			continue
		var vertex_screen := camera.unproject_position(position)
		var radius_point := position + camera.global_basis.x.normalized() * layout.hex_radius
		var radius := clampf(vertex_screen.distance_to(camera.unproject_position(radius_point)) * 0.35, 12.0, 40.0)
		var distance := screen_position.distance_to(vertex_screen)
		if distance <= radius and distance < best_distance:
			best_distance = distance
			best = node
	return best


## 地点在屏幕上的矩形，引导关高亮用；优先取图标矩形，保证高亮框和实际图标一致。
func get_node_screen_rect(node_id: int) -> Rect2:
	if run == null or run.graph == null or camera == null:
		return Rect2()
	var node := run.graph.get_node_by_id(node_id)
	var location := get_location(node_id)
	if node == null or location == null:
		return Rect2()
	var icon_rect := location.get_icon_screen_rect(camera)
	if icon_rect.has_area():
		return icon_rect.grow(6.0)
	var holder: Node3D = location.interaction
	var position := holder.global_position
	if camera.is_position_behind(position):
		return Rect2()
	var screen := camera.unproject_position(position)
	var radius_point := position + camera.global_basis.x.normalized() * layout.hex_radius
	var radius := clampf(screen.distance_to(camera.unproject_position(radius_point)) * 0.35, 18.0, 40.0)
	return Rect2(screen - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)


## 地形和相机共同决定、棋盘可以摆放到哪里（世界 XZ）。只用于居中，不参与布局计算。
func _available_rect(config: MapConfig) -> Rect2:
	var rect := _terrain_rect().grow(-maxf(config.board_margin, 0.0))

	if camera != null and camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		var viewport := get_viewport()
		var viewport_size := Vector2(1152.0, 648.0)
		if viewport != null and viewport.size.x > 0 and viewport.size.y > 0:
			viewport_size = Vector2(viewport.size)
		var aspect := viewport_size.x / maxf(viewport_size.y, 1.0)
		var half_width := camera.size * aspect * 0.5
		var forward := -camera.global_basis.z
		var elevation := asin(clampf(absf(forward.y), 0.0, 1.0))
		var half_depth := camera.size * 0.5 / maxf(sin(elevation), 0.2)
		var center := _camera_ground_center()
		var view_rect := Rect2(
			center.x - half_width,
			center.y - half_depth,
			half_width * 2.0,
			half_depth * 2.0,
		)
		var clipped := rect.intersection(view_rect)
		if clipped.size.x > 0.0 and clipped.size.y > 0.0:
			rect = clipped
	return rect


## 相机视线与 y=0 平面的交点，返回 XZ。
func _camera_ground_center() -> Vector2:
	var origin := camera.global_position
	var forward := -camera.global_basis.z
	if absf(forward.y) < 0.001:
		return Vector2(origin.x, origin.z)
	var distance := -origin.y / forward.y
	if distance <= 0.0:
		return Vector2(origin.x, origin.z)
	var point := origin + forward * distance
	return Vector2(point.x, point.z)


func _compute_board_offset(rect: Rect2) -> void:
	var first := _vertex_offset(run.graph.nodes[0])
	var bounds := Rect2(first, Vector2.ZERO)
	for node in run.graph.nodes:
		bounds = bounds.expand(_vertex_offset(node))
	_board_offset = rect.get_center() - bounds.get_center()


func _vertex_offset(node: MapNode) -> Vector2:
	var scale := layout.hex_radius * 0.5
	return _rotate(Vector2(node.vertex.x * SQRT3, node.vertex.y) * scale, _board_angle)

func _rotate(value: Vector2, angle: float) -> Vector2:
	var cosine := cos(angle)
	var sine := sin(angle)
	return Vector2(value.x * cosine - value.y * sine, value.x * sine + value.y * cosine)


## 让棋盘列方向与相机屏幕的左右方向一致，起点在左、Boss 在右。
func _camera_board_angle() -> float:
	if camera == null:
		return 0.0
	var right := camera.global_basis.x
	return atan2(right.z, right.x)


func _node_vertex(node: MapNode) -> Vector2:
	return _vertex_offset(node) + _board_offset

func get_location(node_id: int) -> MapLocation:
	return _locations.get(node_id)


func _create_tiles() -> void:
	var project_font := load(ProjectSettings.get_setting("gui/theme/custom_font")) as Font
	for node in run.graph.nodes:
		var location := LOCATION_SCENE.instantiate() as MapLocation
		location.name = "Hex_%d" % node.id
		tiles_root.add_child(location)
		var center := _node_vertex(node)
		var ground := _surface.height_at(center)
		if ground == -INF:
			ground = _surface.bounds.end.y
		location.attachment.global_position = Vector3(center.x, ground, center.y)
		if location.label.font == null:
			location.label.font = project_font
		var highlight := HIGHLIGHT.instantiate() as MapHighlight
		location.interaction.add_child(highlight)
		highlight.position = location.label.position
		location.highlight = highlight
		_locations[node.id] = location


func _create_paths() -> void:
	_attachment_paths = _instantiate_path(ATTACHMENT_PATH)
	_interaction_paths = _instantiate_path(INTERACTION_PATH)
	_hover_attached_path = _instantiate_path(HOVER_PATH, ArtPalette.PATH_HOVER, ArtPalette.PATH_HOVER_ALPHA)
	_hover_plane_path = _instantiate_path(HOVER_PATH, ArtPalette.PATH_HOVER, ArtPalette.PATH_HOVER_ALPHA)
	_vertical_trim = _instantiate_path(VERTICAL_TRIM)
	if camera != null:
		_path_view_depth = camera.global_basis.z.normalized()
	for node in run.graph.nodes:
		var attachment: Node3D = _locations[node.id].attachment
		for neighbor_id in node.neighbor_ids:
			if neighbor_id <= node.id:
				continue
			var end: Node3D = _locations[neighbor_id].attachment
			var a := attachment.global_position
			var b := end.global_position
			_paths.append(_surface.trace(a, b))


func _instantiate_path(scene: PackedScene, palette_index: int = -1, line_alpha: float = -1.0) -> MapPath:
	var path := scene.instantiate() as MapPath
	if palette_index >= 0:
		path.palette_index = palette_index
	if line_alpha >= 0.0:
		path.line_alpha = line_alpha
	tiles_root.add_child(path)
	return path


func _zoom_scale() -> float:
	return lerpf(1.0, 1.25, _zoom_height_blend)


func _update_paths() -> void:
	if _interaction_paths == null:
		return
	var attached := SurfaceTool.new()
	var interaction := SurfaceTool.new()
	var hover_attached := SurfaceTool.new()
	var hover_plane := SurfaceTool.new()
	for surface in [attached, interaction, hover_attached, hover_plane]:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var factor := _zoom_scale()
	for path in _paths:
		_draw_path(path, _attachment_paths, _interaction_paths, attached, interaction, factor, 0.0)
	for path in _hover_paths:
		_draw_path(path, _hover_attached_path, _hover_plane_path, hover_attached, hover_plane, factor, HOVER_PATH_LIFT)
	_attachment_paths.mesh = attached.commit()
	_interaction_paths.mesh = interaction.commit()
	if _hover_attached_path != null and _hover_plane_path != null:
		var has_hover := not _hover_paths.is_empty()
		_hover_attached_path.mesh = hover_attached.commit() if has_hover else null
		_hover_plane_path.mesh = hover_plane.commit() if has_hover else null


## 一条贴地折线画两层：贴地表的一层，和俯视时抬到交互平面的那一层。
func _draw_path(path: PackedVector3Array, attached_path: MapPath, plane_path: MapPath,
		attached: SurfaceTool, plane: SurfaceTool, factor: float, height_bias: float) -> void:
	if path.size() < 2 or attached_path == null or plane_path == null:
		return
	if entrance_active and height_bias == 0.0:
		if _entrance_path_progress <= 0.0:
			return
		var clipped := PackedVector3Array([path[0]])
		var end := _entrance_path_progress * float(path.size() - 1)
		var whole := mini(floori(end), path.size() - 1)
		for i in range(1, whole + 1):
			clipped.append(path[i])
		if whole < path.size() - 1:
			clipped.append(path[whole].lerp(path[whole + 1], end - float(whole)))
		path = clipped
	var lift := PATH_LIFT + height_bias
	for i in range(path.size() - 1):
		attached_path.add_segment(attached, path[i] + Vector3.UP * lift, path[i + 1] + Vector3.UP * lift,
			_path_view_depth, factor)
	var a := path[0]
	var b := path[path.size() - 1]
	a.y = lerpf(_interaction_plane, a.y + lift, _zoom_height_blend)
	b.y = lerpf(_interaction_plane, b.y + lift, _zoom_height_blend)
	plane_path.add_segment(plane, a, b, _path_view_depth, factor)


func _update_vertical_trim() -> void:
	if _vertical_trim == null:
		return
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for location in _locations.values():
		_vertical_trim.add_segment(surface, location.interaction.global_position,
			location.attachment.global_position, _path_view_depth, _zoom_scale(), 0.0)
	_vertical_trim.mesh = surface.commit()


func _clear_tiles() -> void:
	for location in _locations.values():
		location.free()
	_locations.clear()
	for node in [_attachment_paths, _interaction_paths, _hover_attached_path, _hover_plane_path, _vertical_trim]:
		if is_instance_valid(node):
			node.free()
	_attachment_paths = null
	_interaction_paths = null
	_hover_attached_path = null
	_hover_plane_path = null
	_vertical_trim = null
	_paths.clear()
	_hover_paths.clear()
	_hover_id = -1
	_pick_ids.clear()
