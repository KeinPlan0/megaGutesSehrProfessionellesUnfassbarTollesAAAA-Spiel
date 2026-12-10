extends CharacterBody3D

const SPEED := 10.0
const JUMP_VELOCITY := 18.0
const COYOTE_TIME := 0.1

var coyote_timer := 0.0

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta * 3
	
	coyote_timer = COYOTE_TIME if is_on_floor() else coyote_timer - delta
	
	if Input.is_action_just_pressed("jump") and coyote_timer > 0.0:
		velocity.y = JUMP_VELOCITY
		coyote_timer = 0.0
	
	velocity.x = Input.get_axis("move_left", "move_right") * SPEED
	velocity.z = 0.0
	
	move_and_slide()
