extends RefCounted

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


var player: Player

var is_grappling := false
var grapple_target: Node3D = null
var grapple_timer := 0.0
var grapple_speed := 0.0
var grapple_beam: MeshInstance3D


func _init(player: Player) -> void:
	self.player = player

func update(delta: float) -> void:
	_update_grapple(delta)
	_update_grapple_beam()


func _los_clear_to(target: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(player.global_position, target)
	query.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty()

func _find_grapple_point() -> Node3D:
	var best: Node3D = null
	var best_dist := GRAPPLE_RANGE
	for point in player.get_tree().get_nodes_in_group("grapple_points"):
		var dist := player.global_position.distance_to(point.global_position)
		if dist < best_dist and _los_clear_to(point.global_position):
			best = point
			best_dist = dist
	return best

func _update_grapple(delta: float) -> void:
	if not is_grappling:
		if player.enable_grapple and Input.is_action_just_pressed("grapple"):
			var point := _find_grapple_point()
			if point != null:
				_start_grapple(point)
		return

	if not player.enable_grapple:
		_release_grapple(1.0)
		return

	grapple_timer += delta
	if not is_instance_valid(grapple_target) \
			or grapple_timer > GRAPPLE_MAX_TIME \
			or not _los_clear_to(grapple_target.global_position):
		_release_grapple(1.0)
		return

	var to_target := grapple_target.global_position - player.global_position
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
	player.velocity = pull_dir * grapple_speed

func _update_point_fx(in_cue: bool, in_window: bool) -> void:
	if is_instance_valid(grapple_target) and grapple_target.has_method("set_window_state"):
		grapple_target.set_window_state(in_cue, in_window)

func _update_grapple_beam() -> void:
	if not is_grappling or not is_instance_valid(grapple_target):
		grapple_beam.visible = false
		return
	var from := player.collision_shape.global_position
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
	var to_point := point.global_position - player.global_position
	var pull_dir := Vector3(to_point.x, to_point.y, 0.0).normalized()
	grapple_speed = clampf(player.velocity.dot(pull_dir), GRAPPLE_START_SPEED, player.SPEED_CEILING)
	player.is_sliding = false
	player.is_crouching = false
	player.stunned = false
	player.air_jumps = player.MAX_AIR_JUMPS


func _release_grapple(mult: float) -> void:
	if is_instance_valid(grapple_target):
		var to_target := grapple_target.global_position - player.global_position
		var distance := Vector2(to_target.x, to_target.y).length()
		var pull_dir := Vector3(to_target.x, to_target.y, 0.0).normalized()
		var launch := grapple_speed * mult
		if mult > 1.0:
			var full_gain := grapple_speed * (GRAPPLE_PERFECT_MULT - 1.0)
			var headroom := player.SPEED_CEILING - grapple_speed
			launch = grapple_speed + minf(full_gain, headroom * GRAPPLE_HEADROOM_RATE)
		player.velocity = pull_dir * launch
		if mult == GRAPPLE_FUMBLE_MULT and grapple_target.has_method("flash_fail"):
			grapple_target.flash_fail()
		print("grapple release mult=", mult, " dist=", snappedf(distance, 0.1), " speed=", snappedf(player.velocity.length(), 0.1))
	end()


func end() -> void:
	_update_point_fx(false, false)
	is_grappling = false
	grapple_target = null
	grapple_timer = 0.0

func create_beam() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = GRAPPLE_BEAM_RADIUS
	mesh.bottom_radius = GRAPPLE_BEAM_RADIUS
	mesh.height = 1.0
	mesh.radial_segments = 8
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = GRAPPLE_BEAM_COLOR
	mesh.material = material
	grapple_beam = MeshInstance3D.new()
	grapple_beam.mesh = mesh
	grapple_beam.visible = false
	player.add_child(grapple_beam)
