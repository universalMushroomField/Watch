extends SceneTree

## 百人斩 / 喉舌首领的待机动画：两个首领场景都应播放 SpriteFrames 的 idle。

const BOSSES := {
	"百人斩": preload("res://fight/encounters/executioner.tscn"),
	"喉舌": preload("res://fight/encounters/mouthpiece.tscn"),
}

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for boss_name in BOSSES:
		var scene: Node = BOSSES[boss_name].instantiate()
		root.add_child(scene)
		await process_frame
		var sprite := scene.get_node("AnimatedSprite2D") as AnimatedSprite2D
		_check(sprite != null, "%s 有 AnimatedSprite2D" % boss_name)
		_check(scene.is_boss, "%s 标记为首领" % boss_name)
		if sprite == null:
			scene.queue_free()
			await process_frame
			continue
		var frames := sprite.sprite_frames
		_check(frames != null and frames.has_animation(&"idle"),
			"%s 的 SpriteFrames 含 idle" % boss_name)
		_check(sprite.animation == &"idle",
			"%s 当前播放 idle（实际 %s）" % [boss_name, sprite.animation])
		_check(sprite.autoplay == "idle", "%s 自动播放 idle" % boss_name)
		_check(sprite.scale == Vector2(3, 3), "%s 精灵放大到 3 倍（实际 %s）" % [boss_name, sprite.scale])
		_check(sprite.is_playing(), "%s 的 idle 正在播放" % boss_name)
		if frames != null and frames.has_animation(&"idle"):
			_check(frames.get_frame_count(&"idle") > 1, "%s 的 idle 是多帧动画" % boss_name)
		scene.queue_free()
		await process_frame
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("BOSS IDLE TEST PASSED")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
