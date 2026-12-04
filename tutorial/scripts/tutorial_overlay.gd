## 引导关的文案面板与聚光遮罩。
##
## 只负责显示：显示哪一步、哪些区域要留亮、要不要等玩家点「继续」，都由
## [TutorialDirector] 决定。所有文字来自 [GameText]。
class_name TutorialOverlay
extends CanvasLayer

## 玩家点了「继续」。
signal continued
## 玩家点了「跳过引导」并在二次确认里确认了。
signal skipped
## 玩家点了「知道了」：只收起这块文案，步骤本身没变。
signal dismissed

const CONFIRM_DIALOG := preload("res://ui/confirm_dialog/confirm_dialog.tscn")

@onready var _spotlight: TutorialSpotlight = $Spotlight
@onready var _panel: PanelContainer = $Panel
@onready var _step_label: Label = %StepLabel
@onready var _text_label: Label = %TextLabel
@onready var _continue_button: Button = %ContinueButton
@onready var _skip_button: Button = %SkipButton

## 文案面板上那颗按钮点下去意味着什么。用枚举而不是比较按钮文案：
## 文案是玩家可见的字符串，随时可能被改得和「知道了」撞车，那时第 2 步就推不动了。
enum Action { CONTINUE, DISMISS }

## 玩家点了「知道了」之后不再画高亮，直到下一步。
var _dismissed := false
var _action := Action.CONTINUE


func _ready() -> void:
	_continue_button.pressed.connect(_on_continue_pressed)
	_skip_button.pressed.connect(_on_skip_pressed)


func _on_continue_pressed() -> void:
	if _action == Action.DISMISS:
		dismissed.emit()
		return
	continued.emit()


## 显示一步引导。[param ack] 为真时显示「继续」，等玩家点完再往下走；
## [param dismiss] 为真时按钮是「知道了」，只收起文案、不推进步骤。
func show_step(
	index: int,
	total: int,
	text: String,
	highlights: Array[Rect2],
	ack: bool,
	dismiss := false,
	outlines: Array[Rect2] = [],
) -> void:
	var copy := GameText.shared()
	# 没有要留亮的区域就不压暗屏幕：玩家该自己操作的时候，屏幕不该一直暗着。
	# 只有画框（不点亮）时也不压暗，光把框画出来。
	_dismissed = false
	_spotlight.visible = not highlights.is_empty() or not outlines.is_empty()
	_spotlight.set_holes(highlights)
	_spotlight.set_outlines(outlines)
	_step_label.text = copy.tutorial_step_format % [index, total]
	_text_label.text = text
	_action = Action.DISMISS if dismiss else Action.CONTINUE
	_continue_button.text = copy.tutorial_dismiss if dismiss else copy.tutorial_continue
	_continue_button.visible = ack or dismiss
	_skip_button.visible = true
	_skip_button.text = copy.tutorial_skip
	_panel.show()


## 跳过要过一道确认：按钮在屏幕角落、不拿键盘焦点，误触也不会直接跳掉。
func _on_skip_pressed() -> void:
	if get_node_or_null("SkipConfirm") != null:
		return
	var copy := GameText.shared()
	var dialog := CONFIRM_DIALOG.instantiate() as ConfirmDialog
	dialog.name = "SkipConfirm"
	dialog.message = copy.tutorial_skip_confirm
	dialog.confirm_text = copy.tutorial_skip
	dialog.cancel_text = copy.tutorial_continue
	dialog.confirmed.connect(func() -> void: skipped.emit())
	add_child(dialog)


## 只换高亮区域；目标在屏幕上移动时每帧调用，文案保持不变。
func set_highlights(highlights: Array[Rect2], outlines: Array[Rect2] = []) -> void:
	if _dismissed:
		return
	_spotlight.visible = not highlights.is_empty() or not outlines.is_empty()
	_spotlight.set_holes(highlights)
	_spotlight.set_outlines(outlines)


## 收起这一步的文案与高亮（「知道了」），步骤推进后会自动重新显示。
##
## 只收面板和遮罩：「跳过引导」得留在右下角——第 5 步可能还要打好几回合，
## 中途想退出引导不能没有入口。
func dismiss() -> void:
	_dismissed = true
	_panel.hide()
	_spotlight.visible = false


## 显示一条不需要高亮的提示，按钮文案由 [param action] 指定。
func show_message(title: String, body: String, action: String) -> void:
	_action = Action.CONTINUE
	_spotlight.visible = false
	_step_label.text = title
	_text_label.text = body
	_continue_button.text = action
	_continue_button.visible = true
	_skip_button.visible = false
	_panel.show()


## 收起引导界面（战败等情况下不再需要提示）。
func hide_all() -> void:
	var confirm := get_node_or_null("SkipConfirm")
	if confirm != null:
		confirm.queue_free()
	_panel.hide()
	_spotlight.visible = false
	_skip_button.hide()
