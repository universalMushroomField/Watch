extends SceneTree

const SCENE_TRANSITION_SCENE := preload("res://ui/scene_transition/scene_transition.tscn")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var transition := SCENE_TRANSITION_SCENE.instantiate()
	root.add_child(transition)
	var started_at := Time.get_ticks_msec()
	var changed_scene := false
	var changed_at := 0
	transition.play(func() -> void:
		changed_scene = true
		changed_at = Time.get_ticks_msec())

	await create_timer(0.9).timeout
	_check(changed_scene, "场景在 0.5 秒左右切换")
	if changed_scene:
		var elapsed := float(changed_at - started_at) / 1000.0
		_check(elapsed >= 0.4 and elapsed <= 0.8, "切换时间约为 0.5 秒（实际 %.3f 秒）" % elapsed)
	await create_timer(0.25).timeout
	_check(not is_instance_valid(transition), "过场在 1 秒后自动消失")

	print("SCENE TRANSITION TEST %s" % ("PASSED" if _failures == 0 else "FAILED"))
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL: " + message)
