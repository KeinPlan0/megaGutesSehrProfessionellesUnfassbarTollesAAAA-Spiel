extends RefCounted

var player: Player


func _init(player: Player) -> void:
	self.player = player


func update() -> void:
	if not player.enable_stomp or player.is_on_floor() or not Input.is_action_just_pressed("stomp"):
		return
	player.stunned = true
	player.is_sliding = false
	player.end_grapple()
	player.velocity.x = 0.0
	player.gravity_multiplier = player.DEFAULT_GRAVITY_MULTIPLIER * 2.0
