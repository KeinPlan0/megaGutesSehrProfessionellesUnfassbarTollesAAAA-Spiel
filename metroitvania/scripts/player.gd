extends CharacterBody3D

const SPEED := 10.0
const JUMP_VELOCITY := 18.0
const COYOTE_TIME := 0.1
const MIN_SLIDE_SPEED := 6.0
const CROUCH_SPEED := 5.0
const SLIDE_FRICTION := 8.0
const STAND_HEIGHT := 2.0
const CROUCH_HEIGHT := 1.0
const ACCELERATION := 100.0
const DECELERATION := 100.0
const GRAVITY_MULTIPLIER := 3.0
const MAX_SLIDE_SPEED := 30.0
const DRAG := 5.0

var coyote_timer := 0.0
var is_crouching := false
var is_sliding := false
var slide_speed := 1.5

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visuals: Node3D = $Node3D

func _ready() -> void:
	collision_shape.shape = collision_shape.shape.duplicate()
	floor_snap_length = 1.0

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta * GRAVITY_MULTIPLIER

	coyote_timer = COYOTE_TIME if is_on_floor() else coyote_timer - delta

	if Input.is_action_just_pressed("jump") and coyote_timer > 0.0:
		velocity.y = JUMP_VELOCITY
		coyote_timer = 0.0

	var input_axis := Input.get_axis("move_left", "move_right")
	var wants_crouch := Input.is_action_pressed("crouch")

	var downhill := Vector3.ZERO
	if is_on_floor():
		var normal := get_floor_normal()
		var gravity := get_gravity() * GRAVITY_MULTIPLIER
		downhill = gravity - normal * gravity.dot(normal)

	if wants_crouch and is_on_floor() and not is_sliding and (absf(velocity.x) > MIN_SLIDE_SPEED or absf(downhill.x) > SLIDE_FRICTION):
		is_sliding = true
		is_crouching = true
		if absf(velocity.x) > MIN_SLIDE_SPEED:
			velocity.x *= slide_speed

	if is_sliding:
		velocity.x += downhill.x * delta
		velocity.x = move_toward(velocity.x, 0.0, SLIDE_FRICTION * delta)
		velocity.x = clampf(velocity.x, -MAX_SLIDE_SPEED, MAX_SLIDE_SPEED)
		velocity.z = 0.0

		var current_horiz_speed := Vector2(velocity.x, velocity.z).length()
		if (current_horiz_speed <= CROUCH_SPEED and absf(downhill.x) <= SLIDE_FRICTION) or not is_on_floor() or not wants_crouch:
			is_sliding = false
			is_crouching = wants_crouch
	else:
		is_crouching = wants_crouch
		if is_on_floor():
			var target_speed := CROUCH_SPEED if is_crouching else SPEED
			var target_x := input_axis * target_speed
			var overspeed := absf(velocity.x) > absf(target_x) and signf(velocity.x) == signf(input_axis) and input_axis != 0.0
			var accel := DRAG if overspeed else (DECELERATION if input_axis == 0.0 else ACCELERATION)
			velocity.x = move_toward(velocity.x, target_x, accel * delta)
		elif input_axis != 0.0 and (signf(velocity.x) != signf(input_axis) or absf(velocity.x) < SPEED):
			velocity.x = move_toward(velocity.x, input_axis * SPEED, ACCELERATION * delta)
		velocity.z = 0.0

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
