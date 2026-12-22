extends CharacterBody3D

# Horizontal movement
const SPEED := 10.0
const CROUCH_SPEED := 5.0
const ACCELERATION := 100.0
const DECELERATION := 100.0
const DRAG := 5.0
const SPEED_CEILING := 50.0
const KILL_PLANE_Y := -50.0

# Jumping
const JUMP_VELOCITY := 18.0
const MAX_AIR_JUMPS := 1
const COYOTE_TIME := 0.1
const JUMP_BUFFER_TIME := 0.15
const DEFAULT_GRAVITY_MULTIPLIER := 3.0

# Sliding
const MIN_SLIDE_SPEED := 6.0
const SLIDE_FRICTION := 4.0
const SLIDE_GRAVITY_MULTIPLIER := 3.0
const SLIDE_BOOST := 2.5
const SLIDE_TERMINAL_SPEED := 36.0

# Crouching
const STAND_HEIGHT := 2.0
const CROUCH_HEIGHT := 1.0

# Wall jumps
const WALL_JUMP_UP := 18.0
const WALL_JUMP_KEEP := 0.85
const WALL_KICK := 7.0
const WALL_COYOTE_TIME := 0.15
const WALL_JUMP_LOCK_TIME := 0.1
const WALL_SLIDE_MAX_FALL := 12.0

const FLOOR_SNAP_LENGTH := 1.0

const TURN_SPEED := 12.0

# Grappling Hook
const GRAPPLE_RANGE := 14.0
const GRAPPLE_START_SPEED := 12.0
const GRAPPLE_MAX_SPEED := 20.0
const GRAPPLE_ACCELERATION := 70.0
const GRAPPLE_MAX_TIME := 3.0

const GRAPPLE_WINDOW_START := 8.0
const GRAPPLE_WINDOW_END := 4.0

const GRAPPLE_WINDOW_CUE := 12.0
const GRAPPLE_PERFECT_MULT := 1.4
const GRAPPLE_FUMBLE_MULT := 0.4
const GRAPPLE_HEADROOM_RATE := 0.75
const GRAPPLE_BEAM_RADIUS := 0.05
const GRAPPLE_BEAM_COLOR := Color(1.0, 0.9, 0.6)


# Particles
const DUST_MIN_SPEED := 0.5
const SLIDE_DUST_MULT := 5.0


@export_group("Ability Toggles")
@export var enable_ground_jumps := true
@export var enable_air_jumps := true
@export var enable_wall_jumps := true
@export var enable_slides := true
@export var enable_grapple := true
@export var enable_stomp := true

var gravity_multiplier := DEFAULT_GRAVITY_MULTIPLIER
var stunned := false
var spawn_position: Vector3

var coyote_timer := 0.0
var air_jumps := MAX_AIR_JUMPS
var is_crouching := false
var is_sliding := false
var is_wall_sliding := false

var wall_coyote_timer := 0.0
var wall_normal_x := 0.0
var wall_jump_lock_timer := 0.0
var last_wall_side := 0.0
var approach_speed := 0.0
var on_climbable_wall := false

var jump_buffer_timer := 0.0
var jump_buffer_waited := false

var is_grappling := false
var grapple_target: Node3D = null
var grapple_timer := 0.0
var grapple_speed := 0.0
var grapple_beam: MeshInstance3D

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
	grapple_beam = _create_grapple_beam()


func _physics_process(delta: float) -> void:
	if global_position.y < KILL_PLANE_Y:
		die()
	_update_grapple(delta)
	_update_grapple_beam()
	if not is_grappling:
		_apply_gravity(delta)
	_update_floor_state(delta)
	_update_wall_jump_state(delta)
	_handle_jumping(delta)

	if not is_grappling:
		var input_axis := Input.get_axis("move_left", "move_right")
		var wants_crouch := Input.is_action_pressed("crouch")
		_handle_horizontal_movement(delta, input_axis, wants_crouch)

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
	_end_grapple()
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
	_consume_jump_buffer()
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


func _update_wall_jump_state(delta: float) -> void:
	if not is_on_wall():
		approach_speed = absf(velocity.x)

	on_climbable_wall = is_on_wall_only() and absf(get_wall_normal().y) < 0.1 and absf(get_wall_normal().x) > 0.5
	if on_climbable_wall:
		wall_coyote_timer = WALL_COYOTE_TIME
		wall_normal_x = signf(get_wall_normal().x)
	else:
		wall_coyote_timer -= delta

	_update_wall_slide()
	wall_jump_lock_timer -= delta


