## 全局设置中心。
##
## 启动时读取 [code]user://settings.cfg[/code] 并立即应用，所有界面通过
## [method get_value] / [method set_value] 读写设置；键名统一写成
## [code]section/key[/code]，例如 [code]audio/master_volume[/code]。
##
## 旧版设置菜单只保存了 [code]display/fullscreen[/code] 和作为分辨率下标的
## [code]display/mode[/code]，[method _migrate] 会把它迁移到新结构。
extends Node

## 任意设置项变化后发出；[param key] 是 [code]section/key[/code]。
signal settings_changed(key: String, value: Variant)

const SETTINGS_PATH := "user://settings.cfg"

## 可选窗口分辨率，下标保存在 [code]display/resolution[/code]。
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]
const WINDOW_MODE_LABELS := ["窗口", "全屏", "无边框"]
const FPS_LIMITS := [30, 60, 120, 144, 0]

## 所有设置项的默认值。新增设置项时同时加到这里，重置和缺失回退都依赖它。
const DEFAULTS := {
	"audio/master_volume": 1.0,
	"audio/music_volume": 0.8,
	"audio/sfx_volume": 1.0,
	"display/mode": 0,
	"display/resolution": 2,
	"display/vsync": true,
	"display/max_fps": 60,
	"display/ui_scale": 1.0,
	"gameplay/autosave": true,
	"gameplay/tutorial_done": false,
	"gameplay/camera_sensitivity": 1.0,
	"gameplay/invert_orbit_x": false,
	"gameplay/invert_orbit_y": false,
	"debug/show_fps": false,
	"debug/panel_enabled": true,
}

var _settings := ConfigFile.new()


func _ready() -> void:
	_settings.load(SETTINGS_PATH)
	_migrate()
	apply_all()


## 读取一项设置；键不存在时返回默认值，键名非法时返回 null。
func get_value(key: String) -> Variant:
	var parts: PackedStringArray = key.split("/", true, 1)
	if parts.size() != 2:
		push_warning("设置键名必须是 section/key：%s" % key)
		return null
	return _settings.get_value(parts[0], parts[1], DEFAULTS.get(key))


## 写入并立即应用一项设置。
func set_value(key: String, value: Variant) -> void:
	var parts: PackedStringArray = key.split("/", true, 1)
	if parts.size() != 2:
		push_warning("设置键名必须是 section/key：%s" % key)
		return
	value = _sanitize(key, value)
	if _settings.has_section_key(parts[0], parts[1]) \
			and _settings.get_value(parts[0], parts[1]) == value:
		return
	_settings.set_value(parts[0], parts[1], value)
	_settings.save(SETTINGS_PATH)
	_apply_key(key)
	settings_changed.emit(key, value)


## 恢复全部默认值并重新应用。
func reset_to_defaults() -> void:
	for key in DEFAULTS:
		var parts: PackedStringArray = key.split("/", true, 1)
		_settings.set_value(parts[0], parts[1], DEFAULTS[key])
	_settings.save(SETTINGS_PATH)
	apply_all()
	for key in DEFAULTS:
		settings_changed.emit(key, DEFAULTS[key])


## 应用全部设置。启动时调用一次；单项修改走 [method set_value]。
func apply_all() -> void:
	_apply_audio()
	_apply_display()
	_apply_debug()


func get_resolution() -> Vector2i:
	var index := clampi(int(get_value("display/resolution")), 0, RESOLUTIONS.size() - 1)
	return RESOLUTIONS[index]


func _sanitize(key: String, value: Variant) -> Variant:
	match key:
		"audio/master_volume", "audio/music_volume", "audio/sfx_volume":
			return clampf(float(value), 0.0, 1.0)
		"display/mode":
			return clampi(int(value), 0, WINDOW_MODE_LABELS.size() - 1)
		"display/resolution":
			return clampi(int(value), 0, RESOLUTIONS.size() - 1)
		"display/max_fps":
			return maxi(0, int(value))
		"display/ui_scale":
			return clampf(float(value), 0.75, 1.5)
		"gameplay/camera_sensitivity":
			return clampf(float(value), 0.25, 2.0)
		"gameplay/autosave", "display/vsync", "debug/show_fps", "debug/panel_enabled":
			return bool(value)
		"gameplay/invert_orbit_x", "gameplay/invert_orbit_y":
			return bool(value)
	return value


func _apply_key(key: String) -> void:
	if key.begins_with("audio/"):
		_apply_audio()
	elif key.begins_with("display/"):
		_apply_display()
	elif key.begins_with("debug/"):
		_apply_debug()


func _apply_audio() -> void:
	_set_bus_volume("Master", float(get_value("audio/master_volume")))
	_set_bus_volume("Music", float(get_value("audio/music_volume")))
	_set_bus_volume("SFX", float(get_value("audio/sfx_volume")))


func _set_bus_volume(bus_name: String, linear: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		index = _create_bus(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.0001)) if linear > 0.0 else -80.0)


## 项目还没有音频总线布局时，按需创建 Music / SFX 总线并送到 Master。
func _create_bus(bus_name: String) -> int:
	if bus_name == "Master":
		return AudioServer.get_bus_index("Master")
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")
	return index


func _apply_display() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var mode := int(get_value("display/mode"))
	match mode:
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var size := get_resolution()
			DisplayServer.window_set_size(size)
			var screen := DisplayServer.window_get_current_screen()
			var screen_size := DisplayServer.screen_get_size(screen)
			DisplayServer.window_set_position((screen_size - size) / 2)
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if bool(get_value("display/vsync")) else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(get_value("display/max_fps"))
	var window := get_window()
	if window != null:
		window.content_scale_factor = float(get_value("display/ui_scale"))


func _apply_debug() -> void:
	# 调试面板与 FPS 显示自行监听 settings_changed，这里只保留统一入口。
	pass


## 把旧版 [code]display/fullscreen[/code] + 分辨率下标迁移到新结构。
func _migrate() -> void:
	if not _settings.has_section_key("display", "fullscreen"):
		return
	var old_resolution := int(_settings.get_value("display", "mode", 0))
	if not _settings.has_section_key("display", "resolution"):
		_settings.set_value("display", "resolution",
			clampi(old_resolution, 0, RESOLUTIONS.size() - 1))
	_settings.set_value("display", "mode",
		1 if bool(_settings.get_value("display", "fullscreen", false)) else 0)
	_settings.erase_section_key("display", "fullscreen")
	_settings.save(SETTINGS_PATH)
