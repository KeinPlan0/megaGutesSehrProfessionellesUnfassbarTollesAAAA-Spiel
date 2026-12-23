extends CharacterBody3D
class_name Player

# General Player Stats
const SPEED_CEILING := 50.0
const FLOOR_SNAP_LENGTH := 1.0
const TURN_SPEED := 12.0

# Jumping
const JUMP_VELOCITY := 18.0
const MAX_AIR_JUMPS := 1
const COYOTE_TIME := 0.1
const JUMP_BUFFER_TIME := 0.15
const DEFAULT_GRAVITY_MULTIPLIER := 3.0

# Crouching
const STAND_HEIGHT := 2.0
const CROUCH_HEIGHT := 1.0

# Particles
const DUST_MIN_SPEED := 0.5
const SLIDE_DUST_MULT := 5.0

# Kill Player
const KILL_PLANE_Y := -50.0

@export_group("Ability Toggles")
@export var enable_ground_jumps := true
@export var enable_air_jumps := true
@export var enable_wall_jumps := true
@export var enable_slides := true
@export var enable_grapple := true
@export var enable_stomp := true

#-------------------------------------------------------------------------------
# Grapple System
const GrappleSystem := preload("res://scripts/player/grapple_system.gd")
var grapple := GrappleSystem.new(self)
var is_grappling: bool:
	get: return grapple.is_grappling

func end_grapple() -> void:
	grapple.end()
#-------------------------------------------------------------------------------
# Movement System
const MovementSystem := preload("res://scripts/player/movement_system.gd")
var movement := MovementSystem.new(self)

#-------------------------------------------------------------------------------
# Wall System
var wall_coyote_timer := 0.0
var wall_normal_x := 0.0
var wall_jump_lock_timer := 0.0
var last_wall_side := 0.0

var jump_buffer_timer := 0.0
var jump_buffer_waited := false

const WallSystem := preload("res://scripts/player/wall_system.gd")
var wall := WallSystem.new(self)
#-------------------------------------------------------------------------------

var gravity_multiplier := DEFAULT_GRAVITY_MULTIPLIER
var stunned := false
var spawn_position: Vector3

var coyote_timer := 0.0
var air_jumps := MAX_AIR_JUMPS
var is_crouching := false
var is_sliding := false
var is_wall_sliding := false




@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visuals: Node3D = $Node3D
@onready var animation_player: AnimationPlayer = $"Node3D/run-loop/AnimationPlayer"
@onready var model: Node3D = $"Node3D/run-loop"

@onready var stand_collision_y := collision_shape.position.y
@onready var stand_visuals_y := visuals.position.y
@onready var runParticles : GPUParticles3D = $"GPUParticles3D"

func _ready() -> void:
	add_to_group("player")
	spawn_position = global_position
	collision_shape.shape = collision_shape.shape.duplicate()
	floor_snap_length = FLOOR_SNAP_LENGTH
	grapple.create_beam()


func _physics_process(delta: float) -> void:
	if global_position.y < KILL_PLANE_Y:
		die()
	grapple.update(delta)
	if not is_grappling:
		_apply_gravity(delta)
	_update_floor_state(delta)

	wall.update(delta)
	_handle_jumping(delta)

	if not is_grappling:
		var input_axis := Input.get_axis("move_left", "move_right")
		var wants_crouch := Input.is_action_pressed("crouch")
		movement.update(delta, input_axis, wants_crouch)

	_handle_stomp()

	_apply_crouch_shape()
	move_and_slide()
	_update_animation()
	_update_facing(delta)
	_enable_particles()

func _update_animation() -> void:
	if is_on_floor() and absf(velocity.x) > 0.5:
		if not animation_player.is_playing():
			animation_player.play("run")
	else:
		animation_player.pause()


func _update_facing(delta: float) -> void:
	var target_yaw := 0.0
	if absf(velocity.x) > 0.5:
		target_yaw = PI / 2.0 if velocity.x > 0.0 else -PI / 2.0
	visuals.rotation.y = lerp_angle(visuals.rotation.y, target_yaw, minf(TURN_SPEED * delta, 1.0))


