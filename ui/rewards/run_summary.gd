class_name RunSummary
extends Control

## 一局结束时的总结画面：通关或阵亡都用它，替代常规战斗结束的奖励结算。
##
## 只显示已经存在的数据（幕、生命、晶珀、胜场、崩解度、卡组与藏品），不额外统计。

const CHARACTER_SELECT := "res://ui/character_select/character_select.tscn"
const START_MENU := "res://ui/start_menu/start_menu.tscn"
## 底图是浅色琥珀托盘，文字统一用深墨色。
const INK := Color(0.07843137, 0.09019608, 0.12156863, 1.0)

@onready var _title: Label = $Center/Body/Title
@onready var _subtitle: Label = $Center/Body/Subtitle
@onready var _rows: VBoxContainer = $Center/Body/Rows
@onready var _retry: Button = $Center/Body/Buttons/Retry
@onready var _menu: Button = $Center/Body/Buttons/Menu


func _ready() -> void:
	_retry.pressed.connect(_on_retry_pressed)
	_menu.pressed.connect(_on_menu_pressed)


## 填内容；[param victory] 为真时标题是通关，否则是阵亡。
func populate(state: RunState, victory: bool) -> void:
	var copy := GameText.shared()
	_title.text = copy.victory_title if victory else "本局结束"
	var type_name: String = RunState.MapType.keys()[state.map_type] if state.map_type >= 0 else ""
	_subtitle.text = "%s · 第 %d / %d 幕" % [type_name, state.act_index + 1, RunState.MapType.size()]
	for child in _rows.get_children():
		child.queue_free()
	for line in _summary_lines(state):
		var label := Label.new()
		label.text = line
		label.add_theme_font_size_override(&"font_size", 20)
		label.add_theme_color_override(&"font_color", INK)
		_rows.add_child(label)
	_retry.grab_focus()


func _summary_lines(state: RunState) -> Array[String]:
	var player := state.player
	var lines: Array[String] = []
	lines.append("生命 %d / %d　晶珀 %d" % [player.health, player.max_health, player.gold])
	lines.append("战斗胜场 %d" % player.battles_won)
	if state.map != null:
		var stage := state.map.get_extreme_stage()
		lines.append("本幕崩解度 %s 步 · 第 %d 档 %s" % [
			_numeral(state.map.extreme_steps), stage, GameText.shared().stage_names[stage]])
	var counts := _level_counts(player.deck)
	lines.append("卡组 %d 张（Lv1 %d · Lv2 %d · Lv3 %d）" % [
		player.deck.cards.size(), counts[1], counts[2], counts[3]])
	var held: Array[String] = []
	if state.backpack != null:
		for item in state.backpack.items:
			held.append(state.backpack.label_of(item))
	if held.is_empty():
		lines.append("藏品 0 件")
	else:
		lines.append("藏品 %d 件：%s" % [held.size(), "、".join(held)])
	return lines


func _level_counts(deck: CardDeck) -> Dictionary:
	var counts := {1: 0, 2: 0, 3: 0}
	for card in deck.cards:
		var level: int = card.slot_level()
		counts[level] = int(counts.get(level, 0)) + 1
	return counts


## 崩解度步数可能是 4.25 这种，整数时不带小数点。
func _numeral(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return "%.2f" % value


func _on_retry_pressed() -> void:
	SeedGenerator.randomize_run_seed()
	get_tree().change_scene_to_file(CHARACTER_SELECT)


func _on_menu_pressed() -> void:
	get_tree().change_scene_to_file(START_MENU)
