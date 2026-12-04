extends Node3D

func _ready() -> void:
	var model := $Model as Node3D
	model.rotation_degrees = Vector3(-18, 22, -12)
	var bounds := AABB()
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		var local: Transform3D = global_transform.affine_inverse() * mesh.global_transform
		var part: AABB = local * mesh.get_aabb()
		bounds = bounds.merge(part) if bounds.has_surface() else part
	var extent := maxf(bounds.size.x, bounds.size.y)
	if extent > 0.0:
		var fit := 2.56 / extent
		model.scale *= fit
		model.position -= bounds.get_center() * fit
