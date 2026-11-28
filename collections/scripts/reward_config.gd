class_name CollectionRewardConfig
extends Resource

enum Mode { RANDOM, SPECIFIED, NONE }
@export var mode := Mode.RANDOM
@export var specified: Collectible
