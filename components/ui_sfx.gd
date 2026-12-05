## UI 音效约定：按钮按下时播放哪条音效，写在节点的 `ui_sfx` meta 上。
##
## [AudioManager] 会给场景树里的所有 [BaseButton] 自动挂按下音效：
## 默认播按钮音效，卡牌选择类按钮标记为 [constant CARD]，
## 只是展示卡面、没有动作的预览按钮标记为 [constant NONE]。
class_name UiSfx
extends RefCounted

const META := &"ui_sfx"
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
