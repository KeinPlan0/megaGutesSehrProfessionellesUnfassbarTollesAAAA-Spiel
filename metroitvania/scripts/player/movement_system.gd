extends RefCounted

# Horizontal movement
const SPEED := 10.0
const CROUCH_SPEED := 5.0
const ACCELERATION := 100.0
const DECELERATION := 100.0
const DRAG := 5.0

# Sliding
const MIN_SLIDE_SPEED := 6.0
const SLIDE_FRICTION := 4.0
const SLIDE_GRAVITY_MULTIPLIER := 3.0
const SLIDE_BOOST := 2.5
const SLIDE_TERMINAL_SPEED := 36.0

var player: Player

func _init(player: Player) -> void:
	self.player = player

func update(delta: float, input_axis: float, wants_crouch: bool) -> void:
	var downhill_x := 0.0
	var slide_pull_x := 0.0
	if player.is_on_floor():
		var along_x := _gravity_along_floor().x
		downhill_x = along_x * player.gravity_multiplier
		slide_pull_x = along_x * SLIDE_GRAVITY_MULTIPLIER

	if player.is_sliding and not player.enable_slides:
		player.is_sliding = false

	_try_start_slide(wants_crouch, downhill_x)

	if player.is_sliding:
		_apply_slide(delta, downhill_x, slide_pull_x, wants_crouch)
	else:
		_apply_normal_movement(delta, input_axis, wants_crouch)


func reset() -> void:
	player.is_sliding = false
	player.is_crouching = false


func _gravity_along_floor() -> Vector3:
	var gravity := player.get_gravity()
	var normal := player.get_floor_normal()
	return gravity - normal * gravity.dot(normal)


func _try_start_slide(wants_crouch: bool, downhill_x: float) -> void:
	if not player.enable_slides or not wants_crouch or not player.is_on_floor() or player.is_sliding:
		return
	var moving_fast := absf(player.velocity.x) > MIN_SLIDE_SPEED
	var on_steep_slope := absf(downhill_x) > SLIDE_FRICTION
	if not (moving_fast or on_steep_slope):
		return
	player.is_sliding = true
	player.is_crouching = true
	if moving_fast and absf(player.velocity.x) <= SPEED:
		player.velocity.x *= SLIDE_BOOST


func _apply_slide(delta: float, downhill_x: float, slide_pull_x: float, wants_crouch: bool) -> void:
	var pull := slide_pull_x
	if signf(pull) == signf(player.velocity.x):
		pull *= 1.0 - clampf(absf(player.velocity.x) / SLIDE_TERMINAL_SPEED, 0.0, 1.0)
	player.velocity.x += pull * delta
	player.velocity.x = move_toward(player.velocity.x, 0.0, SLIDE_FRICTION * delta)
	player.velocity.z = 0.0

	var current_horiz_speed := Vector2(player.velocity.x, player.velocity.z).length()
	var slowed_down := current_horiz_speed <= CROUCH_SPEED and absf(downhill_x) <= SLIDE_FRICTION
	if slowed_down or not player.is_on_floor() or not wants_crouch:
		player.is_sliding = false
		player.is_crouching = wants_crouch


func _apply_normal_movement(delta: float, input_axis: float, wants_crouch: bool) -> void:
	player.is_crouching = wants_crouch
	if not player.stunned:
		if player.is_on_floor():
			var target_speed := CROUCH_SPEED if player.is_crouching else SPEED
			var target_x := input_axis * target_speed
			var overspeed := absf(player.velocity.x) > absf(target_x) and signf(player.velocity.x) == signf(input_axis) and input_axis != 0.0
			var accel := DRAG if overspeed else (DECELERATION if input_axis == 0.0 else ACCELERATION)

			player.velocity.x = move_toward(player.velocity.x, target_x, accel * delta)
		elif player.wall_jump_lock_timer <= 0.0 and input_axis != 0.0 and (signf(player.velocity.x) != signf(input_axis) or absf(player.velocity.x) < SPEED):
			player.velocity.x = move_toward(player.velocity.x, input_axis * SPEED, ACCELERATION * delta)
	player.velocity.z = 0.0
