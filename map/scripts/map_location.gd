## 地图蜂巢顶点上的一个地点。
##
## 视觉状态有五种（见 [enum State]）；球体、图标和标记环（[MapHighlight]）一起表达
## 「当前 / 可前往 / 已访问但可回去 / 已访问 / 未到达」。
class_name MapLocation
extends Node3D

const MAP_ICONS := preload("res://public/ui/kit/map_icons_fix.png")
const GUIDE_ARROW := preload("res://public/ui/kit/guide_arrow_fix.png")
const ICON_CELL := Vector2(160, 160)

## 节点在刷新时的呈现状态。
enum State {
	## 没有从任何已探索节点连过来，先淡出成背景。
	UNREACHED,
	## 从某个已探索节点一步可达，本类型色 + 环形标记。
	REACHABLE,
	## 已经走过，本类型色让位给统一的「走过了」色。
	VISITED,
	## 已经走过，但仍能从当前区域走回去；保留已访问色，同时加可前往环。
	VISITED_REACHABLE,
	## 玩家此刻所在的位置，色板里唯一的高饱和红，上方有指向节点的箭头。
	CURRENT,
}

## 本地点类型在色板里的下标，见 [ArtPalette]。
@export var palette_index: int = 0

@onready var attachment: Node3D = $AttachmentPoint
@onready var interaction: Node3D = $InteractionPoint
@onready var label: Label3D = $InteractionPoint/Label
## 标记环，由 [MapHexLayer] 生成节点时挂到 [member interaction] 上。
var highlight: MapHighlight
## 当前状态。
var state: State = State.UNREACHED

## 玩家所在节点标签的放大倍数。
const CURRENT_LABEL_SCALE := 1.25
## Boss 类型图标比其他地点大一圈，远看就能认出本幕终点。
const BOSS_ICON_SCALE := 1.3

var _type_color := Color.WHITE
var _glyph_view := SubViewport.new()
var _glyph := Label.new()
var _label_height := 0.0
var _attachment_material := StandardMaterial3D.new()
var _interaction_material := StandardMaterial3D.new()
var _special_marker_pillar: MeshInstance3D
var _icon: Sprite3D
var _icon_scale := 1.0
var _arrow: Sprite3D
var _icon_cache := {}

@onready var _attachment_scale: Vector3 = attachment.scale
@onready var _interaction_scale: Vector3 = interaction.scale


func _ready() -> void:
	_type_color = ArtPalette.color(palette_index)
	_label_height = label.position.y
	_paint_marker(attachment, _attachment_material)
	_paint_marker(interaction, _interaction_material)
	_create_special_marker_pillar()
	apply_state(State.UNREACHED)


## 显示/隐藏「无用密钥」留下的半透明光柱。
func set_special_marker(enabled: bool) -> void:
	if _special_marker_pillar != null:
		_special_marker_pillar.visible = enabled


func _create_special_marker_pillar() -> void:
	_special_marker_pillar = MeshInstance3D.new()
	_special_marker_pillar.name = "SpecialMarkerPillar"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.022
	mesh.bottom_radius = 0.05
	mesh.height = 1.5
	mesh.radial_segments = 8
	mesh.cap_top = false
	mesh.cap_bottom = false
	_special_marker_pillar.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var color := ArtPalette.color(ArtPalette.NODE_SPECIAL_MARKER)
	material.albedo_color = Color(color.r, color.g, color.b, 0.16)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.45
	# Keep the beam depth-tested and single-sided so a camera passing near it
	# cannot turn a translucent backface into a full-screen tint.
	material.cull_mode = BaseMaterial3D.CULL_BACK
	material.no_depth_test = false
	_special_marker_pillar.material_override = material
	_special_marker_pillar.position = Vector3(0, 0.75, 0)
	_special_marker_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_special_marker_pillar.visible = false
	attachment.add_child(_special_marker_pillar)


func _create_arrow() -> void:
	_arrow = Sprite3D.new()
	_arrow.name = "GuideArrow"
	_arrow.texture = GUIDE_ARROW
	_arrow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_arrow.no_depth_test = true
	_arrow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_arrow.pixel_size = 0.04
	_arrow.render_priority = 3
	_arrow.position = label.position + Vector3(0, 1.35, 0)
	_arrow.visible = false
	interaction.add_child(_arrow)