func die() -> void:
	end_grapple()
	velocity = Vector3.ZERO
	global_position = spawn_position
	is_sliding = false
	is_crouching = false
	stunned = false
	is_wall_sliding = false
	gravity_multiplier = DEFAULT_GRAVITY_MULTIPLIER
	air_jumps = MAX_AIR_JUMPS
	coyote_timer = 0.0
	wall_coyote_timer = 0.0
	wall_jump_lock_timer = 0.0
	last_wall_side = 0.0
	consume_jump_buffer()
	get_tree().call_group("camera_rig", "snap_to_target")


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta * gravity_multiplier
		velocity.y = maxf(velocity.y, -SPEED_CEILING)


func _update_floor_state(delta: float) -> void:
	coyote_timer = COYOTE_TIME if is_on_floor() else coyote_timer - delta

	if is_on_floor():
		gravity_multiplier = DEFAULT_GRAVITY_MULTIPLIER
		air_jumps = MAX_AIR_JUMPS
		last_wall_side = 0.0
		jump_buffer_waited = false
		stunned = false



func _handle_jumping(delta: float) -> void:
	var wall_ahead_x := _probe_wall_ahead()

	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = JUMP_BUFFER_TIME
		jump_buffer_waited = false
	else:
		jump_buffer_timer -= delta

	if jump_buffer_timer > 0.0:
		var can_wall_jump := wall_coyote_timer > 0.0 and not is_on_floor() and wall_normal_x != last_wall_side
		if can_wall_jump:
			wall.wall_jump()
		elif coyote_timer > 0.0:
			_ground_jump()
		elif air_jumps > 0 and (wall_ahead_x == 0.0 or wall_ahead_x == last_wall_side):
			_air_jump()
		elif wall_ahead_x != 0.0:
			jump_buffer_waited = true
	elif jump_buffer_waited and air_jumps > 0:
		_air_jump()

func _enable_particles() -> void:
	runParticles.emitting = is_on_floor() and absf(velocity.x) > DUST_MIN_SPEED
	runParticles.amount_ratio = 1.0 if is_sliding else 1.0 / SLIDE_DUST_MULT

func _probe_wall_ahead() -> float:
	if is_on_floor() or wall_coyote_timer > 0.0 or velocity.x == 0.0:
		return 0.0
	var probe_x := absf(velocity.x) * JUMP_BUFFER_TIME
	if test_move(global_transform, Vector3(signf(velocity.x) * probe_x, 0.0, 0.0)):
		return -signf(velocity.x)
	return 0.0



func _ground_jump() -> void:
	if not enable_ground_jumps:
		return
	velocity.y = JUMP_VELOCITY
	coyote_timer = 0.0
	consume_jump_buffer()


func _air_jump() -> void:
	if not enable_air_jumps:
		return
	velocity.y = JUMP_VELOCITY
	air_jumps -= 1
	end_grapple()
	consume_jump_buffer()


func consume_jump_buffer() -> void:
	jump_buffer_timer = 0.0
	jump_buffer_waited = false


func _handle_stomp() -> void:
	if not enable_stomp or is_on_floor() or not Input.is_action_just_pressed("stomp"):
		return
	stunned = true
	is_sliding = false
	end_grapple()
	velocity.x = 0.0
	gravity_multiplier = DEFAULT_GRAVITY_MULTIPLIER * 2.0


func _apply_crouch_shape() -> void:
	var target_height := CROUCH_HEIGHT if is_crouching else STAND_HEIGHT
	var capsule: CapsuleShape3D = collision_shape.shape
	if not is_crouching and capsule.height == CROUCH_HEIGHT and not _can_stand_up():
		target_height = CROUCH_HEIGHT
	if capsule.height == target_height:
		return
	capsule.height = target_height

	var crouched := target_height == CROUCH_HEIGHT
	var offset := (CROUCH_HEIGHT - STAND_HEIGHT) / 2.0
	var squash := CROUCH_HEIGHT / STAND_HEIGHT
	collision_shape.position.y = stand_collision_y + (offset if crouched else 0.0)
	visuals.scale = Vector3(1.0, squash, 1.0) if crouched else Vector3.ONE
	# Squash around the model's feet so it stays grounded in both states.
	visuals.position.y = stand_visuals_y + (model.position.y * (1.0 - squash) if crouched else 0.0)


func _can_stand_up() -> bool:
	return not test_move(global_transform, Vector3.UP * (STAND_HEIGHT - CROUCH_HEIGHT))
