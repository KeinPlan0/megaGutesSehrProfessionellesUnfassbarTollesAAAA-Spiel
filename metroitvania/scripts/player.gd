extends CharacterBody3D

const SPEED := 10.0
const JUMP_VELOCITY := 18.0
const COYOTE_TIME := 0.1
const MAX_AIR_JUMPS := 1
const MIN_SLIDE_SPEED := 6.0
const CROUCH_SPEED := 5.0
const SLIDE_FRICTION := 6.0
const STAND_HEIGHT := 2.0
const CROUCH_HEIGHT := 1.0
const ACCELERATION := 100.0
const DECELERATION := 100.0
const SLIDE_GRAVITY_MULTIPLIER := 6.0
const MAX_SLIDE_SPEED := 40.0
const DRAG := 5.0
const SLIDE_BOOST := 2.5
const DEFAULT_GRAVITY_MULTIPLYER = 3.0

const WALL_JUMP_BOOST := 0.0
const WALL_JUMP_UP := 18.0
const WALL_COYOTE_TIME := 0.5
const WALL_JUMP_LOCK_TIME := 0.1
const JUMP_BUFFER_TIME := 0.15

var gravity_multiplyer := DEFAULT_GRAVITY_MULTIPLYER

var coyote_timer := 0.0
var air_jumps := MAX_AIR_JUMPS
var is_crouching := false
var is_sliding := false
var wall_coyote_timer := 0.0
var wall_normal_x := 0.0
var wall_jump_lock_timer := 0.0
var last_wall_side := 0.0
var approach_speed := 0.0
var jump_buffer_timer := 0.0
var jump_buffer_waited := false
var stunned = false

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visuals: Node3D = $Node3D

