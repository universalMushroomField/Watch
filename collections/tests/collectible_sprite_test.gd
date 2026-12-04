extends SceneTree
## 藏品 sprite 回归测试：确认每个 2D 化图标都是「SubViewport + 正交相机 + 模型」的活性晶珀形式，
## 模型确实有几何、在画面里居中且占比一致。模型导出成空文件（只有 SceneInfo）时这里会失败。

## 与 collections/templates/living_amber_sc.tscn 保持一致：正交相机口径。
const ORTHO_SIZE := 3.61
## 图标可见方向的最大尺寸，取 ORTHO_SIZE * 0.71，与活性晶珀在画面里的占比一致。
const TARGET_EXTENT := 2.56
const EXTENT_TOLERANCE := 0.06
const CENTER_TOLERANCE := 0.02
const FRAME_SIZE := Vector2i(512, 512)

const SPRITES := [
	["res://collections/templates/rusty_knife.tscn", "锈刀"],
	["res://collections/templates/bloody_scroll.tscn", "染血卷轴"],
	["res://collections/templates/surge_amber.tscn", "涌动之珀"],
]

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var amber := _check_reference()
	for entry in SPRITES:
		await _check_sprite(entry[0], entry[1], amber)
	_finish()


func _check_reference() -> Vector2i:
	var scene: PackedScene = load("res://collections/templates/living_amber.tscn")
	_check(scene != null, "活性晶珀场景可以加载")
	if scene == null:
		return Vector2i.ZERO
	var sprite := scene.instantiate() as Sprite2D
	_check(sprite != null, "活性晶珀根节点是 Sprite2D")
	if sprite == null:
		return Vector2i.ZERO
	var view := sprite.get_node_or_null("SubViewport") as SubViewport
	_check(view != null, "活性晶珀带 SubViewport")
	var size := view.size if view != null else Vector2i.ZERO
	print("  活性晶珀视口 %s" % size)
	sprite.free()
	return size


func _check_sprite(path: String, label: String, reference_size: Vector2i) -> void:
	var scene: PackedScene = load(path)
	_check(scene != null, "%s：场景可以加载" % label)
	if scene == null:
		return
	var sprite := scene.instantiate() as Sprite2D
	_check(sprite != null, "%s：根节点是 Sprite2D" % label)
	if sprite == null:
		return
	root.add_child(sprite)
	await process_frame
	await process_frame

	_check(sprite.texture is ViewportTexture, "%s：贴图来自 ViewportTexture" % label)
	var view := sprite.get_node_or_null("SubViewport") as SubViewport
	_check(view != null, "%s：带 SubViewport" % label)
	if view == null:
		sprite.queue_free()
		return
	_check(view.own_world_3d, "%s：SubViewport 使用独立 3D 世界" % label)
	_check(view.transparent_bg, "%s：SubViewport 背景透明" % label)
	_check(view.size == FRAME_SIZE, "%s：视口为 %s" % [label, FRAME_SIZE])
	_check(view.size == reference_size, "%s：视口尺寸与活性晶珀一致，可共用同一缩放系数" % label)

	var camera := _find_first(view, "Camera3D") as Camera3D
	_check(camera != null, "%s：场景里有相机" % label)
	if camera != null:
		_check(camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "%s：相机为正交投影" % label)
		_check(is_equal_approx(camera.size, ORTHO_SIZE), "%s：正交尺寸 %.2f" % [label, ORTHO_SIZE])
		_check(camera.current, "%s：相机是当前相机" % label)

	var meshes := _collect_meshes(view)
	_check(not meshes.is_empty(), "%s：场景里有网格实例" % label)
	var vertices_total := 0
	var low := Vector3.INF
	var high := -Vector3.INF
	for mesh_instance in meshes:
		var mesh: Mesh = mesh_instance.mesh
		for surface in mesh.get_surface_count():
			var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			vertices_total += vertices.size()
			for vertex in vertices:
				var point: Vector3 = mesh_instance.global_transform * vertex
				low = low.min(point)
				high = high.max(point)
	_check(vertices_total > 0, "%s：模型有顶点（空导出会在这里失败）" % label)
	if vertices_total > 0:
		var size := high - low
		var center := (high + low) * 0.5
		var extent := maxf(size.x, size.y)
		print("  %s：顶点 %d，可见包围盒 %.3f × %.3f，中心 (%.3f, %.3f)" % [
			label, vertices_total, size.x, size.y, center.x, center.y])
		_check(absf(extent - TARGET_EXTENT) <= EXTENT_TOLERANCE,
			"%s：可见尺寸 %.2f 与目标 %.2f 相符" % [label, extent, TARGET_EXTENT])
		_check(absf(center.x) <= CENTER_TOLERANCE and absf(center.y) <= CENTER_TOLERANCE,
			"%s：模型在画面中居中" % label)
	sprite.queue_free()


func _find_first(parent: Node, type_name: String) -> Node:
	for child in parent.get_children():
		if child.is_class(type_name):
			return child
		var found := _find_first(child, type_name)
		if found != null:
			return found
	return null


func _collect_meshes(parent: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for child in parent.get_children():
		if child is MeshInstance3D:
			result.append(child)
		result.append_array(_collect_meshes(child))
	return result


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok - ", message)
	else:
		_failures += 1
		printerr("  FAIL - ", message)


func _finish() -> void:
	if _failures == 0:
		print("COLLECTIBLE SPRITE TEST PASSED")
		quit(0)
	else:
		printerr("COLLECTIBLE SPRITE TEST FAILED (%d)" % _failures)
		quit(1)
