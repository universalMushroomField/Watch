@tool
## 全局界面文案。固定的界面文字集中在这一份资源里，改文案只改 [code]ui/text/game_text.tres[/code]。
##
## 货币名也放在这里：以后把「活性晶珀」改名，连带范围只有这一个文件，不用翻脚本和场景。
## 带 [code]%d[/code]/[code]%s[/code] 的字段是格式串，参数含义写在各自的注释里。
class_name GameText
extends Resource

## 共享文案资源的默认路径。
const DEFAULT_PATH := "res://ui/text/game_text.tres"

@export var stage_names: PackedStringArray
@export var stage_effects: PackedStringArray
@export var stage_quotes: PackedStringArray
@export var stage_caption: String
@export var continue_action: String
@export var start_new_action: String
@export var victory_title: String
@export var menu_action: String

static var _shared: GameText

## 局内货币的名称。
@export var currency_name: String
## 局内货币的图标；留空时界面只显示名称与数量。
@export var currency_icon: Texture2D
## 顶栏货币，参数依次为名称、数量。
@export var currency_amount_format: String

## 顶栏幕数，参数为幕序号（从 1 开始）。
@export var act_label_format: String
## 顶栏生命，参数依次为当前生命、最大生命。
@export var health_label_format: String
## 顶栏卡组张数，参数为张数。
@export var deck_label_format: String
## 顶栏崩解度，参数依次为百分比、已探索地点数、当前幕地点总数。
@export var decay_label_format: String

## 顶栏种子，参数为格式化后的种子文本。
@export var seed_label_format: String
## 复制种子按钮文字。
@export var copy_seed_action: String
## 复制种子后的提示。
@export var copy_seed_message: String
## 存档按钮文字。
@export var save_action: String
## 存档菜单标题。
@export var save_menu_title: String
## 局外档案分区标题。
@export var profile_title: String
## 当前单局分区标题。
@export var current_run_title: String
## 没有单局存档时的提示。
@export var no_save_text: String
## 删除存档按钮文字。
@export var delete_action: String
## 立即保存按钮文字。
@export var save_now_action: String
## 关闭菜单按钮文字。
@export var close_action: String
## 存档时间，参数为时间字符串。
@export var saved_at_format: String
## 保存成功提示。
@export var save_success_message: String
## 保存失败提示。
@export var save_failed_message: String
## 读档失败提示。
@export var load_failed_message: String
## 删除成功提示。
@export var save_deleted_message: String
## 删除存档确认文案。
@export var delete_save_confirm: String
## 已有存档时开始新游戏的确认文案。
@export var overwrite_save_confirm: String
## 已有存档时只允许继续的提示。
@export var only_continue_message: String
## 自动存档栏名称。
@export var auto_slot_name: String
## 自动存档栏说明。
@export var auto_slot_hint: String
## 手动存档栏名称，参数为栏位序号（从 1 开始）。
@export var manual_slot_name_format: String
## 空栏位提示。
@export var empty_slot_text: String
## 保存到指定栏位按钮文字。
@export var save_to_slot_action: String
## 读取指定栏位按钮文字。
@export var load_slot_action: String
## 删除指定栏位按钮文字。
@export var delete_slot_action: String
## 覆盖已有栏位的确认文案。
@export var overwrite_slot_confirm: String
## 删除指定栏位的确认文案，参数为栏位名称。
@export var delete_slot_confirm: String
## 战斗中禁止存档的提示。
@export var save_blocked_in_battle: String
## 暂停菜单标题。
@export var pause_title: String
## 继续游戏按钮文字。
@export var resume_action: String
## 设置按钮文字。
@export var settings_action: String
## 返回主菜单按钮文字。
@export var return_to_menu_action: String
## 返回主菜单确认文案。
@export var return_to_menu_confirm: String
## 放弃本局按钮文字。
@export var abandon_run_action: String
## 放弃本局确认文案。
@export var abandon_run_confirm: String
## 放弃本局后的提示。
@export var abandon_run_message: String
## 局外档案统计，参数依次为开局、通关、战败、战斗胜利次数。
@export var profile_stats_format: String
## 局外档案最远区域，参数为区域序号。
@export var profile_best_act_format: String
## 局外档案卡牌解锁数，参数为数量。
@export var profile_cards_format: String
## 单局摘要，参数依次为区域、生命、最大生命、晶珀、卡组张数。
@export var run_summary_format: String
## 角色选择界面的种子输入提示。
@export var seed_hint: String
## 随机种子按钮文字。
@export var random_seed_action: String

