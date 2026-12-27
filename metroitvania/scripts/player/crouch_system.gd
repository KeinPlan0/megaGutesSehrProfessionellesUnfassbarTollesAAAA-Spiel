extends RefCounted

const STAND_HEIGHT := 2.0
const CROUCH_HEIGHT := 1.0

var player: Player


func _init(player: Player) -> void:
	self.player = player


func update() -> void:
	var target_height := CROUCH_HEIGHT if player.is_crouching else STAND_HEIGHT
	var capsule: CapsuleShape3D = player.collision_shape.shape
	if not player.is_crouching and capsule.height == CROUCH_HEIGHT and not _can_stand_up():
		target_height = CROUCH_HEIGHT
	if capsule.height == target_height:
		return
	capsule.height = target_height

	var crouched := target_height == CROUCH_HEIGHT
	var offset := (CROUCH_HEIGHT - STAND_HEIGHT) / 2.0
	var squash := CROUCH_HEIGHT / STAND_HEIGHT
	player.collision_shape.position.y = player.stand_collision_y + (offset if crouched else 0.0)
	player.visuals.scale = Vector3(1.0, squash, 1.0) if crouched else Vector3.ONE
	# Squash around the model's feet so it stays grounded in both states.
	player.visuals.position.y = player.stand_visuals_y + (player.model.position.y * (1.0 - squash) if crouched else 0.0)


func _can_stand_up() -> bool:
	return not player.test_move(player.global_transform, Vector3.UP * (STAND_HEIGHT - CROUCH_HEIGHT))
