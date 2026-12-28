extends RefCounted

const WALL_JUMP_UP := 18.0
const WALL_JUMP_KEEP := 0.85
const WALL_KICK := 7.0
const WALL_COYOTE_TIME := 0.15
const WALL_JUMP_LOCK_TIME := 0.1
const WALL_SLIDE_MAX_FALL := 12.0

var player: Player
var approach_speed := 0.0

var on_climbable_wall := false

func _init(player: Player) -> void:
	self.player = player

func update(delta: float) -> void:
	if not player.is_on_wall():
		approach_speed = absf(player.velocity.x)

	on_climbable_wall = player.is_on_wall_only() and absf(player.get_wall_normal().y) < 0.1 and absf(player.get_wall_normal().x) > 0.5
	if on_climbable_wall:
		player.wall_coyote_timer = WALL_COYOTE_TIME
		player.wall_normal_x = signf(player.get_wall_normal().x)
	else:
		player.wall_coyote_timer -= delta

	_update_wall_slide()
	player.wall_jump_lock_timer -= delta


func reset() -> void:
	player.wall_coyote_timer = 0.0
	player.wall_jump_lock_timer = 0.0
	player.last_wall_side = 0.0
	player.is_wall_sliding = false


func _update_wall_slide() -> void:
	var holding_toward_wall := signf(Input.get_axis("move_left", "move_right")) == -player.wall_normal_x
	player.is_wall_sliding = on_climbable_wall \
			and not player.is_on_floor() and not player.is_grappling and not player.stunned \
			and holding_toward_wall and player.velocity.y < 0.0
	if player.is_wall_sliding:
		player.velocity.y = maxf(player.velocity.y, -WALL_SLIDE_MAX_FALL)

func wall_jump() -> void:
	if not player.enable_wall_jumps:
		return
	var speed_x := minf(approach_speed * WALL_JUMP_KEEP + WALL_KICK, player.SPEED_CEILING)
	player.velocity.x = player.wall_normal_x * speed_x
	player.velocity.y = WALL_JUMP_UP
	print("walljump side=", player.wall_normal_x, " approach=", snappedf(approach_speed, 0.1), " launch=", Vector2(player.velocity.x, player.velocity.y))
	player.wall_coyote_timer = 0.0
	player.wall_jump_lock_timer = WALL_JUMP_LOCK_TIME
	player.last_wall_side = player.wall_normal_x
	player.is_sliding = false
	player.is_wall_sliding = false
	player.end_grapple()
	player.consume_jump_buffer()
