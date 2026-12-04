extends SceneTree

## 无用密钥特殊标记：节点可序列化，并显示半透明光柱。

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var node := MapNode.new(7, MapNode.Type.EVENT, 2, 1)
	node.special_marker = true
	var restored := MapNode.from_dict(node.to_dict())
	_check(restored.special_marker, "特殊标记写入存档并恢复")
	var location := (load("res://map/templates/node/location.tscn") as PackedScene).instantiate() as MapLocation
	root.add_child(location)
	await process_frame
	location.set_special_marker(true)
	var pillar := location.get_node_or_null("AttachmentPoint/SpecialMarkerPillar") as MeshInstance3D
	_check(pillar != null, "节点生成光柱")
	_check(pillar != null and pillar.visible, "标记后光柱可见")
	if pillar != null:
		var material := pillar.material_override as StandardMaterial3D
		_check(material != null and material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "光柱材质半透明")
		_check(material != null and material.cull_mode == BaseMaterial3D.CULL_BACK, "光柱只渲染外侧面")
		_check(material != null and not material.no_depth_test, "光柱参与深度测试")
	location.set_special_marker(false)
	_check(pillar != null and not pillar.visible, "取消标记后光柱隐藏")
	location.queue_free()
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _finish() -> void:
	if _failures == 0:
		print("SPECIAL MARKER TEST PASSED")
		quit(0)
	else:
		quit(1)
