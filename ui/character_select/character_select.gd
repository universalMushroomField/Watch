class_name CharacterSelect
extends Control

const Sfx := preload("res://components/ui_sfx.gd")

## 从「重玩引导」进来时为 true，忽略「已看过引导」的标记。
static var force_tutorial := false

const CARD_PREVIEW := preload("res://shop/scripts/product_button.gd")
const RUN := preload("res://run/templates/run.tscn")
## 与牌堆浏览一致：一行按最多五张卡计算单张大小。
const DECK_COLUMNS := 5
const CARD_BASE_WIDTH := 128.0
@export var characters: Array[PackedScene] = [preload("res://character/templates/character_a.tscn")]

var selected: PackedScene
var _starting_run := false

func _ready() -> void:
	var group := ButtonGroup.new()
	for scene in characters:
		var character := scene.instantiate() as CharacterSelectable
		character._show_head()
		var button := Button.new()
		button.text = character.character_name
		button.toggle_mode = true
		button.button_group = group
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		if character.sprite != null:
			var sprite := character.sprite
			button.icon = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
		button.pressed.connect(_select.bind(scene, character.character_name, character.deck))
		%Roster.add_child(button)
		character.free()
	%Confirm.pressed.connect(_confirm)
	%Back.pressed.connect(func() -> void:
		# 取消选择时也取消「重玩引导」的意图，否则下次「开始游戏」还会进引导。
		force_tutorial = false
		get_tree().change_scene_to_file("res://ui/start_menu/start_menu.tscn"))
	%RandomSeedButton.pressed.connect(_on_random_seed_pressed)
	%SeedInput.text = SeedGenerator.format_seed(SeedGenerator.run_seed)
	if %Roster.get_child_count() > 0:
		%Roster.get_child(0).grab_focus()


func _on_random_seed_pressed() -> void:
	SeedGenerator.randomize_run_seed()
	%SeedInput.text = SeedGenerator.format_seed(SeedGenerator.run_seed)


func _select(scene: PackedScene, title: String, deck: CardDeck) -> void:
	selected = scene
	for child in %Cards.get_children():
		%Cards.remove_child(child)
		child.queue_free()
	%Confirm.disabled = deck == null
	var card_scale := _deck_card_scale()
	var count := 0
	if deck != null:
		for card in deck.cards:
			var view := CARD_PREVIEW.new()
			view.setup_card(card, card_scale)
			view.mouse_default_cursor_shape = Control.CURSOR_ARROW
			Sfx.tag(view, Sfx.NONE)
			%Cards.add_child(view)
			count += 1
	%DeckTitle.text = "%s 的初始卡组（%d 张）" % [title, count]
	%Scroll.scroll_vertical = 0


## 与牌堆浏览保持同尺寸：直接按牌堆面板的宽度公式算单张大小。
## 牌堆面板占窗口 86%，内部扣掉 Content 48、滚动条 12、GridMargin 32。
func _deck_card_scale() -> float:
	var available := get_viewport_rect().size.x * 0.86 - 48.0 - 12.0 - 32.0
	var card_width := (available - 12.0 * float(DECK_COLUMNS - 1)) / float(DECK_COLUMNS)
	if card_width < 1.0:
		return 1.0
	return floorf(card_width) / CARD_BASE_WIDTH


func _confirm() -> void:
	if _starting_run or selected == null or %Confirm.disabled:
		return
	var seed_value := SeedGenerator.parse_seed(%SeedInput.text)
	if seed_value == 0:
		SeedGenerator.randomize_run_seed()
	else:
		SeedGenerator.set_run_seed(seed_value)
	_starting_run = true
	%Confirm.disabled = true
	begin_run(get_tree(), selected, force_tutorial or not bool(SettingsManager.get_value("gameplay/tutorial_done")))
	force_tutorial = false


## 开一局。引导关和正式局的差别只有三处：标记位、不写档、固定教学地图。
## [param tree] 由调用方给，这样引导导演也能在流程中间直接开正式局。
static func begin_run(tree: SceneTree, character: PackedScene, tutorial: bool) -> void:
	var run := RUN.instantiate() as RunState
	run.run_seed = SeedGenerator.run_seed
	run.tutorial = tutorial
	run.character_scene_path = character.resource_path
	run.player_character = character.instantiate() as CharacterSelectable
	if run.player_character.sprite != null:
		run.player_character.sprite.hide()
	run.add_child(run.player_character)
	# 等单局节点进入场景树、地图视图完成初始化后再记录开局并写档，
	# 否则会先写入一份没有地图和玩家的半成品存档。引导关不写档。
	if not tutorial:
		run.ready.connect(func() -> void: SaveManager.begin_run(run), CONNECT_ONE_SHOT)
	SceneTransition.show_transition(tree, func() -> void:
		var error := tree.change_scene_to_node(run)
		if error != OK:
			push_error("确认角色后切换场景失败：%s" % error_string(error)))
