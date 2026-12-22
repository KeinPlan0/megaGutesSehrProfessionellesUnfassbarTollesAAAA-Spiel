extends Node3D

@export var target: Node3D
@export var follow_speed := 5.0
@export var z_offset := 5.0

func _ready() -> void:
	if target == null:
		target = get_tree().get_first_node_in_group("player") as Node3D
	if target == null:
		push_warning("CameraRig has no target")
		return
	global_position = target.global_position

func _physics_process(delta: float) -> void:
	if target == null:
		return
	var target_pos := target.global_position
	target_pos.z = z_offset

	# Frame-rate independent smoothing: t converges towards 1 as delta grows.
	var t := 1.0 - exp(-follow_speed * delta)
	global_position = global_position.lerp(target_pos, t)

func _adopt_target() -> void:
	target = get_tree().get_first_node_in_group("player") as Node3D

func snap_to_target() -> void:
	if target == null:
		return
	var target_pos := target.global_position
	target_pos.z = z_offset
	global_position = target_pos
