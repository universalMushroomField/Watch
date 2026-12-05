## UI 音效约定：按钮按下时播放哪条音效，写在节点的 `ui_sfx` meta 上；
## 鼠标进入按钮时默认播放 btn_into，卡牌悬停改用 card_select。
##
## [AudioManager] 会给场景树里的所有 [BaseButton] 自动挂按下与鼠标进入音效：
## 默认按钮按下播 btn_select、进入播 btn_into，卡牌选择类按钮标记为 [constant CARD]，
## 只是展示卡面、没有动作的预览按钮按下标记为 [constant NONE]。
class_name UiSfx
extends RefCounted

const META := &"ui_sfx"
## 鼠标进入音效类型；普通按钮默认 BUTTON，卡牌悬停标记为 CARD。
const HOVER_META := &"ui_sfx_hover"
## 普通按钮。
const BUTTON := &"button"
## 卡牌选择按钮（三选一、奖励选牌、商店买牌等）。
const CARD := &"card"
## 不播放音效（纯展示、无动作的按钮）。
const NONE := &"none"


## 鼠标进入卡牌时统一播卡牌音效；同一张卡 150ms 内只播一次。
const HOVER_TIME_META := &"_card_sfx_time"


## 标记按钮按下时使用的音效；[param button] 也可以是任意 [BaseButton] 子类。
static func tag(button: BaseButton, kind: StringName) -> void:
	if button == null:
		return
	button.set_meta(META, kind)


## 标记按钮鼠标进入时使用的音效；卡牌按钮用 [constant CARD] 交给卡面逻辑。
static func tag_hover(control: Control, kind: StringName) -> void:
	if control == null:
		return
	control.set_meta(HOVER_META, kind)


## 鼠标进入卡牌区域时播放 card_select；卡牌在按钮里时由外层按钮调用。
static func play_card_hover(control: Control) -> void:
	if control == null or Engine.is_editor_hint() or not control.is_inside_tree():
		return
	var now := Time.get_ticks_msec()
	if now - int(control.get_meta(HOVER_TIME_META, -10000)) < 150:
		return
	control.set_meta(HOVER_TIME_META, now)
	var audio := control.get_tree().root.get_node_or_null("AudioManager")
	if audio != null and audio.has_method("play_ui"):
		audio.call("play_ui", CARD)
