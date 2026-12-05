extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var fight := (load("res://fight/templates/base_fight.tscn") as PackedScene).instantiate() as BaseFight
	root.add_child(fight)
	await process_frame
	var ground := fight.get_node("BattleGround") as ColorRect
	var material := ground.material as ShaderMaterial
	_check(ground.size.is_equal_approx(root.get_visible_rect().size), "地面覆盖战斗视口")
	_check(ground.z_index < 0 and ground.mouse_filter == Control.MOUSE_FILTER_IGNORE, "地面在角色下方且不阻挡输入")
	fight.set_ground_region(false)
	_check(material.get_shader_parameter("center_color").is_equal_approx(ArtPalette.color(27)), "百人斩区域使用灰紫色")
	fight.set_ground_region(true)
	_check(material.get_shader_parameter("center_color").is_equal_approx(ArtPalette.color(6)), "喉舌区域使用苔绿色")
	_check(material.get_shader_parameter("edge_color").is_equal_approx(ArtPalette.color(0)), "喉舌边缘使用深青色")
	fight.queue_free()
	await process_frame
	print("BATTLE GROUND TEST ", "PASSED" if failures == 0 else "FAILED")
	quit(1 if failures else 0)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: ", message)