func _update_wall_slide() -> void:
	var holding_toward_wall := signf(Input.get_axis("move_left", "move_right")) == -wall_normal_x
	is_wall_sliding = on_climbable_wall \
			and not is_on_floor() and not is_grappling and not stunned \
			and holding_toward_wall and velocity.y < 0.0
	if is_wall_sliding:
		velocity.y = maxf(velocity.y, -WALL_SLIDE_MAX_FALL)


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
			_wall_jump()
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

func _wall_jump() -> void:
	if not enable_wall_jumps:
		return
	var speed_x := minf(approach_speed + WALL_JUMP_BOOST, SPEED_CEILING)
	var entry := Vector2(velocity.x, velocity.y)
	velocity.x = wall_normal_x * speed_x
	velocity.y = WALL_JUMP_UP
	print("walljump side=", wall_normal_x, " approach=", snappedf(approach_speed, 0.1), " launch=", Vector2(velocity.x, velocity.y))
	wall_coyote_timer = 0.0
	wall_jump_lock_timer = WALL_JUMP_LOCK_TIME
	last_wall_side = wall_normal_x
	is_sliding = false
	is_wall_sliding = false
	_end_grapple()
	_consume_jump_buffer()


func _ground_jump() -> void:
	if not enable_ground_jumps:
		return
	velocity.y = JUMP_VELOCITY
	coyote_timer = 0.0
	_consume_jump_buffer()


func _air_jump() -> void:
	if not enable_air_jumps:
		return
	velocity.y = JUMP_VELOCITY
	air_jumps -= 1
	_end_grapple()
	_consume_jump_buffer()


func _consume_jump_buffer() -> void:
	jump_buffer_timer = 0.0
	jump_buffer_waited = false


func _handle_horizontal_movement(delta: float, input_axis: float, wants_crouch: bool) -> void:
	var downhill_x := 0.0
	var slide_pull_x := 0.0
	if is_on_floor():
		var along_x := _gravity_along_floor().x
		downhill_x = along_x * gravity_multiplier
		slide_pull_x = along_x * SLIDE_GRAVITY_MULTIPLIER

	if is_sliding and not enable_slides:
		is_sliding = false

	_try_start_slide(wants_crouch, downhill_x)

	if is_sliding:
		_apply_slide(delta, downhill_x, slide_pull_x, wants_crouch)
	else:
		_apply_normal_movement(delta, input_axis, wants_crouch)


func _gravity_along_floor() -> Vector3:
	var gravity := get_gravity()
	var normal := get_floor_normal()
	return gravity - normal * gravity.dot(normal)


func _try_start_slide(wants_crouch: bool, downhill_x: float) -> void:
	if not enable_slides or not wants_crouch or not is_on_floor() or is_sliding:
		return
	var moving_fast := absf(velocity.x) > MIN_SLIDE_SPEED
	var on_steep_slope := absf(downhill_x) > SLIDE_FRICTION
	if not (moving_fast or on_steep_slope):
		return
	is_sliding = true
	is_crouching = true
	if moving_fast and absf(velocity.x) <= SPEED:
		velocity.x *= SLIDE_BOOST


func _apply_slide(delta: float, downhill_x: float, slide_pull_x: float, wants_crouch: bool) -> void:
	var pull := slide_pull_x
	if signf(pull) == signf(velocity.x):
		pull *= 1.0 - clampf(absf(velocity.x) / SLIDE_TERMINAL_SPEED, 0.0, 1.0)
	velocity.x += pull * delta
	velocity.x = move_toward(velocity.x, 0.0, SLIDE_FRICTION * delta)
	velocity.z = 0.0

	var current_horiz_speed := Vector2(velocity.x, velocity.z).length()
	var slowed_down := current_horiz_speed <= CROUCH_SPEED and absf(downhill_x) <= SLIDE_FRICTION
	if slowed_down or not is_on_floor() or not wants_crouch:
		is_sliding = false
		is_crouching = wants_crouch


func _apply_normal_movement(delta: float, input_axis: float, wants_crouch: bool) -> void:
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


func _handle_stomp() -> void:
	if not enable_stomp or is_on_floor() or not Input.is_action_just_pressed("stomp"):
		return
	stunned = true
	is_sliding = false
	_end_grapple()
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


func _los_clear_to(target: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position, target)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty()

