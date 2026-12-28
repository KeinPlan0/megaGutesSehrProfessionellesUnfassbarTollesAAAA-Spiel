extends RefCounted

const JUMP_VELOCITY := 18.0
const JUMP_BUFFER_TIME := 0.15

var player: Player


func _init(player: Player) -> void:
	self.player = player


func update(delta: float) -> void:
	var wall_ahead_x := _probe_wall_ahead()

	if Input.is_action_just_pressed("jump"):
		player.jump_buffer_timer = JUMP_BUFFER_TIME
		player.jump_buffer_waited = false
	else:
		player.jump_buffer_timer -= delta

	if player.jump_buffer_timer > 0.0:
		var can_wall_jump := player.wall_coyote_timer > 0.0 and not player.is_on_floor() and player.wall_normal_x != player.last_wall_side
		if can_wall_jump:
			player.wall_jump()
		elif player.coyote_timer > 0.0:
			_ground_jump()
		elif player.air_jumps > 0 and (wall_ahead_x == 0.0 or wall_ahead_x == player.last_wall_side):
			_air_jump()
		elif wall_ahead_x != 0.0:
			player.jump_buffer_waited = true
	elif player.jump_buffer_waited and player.air_jumps > 0:
		_air_jump()


func reset() -> void:
	player.air_jumps = player.MAX_AIR_JUMPS
	player.coyote_timer = 0.0
	player.jump_buffer_timer = 0.0
	player.jump_buffer_waited = false


func _air_jump() -> void:
	if not player.enable_air_jumps:
		return
	player.velocity.y = JUMP_VELOCITY
	player.air_jumps -= 1
	player.end_grapple()
	player.consume_jump_buffer()


func _probe_wall_ahead() -> float:
	if player.is_on_floor() or player.wall_coyote_timer > 0.0 or player.velocity.x == 0.0:
		return 0.0
	var probe_x := absf(player.velocity.x) * JUMP_BUFFER_TIME
	if player.test_move(player.global_transform, Vector3(signf(player.velocity.x) * probe_x, 0.0, 0.0)):
		return -signf(player.velocity.x)
	return 0.0


func _ground_jump() -> void:
	if not player.enable_ground_jumps:
		return
	player.velocity.y = JUMP_VELOCITY
	player.coyote_timer = 0.0
	player.consume_jump_buffer()