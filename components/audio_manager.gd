extends AudioStreamPlayer

const Sfx := preload("res://components/ui_sfx.gd")

var alw_theme := preload("res://public/audios/music/theme_alw.mp3")
var battle_theme := preload("res://public/audios/music/theme_fight.mp3")

## UI 按钮与卡牌选择音效。
const UI_BUTTON_SFX := preload("res://public/audios/sfx/btn_select.mp3")
const UI_BUTTON_HOVER_SFX := preload("res://public/audios/sfx/btn_into.mp3")
const UI_CARD_SFX := preload("res://public/audios/sfx/card_select.mp3")
## 已经挂过按下/悬停音效的按钮标记，避免节点重新入树时重复连接。
const HOOKED_META := &"_ui_sfx_hooked"

## 每次实际播放一条音效时发出，供测试与调试观察。
signal sfx_played(sound: AudioStream)

var battle_id := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus = &"Music"
	alw_theme.loop = true
	battle_theme.loop = true
	_play_theme(alw_theme)
	# 所有按钮统一挂按下与鼠标进入音效；卡牌选择类按钮在 meta 里改用 card_select。
	get_tree().node_added.connect(_on_node_added)
	_hook_buttons(get_tree().root)


func enter_battle(battle: Node) -> void:
	battle_id = battle.get_instance_id()
	battle.tree_exiting.connect(_leave_battle.bind(battle_id), CONNECT_ONE_SHOT)
	battle.connect("finished", _leave_battle.bind(battle_id).unbind(1), CONNECT_ONE_SHOT)
	_play_theme(battle_theme)


func _leave_battle(id: int) -> void:
	if id == battle_id:
		battle_id = 0
		_play_theme(alw_theme)


func _play_theme(theme: AudioStream) -> void:
	if stream != theme:
		stream = theme
		play()


## 按 UI 音效类型播放；未知值按普通按钮处理。
func play_ui(kind: StringName = Sfx.BUTTON) -> void:
	match kind:
		Sfx.NONE:
			return
		Sfx.CARD:
			play_sfx(UI_CARD_SFX)
		_:
			play_sfx(UI_BUTTON_SFX)


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		_hook_button(node as BaseButton)


func _hook_buttons(tree_root: Node) -> void:
	for node in tree_root.find_children("*", "BaseButton", true, false):
		_hook_button(node as BaseButton)


func _hook_button(button: BaseButton) -> void:
	if button.has_meta(HOOKED_META):
		return
	button.set_meta(HOOKED_META, true)
	button.pressed.connect(_play_button_sfx.bind(button))
	if not button.mouse_entered.is_connected(_play_button_hover):
		button.mouse_entered.connect(_play_button_hover.bind(button))


func _play_button_sfx(button: BaseButton) -> void:
	play_ui(StringName(button.get_meta(Sfx.META, Sfx.BUTTON)))


## 鼠标进入按钮范围时播放 btn_into；卡牌按钮由卡面/商品按钮自己播 card_select。
func _play_button_hover(button: BaseButton) -> void:
	if button.disabled:
		return
	if StringName(button.get_meta(Sfx.HOVER_META, Sfx.BUTTON)) == Sfx.CARD:
		return
	# NONE 只用于纯展示按钮：按下静音，鼠标进入也不额外发声。
	if StringName(button.get_meta(Sfx.META, Sfx.BUTTON)) == Sfx.NONE:
		return
	play_sfx(UI_BUTTON_HOVER_SFX)


func play_sfx(sound: AudioStream) -> void:
	if sound == null:
		return
	var player := AudioStreamPlayer.new()
	player.bus = &"SFX"
	player.stream = sound
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	sfx_played.emit(sound)