func _find_grapple_point() -> Node3D:
	var best: Node3D = null
	var best_dist := GRAPPLE_RANGE
	for point in get_tree().get_nodes_in_group("grapple_points"):
		var dist := global_position.distance_to(point.global_position)
		if dist < best_dist and _los_clear_to(point.global_position):
			best = point
			best_dist = dist
	return best

func _update_grapple(delta: float) -> void:
	if not is_grappling:
		if enable_grapple and Input.is_action_just_pressed("grapple"):
			var point := _find_grapple_point()
			if point != null:
				_start_grapple(point)
		return

	if not enable_grapple:
		_release_grapple(1.0)
		return

	grapple_timer += delta
	if not is_instance_valid(grapple_target) \
			or grapple_timer > GRAPPLE_MAX_TIME \
			or not _los_clear_to(grapple_target.global_position):
		_release_grapple(1.0)
		return

	var to_target := grapple_target.global_position - global_position
	var distance := Vector2(to_target.x, to_target.y).length()
	_update_point_fx(distance <= GRAPPLE_WINDOW_CUE, distance <= GRAPPLE_WINDOW_START)

	if distance <= GRAPPLE_WINDOW_END:
		_release_grapple(GRAPPLE_FUMBLE_MULT)
		return

	if Input.is_action_just_released("grapple"):
		var perfect := distance <= GRAPPLE_WINDOW_START
		_release_grapple(GRAPPLE_PERFECT_MULT if perfect else 1.0)
		return

	var pull_dir := Vector3(to_target.x, to_target.y, 0.0).normalized()
	grapple_speed = minf(grapple_speed + GRAPPLE_ACCELERATION * delta, maxf(GRAPPLE_MAX_SPEED, grapple_speed))
	velocity = pull_dir * grapple_speed

func _update_point_fx(in_cue: bool, in_window: bool) -> void:
	if is_instance_valid(grapple_target) and grapple_target.has_method("set_window_state"):
		grapple_target.set_window_state(in_cue, in_window)

func _update_grapple_beam() -> void:
	if not is_grappling or not is_instance_valid(grapple_target):
		grapple_beam.visible = false
		return
	var from := collision_shape.global_position
	var to := grapple_target.global_position
	var distance := from.distance_to(to)
	grapple_beam.visible = distance > 0.01
	if not grapple_beam.visible:
		return
	grapple_beam.global_position = (from + to) * 0.5
	grapple_beam.look_at(to, Vector3.BACK)
	grapple_beam.rotate_object_local(Vector3.RIGHT, PI / 2.0)
	grapple_beam.scale = Vector3(1.0, distance, 1.0)

func _start_grapple(point: Node3D) -> void:
	is_grappling = true
	grapple_target = point
	grapple_timer = 0.0
	var to_point := point.global_position - global_position
	var pull_dir := Vector3(to_point.x, to_point.y, 0.0).normalized()
	grapple_speed = clampf(velocity.dot(pull_dir), GRAPPLE_START_SPEED, SPEED_CEILING)
	is_sliding = false
	is_crouching = false
	stunned = false
	air_jumps = MAX_AIR_JUMPS


func _release_grapple(mult: float) -> void:
	if is_instance_valid(grapple_target):
		var to_target := grapple_target.global_position - global_position
		var distance := Vector2(to_target.x, to_target.y).length()
		var pull_dir := Vector3(to_target.x, to_target.y, 0.0).normalized()
		var launch := grapple_speed * mult
		if mult > 1.0:
			var full_gain := grapple_speed * (GRAPPLE_PERFECT_MULT - 1.0)
			var headroom := SPEED_CEILING - grapple_speed
			launch = grapple_speed + minf(full_gain, headroom * GRAPPLE_HEADROOM_RATE)
		velocity = pull_dir * launch
		if mult == GRAPPLE_FUMBLE_MULT and grapple_target.has_method("flash_fail"):
			grapple_target.flash_fail()
		print("grapple release mult=", mult, " dist=", snappedf(distance, 0.1), " speed=", snappedf(velocity.length(), 0.1))
	_end_grapple()


func _end_grapple() -> void:
	_update_point_fx(false, false)
	is_grappling = false
	grapple_target = null
	grapple_timer = 0.0

func _create_grapple_beam() -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = GRAPPLE_BEAM_RADIUS
	mesh.bottom_radius = GRAPPLE_BEAM_RADIUS
	mesh.height = 1.0
	mesh.radial_segments = 8
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = GRAPPLE_BEAM_COLOR
	mesh.material = material
	var beam := MeshInstance3D.new()
	beam.mesh = mesh
	beam.visible = false
	add_child(beam)
	return beam
