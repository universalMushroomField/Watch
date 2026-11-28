class_name CollectionBonus
extends Resource

@export var max_health_delta: int

func apply(player: RunPlayerState) -> void:
	player.change_max_health(max_health_delta)
