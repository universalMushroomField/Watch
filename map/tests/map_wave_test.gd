extends SceneTree

## 百人斩三角网格扩散波：每批 3~5 个波源、5.5~8 秒，
## 使用 Wave 参数与地图过渡色，且换批后批次年龄归零。

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var view = load("res://ui/gui_map/map_view.tscn").instantiate()
	var state := RunState.new()
	state.name = "RunState"
	state.run_seed = 4242
	view.run_state = state
	view.add_child(state)
	root.add_child(view)
	await process_frame
	await process_frame

	var layer: MapHexLayer = view._hex_layer
	layer.terrain.apply_region_palette(false)
	layer._batch_duration = 0.0
	layer._batch_age = 0.0
	layer.refresh()
	var material := layer.terrain.material_override as ShaderMaterial
	_check(not bool(material.get_shader_parameter("echo_region")), "百人斩使用扩散波")
	var count := int(material.get_shader_parameter("source_count"))
	_check(count >= 3 and count <= 5, "每批 3~5 个波源（实际 %d）" % count)
	var duration := float(material.get_shader_parameter("batch_duration"))
	_check(duration >= 5.5 and duration <= 8.0, "整批时长 5.5~8 秒（实际 %.2f）" % duration)
	for param in ["wave_cell_size", "wave_speed", "wave_frequency", "wave_sharpness",
			"wave_radius", "wave_height", "wave_palette_row"]:
		_check(material.get_shader_parameter(param) != null, "扩散波参数 %s 已设置" % param)
	var row := float(material.get_shader_parameter("wave_palette_row"))
	_check(row >= 1.5 and row <= 3.0, "波峰取百人斩过渡色（行号 %.1f）" % row)

	layer._batch_age = duration + 0.1
	layer._tick_territory_effect(0.0)
	_check(is_zero_approx(float(material.get_shader_parameter("batch_age"))), "换批后批次年龄归零")
	_check(int(material.get_shader_parameter("source_count")) >= 3, "换批后仍有波源")

	view.queue_free()
	await process_frame
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("MAP WAVE TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
