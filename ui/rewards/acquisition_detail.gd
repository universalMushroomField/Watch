extends Window

## 这个窗口的三种用法：领取、购买、只是看一眼。
## 查看模式下不问「是否领取」，按钮只有「使用/关闭」，避免复用获取流程时读错标题。
enum Mode { ACQUIRE, PURCHASE, VIEW }

const PANEL := preload("res://public/ui/main_theme.tres")
const CARD := preload("res://cards/templates/sprite_tscn/default_card.tscn")
const DIALOG_TEXTURE := preload("res://public/ui/kit/dialog_fix.png")
const ICON_BACK := preload("res://public/ui/kit/ic-back_fix.png")
const STAMP := preload("res://public/ui/kit/result_stamp_fix.png")


## [param detail_level] 藏品在本局的档位（-1 表示用资源自带的等级）；
## [param prompt] 自定对话框里的提问句，留空时按价格/领取自动生成。
## [param mode] 见 [enum Mode]；`ACQUIRE` 且带价格时按购买处理，兼容旧调用。
## [param blocked_reason] 非空时按钮仍在但按不动，界面里写明原因
## （战斗中遇到只作用于地图的藏品就是这条路径）。
static func present(host: Node, entry: Resource, confirm: Callable, price := -1, action_text := "",
		detail_level := -1, prompt := "", mode := Mode.ACQUIRE, blocked_reason := "") -> void:
	if host.has_node("AcquisitionDetail"):
		return
	var dialog := new()
	dialog.name = "AcquisitionDetail"
	dialog.transient = true
	dialog.exclusive = true
	dialog.borderless = true
	dialog.unresizable = true
	dialog.theme = PANEL
	dialog.visible = false
	host.add_child(dialog)
	dialog.add_to_group("acquisition_details")
	dialog._build(entry, confirm, price, action_text, detail_level, prompt, mode, blocked_reason)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered_clamped(Vector2i(960, 474), 0.94)


func _build(entry: Resource, confirm: Callable, price: int, action_text: String,
		detail_level := -1, prompt := "", mode := Mode.ACQUIRE, blocked_reason := "") -> void:
	var viewing := mode == Mode.VIEW
	var purchase := mode == Mode.PURCHASE or (mode == Mode.ACQUIRE and price >= 0)
	var panel := PanelContainer.new()
	var dialog_style := StyleBoxTexture.new()
	dialog_style.texture = DIALOG_TEXTURE
	dialog_style.texture_margin_left = 8
	dialog_style.texture_margin_top = 8
	dialog_style.texture_margin_right = 8
	dialog_style.texture_margin_bottom = 8
	dialog_style.content_margin_left = 22
	dialog_style.content_margin_top = 18
	dialog_style.content_margin_right = 22
	dialog_style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", dialog_style)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.z_index = 1
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)
	var collectible := entry as Collectible
	var card := entry as CardData
	var level := detail_level if detail_level > 0 else (collectible.level if collectible else 1)
	var title_text := ""
	if collectible != null:
		title_text = collectible.display_name + CardText.level_suffix(level)
	else:
		title_text = card.face_name()
	var title_label := Label.new()
	title_label.text = title_text
	title_label.add_theme_font_size_override("font_size", 32)
	box.add_child(title_label)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 32)
	box.add_child(body)
	var art := CenterContainer.new()
	art.custom_minimum_size.x = 200
	body.add_child(art)
	if collectible:
		var stamp := TextureRect.new()
		stamp.name = "CollectibleStamp"
		stamp.texture = STAMP
		stamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		stamp.custom_minimum_size = Vector2(210, 210)
		stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stamp.modulate = Color(1, 1, 1, 0.68)
		art.add_child(stamp)
		var face := collectible.card_scene.instantiate() as CollectibleCard
		face.item = collectible
		art.add_child(face)
	else:
		var face := CARD.instantiate() as CardView
		face.show_card(card)
		art.add_child(face)
		face.set_process(false)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy.add_theme_constant_override("separation", 16)
	scroll.add_child(copy)
	if collectible:
		_paragraph(copy, collectible.description_at(level), false)
	else:
		_paragraph(copy, card.description_text(), false)
	if collectible and not collectible.lore.is_empty():
		_paragraph(copy, collectible.lore, true)
	var question_text := prompt
	if question_text.is_empty() and not viewing:
		question_text = ("是否消耗 %d %s购买「%s」？" % [price, GameText.shared().currency_name, title_text]
				if purchase else "是否领取「%s」？" % title_text)
	if not question_text.is_empty() or not blocked_reason.is_empty():
		var question := Label.new()
		question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if blocked_reason.is_empty():
			question.text = question_text
		else:
			# 按钮按不动时原因必须写在正文里：禁用的按钮收不到鼠标，tooltip 不会出现。
			question.name = "Blocked"
			question.text = blocked_reason
			question.add_theme_color_override("font_color", ArtPalette.color(43))
		box.add_child(question)
	var actions := HBoxContainer.new()
	box.add_child(actions)
	var cancel := Button.new()
	cancel.name = "Cancel"
	cancel.theme_type_variation = &"SecondaryButton"
	cancel.text = "关闭" if viewing else "返回"
	var back := AtlasTexture.new()
	back.atlas = ICON_BACK
	back.region = Rect2(0, 0, 160, 160)
	cancel.icon = back
	cancel.expand_icon = true
	cancel.add_theme_constant_override("icon_max_width", 22)
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.custom_minimum_size.y = 48
	cancel.pressed.connect(queue_free)
	actions.add_child(cancel)
	var accept := Button.new()
	accept.name = "Confirm"
	var accent := StyleBoxFlat.new()
	accent.bg_color = ArtPalette.color(1)
	accept.add_theme_stylebox_override("normal", accent)
	var highlight := accent.duplicate() as StyleBoxFlat
	highlight.bg_color = ArtPalette.color(2)
	accept.add_theme_stylebox_override("hover", highlight)
	accept.text = action_text if not action_text.is_empty() else ("确认购买" if purchase else "确认领取")
	accept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	accept.pressed.connect(func():
		if not is_queued_for_deletion():
			hide()
			queue_free()
			if confirm.is_valid():
				confirm.call())
	if not blocked_reason.is_empty():
		accept.disabled = true
		accept.tooltip_text = blocked_reason
	actions.add_child(accept)
	if viewing and action_text.is_empty():
		accept.hide()
		cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.grab_focus()


func _paragraph(parent: Control, value: String, story: bool) -> void:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = value
	label.add_theme_font_size_override("font_size", 20 if story else 24)
	if story:
		label.add_theme_color_override("font_color", ArtPalette.color(43))
	parent.add_child(label)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()
