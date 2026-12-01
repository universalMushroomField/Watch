## 全局种子生成器。
##
## 单局种子是一个非负 64 位整数。界面上用 [method format_seed] 显示成大写十六进制，
## 用 [method parse_seed] 原样读回；玩家输入非十六进制文字时按文本哈希成一个稳定种子。
## 各子系统不要直接拿时间或自建 RNG，统一用 [method derive_seed] 从本局种子派生，
## 这样同一个种子可以复现整局。
extends Node

signal run_seed_changed

var run_seed: int = 0:
	set(value):
		var normalized := absi(value)
		if run_seed == normalized:
			return
		run_seed = normalized
		run_seed_changed.emit()


func _ready() -> void:
	if run_seed == 0:
		randomize_run_seed()


## 直接指定本局种子，0 视为“随机”。
func set_run_seed(value: int) -> void:
	if value == 0:
		randomize_run_seed()
		return
	run_seed = value


## 重新生成一个随机本局种子。
func randomize_run_seed(salt: String = "") -> void:
	run_seed = generate_run_seed(salt)


## 基于当前时间生成一局游戏使用的种子。
##
## [param salt] 用于区分不同模式、关卡或重开轮次；传空则只依赖时间。
func generate_run_seed(salt: String = "") -> int:
	var timestamp := Time.get_unix_time_from_system()

	# 将系统时间、单调时钟和调用序号混入种子，区分短时间内的连续调用。
	var sequence := _next_sequence()
	var raw := "%d|%.6f|%d|%s|%d|%d|%d" % [
		OS.get_process_id(),
		timestamp,
		Time.get_ticks_usec(),
		salt,
		sequence,
		Engine.get_version_info()["hex"],
		hash(OS.get_unique_id())
	]

	var seed_value := absi(hash(raw))
	if seed_value == 0:
		seed_value = 1
	return seed_value


## 创建使用当前单局种子的确定性随机数发生器。
func create_run_rng(salt: String = "") -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed if run_seed != 0 else generate_run_seed(salt)
	return rng


## 从主种子派生一个具名子种子。
## 例如 "draw"、"enemy"、"map"，确保各系统随机序列互不干扰。
func derive_seed(root_seed: int, domain: StringName) -> int:
	var derived := absi(hash("%d|%s" % [root_seed, domain]))
	return derived if derived != 0 else 1


## 从主种子派生一个带序号的子种子，例如第 2 幕的地图、某个节点的奖励。
func derive_indexed_seed(root_seed: int, domain: StringName, index: int) -> int:
	return derive_seed(root_seed, StringName("%s/%d" % [domain, index]))


## 创建具名子系统的 RNG。
func create_derived_rng(root_seed: int, domain: StringName) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = derive_seed(root_seed, domain)
	return rng


## 把种子格式化成可读、可复制、可原样解析的文本，例如 "1A2B-3C4D-5E6F-7081"。
func format_seed(seed_value: int, group_size: int = 4) -> String:
	group_size = maxi(1, group_size)
	var text := "%X" % absi(seed_value)
	while text.length() < 8:
		text = "0" + text
	var groups := PackedStringArray()
	for index in range(0, text.length(), group_size):
		groups.append(text.substr(index, group_size))
	return "-".join(groups)


## 解析玩家输入的种子。空串返回 0（表示随机）；纯十六进制按数值解析；
## 其他文字按稳定哈希解析，便于输入“试试运气”这类自定义种子。
func parse_seed(text: String) -> int:
	var cleaned := text.strip_edges().replace("-", "").replace(" ", "").to_upper()
	if cleaned.is_empty():
		return 0
	if cleaned.is_valid_hex_number():
		var value := cleaned.hex_to_int()
		return value if value != 0 else 1
	var hashed := absi(hash(cleaned))
	return hashed if hashed != 0 else 1


var _sequence_counter: int = 0

func _next_sequence() -> int:
	_sequence_counter += 1
	return _sequence_counter
