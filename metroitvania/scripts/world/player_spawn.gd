extends Marker3D

## Spawns the player at this marker's position when the level loads.

const PlayerScene := preload("res://scenes/player/player.tscn")

@export_group("Ability Toggles")
@export var enable_ground_jumps := true
@export var enable_air_jumps := true
@export var enable_wall_jumps := true
@export var enable_slides := true
@export var enable_grapple := true
@export var enable_stomp := true


func _ready() -> void:
	var player: Player = PlayerScene.instantiate()
	player.enable_ground_jumps = enable_ground_jumps
	player.enable_air_jumps = enable_air_jumps
	player.enable_wall_jumps = enable_wall_jumps
	player.enable_slides = enable_slides
	player.enable_grapple = enable_grapple
	player.enable_stomp = enable_stomp

	player.transform = transform
	add_sibling.call_deferred(player)
