extends SceneTree

## 主场景配置测试。
##
## `project.godot` 里的 `application/run/main_scene` 存的是 UID。编辑器里
## 「刷新配置」或误存一次就会把它改成别的资源（曾经被改成某个导入的 .fbx），
## 于是启动游戏什么都不显示、也不报错。UID 相撞时引擎不会提示，只会静默加载
## 另一个文件，所以这里直接断言「配的那个 UID 就是开始菜单」。

const START_MENU_PATH := "res://ui/start_menu/start_menu.tscn"
const START_MENU_SCRIPT := "res://ui/start_menu/start_menu.gd"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var setting: Variant = ProjectSettings.get_setting("application/run/main_scene")
	var main_scene := str(setting)
	_check(main_scene != "", "配了主场景（实际 %s）" % main_scene)

	# 开始菜单自己声明的 UID 必须就是主场景配的 UID：
	# 只比路径不够，UID 撞车时按 UID 加载会拿到别的文件。
	var expected_uid := _declared_uid(START_MENU_PATH)
	_check(expected_uid != "", "%s 有 uid" % START_MENU_PATH)
	if main_scene.begins_with("uid://"):
		_check(main_scene == expected_uid,
			"主场景指向开始菜单（配置 %s，开始菜单 %s）" % [main_scene, expected_uid])
	else:
		_check(main_scene == START_MENU_PATH, "主场景指向开始菜单（实际 %s）" % main_scene)

	# 真的按配置加载一次：UID 撞车时会加载到别的资源，这一步能直接抓到。
	var packed := load(main_scene) as PackedScene
	_check(packed != null, "主场景能按配置加载（%s）" % main_scene)
	if packed != null:
		var instance := packed.instantiate()
		_check(instance != null, "主场景能实例化")
		if instance != null:
			var script: Script = instance.get_script() as Script
			var script_path := script.resource_path if script != null else ""
			_check(script_path == START_MENU_SCRIPT,
				"主场景根节点挂着开始菜单脚本（实际 %s）" % script_path)
			instance.free()

	_finish()


## 读场景文件头里的 `uid="uid://..."`，不依赖引擎的 UID 缓存。
func _declared_uid(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var header := file.get_line()
	var marker := header.find("uid=\"")
	if marker < 0:
		return ""
	var start := marker + 5
	var end := header.find("\"", start)
	if end < 0:
		return ""
	return header.substr(start, end - start)


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL: %s" % message)


func _finish() -> void:
	if _failures == 0:
		print("START MENU TEST PASSED")
		quit(0)
		return
	print("START MENU TEST FAILED: %d" % _failures)
	quit(1)
