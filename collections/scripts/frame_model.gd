extends Node3D

## 统一藏品模型的取景：旋转后按真实顶点计算包围盒，缩放到固定可见尺寸并居中。
func _ready() -> void:
	var model := $Model as Node3D
	model.rotation_degrees = Vector3(-18, 22, -12)
	var low := Vector3.INF
	var high := -Vector3.INF
	var found := false
	for mesh_instance in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mesh_instance as MeshInstance3D).mesh
		if mesh == null:
			continue
		var local := global_transform.affine_inverse() * (mesh_instance as MeshInstance3D).global_transform
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for vertex in vertices:
				var point := local * vertex
				low = low.min(point)
				high = high.max(point)
				found = true
	if not found:
		return
	var size := high - low
	var extent := maxf(size.x, size.y)
	if extent <= 0.0:
		return
	var fit := 2.56 / extent
	var center := (low + high) * 0.5
	model.scale *= fit
	model.position -= center * fit
