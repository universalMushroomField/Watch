extends SceneTree

## 百人斩骨刺批次测试：每批 3~5 个地点，整批 5.5~8 秒；
## 批次结束后重选地点并换随机种子；着色器需要的高度/时间参数都在。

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
	_check(not bool(material.get_shader_parameter("echo_region")), "骨刺批次使用百人斩配色")
	var count := int(material.get_shader_parameter("source_count"))
	_check(count >= 3 and count <= 5, "每批选择 3~5 个地点（实际 %d）" % count)
	var seed_a := float(material.get_shader_parameter("batch_seed"))
	_check(seed_a > 0.0, "骨刺批次带随机种子")
	var sources_a: PackedVector2Array = material.get_shader_parameter("effect_sources")
	var duration := float(material.get_shader_parameter("batch_duration"))
	_check(duration >= 5.5 and duration <= 8.0, "整批时长 5.5~8 秒（实际 %.2f）" % duration)

	layer._batch_age = duration + 0.1
	layer._tick_territory_effect(0.0)
	var seed_b := float(material.get_shader_parameter("batch_seed"))
	var sources_b: PackedVector2Array = material.get_shader_parameter("effect_sources")
	_check(seed_b != seed_a or sources_a != sources_b, "换批后地点与随机种子重新洗牌")
	_check(is_zero_approx(float(material.get_shader_parameter("batch_age"))), "换批后批次年龄归零")

	for param in ["spike_height", "spike_spacing", "spike_radius", "spike_bands",
			"spike_rise_time", "spike_retract_time"]:
		_check(material.get_shader_parameter(param) != null, "骨刺参数 %s 已设置" % param)
	_check(float(material.get_shader_parameter("spike_rise_time")) < 1.0,
		"骨刺突起时间小于一秒（快速突起）")
	_check(float(material.get_shader_parameter("spike_retract_time")) < 1.0,
		"骨刺收回时间小于一秒（快速收回）")

	view.queue_free()
	await process_frame
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("BONE SPIKES TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