func _ready() -> void:
	collision_shape.shape = collision_shape.shape.duplicate()
	floor_snap_length = 1.0

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta * gravity_multiplyer

	coyote_timer = COYOTE_TIME if is_on_floor() else coyote_timer - delta

	if is_on_floor():
		gravity_multiplyer = DEFAULT_GRAVITY_MULTIPLYER
		air_jumps = MAX_AIR_JUMPS
		last_wall_side = 0.0
		jump_buffer_waited = false
		stunned = false

	if not is_on_wall():
		approach_speed = Vector2(velocity.x, velocity.y).length()

	if is_on_wall_only() and absf(get_wall_normal().y) < 0.1 and absf(get_wall_normal().x) > 0.5:
		wall_coyote_timer = WALL_COYOTE_TIME
		wall_normal_x = signf(get_wall_normal().x)
	else:
		wall_coyote_timer -= delta

	wall_jump_lock_timer -= delta

	var wall_ahead_x := 0.0
	if not is_on_floor() and wall_coyote_timer <= 0.0 and velocity.x != 0.0:
		var probe_x := absf(velocity.x) * JUMP_BUFFER_TIME
		if test_move(global_transform, Vector3(signf(velocity.x) * probe_x, 0.0, 0.0)):
			wall_ahead_x = -signf(velocity.x)

	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = JUMP_BUFFER_TIME
		jump_buffer_waited = false
	else:
		jump_buffer_timer -= delta

	if jump_buffer_timer > 0.0:
		if wall_coyote_timer > 0.0 and not is_on_floor() and wall_normal_x != last_wall_side:
			var speed_x := minf(approach_speed + WALL_JUMP_BOOST, MAX_SLIDE_SPEED)
			var entry := Vector2(velocity.x, velocity.y)
			velocity.x = wall_normal_x * speed_x
			velocity.y = WALL_JUMP_UP
			print("walljump side=", wall_normal_x, " entry=", entry, " approach=", snappedf(approach_speed, 0.1), " launch=", Vector2(velocity.x, velocity.y))
			wall_coyote_timer = 0.0
			wall_jump_lock_timer = WALL_JUMP_LOCK_TIME
			last_wall_side = wall_normal_x
			is_sliding = false
			jump_buffer_timer = 0.0
			jump_buffer_waited = false
		elif coyote_timer > 0.0:
			velocity.y = JUMP_VELOCITY
			coyote_timer = 0.0
			jump_buffer_timer = 0.0
			jump_buffer_waited = false
		elif air_jumps > 0 and (wall_ahead_x == 0.0 or wall_ahead_x == last_wall_side):
			velocity.y = JUMP_VELOCITY
			air_jumps -= 1
			jump_buffer_timer = 0.0
			jump_buffer_waited = false
		elif wall_ahead_x != 0.0:
			jump_buffer_waited = true
	elif jump_buffer_waited and air_jumps > 0:
		velocity.y = JUMP_VELOCITY
		air_jumps -= 1
		jump_buffer_waited = false

	var input_axis := Input.get_axis("move_left", "move_right")
	var wants_crouch := Input.is_action_pressed("crouch")

	var downhill_x := 0.0
	var slide_pull_x := 0.0
	if is_on_floor():
		var normal := get_floor_normal()
		var gravity := get_gravity()
		var along := gravity - normal * gravity.dot(normal)
		downhill_x = along.x * gravity_multiplyer
		slide_pull_x = along.x * SLIDE_GRAVITY_MULTIPLIER
		gravity_multiplyer = 3;
	if wants_crouch and is_on_floor() and not is_sliding and (absf(velocity.x) > MIN_SLIDE_SPEED or absf(downhill_x) > SLIDE_FRICTION):
		is_sliding = true
		is_crouching = true
		if absf(velocity.x) > MIN_SLIDE_SPEED and absf(velocity.x) <= SPEED:
			velocity.x *= SLIDE_BOOST

	if is_sliding:
		velocity.x += slide_pull_x * delta
		velocity.x = move_toward(velocity.x, 0.0, SLIDE_FRICTION * delta)
		velocity.x = clampf(velocity.x, -MAX_SLIDE_SPEED, MAX_SLIDE_SPEED)
		velocity.z = 0.0

		var current_horiz_speed := Vector2(velocity.x, velocity.z).length()
		if (current_horiz_speed <= CROUCH_SPEED and absf(downhill_x) <= SLIDE_FRICTION) or not is_on_floor() or not wants_crouch:
			is_sliding = false
			is_crouching = wants_crouch
	else:
		is_crouching = wants_crouch
		if not stunned:
			if is_on_floor():
				var target_speed := CROUCH_SPEED if is_crouching else SPEED
				var target_x := input_axis * target_speed
				var overspeed := absf(velocity.x) > absf(target_x) and signf(velocity.x) == signf(input_axis) and input_axis != 0.0
				var accel := DRAG if overspeed else (DECELERATION if input_axis == 0.0 else ACCELERATION)

				velocity.x = move_toward(velocity.x, target_x, accel * delta)
			elif wall_jump_lock_timer <= 0.0 and input_axis != 0.0 and (signf(velocity.x) != signf(input_axis) or absf(velocity.x) < SPEED):
				velocity.x = move_toward(velocity.x, input_axis * SPEED, ACCELERATION * delta)
		velocity.z = 0.0
	
	if !is_on_floor() and Input.is_action_just_pressed("stomp"):
		stunned = true
		is_sliding = false
		velocity.x = 0.0
		gravity_multiplyer = DEFAULT_GRAVITY_MULTIPLYER * 2
	
	_apply_crouch_shape()

	move_and_slide()

func _apply_crouch_shape() -> void:
	var target_height := CROUCH_HEIGHT if is_crouching else STAND_HEIGHT
	var capsule: CapsuleShape3D = collision_shape.shape
	if not is_crouching and capsule.height == CROUCH_HEIGHT:
		if test_move(global_transform, Vector3.UP * (STAND_HEIGHT - CROUCH_HEIGHT)):
			target_height = CROUCH_HEIGHT
	if capsule.height == target_height:
		return
	capsule.height = target_height
	var crouched := target_height == CROUCH_HEIGHT
	var offset := (CROUCH_HEIGHT - STAND_HEIGHT) / 2.0
	collision_shape.position.y = offset if crouched else 0.0
	var squash := CROUCH_HEIGHT / STAND_HEIGHT
	visuals.scale = Vector3(1.0, squash, 1.0) if crouched else Vector3.ONE
	visuals.position.y = offset if crouched else 0.0
