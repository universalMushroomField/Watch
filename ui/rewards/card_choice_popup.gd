class_name CardChoicePopup
extends CanvasLayer

## 通用卡牌选择弹窗：展示若干张牌，点击一张后发出 [signal chosen]，取消则发出
## [signal canceled]。弹窗独立于调用方所在的 Control 布局，用高 [member layer]
## 的 CanvasLayer 盖住当前界面。

signal chosen(card: CardData)
signal canceled

const CARD_SCENE := preload("res://cards/templates/sprite_tscn/default_card.tscn")
const CARD_SCALE := 1.5

@onready var _title: Label = %Title
@onready var _card_row: HBoxContainer = %Cards
@onready var _cancel_button: Button = %Cancel
@onready var _dim: ColorRect = %Dim

var _buttons: Array[Button] = []
var _locked := false
var _previous_focus: Control


func _ready() -> void:
	add_to_group("card_choice_popups")
	visible = false
	_cancel_button.pressed.connect(_cancel_choice)
	_dim.gui_input.connect(_on_dim_input)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_cancel_choice()
		get_viewport().set_input_as_handled()


## 展示 [param cards]；[param title] 为弹窗标题。重复调用会清空上一批卡牌。
func present(cards: Array[CardData], title := "选择一张牌") -> void:
	_previous_focus = get_viewport().gui_get_focus_owner()
	_locked = false
	_title.text = title
	for child in _card_row.get_children():
		_card_row.remove_child(child)
		child.queue_free()
	_buttons.clear()
	for card in cards:
		if card == null:
			continue
		var button := _make_card_button(card)
		_card_row.add_child(button)
		# CardView 的 _ready() 会重新打开 process；进入场景树后再关闭，
		# 让悬停动画完全由按钮的 mouse_entered / mouse_exited 驱动。
		for child in button.get_children():
			if child is CardView:
				(child as CardView).set_process(false)
	visible = true
	if not _buttons.is_empty():
		_buttons[0].grab_focus()
	else:
		_cancel_button.grab_focus()


func _make_card_button(card: CardData) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(210, 310)
	button.flat = true
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = card.display_name + "\n" + card.description
	button.pressed.connect(_on_card_pressed.bind(card))

	var view := CARD_SCENE.instantiate() as CardView
	view.show_card(card)
	view.set_process(false)
	button.mouse_entered.connect(view.set_hovered.bind(true))
	button.mouse_exited.connect(view.set_hovered.bind(false))
	for child in view.find_children("*", "Control", true, false):
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.scale = Vector2(CARD_SCALE, CARD_SCALE)
	view.position = (button.custom_minimum_size - view.custom_minimum_size * CARD_SCALE) * 0.5
	button.add_child(view)

	_buttons.append(button)
	return button


func _on_card_pressed(card: CardData) -> void:
	if _locked:
		return
	_locked = true
	for button in _buttons:
		button.disabled = true
	chosen.emit(card)
	_close()


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_dim.accept_event()
		_cancel_choice()


func _cancel_choice() -> void:
	if _locked:
		return
	_locked = true
	canceled.emit()
	_close()


func _close() -> void:
	visible = false
	if is_instance_valid(_previous_focus) and _previous_focus.is_inside_tree() and not _previous_focus.is_queued_for_deletion():
		_previous_focus.grab_focus()
	queue_free()
