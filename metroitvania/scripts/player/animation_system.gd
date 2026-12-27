extends RefCounted

const TURN_SPEED := 12.0

var player: Player


func _init(player: Player) -> void:
	self.player = player


func update(delta: float) -> void:
	_update_animation()
	_update_facing(delta)


func _update_facing(delta: float) -> void:
	var target_yaw := 0.0
	if absf(player.velocity.x) > 0.5:
		target_yaw = PI / 2.0 if player.velocity.x > 0.0 else -PI / 2.0
	player.visuals.rotation.y = lerp_angle(player.visuals.rotation.y, target_yaw, minf(TURN_SPEED * delta, 1.0))


func _update_animation() -> void:
	if player.is_on_floor() and absf(player.velocity.x) > 0.5:
		if not player.animation_player.is_playing():
			player.animation_player.play("run")
	else:
		player.animation_player.pause()