## 用地图类型图标替换单字标签。图集实际格子顺序（按 `map_icons_fix.png` 画面读出来的，
## 与 `public/ui/kit/README.md` 里曾经写的旧顺序不同）：
## 战斗、枢纽、首领、休息、精英、商店、事件、起点。
func set_icon(node_type: int) -> void:
	if _icon == null:
		_create_icon()
	_icon_scale = BOSS_ICON_SCALE if node_type == MapNode.Type.BOSS else 1.0
	var index := _icon_index(node_type)
	var atlas: AtlasTexture = _icon_cache.get(index)
	if atlas == null:
		atlas = AtlasTexture.new()
		atlas.atlas = MAP_ICONS
		atlas.region = Rect2(index * ICON_CELL.x, 0, ICON_CELL.x, ICON_CELL.y)
		_icon_cache[index] = atlas
	_icon.texture = atlas
	_icon.visible = true
	label.visible = false


## 图标在屏幕上的矩形。Sprite3D 的 billboard 朝向、交互点缩放和当前节点放大
## 都体现在 global_transform 里，因此四个角必须从 AABB 投影，不能用固定像素半径。
func get_icon_screen_rect(camera: Camera3D) -> Rect2:
	if _icon == null or _icon.texture == null or camera == null:
		return Rect2()
	var aabb := _icon.get_aabb()
	var transform := _icon.global_transform
	var corners: Array[Vector3] = [
		transform * aabb.position,
		transform * Vector3(aabb.end.x, aabb.position.y, aabb.position.z),
		transform * Vector3(aabb.position.x, aabb.end.y, aabb.position.z),
		transform * aabb.end,
	]
	var min_point := Vector2(INF, INF)
	var max_point := Vector2(-INF, -INF)
	for corner in corners:
		if camera.is_position_behind(corner):
			return Rect2()
		var screen := camera.unproject_position(corner)
		min_point = Vector2(minf(min_point.x, screen.x), minf(min_point.y, screen.y))
		max_point = Vector2(maxf(max_point.x, screen.x), maxf(max_point.y, screen.y))
	return Rect2(min_point, max_point - min_point)


func _icon_index(node_type: int) -> int:
	# fix 图集顺序：战斗、枢纽、首领、休息、精英、商店、事件、起点。
	match node_type:
		MapNode.Type.BATTLE:
			return 0
		MapNode.Type.HUB:
			return 1
		MapNode.Type.BOSS:
			return 2
		MapNode.Type.REST:
			return 3
		MapNode.Type.ELITE:
			return 4
		MapNode.Type.SHOP:
			return 5
		MapNode.Type.EVENT:
			return 6
		MapNode.Type.SUPPORT:
			# 支援节点没有专属图标，借用枢纽的族群图标（枢纽本身也提供同类支援）。
			return 1
		_:
			return 7


func _create_icon() -> void:
	_icon = Sprite3D.new()
	_icon.name = "TypeIcon"
	_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_icon.no_depth_test = true
	_icon.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_icon.pixel_size = 0.0085
	_icon.render_priority = 2
	_icon.position = label.position
	interaction.add_child(_icon)


func set_label_text(value: String) -> void:
	if _glyph_view.get_parent() != null:
		if label.text != value:
			label.text = value
			_glyph.text = value
			_glyph_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	label.text = value
	label.layers = 0
	_glyph_view.transparent_bg = true
	_glyph_view.disable_3d = true
	_glyph_view.gui_disable_input = true
	add_child(_glyph_view)
	_glyph.text = value
	if label.font != null:
		_glyph.add_theme_font_override("font", label.font)
	_glyph.add_theme_font_size_override("font_size", label.font_size)
	_glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_glyph_view.add_child(_glyph)
	_glyph_view.size = Vector2i(_glyph.get_combined_minimum_size().ceil()) + Vector2i.ONE * (2 * label.outline_size + 4)
	_glyph.size = _glyph_view.size
	_glyph_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var material := ShaderMaterial.new()
	material.shader = preload("res://public/shaders/node/node_text_pixelate.gdshader")
	material.render_priority = label.render_priority
	material.set_shader_parameter("glyph", _glyph_view.get_texture())
	var quad := QuadMesh.new()
	quad.size = Vector2(_glyph_view.size) * label.pixel_size
	var display := MeshInstance3D.new()
	display.mesh = quad
	display.material_override = material
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.add_child(display)


## 本地点类型在色板里的颜色。
func get_type_color() -> Color:
	return _type_color


