extends RefCounted

const DUST_MIN_SPEED := 0.5
const SLIDE_DUST_MULT := 5.0

var player: Player


func _init(player: Player) -> void:
	self.player = player


func update() -> void:
	player.run_particles.emitting = player.is_on_floor() and absf(player.velocity.x) > DUST_MIN_SPEED
	player.run_particles.amount_ratio = 1.0 if player.is_sliding else 1.0 / SLIDE_DUST_MULT
