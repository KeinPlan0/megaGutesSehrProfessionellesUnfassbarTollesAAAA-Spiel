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

var coyote_timer := 0.0
var is_crouching := false
var is_sliding := false
var slide_speed := 1.5

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visuals: Node3D = $Node3D

func _ready() -> void:
	collision_shape.shape = collision_shape.shape.duplicate()

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta * GRAVITY_MULTIPLIER

	coyote_timer = COYOTE_TIME if is_on_floor() else coyote_timer - delta

	if Input.is_action_just_pressed("jump") and coyote_timer > 0.0:
		velocity.y = JUMP_VELOCITY
		coyote_timer = 0.0

	var input_axis := Input.get_axis("move_left", "move_right")
	var wants_crouch := Input.is_action_pressed("crouch")

	if wants_crouch and is_on_floor() and not is_sliding and absf(velocity.x) > MIN_SLIDE_SPEED:
		is_sliding = true
		is_crouching = true
		velocity.x *= slide_speed

	if is_sliding:
		velocity.x = move_toward(velocity.x, 0.0, SLIDE_FRICTION * delta)
		velocity.z = 0.0

		var current_horiz_speed := Vector2(velocity.x, velocity.z).length()
		if current_horiz_speed <= CROUCH_SPEED or not is_on_floor() or not wants_crouch:
			is_sliding = false
			is_crouching = wants_crouch
	else:
		is_crouching = wants_crouch
		var target_speed := CROUCH_SPEED if is_crouching else SPEED
		var accel := DECELERATION if input_axis == 0.0 else ACCELERATION
		velocity.x = move_toward(velocity.x, input_axis * target_speed, accel * delta)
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
