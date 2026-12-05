class_name SceneTransition
extends CanvasLayer

const SCENE_PATH := "res://ui/scene_transition/scene_transition.tscn"
const HALF_DURATION := 0.5

@onready var _cover: ColorRect = $Cover


static func show_transition(tree: SceneTree, change_scene: Callable) -> void:
	var scene := load(SCENE_PATH) as PackedScene
	if scene == null:
		push_error("无法加载场景过场：%s" % SCENE_PATH)
		change_scene.call()
		return
	var transition := scene.instantiate() as SceneTransition
	if transition == null:
		push_error("无法实例化场景过场：%s" % SCENE_PATH)
		change_scene.call()
		return
	tree.root.add_child(transition)
	transition.play(change_scene)


func play(change_scene: Callable) -> void:
	var tween := create_tween()
	tween.tween_property(_cover, "modulate:a", 1.0, HALF_DURATION)
	tween.tween_callback(change_scene)
	tween.tween_property(_cover, "modulate:a", 0.0, HALF_DURATION)
	tween.tween_callback(queue_free)
