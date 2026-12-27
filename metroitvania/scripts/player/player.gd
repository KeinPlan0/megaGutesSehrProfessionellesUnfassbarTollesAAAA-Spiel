extends CharacterBody3D
class_name Player

#region Config
# General Player Stats
const SPEED_CEILING := 50.0
const FLOOR_SNAP_LENGTH := 1.0

# Jumping
const MAX_AIR_JUMPS := 1
const COYOTE_TIME := 0.1
const DEFAULT_GRAVITY_MULTIPLIER := 3.0

# Kill Player
const KILL_PLANE_Y := -50.0

@export_group("Ability Toggles")
@export var enable_ground_jumps := true
@export var enable_air_jumps := true
@export var enable_wall_jumps := true
@export var enable_slides := true
@export var enable_grapple := true
@export var enable_stomp := true
#endregion

#region Systems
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

const WallSystem := preload("res://scripts/player/wall_system.gd")
var wall := WallSystem.new(self)

func wall_jump() -> void:
	wall.wall_jump()
#-------------------------------------------------------------------------------
# Jump System
const JumpSystem := preload("res://scripts/player/jump_system.gd")
var jump := JumpSystem.new(self)

#-------------------------------------------------------------------------------
# Crouch System
const CrouchSystem := preload("res://scripts/player/crouch_system.gd")
var crouch := CrouchSystem.new(self)

#-------------------------------------------------------------------------------
# Stomp System
const StompSystem := preload("res://scripts/player/stomp_system.gd")
var stomp := StompSystem.new(self)

#-------------------------------------------------------------------------------
# Animation System
const AnimationSystem := preload("res://scripts/player/animation_system.gd")
var animation := AnimationSystem.new(self)

#-------------------------------------------------------------------------------
# FX System
const FXSystem := preload("res://scripts/player/fx_system.gd")
var fx := FXSystem.new(self)
#endregion

#region State
var gravity_multiplier := DEFAULT_GRAVITY_MULTIPLIER
var stunned := false
var spawn_position: Vector3

var coyote_timer := 0.0
var air_jumps := MAX_AIR_JUMPS
var jump_buffer_timer := 0.0
var jump_buffer_waited := false
var is_crouching := false
var is_sliding := false
var is_wall_sliding := false




@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visuals: Node3D = $Node3D
@onready var animation_player: AnimationPlayer = $"Node3D/run-loop/AnimationPlayer"
@onready var model: Node3D = $"Node3D/run-loop"

@onready var stand_collision_y := collision_shape.position.y
@onready var stand_visuals_y := visuals.position.y
@onready var run_particles: GPUParticles3D = $"GPUParticles3D"
#endregion

#region Main Loop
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
	jump.update(delta)

	if not is_grappling:
		var input_axis := Input.get_axis("move_left", "move_right")
		var wants_crouch := Input.is_action_pressed("crouch")
		movement.update(delta, input_axis, wants_crouch)

	stomp.update()

	crouch.update()
	move_and_slide()
	animation.update(delta)
	fx.update()
#endregion

#region API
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


func consume_jump_buffer() -> void:
	jump_buffer_timer = 0.0
	jump_buffer_waited = false
#endregion

#region Helpers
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
#endregion
