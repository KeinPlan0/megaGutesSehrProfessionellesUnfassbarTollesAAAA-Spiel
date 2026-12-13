extends Node3D

@export var target: Node3D
@export var follow_speed := 5.0
@export var z_offset := 5.0

func _ready() -> void:
	global_position = target.global_position

func _physics_process(delta: float) -> void:
	var target_pos := target.global_position
	target_pos.z = z_offset

	# Frame-rate independent smoothing: t converges towards 1 as delta grows.
	var t := 1.0 - exp(-follow_speed * delta)
	global_position = global_position.lerp(target_pos, t)