## 底部状态栏的默认提示。
@export var travel_hint: String
## 试图前往不可达地点时的提示。
@export var travel_rejected_message: String
## 进入新一幕时的提示，参数为幕序号（从 1 开始）。
@export var act_started_format: String

## 节点面板里进入下一幕的按钮文字。
@export var next_act_action: String
## 节点面板里返回地图的按钮文字。
@export var close_panel_action: String

## 序列符号在界面上的显示名。代码里是 `RED` / `BLUE` / `YI`，玩家看到什么字只取决于
## 这三个字段，改叫法只改这里。
@export var symbol_red_name: String
@export var symbol_blue_name: String
@export var symbol_yi_name: String
## 序列为空时的提示。
@export var sequence_empty_text: String

## 首个枢纽给的支援面板顶部的说明。
@export var hub_support_intro: String
## 枢纽的支援用掉之后，面板里剩下的说明。
@export var hub_activated_text: String
## 支援面板顶部还剩几次。
@export var support_remaining_format: String
## 只剩一次时的写法（说完就离开）。
@export var support_single_hint: String

## 藏品详情里的本局状态句。
@export var collectible_status_unused: String
@export var collectible_status_used: String
@export var collectible_status_passive: String
## 藏品详情里的使用提问，参数为藏品名。
@export var collectible_use_prompt_format: String

## 战斗中点了只作用于地图的藏品时的说明（按钮仍在但按不动）。
@export var collectible_use_map_only: String

## 藏品要在图上选落点时，状态行给的指示。
@export var collectible_pick_hint: String
## 选落点时点到了不能去的地方。
@export var collectible_pick_invalid: String
## 选落点被取消，参数为藏品名。
@export var collectible_pick_cancelled_format: String

## 序列条左端的小提示，说明新符号从哪一端加进来。
@export var sequence_grow_hint: String


## 符号的显示名。没有配置时返回空串并报警告，避免把代码标识符泄露到界面上。
func symbol_name(symbol: CardSequence.Symbol) -> String:
	match symbol:
		CardSequence.Symbol.RED:
			return symbol_red_name
		CardSequence.Symbol.BLUE:
			return symbol_blue_name
		CardSequence.Symbol.YI:
			return symbol_yi_name
	push_warning("文案资源没有为符号 %d 配置显示名。" % symbol)
	return ""


## 取共享的文案资源。所有文案字段都没有脚本默认值，唯一来源是 [code]game_text.tres[/code]；
## 资源缺失时退回一份空实例并报警告，免得界面直接报错，但这时界面会缺文字。
static func shared() -> GameText:
	if _shared == null:
		_shared = load(DEFAULT_PATH) as GameText
	if _shared == null:
		push_warning("找不到文案资源 %s，界面文字会缺。" % DEFAULT_PATH)
		_shared = GameText.new()
	return _shared


## ---- 引导关 ----
## 步骤进度，例如「引导 1/9」。
@export var tutorial_step_format: String
@export var tutorial_continue: String
@export var tutorial_skip: String
@export var tutorial_dismiss: String
## 点「跳过引导」后的二次确认。
@export var tutorial_skip_confirm: String
@export var tutorial_map_forward: String
@export var tutorial_battle_intent: String
@export var tutorial_free_play: String
@export var tutorial_cost_play: String
@export var tutorial_end_turn: String
@export var tutorial_settlement: String
@export var tutorial_map_second: String
@export var tutorial_second_battle: String
@export var tutorial_finish: String
@export var tutorial_complete_title: String
@export var tutorial_complete_body: String
## 单存档里已经有一局时，收尾文案要指向「回主菜单继续」而不是「开新的一局」。
@export var tutorial_complete_body_saved: String
@export var tutorial_complete_action_saved: String
@export var tutorial_complete_action: String
## 开始菜单上的「重玩引导」。
@export var tutorial_replay: String
## 设置里的「重置游戏进度」。
@export var reset_progress_action: String
@export var reset_progress_confirm: String
@export var reset_progress_done: String
