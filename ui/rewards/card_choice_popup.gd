class_name CardChoicePopup
extends CanvasLayer

const Sfx := preload("res://components/ui_sfx.gd")

## 通用卡牌选择弹窗：展示若干张牌，点击一张后发出 [signal chosen]，取消则发出
## [signal canceled]。弹窗独立于调用方所在的 Control 布局，用高 [member layer]
## 的 CanvasLayer 盖住当前界面。

signal chosen(card: CardData)
signal canceled

const GLOW_BUTTON := preload("res://shop/scripts/product_button.gd")
const MAX_CARD_SCALE := 1.8
const CARD_AREA_WIDTH := 1600.0
const CARD_GAP := 16.0

@onready var _title: Label = %Title
@onready var _card_row: HBoxContainer = %Cards
@onready var _cancel_button: Button = %Cancel
@onready var _dim: ColorRect = %Dim

var _buttons: Array[Button] = []
var _preview_acquisition := true
var _cancellable := true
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
	if event.is_action_pressed("ui_cancel") and _cancellable:
		_cancel_choice()
		get_viewport().set_input_as_handled()


## 展示 [param cards]；[param title] 为弹窗标题。重复调用会清空上一批卡牌。
## [param cancellable] 为 false 时隐藏返回按钮并禁用 Esc/点暗幕取消，必须选择一张。
func present(cards: Array[CardData], title := "选择一张牌", preview_acquisition := true, cancellable := true) -> void:
	_preview_acquisition = preview_acquisition
	_cancellable = cancellable
	_cancel_button.visible = cancellable
	_previous_focus = get_viewport().gui_get_focus_owner()
	_locked = false
	_title.text = title
	for child in _card_row.get_children():
		_card_row.remove_child(child)
		child.queue_free()
	_buttons.clear()
	var card_scale := _card_scale(cards.size())
	for card in cards:
		if card == null:
			continue
		var button := _make_card_button(card, card_scale)
		_card_row.add_child(button)
	visible = true
	# 不默认聚焦第一张：焦点框会和悬停框叠成两个选择框。
	if _cancel_button.visible:
		_cancel_button.grab_focus()


func _make_card_button(card: CardData, card_scale: float) -> Button:
	var button := GLOW_BUTTON.new()
	button.setup_card(card, card_scale)
	Sfx.tag(button, Sfx.CARD)
	button.face.position.x = 0.0
	if _preview_acquisition:
		button.pressed.connect(preload("res://ui/rewards/acquisition_detail.gd").present.bind(self, card, _on_card_pressed.bind(card)))
	else:
		button.pressed.connect(_on_card_pressed.bind(card))

	_buttons.append(button)
	return button


## 六张牌也要完整落在面板里；按视口宽度动态缩小，避免第五/第六张被裁掉。
func _card_scale(count: int) -> float:
	if count <= 0:
		return MAX_CARD_SCALE
	var viewport_width := get_viewport().get_visible_rect().size.x
	var available := clampf(viewport_width - 64.0, 640.0, CARD_AREA_WIDTH)
	var raw := (available - (count - 1) * CARD_GAP) / (count * 128.0)
	return clampf(raw, 0.8, MAX_CARD_SCALE)


func _on_card_pressed(card: CardData) -> void:
	if _locked:
		return
	_locked = true
	for button in _buttons:
		button.disabled = true
	chosen.emit(card)
	_close()


func _on_dim_input(event: InputEvent) -> void:
	if _cancellable and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_dim.accept_event()
		_cancel_choice()


func _cancel_choice() -> void:
	if _locked or not _cancellable:
		return
	_locked = true
	canceled.emit()
	_close()


func _close() -> void:
	visible = false
	if is_instance_valid(_previous_focus) and _previous_focus.is_inside_tree() and not _previous_focus.is_queued_for_deletion():
		_previous_focus.grab_focus()
	queue_free()
