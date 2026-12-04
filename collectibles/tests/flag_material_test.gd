extends SceneTree

## flag.tscn 材质回归：旗面使用暗红着色器，旗杆使用色板中的深木色。

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene := load("res://collectibles/flag/flag.tscn") as PackedScene
	_check(scene != null, "flag.tscn 可以加载")
	if scene == null:
		_finish()
		return
	var flag := scene.instantiate()
	root.add_child(flag)
	var banner := _find_mesh(flag, "banner")
	var pole := _find_mesh(flag, "flagpole")
	_check(banner != null, "找到旗面")
	_check(pole != null, "找到旗杆")
	var cloth := banner.get_surface_override_material(0) as ShaderMaterial if banner else null
	var pole_material := pole.get_surface_override_material(0) as StandardMaterial3D if pole else null
	_check(cloth != null, "旗面使用着色器材质")
	_check(pole_material != null, "旗杆使用材质")
	if cloth != null:
		var color: Color = cloth.get_shader_parameter("cloth_color")
		_check(color.is_equal_approx(ArtPalette.color(16)), "旗面使用色板 16 号暗红")
		_check(float(cloth.get_shader_parameter("wave_amplitude")) > 0.0, "旗面配置飘动幅度")
	if pole_material != null:
		_check(pole_material.albedo_color.is_equal_approx(ArtPalette.color(11)), "旗杆使用色板 11 号木色")
	_finish()


func _find_mesh(node: Node, target: String) -> MeshInstance3D:
	if node is MeshInstance3D and node.name == target:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh(child, target)
		if found != null:
			return found
	return null


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_failures += 1


func _finish() -> void:
	if _failures == 0:
		print("FLAG MATERIAL TEST PASSED")
		quit(0)
	else:
		quit(1)
