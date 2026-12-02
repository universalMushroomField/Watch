extends AudioStreamPlayer

var alw_theme := preload("res://public/audios/music/theme_alw.mp3")
var battle_theme := preload("res://public/audios/music/theme_fight.mp3")

var battle_id := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus = &"Music"
	alw_theme.loop = true
	battle_theme.loop = true
	_play_theme(alw_theme)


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


func play_sfx(sound: AudioStream) -> void:
	if sound == null:
		return
	var player := AudioStreamPlayer.new()
	player.bus = &"SFX"
	player.stream = sound
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