## 某个状态下的球体与标记圆底色。
func get_state_color(next_state: State) -> Color:
	match next_state:
		State.CURRENT:
			return ArtPalette.color(ArtPalette.NODE_CURRENT)
		State.VISITED, State.VISITED_REACHABLE:
			return ArtPalette.color(ArtPalette.NODE_VISITED)
		State.REACHABLE:
			return _type_color
		_:
			return ArtPalette.fade(palette_index, ArtPalette.NODE_UNREACHED_FADE)


## 标签在某个状态下的颜色。玩家所在节点压在自己的实心圆底上，换成近白色才读得清。
## [param candidate] 为真表示这个节点正被当作选点目标（例如藏品的落点）。
func get_label_color(next_state: State, hovered: bool = false, candidate: bool = false) -> Color:
	if next_state == State.CURRENT:
		return ArtPalette.color(ArtPalette.NODE_CURRENT_LABEL)
	if hovered:
		return ArtPalette.color(ArtPalette.NODE_HOVER)
	if candidate:
		return ArtPalette.color(ArtPalette.NODE_REACHABLE)
	if next_state == State.VISITED_REACHABLE:
		# 已走过的枢纽/节点仍可回去时，用可前往色提示，而不是混在已访问里。
		return ArtPalette.color(ArtPalette.NODE_REACHABLE)
	return get_state_color(next_state)


## 按状态刷新球体、标签与标记环。[param hovered] 为真时标签和环换成悬停色；
## [param candidate] 为真时这个节点是当前的选点目标，会带一圈「可以选」的环。
func apply_state(next_state: State, hovered: bool = false, candidate: bool = false) -> void:
	state = next_state
	_attachment_material.albedo_color = get_state_color(next_state)
	_interaction_material.albedo_color = get_state_color(next_state)
	label.modulate = get_label_color(next_state, hovered, candidate)
	if _icon != null:
		_icon.modulate = label.modulate
		_icon.scale = Vector3.ONE * _icon_scale * (CURRENT_LABEL_SCALE if next_state == State.CURRENT else 1.0)
	if _arrow == null and next_state == State.CURRENT:
		_create_arrow()
	if _arrow != null:
		_arrow.visible = next_state == State.CURRENT
		_arrow.modulate = label.modulate
	if _glyph.modulate != label.modulate:
		_glyph.modulate = label.modulate
		_glyph_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	label.scale = Vector3.ONE * (CURRENT_LABEL_SCALE if next_state == State.CURRENT else 1.0)
	set_label_offset(0.0)
	_apply_highlight(next_state, hovered, candidate)


func _apply_highlight(next_state: State, hovered: bool = false, candidate: bool = false) -> void:
	if highlight == null:
		return
	if next_state == State.CURRENT:
		# 当前节点改由 guide_arrow_fix 的 Sprite3D 指向，不再使用着色器箭头。
		highlight.clear()
		return
	# 选点目标优先：未悬停时是「可选」细环，悬停时换成更亮的悬停环。
	if candidate:
		if hovered:
			highlight.apply(MapHighlight.Kind.HOVER, ArtPalette.color(ArtPalette.NODE_HOVER))
		else:
			highlight.apply(MapHighlight.Kind.REACHABLE, ArtPalette.color(ArtPalette.NODE_REACHABLE))
		return
	if next_state == State.REACHABLE or next_state == State.VISITED_REACHABLE:
		if hovered:
			highlight.apply(MapHighlight.Kind.HOVER, ArtPalette.color(ArtPalette.NODE_HOVER))
		else:
			highlight.apply(MapHighlight.Kind.REACHABLE, ArtPalette.color(ArtPalette.NODE_REACHABLE))
		return
	if next_state == State.VISITED and hovered:
		highlight.apply(MapHighlight.Kind.HOVER, ArtPalette.color(ArtPalette.NODE_HOVER))
		return
	highlight.clear()


## 标签相对模板高度的偏移，用来让玩家所在节点的标记与标签一起上下浮动。
func set_label_offset(offset: float) -> void:
	label.position.y = _label_height + offset
	if _icon != null:
		_icon.position.y = _label_height + offset
	if _arrow != null:
		_arrow.position.y = _label_height + offset + 1.35
	if highlight != null:
		highlight.position.y = _label_height + offset


func update_zoom_scale(factor: float) -> void:
	attachment.scale = _attachment_scale * factor
	interaction.scale = _interaction_scale * factor


## 小球是不投影的纯色材质，颜色统一取自色板，覆盖模板里的编辑器预览色。
## 材质常驻，状态变化时只改 albedo，避免每次刷新都新建材质。
func _paint_marker(point: Node3D, material: StandardMaterial3D) -> void:
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = _type_color
	for child in point.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_override = material
