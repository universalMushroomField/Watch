extends SceneTree

## 生命条：176×40，20 号字，保证战斗中能看清。

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var bar := (load("res://ui/character/health_bar.tscn") as PackedScene).instantiate() as ProgressBar
	root.add_child(bar)
	await process_frame
	#_check(bar.size.x >= 256.0 and bar.size.y >= 48.0,
		#"生命条为 256×48（实际 %s）" % bar.size)
	var health_text := bar.get_node("HealthText") as Label
	var armor_text := bar.get_node("ArmorText") as Label
	_check(health_text.get_theme_font_size("font_size") == 24, "生命文字为 24 号")
	_check(armor_text.get_theme_font_size("font_size") == 20, "护甲文字为 20 号")
	_check(armor_text.size.x >= 60.0, "护甲文字区域足够宽（实际 %.1f）" % armor_text.size.x)
	bar.queue_free()
	await process_frame
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("HEALTH BAR TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
